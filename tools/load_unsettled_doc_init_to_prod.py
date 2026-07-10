from __future__ import annotations

import argparse
from dataclasses import dataclass
from datetime import datetime
from decimal import Decimal
from pathlib import Path
import re

import openpyxl
import oracledb


ROOT_DIR = Path(__file__).resolve().parent.parent
DEFAULT_WORKBOOK_PATH = ROOT_DIR / "doc" / "未结单据初始化-提供给顾问.xlsx"
DEFAULT_ENV_PATH = Path(r"E:\soft\AIProjects\mcp\mcp-server-oracle\.env")
TARGET_DBLINK = "TO_EBS_PROD_APPS"
TARGET_GLOBAL_NAME = "PROD.AULDEY.COM"
TARGET_DB_NAME = "PRODCDB"


@dataclass(frozen=True)
class ColumnConfig:
    excel_header: str
    db_column: str
    oracle_type: str
    comment: str


@dataclass(frozen=True)
class TableConfig:
    table_name: str
    sheet_name: str
    table_comment: str
    columns: tuple[ColumnConfig, ...]
    sample_columns: tuple[str, ...]


META_COLUMNS = (
    ("SOURCE_ROW_NUM", "NUMBER", "Excel 原始行号"),
    ("SOURCE_FILE_NAME", "VARCHAR2(240)", "来源文件名"),
    ("SOURCE_SHEET_NAME", "VARCHAR2(60)", "来源 Sheet 名"),
    ("LOAD_BATCH_ID", "VARCHAR2(30)", "本次装载批次号"),
)

AUDIT_COLUMNS = (
    ("CREATION_DATE", "DATE DEFAULT SYSDATE NOT NULL", "创建时间"),
    ("CREATED_BY", "NUMBER DEFAULT -1 NOT NULL", "创建人"),
    ("LAST_UPDATE_DATE", "DATE DEFAULT SYSDATE NOT NULL", "最后更新时间"),
    ("LAST_UPDATED_BY", "NUMBER DEFAULT -1 NOT NULL", "最后更新人"),
)

TABLE_CONFIGS = (
    TableConfig(
        table_name="CUX_UNSETTLED_DOC_INV_PAY",
        sheet_name="01-导入版-到票支付",
        table_comment="未结单据初始化到票支付数据表，对应 Excel Sheet: 01-导入版-到票支付",
        columns=(
            ColumnConfig("单据类型", "DOC_TYPE", "VARCHAR2(30)", "单据类型"),
            ColumnConfig("费用类型", "FEE_TYPE", "VARCHAR2(30)", "费用类型"),
            ColumnConfig("公司段", "COMPANY_SEGMENT", "VARCHAR2(60)", "公司段"),
            ColumnConfig("供应商名称", "VENDOR_NAME", "VARCHAR2(240)", "供应商名称"),
            ColumnConfig("供应商编号", "VENDOR_NUMBER", "VARCHAR2(60)", "供应商编号"),
            ColumnConfig("供应商地点", "VENDOR_SITE_NAME", "VARCHAR2(60)", "供应商地点"),
            ColumnConfig("发票日期", "INVOICE_DATE", "DATE", "发票日期"),
            ColumnConfig("发票号", "INVOICE_NUM", "VARCHAR2(60)", "发票号"),
            ColumnConfig("发票币种", "INVOICE_CURRENCY_CODE", "VARCHAR2(15)", "发票币种"),
            ColumnConfig("余额-原币", "BALANCE_AMOUNT", "NUMBER(18,2)", "余额-原币"),
            ColumnConfig("摘要", "SUMMARY_TEXT", "VARCHAR2(240)", "摘要"),
            ColumnConfig("员工姓名", "EMPLOYEE_NAME", "VARCHAR2(60)", "员工姓名"),
            ColumnConfig("员工工号", "EMPLOYEE_NUM", "VARCHAR2(60)", "员工工号"),
            ColumnConfig("员工部门编码", "EMPLOYEE_DEPT_CODE", "VARCHAR2(60)", "员工部门编码"),
        ),
        sample_columns=("SOURCE_ROW_NUM", "VENDOR_NAME", "INVOICE_NUM", "BALANCE_AMOUNT"),
    ),
    TableConfig(
        table_name="CUX_UNSETTLED_DOC_PREPAY",
        sheet_name="02-导入版-无票预付",
        table_comment="未结单据初始化无票预付数据表，对应 Excel Sheet: 02-导入版-无票预付",
        columns=(
            ColumnConfig("单据类型", "DOC_TYPE", "VARCHAR2(30)", "单据类型"),
            ColumnConfig("费用类型", "FEE_TYPE", "VARCHAR2(30)", "费用类型"),
            ColumnConfig("公司段", "COMPANY_SEGMENT", "VARCHAR2(60)", "公司段"),
            ColumnConfig("科目描述", "ACCOUNT_DESC", "VARCHAR2(60)", "科目描述"),
            ColumnConfig("供应商名称", "VENDOR_NAME", "VARCHAR2(240)", "供应商名称"),
            ColumnConfig("供应商编号", "VENDOR_NUMBER", "VARCHAR2(60)", "供应商编号"),
            ColumnConfig("供应商地点", "VENDOR_SITE_NAME", "VARCHAR2(60)", "供应商地点"),
            ColumnConfig("发票日期", "INVOICE_DATE", "DATE", "发票日期"),
            ColumnConfig("发票号", "INVOICE_NUM", "VARCHAR2(60)", "发票号"),
            ColumnConfig("发票币种", "INVOICE_CURRENCY_CODE", "VARCHAR2(15)", "发票币种"),
            ColumnConfig("余额-原币", "BALANCE_AMOUNT", "NUMBER(18,2)", "余额-原币"),
            ColumnConfig("摘要", "SUMMARY_TEXT", "VARCHAR2(240)", "摘要"),
            ColumnConfig("员工姓名", "EMPLOYEE_NAME", "VARCHAR2(60)", "员工姓名"),
            ColumnConfig("员工工号", "EMPLOYEE_NUM", "VARCHAR2(60)", "员工工号"),
            ColumnConfig("员工部门编码", "EMPLOYEE_DEPT_CODE", "VARCHAR2(60)", "员工部门编码"),
        ),
        sample_columns=("SOURCE_ROW_NUM", "VENDOR_NAME", "INVOICE_NUM", "BALANCE_AMOUNT"),
    ),
)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="创建并装载未结单据初始化表到 PROD")
    parser.add_argument("--workbook", type=Path, default=DEFAULT_WORKBOOK_PATH)
    parser.add_argument("--env-file", type=Path, default=DEFAULT_ENV_PATH)
    parser.add_argument("--preview", action="store_true", help="只读取工作簿并打印统计信息")
    parser.add_argument(
        "--replace-existing",
        action="store_true",
        help="当目标表已存在且有数据时，先清空再重装",
    )
    return parser.parse_args()


