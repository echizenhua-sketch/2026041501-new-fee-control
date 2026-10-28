# -*- coding: utf-8 -*-
"""
===============================================================
  Program Name:   compile_pkg_to_prod.py
  Author      :   echizenhua
  Created     :   2026-10-09
  Purpose     :   通用 PL/SQL 包编译器：把本地 pkg/<PKG>.pck 编译到 PROD
  Parameters  :
               argv[1..n]  -- 包名（不含扩展名），可一次传多个
               --marker=X   -- 可选，编译后必须在 PROD 包体源码中命中的标记，可多次
               --dry-run    -- 只做本地分片自检，不连库
  Return      :   0=成功，非0=失败
  Description :   经 UAT 会话桥接、DBLink @to_ebs_prod_apps、PROD 本地
                  CLOB DBMS_SQL.PARSE 编译包规范与包体。
                  编译前校验目标库身份，编译后校验对象状态、ALL_ERRORS
                  与源码标记，最后无条件清理临时编译器。
                  逻辑沿用 compile_ar_inv_pkg_to_prod.py，仅做包名参数化。
  Update History
  Version    Date         Name             Description
  --------  ----------   ---------------   --------------------
  V1.0      2026-10-09   echizenhua        初始创建（由单包脚本泛化而来）
  V1.1      2026-10-09   echizenhua        远端临时过程首调容忍并重试 ORA-04062（会话持有旧时间戳描述）
  V1.2      2026-10-09   echizenhua        新增 --part 分段编译，支持只替换包体以避开在跑请求的依赖失效冲击
===============================================================
"""

from __future__ import annotations

import re
import sys
from datetime import datetime
from pathlib import Path

import oracledb

ROOT = Path(__file__).resolve().parents[1]
DBLINK = "@to_ebs_prod_apps"
MAX_CHUNK_BYTES = 3200
DELIMS = ["~", "^", "#", "!", "%", "|", "`"]

HELPER_PROC = """
CREATE OR REPLACE PROCEDURE APPS.CUX_CODEX_DDL_COMPILE(P_RUN_ID IN VARCHAR2) AUTHID DEFINER IS
  L_CURSOR INTEGER;
  L_SOURCE CLOB;
BEGIN
  DBMS_LOB.CREATETEMPORARY(L_SOURCE, TRUE);
  FOR R IN (SELECT CHUNK_TEXT FROM APPS.CUX_CODEX_DDL_STAGE WHERE RUN_ID = P_RUN_ID ORDER BY CHUNK_NO) LOOP
    DBMS_LOB.APPEND(L_SOURCE, R.CHUNK_TEXT);
  END LOOP;
  IF DBMS_LOB.GETLENGTH(L_SOURCE) IS NULL THEN
    RAISE_APPLICATION_ERROR(-20000, 'NO DDL CHUNKS FOR RUN_ID=' || P_RUN_ID);
  END IF;
  L_CURSOR := DBMS_SQL.OPEN_CURSOR;
  BEGIN
    DBMS_SQL.PARSE(L_CURSOR, L_SOURCE, DBMS_SQL.NATIVE);
    DBMS_SQL.CLOSE_CURSOR(L_CURSOR);
    DBMS_LOB.FREETEMPORARY(L_SOURCE);
  EXCEPTION
    WHEN OTHERS THEN
      IF DBMS_SQL.IS_OPEN(L_CURSOR) THEN
        DBMS_SQL.CLOSE_CURSOR(L_CURSOR);
      END IF;
      IF DBMS_LOB.ISTEMPORARY(L_SOURCE) = 1 THEN
        DBMS_LOB.FREETEMPORARY(L_SOURCE);
      END IF;
      RAISE;
  END;
END CUX_CODEX_DDL_COMPILE;
""".strip()


def q(text: str) -> str:
    """用 q-quote 包裹文本；分隔符不得出现在文本里。"""
    for delim in DELIMS:
        if delim + "'" not in text:
            return f"q'{delim}{text}{delim}'"
    raise SystemExit("分片中包含全部分隔符，无法安全引用")