def read_env_file(path: Path) -> dict[str, str]:
    env: dict[str, str] = {}
    for raw_line in path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        env[key.strip()] = value.strip()
    return env


def init_oracle_client(lib_dir: str | None) -> None:
    if not lib_dir:
        return
    try:
        oracledb.init_oracle_client(lib_dir=lib_dir)
    except Exception as exc:
        if "already been initialized" not in str(exc):
            raise


def connect_from_env(env: dict[str, str]) -> oracledb.Connection:
    conn_str = env.get("ORACLE_CONNECTION_STRING")
    if not conn_str:
        raise RuntimeError(".env 中缺少 ORACLE_CONNECTION_STRING")

    match = re.fullmatch(r"([^/]+)/([^@]+)@(.+)", conn_str)
    if not match:
        raise RuntimeError("无法解析 ORACLE_CONNECTION_STRING，请检查 .env 配置")

    user, password, dsn = match.groups()
    return oracledb.connect(user=user, password=password, dsn=dsn)


def normalize_value(value: object, oracle_type: str) -> object:
    if value is None:
        return None
    if oracle_type == "DATE":
        return value
    if oracle_type.startswith("NUMBER"):
        return Decimal(str(value))
    return str(value)


def load_workbook_rows(workbook_path: Path) -> tuple[str, dict[str, list[dict[str, object]]]]:
    workbook = openpyxl.load_workbook(workbook_path, data_only=True, read_only=True)
    file_name = workbook_path.name
    data_by_table: dict[str, list[dict[str, object]]] = {}

    for config in TABLE_CONFIGS:
        worksheet = workbook[config.sheet_name]
        rows = worksheet.iter_rows(values_only=True)
        header_row = list(next(rows))
        expected_headers = [column.excel_header for column in config.columns]
        if header_row[: len(expected_headers)] != expected_headers:
            raise RuntimeError(
                f"Sheet {config.sheet_name} 表头不匹配，期望 {expected_headers}，实际 {header_row[:len(expected_headers)]}"
            )

        table_rows: list[dict[str, object]] = []
        for row_index, row in enumerate(rows, start=2):
            if all(cell is None for cell in row[: len(expected_headers)]):
                continue

            current_row = {
                "SOURCE_ROW_NUM": row_index,
                "SOURCE_FILE_NAME": file_name,
                "SOURCE_SHEET_NAME": config.sheet_name,
            }
            for column_index, column in enumerate(config.columns):
                current_row[column.db_column] = normalize_value(row[column_index], column.oracle_type)
            table_rows.append(current_row)

        data_by_table[config.table_name] = table_rows

    return file_name, data_by_table