def chunks_by_line(text: str) -> list[str]:
    """按行聚合成不超过字节上限的分片，单行超限时在码点边界切开。"""
    chunks: list[str] = []
    buf: list[str] = []
    size = 0
    for line in text.splitlines(keepends=True):
        line_size = len(line.encode("utf-8"))
        if buf and size + line_size > MAX_CHUNK_BYTES:
            chunks.append("".join(buf))
            buf, size = [], 0
        if line_size > MAX_CHUNK_BYTES:
            if buf:
                chunks.append("".join(buf))
                buf, size = [], 0
            raw = line.encode("utf-8")
            start = 0
            while start < len(raw):
                end = min(start + MAX_CHUNK_BYTES, len(raw))
                while True:
                    try:
                        raw[start:end].decode("utf-8")
                        break
                    except UnicodeDecodeError:
                        end -= 1
                chunks.append(raw[start:end].decode("utf-8"))
                start = end
        else:
            buf.append(line)
            size += line_size
    if buf:
        chunks.append("".join(buf))
    return chunks


def split_package(text: str, pkg_name: str) -> list[str]:
    """按独立一行的斜杠切成包规范与包体两段。"""
    parts = [p.strip() + "\n" for p in re.split(r"(?m)^\s*/\s*$", text) if p.strip()]
    if len(parts) != 2:
        raise SystemExit(f"{pkg_name} 应切成 2 段（包规范+包体），实际 {len(parts)} 段")
    return parts


def load_source(pkg_name: str, markers: list[str]) -> list[str]:
    """读取并校验本地包源码。"""
    pkg_file = ROOT / "pkg" / f"{pkg_name}.pck"
    if not pkg_file.exists():
        raise SystemExit(f"源文件不存在：{pkg_file}")
    text = pkg_file.read_text(encoding="utf-8").replace("\ufeff", "").replace("\r\n", "\n")
    if "EDITIONABLE" in text.upper():
        raise SystemExit(f"{pkg_name} 源码含 EDITIONABLE，停止")
    for marker in markers:
        if marker not in text:
            raise SystemExit(f"{pkg_name} 源码缺少版本标记：{marker}")
    return split_package(text, pkg_name)


def self_check(pkg_name: str, parts: list[str]) -> None:
    """编译前自检：分片字节数与引用分隔符。"""
    for index, ddl in enumerate(parts, start=1):
        for number, chunk in enumerate(chunks_by_line(ddl), start=1):
            length = len(chunk.encode("utf-8"))
            if length > MAX_CHUNK_BYTES:
                raise SystemExit(f"{pkg_name} 第 {index} 段第 {number} 片超限：{length} 字节")
            q(chunk)
    print(f"[OK] {pkg_name} 分片自检通过")


def run(cursor, sql: str, **params):
    """执行一条语句并提交。"""
    cursor.execute(sql, **params)
    cursor.connection.commit()


def run_remote_proc(cursor, sql: str, **params):
    """
    调用远端临时过程并容忍一次 ORA-04062。
    临时编译器是本次会话经 DBLink 新建的，会话内可能仍持有上一轮同名
    远端过程的时间戳描述，首调必然抛 ORA-04062；该错误已迫使会话刷新
    描述缓存，重试一次即可正常执行。
    """
    try:
        run(cursor, sql, **params)
    except oracledb.DatabaseError as exc:
        if "ORA-04062" not in str(exc):
            raise
        print("[INFO] 远端过程时间戳已刷新(ORA-04062)，重试一次")
        run(cursor, sql, **params)


def gate_target(cursor) -> None:
    """目标库门禁：写任何东西之前先确认是 PROD。"""
    cursor.execute(f"SELECT GLOBAL_NAME FROM GLOBAL_NAME{DBLINK}")
    global_name = cursor.fetchone()[0]
    cursor.execute(f"SELECT NAME FROM V$DATABASE{DBLINK}")
    db_name = cursor.fetchone()[0]
    cursor.execute(f"SELECT USER FROM DUAL{DBLINK}")
    remote_user = cursor.fetchone()[0]
    print(f"目标：{global_name} / {db_name} / {remote_user}")
    if global_name != "PROD.AULDEY.COM" or db_name != "PRODCDB" or remote_user != "APPS":
        raise SystemExit("目标库门禁未通过，停止")