def preview_workbook(data_by_table: dict[str, list[dict[str, object]]]) -> None:
    for config in TABLE_CONFIGS:
        rows = data_by_table[config.table_name]
        print(f"[{config.sheet_name}] -> {config.table_name}: {len(rows)} rows")
        if rows:
            sample = rows[0]
            print(
                "  sample:",
                sample["SOURCE_ROW_NUM"],
                sample.get("VENDOR_NAME"),
                sample.get("INVOICE_NUM"),
                sample.get("BALANCE_AMOUNT"),
            )


def build_remote_ddl(config: TableConfig) -> list[str]:
    column_lines = [f"  {name:<22} {data_type} NOT NULL" for name, data_type, _ in META_COLUMNS]
    column_lines.extend(
        f"  {column.db_column:<22} {column.oracle_type}" for column in config.columns
    )
    column_lines.extend(f"  {name:<22} {data_type}" for name, data_type, _ in AUDIT_COLUMNS)

    statements = [
        f"CREATE TABLE APPS.{config.table_name}\n(\n" + ",\n".join(column_lines) + "\n)",
        f"COMMENT ON TABLE APPS.{config.table_name} IS '{config.table_comment}'",
    ]

    for name, _, comment in META_COLUMNS:
        statements.append(f"COMMENT ON COLUMN APPS.{config.table_name}.{name} IS '{comment}'")
    for column in config.columns:
        statements.append(
            f"COMMENT ON COLUMN APPS.{config.table_name}.{column.db_column} IS '{column.comment}'"
        )
    for name, _, comment in AUDIT_COLUMNS:
        statements.append(f"COMMENT ON COLUMN APPS.{config.table_name}.{name} IS '{comment}'")

    statements.append(
        f"ALTER TABLE APPS.{config.table_name} ADD CONSTRAINT {config.table_name}_PK PRIMARY KEY (SOURCE_ROW_NUM)"
    )
    return statements


def execute_remote_ddl(cursor: oracledb.Cursor, ddl_sql: str) -> None:
    cursor.execute(
        f"BEGIN DBMS_UTILITY.EXEC_DDL_STATEMENT@{TARGET_DBLINK}(:ddl_sql); END;",
        ddl_sql=ddl_sql,
    )


def query_single_value(cursor: oracledb.Cursor, sql: str, **binds: object) -> object:
    cursor.execute(sql, binds)
    row = cursor.fetchone()
    return row[0] if row else None


def ensure_prod_target(cursor: oracledb.Cursor) -> tuple[str, str, str]:
    global_name = query_single_value(cursor, f"SELECT GLOBAL_NAME FROM GLOBAL_NAME@{TARGET_DBLINK}")
    db_name = query_single_value(cursor, f"SELECT NAME FROM V$DATABASE@{TARGET_DBLINK}")
    current_schema = query_single_value(
        cursor,
        f"SELECT SYS_CONTEXT('USERENV', 'CURRENT_SCHEMA') FROM DUAL@{TARGET_DBLINK}",
    )
    if global_name != TARGET_GLOBAL_NAME or db_name != TARGET_DB_NAME:
        raise RuntimeError(
            f"DBLink 落点异常，期望 {TARGET_GLOBAL_NAME}/{TARGET_DB_NAME}，实际 {global_name}/{db_name}"
        )
    return str(global_name), str(db_name), str(current_schema)


def remote_table_exists(cursor: oracledb.Cursor, table_name: str) -> bool:
    count = query_single_value(
        cursor,
        f"""
        SELECT COUNT(*)
          FROM ALL_OBJECTS@{TARGET_DBLINK}
         WHERE OWNER = 'APPS'
           AND OBJECT_NAME = :table_name
           AND OBJECT_TYPE = 'TABLE'
        """,
        table_name=table_name,
    )
    return bool(count)


def remote_table_columns(cursor: oracledb.Cursor, table_name: str) -> list[str]:
    cursor.execute(
        f"""
        SELECT COLUMN_NAME
          FROM ALL_TAB_COLUMNS@{TARGET_DBLINK}
         WHERE OWNER = 'APPS'
           AND TABLE_NAME = :table_name
         ORDER BY COLUMN_ID
        """,
        table_name=table_name,
    )
    return [row[0] for row in cursor.fetchall()]


def expected_column_names(config: TableConfig) -> list[str]:
    names = [name for name, _, _ in META_COLUMNS]
    names.extend(column.db_column for column in config.columns)
    names.extend(name for name, _, _ in AUDIT_COLUMNS)
    return names


def remote_table_row_count(cursor: oracledb.Cursor, table_name: str) -> int:
    return int(query_single_value(cursor, f"SELECT COUNT(*) FROM APPS.{table_name}@{TARGET_DBLINK}"))