def rebuild_helper(cursor) -> None:
    """重建临时编译器（staging 表 + CLOB 解析过程）。"""
    run(cursor, f"""
        BEGIN
          BEGIN DBMS_UTILITY.EXEC_DDL_STATEMENT{DBLINK}('DROP TABLE APPS.CUX_CODEX_DDL_STAGE PURGE');
          EXCEPTION WHEN OTHERS THEN NULL; END;
          BEGIN DBMS_UTILITY.EXEC_DDL_STATEMENT{DBLINK}('DROP PROCEDURE APPS.CUX_CODEX_DDL_COMPILE');
          EXCEPTION WHEN OTHERS THEN NULL; END;
        END;
    """)
    run(cursor, f"""
        BEGIN
          DBMS_UTILITY.EXEC_DDL_STATEMENT{DBLINK}(
            'CREATE TABLE APPS.CUX_CODEX_DDL_STAGE (RUN_ID VARCHAR2(100) NOT NULL, CHUNK_NO NUMBER NOT NULL, CHUNK_TEXT VARCHAR2(4000), CONSTRAINT CUX_CODEX_DDL_STAGE_U1 UNIQUE (RUN_ID, CHUNK_NO))');
        END;
    """)
    run(cursor, f"BEGIN DBMS_UTILITY.EXEC_DDL_STATEMENT{DBLINK}(:ddl); END;", ddl=HELPER_PROC)
    cursor.execute(
        f"SELECT OBJECT_NAME, STATUS FROM ALL_OBJECTS{DBLINK} "
        "WHERE OWNER='APPS' AND OBJECT_NAME IN ('CUX_CODEX_DDL_STAGE','CUX_CODEX_DDL_COMPILE') ORDER BY 1"
    )
    print("编译器：", cursor.fetchall())


def drop_helper(cursor) -> None:
    """无条件清理临时编译器并复查残留。"""
    run(cursor, f"""
        BEGIN
          BEGIN DBMS_UTILITY.EXEC_DDL_STATEMENT{DBLINK}('DROP PROCEDURE APPS.CUX_CODEX_DDL_COMPILE');
          EXCEPTION WHEN OTHERS THEN NULL; END;
          BEGIN DBMS_UTILITY.EXEC_DDL_STATEMENT{DBLINK}('DROP TABLE APPS.CUX_CODEX_DDL_STAGE PURGE');
          EXCEPTION WHEN OTHERS THEN NULL; END;
        END;
    """)
    cursor.execute(
        f"SELECT OBJECT_NAME FROM ALL_OBJECTS{DBLINK} "
        "WHERE OWNER='APPS' AND OBJECT_NAME LIKE 'CUX_CODEX_DDL%'"
    )
    leftover = cursor.fetchall()
    print("临时对象残留：", leftover if leftover else "0")


def compile_pkg(cursor, pkg_name: str, parts: list[str], run_prefix: str,
                markers: list[str], only_parts: list[int] | None = None) -> None:
    """
    先包规范、后包体依序编译，并逐段校验状态与错误。
    only_parts 指定仅编译的段号（1=包规范，2=包体）。
    生产库上若有会话正在执行依赖本包的代码，可用 only_parts=[2] 只替换包体：
    重编包体不会使任何依赖对象失效，对在跑的请求零冲击。
    """
    for index, ddl in enumerate(parts, start=1):
        if only_parts and index not in only_parts:
            print(f"--- 跳过 {pkg_name} 第 {index} 段（按 --part 指定） ---")
            continue
        run_id = f"{run_prefix}{pkg_name}_{index}"
        chunks = chunks_by_line(ddl)
        print(f"=== {pkg_name} 第 {index} 段，{len(chunks)} 片，{run_id} ===")
        run(cursor, f"DELETE FROM APPS.CUX_CODEX_DDL_STAGE{DBLINK} WHERE RUN_ID = :run_id", run_id=run_id)
        for number, chunk in enumerate(chunks, start=1):
            run(
                cursor,
                f"INSERT INTO APPS.CUX_CODEX_DDL_STAGE{DBLINK} (RUN_ID, CHUNK_NO, CHUNK_TEXT) "
                "VALUES (:run_id, :chunk_no, :chunk_text)",
                run_id=run_id,
                chunk_no=number,
                chunk_text=chunk,
            )
        run_remote_proc(cursor, f"BEGIN APPS.CUX_CODEX_DDL_COMPILE{DBLINK}(:run_id); END;", run_id=run_id)
        cursor.execute(
            f"SELECT OBJECT_TYPE, STATUS, TO_CHAR(LAST_DDL_TIME,'YYYY-MM-DD HH24:MI:SS') "
            f"FROM ALL_OBJECTS{DBLINK} WHERE OWNER='APPS' AND OBJECT_NAME='{pkg_name}' ORDER BY OBJECT_TYPE"
        )
        print("状态：", cursor.fetchall())
        cursor.execute(
            f"SELECT TYPE, LINE, POSITION, TEXT FROM ALL_ERRORS{DBLINK} "
            f"WHERE OWNER='APPS' AND NAME='{pkg_name}' ORDER BY TYPE, SEQUENCE"
        )
        errors = cursor.fetchall()
        if errors:
            for row in errors:
                print("ERROR", row)
            raise SystemExit(f"{pkg_name} 编译出现错误，停止")

    # 用源码标记确认 PROD 上确为本次版本
    for marker in markers:
        cursor.execute(
            f"SELECT COUNT(*) FROM ALL_SOURCE{DBLINK} WHERE OWNER='APPS' AND NAME=:n "
            "AND TYPE='PACKAGE BODY' AND INSTR(TEXT, :m) > 0",
            n=pkg_name,
            m=marker,
        )
        hits = cursor.fetchone()[0]
        print(f"版本标记 [{marker}] 命中包体行数：{hits}")
        if hits == 0:
            raise SystemExit(f"{pkg_name} 包体未命中标记：{marker}")


def main() -> int:
    argv = sys.argv[1:]
    dry_run = "--dry-run" in argv
    markers = [a.split("=", 1)[1] for a in argv if a.startswith("--marker=")]
    only_parts = [int(a.split("=", 1)[1]) for a in argv if a.startswith("--part=")] or None
    pkg_names = [a for a in argv if not a.startswith("--")]
    if not pkg_names:
        raise SystemExit(
            "用法：compile_pkg_to_prod.py <PKG_NAME> [PKG_NAME...] "
            "[--marker=TEXT] [--part=1|2] [--dry-run]"
        )

    loaded = {}
    for pkg_name in pkg_names:
        parts = load_source(pkg_name, markers)
        self_check(pkg_name, parts)
        loaded[pkg_name] = parts

    if dry_run:
        for pkg_name, parts in loaded.items():
            print(f"{pkg_name}: " + ", ".join(f"part{i}={len(chunks_by_line(p))} chunks"
                                              for i, p in enumerate(parts, start=1)))
        return 0

    run_prefix = datetime.now().strftime("CODEX_%Y%m%d_%H%M%S_")
    oracledb.init_oracle_client(lib_dir=r"E:\soft\instantclient_23_9")
    conn = oracledb.connect(user="apps", password="apps", dsn="172.30.65.109:1552/ebs_UAT")
    cursor = conn.cursor()
    try:
        gate_target(cursor)
        rebuild_helper(cursor)
        for pkg_name, parts in loaded.items():
            compile_pkg(cursor, pkg_name, parts, run_prefix, markers, only_parts)
        scope = "全部段" if not only_parts else f"第 {only_parts} 段"
        print(f"[SUCCESS] PROD 编译完成（{scope}）：" + ", ".join(pkg_names))
        return 0
    finally:
        try:
            drop_helper(cursor)
        except Exception as exc:  # noqa: BLE001
            print(f"[WARN] 清理临时编译器失败：{exc}")
        cursor.close()
        conn.close()


if __name__ == "__main__":
    raise SystemExit(main())