def truncate_remote_table(cursor: oracledb.Cursor, table_name: str) -> None:
    execute_remote_ddl(cursor, f"TRUNCATE TABLE APPS.{table_name}")


def insert_remote_rows(
    cursor: oracledb.Cursor,
    config: TableConfig,
    rows: list[dict[str, object]],
    load_batch_id: str,
) -> None:
    insert_columns = [name for name, _, _ in META_COLUMNS]
    insert_columns.extend(column.db_column for column in config.columns)
    insert_sql = (
        f"INSERT INTO APPS.{config.table_name}@{TARGET_DBLINK} ("
        + ", ".join(insert_columns)
        + ") VALUES ("
        + ", ".join(f":{index + 1}" for index in range(len(insert_columns)))
        + ")"
    )

    bind_rows: list[tuple[object, ...]] = []
    for row in rows:
        bind_row: list[object] = [
            row["SOURCE_ROW_NUM"],
            row["SOURCE_FILE_NAME"],
            row["SOURCE_SHEET_NAME"],
            load_batch_id,
        ]
        for column in config.columns:
            bind_row.append(row[column.db_column])
        bind_rows.append(tuple(bind_row))

    cursor.executemany(insert_sql, bind_rows)


def fetch_object_status(cursor: oracledb.Cursor, table_name: str) -> tuple[str, str, str, str]:
    cursor.execute(
        f"""
        SELECT OWNER, OBJECT_NAME, OBJECT_TYPE, STATUS
          FROM ALL_OBJECTS@{TARGET_DBLINK}
         WHERE OWNER = 'APPS'
           AND OBJECT_NAME = :table_name
           AND OBJECT_TYPE = 'TABLE'
        """,
        table_name=table_name,
    )
    row = cursor.fetchone()
    if not row:
        raise RuntimeError(f"ALL_OBJECTS@{TARGET_DBLINK} 未找到 APPS.{table_name}")
    return tuple(str(value) if value is not None else "NULL" for value in row)


def fetch_remote_samples(cursor: oracledb.Cursor, config: TableConfig) -> list[tuple[object, ...]]:
    sample_expr = ", ".join(config.sample_columns)
    cursor.execute(
        f"""
        SELECT {sample_expr}
          FROM (
                SELECT {sample_expr}
                  FROM APPS.{config.table_name}@{TARGET_DBLINK}
                 ORDER BY SOURCE_ROW_NUM
               )
         WHERE ROWNUM <= 3
        """
    )
    return cursor.fetchall()


def main() -> None:
    args = parse_args()
    _, data_by_table = load_workbook_rows(args.workbook)

    if args.preview:
        preview_workbook(data_by_table)
        return

    env = read_env_file(args.env_file)
    init_oracle_client(env.get("ORACLE_CLIENT_LIB_DIR"))
    load_batch_id = datetime.now().strftime("%Y%m%d%H%M%S")

    with connect_from_env(env) as connection:
        with connection.cursor() as cursor:
            global_name, db_name, current_schema = ensure_prod_target(cursor)
            print(f"TARGET: {global_name}/{db_name}, REMOTE_SCHEMA={current_schema}")

            for config in TABLE_CONFIGS:
                rows = data_by_table[config.table_name]
                if not remote_table_exists(cursor, config.table_name):
                    for ddl_sql in build_remote_ddl(config):
                        execute_remote_ddl(cursor, ddl_sql)
                else:
                    actual_columns = remote_table_columns(cursor, config.table_name)
                    expected_columns = expected_column_names(config)
                    if actual_columns != expected_columns:
                        raise RuntimeError(
                            f"APPS.{config.table_name} 已存在但字段不匹配。\n"
                            f"实际: {actual_columns}\n期望: {expected_columns}"
                        )

                    existing_rows = remote_table_row_count(cursor, config.table_name)
                    if existing_rows > 0 and not args.replace_existing:
                        raise RuntimeError(
                            f"APPS.{config.table_name} 已存在且有 {existing_rows} 行数据。"
                            "如需覆盖，请显式传入 --replace-existing。"
                        )
                    if existing_rows > 0:
                        truncate_remote_table(cursor, config.table_name)

                insert_remote_rows(cursor, config, rows, load_batch_id)
                connection.commit()

                actual_count = remote_table_row_count(cursor, config.table_name)
                if actual_count != len(rows):
                    raise RuntimeError(
                        f"APPS.{config.table_name} 行数校验失败，期望 {len(rows)}，实际 {actual_count}"
                    )

                object_status = fetch_object_status(cursor, config.table_name)
                print(f"OBJECT: {object_status}")
                print(f"LOADED: APPS.{config.table_name} -> {actual_count} rows")
                for sample in fetch_remote_samples(cursor, config):
                    print(f"  SAMPLE: {sample}")


if __name__ == "__main__":
    main()
