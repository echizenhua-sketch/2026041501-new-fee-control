"""
大数据量Excel导入Oracle数据库通用脚本
功能：高效地将Excel文件数据批量导入到Oracle数据库表中
作者：AI Assistant
创建时间：2025-11-07
修改记录：
  2025-11-07 创建初始版本 - 支持大数据量分批导入、进度显示、错误处理
"""

import os
import sys
import time
from datetime import datetime
from typing import List, Tuple, Optional, Dict, Any
import pandas as pd
from tqdm import tqdm

# 添加Oracle模板路径
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'oracle-python-template'))

from oracle_db_template import OracleDBTemplate
from oracle_config_loader import OracleConfigLoader


class ExcelToOracleImporter:
    """
    Excel数据导入Oracle数据库类

    功能说明：
        1. 支持大数据量Excel文件导入（分批处理）
        2. 自动数据类型转换和验证
        3. 进度显示和错误处理
        4. 支持连接池提高性能
        5. 支持事务控制（批量提交或回滚）

    使用示例：
        # 创建导入器
        importer = ExcelToOracleImporter(
            excel_file="data.xlsx",
            table_name="TARGET_TABLE",
            column_mapping={
                "Excel列名1": "DB_COLUMN1",
                "Excel列名2": "DB_COLUMN2"
            }
        )

        # 执行导入
        result = importer.import_data()
        print(f"导入成功: {result['success_count']} 条")
    """

    def __init__(
        self,
        excel_file: str,
        table_name: str,
        column_mapping: Dict[str, str],
        sheet_name: Optional[str] = None,
        db_config: Optional[Dict] = None,
        batch_size: int = 1000,
        skip_rows: int = 0,
        use_connection_pool: bool = True,
        auto_commit: bool = True,
        log_file: Optional[str] = None
    ):
        """
        初始化导入器

        参数说明：
            excel_file: Excel文件路径
            table_name: 目标表名
            column_mapping: Excel列名到数据库列名的映射字典
            sheet_name: Excel工作表名称（None表示使用第一个工作表）
            db_config: 数据库配置字典（None表示从配置文件或环境变量加载）
            batch_size: 批量插入大小（默认1000）
            skip_rows: 跳过Excel前N行（默认0，用于跳过标题行）
            use_connection_pool: 是否使用连接池（默认True）
            auto_commit: 是否自动提交（默认True）
            log_file: 日志文件路径（None表示不写入文件）
        """
        self.excel_file = excel_file
        self.table_name = table_name
        self.column_mapping = column_mapping
        self.sheet_name = sheet_name
        self.batch_size = batch_size
        self.skip_rows = skip_rows
        self.use_connection_pool = use_connection_pool
        self.auto_commit = auto_commit
        self.log_file = log_file

        # 初始化数据库连接
        if db_config:
            self.db = OracleDBTemplate(**db_config)
        else:
            # 尝试从配置文件加载
            config_file = os.path.join(
                os.path.dirname(__file__), '..', 'oracle-python-template', 'oracle_config.json'
            )
            if os.path.exists(config_file):
                config = OracleConfigLoader.from_json_file(config_file)
                self.db = OracleDBTemplate(**config)
            else:
                # 使用环境变量
                self.db = OracleDBTemplate()

        # 创建连接池（如果需要）
        if self.use_connection_pool:
            self.db.create_connection_pool()

        # 统计信息
        self.stats = {
            'total_rows': 0,
            'success_count': 0,
            'error_count': 0,
            'skipped_count': 0,
            'start_time': None,
            'end_time': None,
            'errors': []
        }

    def _log(self, message: str, level: str = "INFO"):
        """
        记录日志

        功能说明：
            输出日志到控制台和文件（如果指定）

        参数：
            message: 日志消息
            level: 日志级别（INFO, WARNING, ERROR）
        """
        timestamp = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
        log_msg = f"[{timestamp}] [{level}] {message}"

        # 输出到控制台
        print(log_msg)

        # 输出到文件（如果指定）
        if self.log_file:
            with open(self.log_file, 'a', encoding='utf-8') as f:
                f.write(log_msg + '\n')

    def read_excel_data(self) -> pd.DataFrame:
        """
        读取Excel文件数据

        功能说明：
            读取Excel文件并返回DataFrame，支持大数据量分块读取

        返回：
            DataFrame数据
        """
        self._log(f"开始读取Excel文件: {self.excel_file}")

        try:
            # 读取Excel文件
            if self.sheet_name:
                df = pd.read_excel(
                    self.excel_file,
                    sheet_name=self.sheet_name,
                    skiprows=self.skip_rows
                )
            else:
                # 如果没有指定sheet，读取第一个sheet
                xl_file = pd.ExcelFile(self.excel_file)
                self.sheet_name = xl_file.sheet_names[0]
                df = pd.read_excel(
                    self.excel_file,
                    sheet_name=self.sheet_name,
                    skiprows=self.skip_rows
                )
                self._log(f"使用工作表: {self.sheet_name}")

            self._log(f"Excel读取成功，共 {len(df)} 行数据")
            self._log(f"列名: {list(df.columns)}")

            return df

        except Exception as e:
            self._log(f"Excel读取失败: {str(e)}", "ERROR")
            raise

    def convert_row_to_tuple(self, row: pd.Series) -> Optional[Tuple]:
        """
        将Excel行数据转换为数据库插入格式

        功能说明：
            根据列映射将Excel行转换为数据库插入所需的元组格式
            自动处理数据类型转换和空值处理

        参数：
            row: Excel行数据（pandas Series）

        返回：
            数据元组，如果转换失败返回None
        """
        try:
            data_values = []

            # 按照column_mapping的顺序转换数据
            for excel_col, db_col in self.column_mapping.items():
                value = row.get(excel_col)

                # 处理空值
                if pd.isna(value) or value is None:
                    data_values.append(None)
                    continue

                # 根据数据库列类型进行转换（这里需要根据实际情况调整）
                # 默认转换为字符串，数字类型需要特殊处理
                if isinstance(value, (int, float)):
                    # 如果是整数类型的浮点数，转换为整数
                    if isinstance(value, float) and value.is_integer():
                        data_values.append(int(value))
                    else:
                        data_values.append(value)
                else:
                    # 字符串类型，去除首尾空格
                    str_value = str(value).strip()
                    data_values.append(str_value if str_value else None)

            return tuple(data_values)

        except Exception as e:
            self._log(f"数据转换失败: {str(e)}, 行数据: {dict(row)}", "WARNING")
            return None

    def get_table_columns(self) -> List[str]:
        """
        获取目标表的列信息

        功能说明：
            查询数据库表结构，返回列名列表

        返回：
            列名列表
        """
        try:
            sql = """
                SELECT COLUMN_NAME
                FROM USER_TAB_COLUMNS
                WHERE TABLE_NAME = :table_name
                ORDER BY COLUMN_ID
            """
            results = self.db.execute_query(sql, {"table_name": self.table_name.upper()})
            columns = [row[0] for row in results]
            self._log(f"获取到表 {self.table_name} 的列: {columns}")
            return columns
        except Exception as e:
            self._log(f"获取表结构失败: {str(e)}", "ERROR")
            raise

    def build_insert_sql(self, columns: List[str]) -> str:
        """
        构建INSERT SQL语句

        功能说明：
            根据列名构建参数化的INSERT语句

        参数：
            columns: 数据库列名列表

        返回：
            INSERT SQL语句
        """
        # 构建列名列表
        column_names = ", ".join(columns)

        # 构建占位符列表（:1, :2, :3, ...）
        placeholders = ", ".join([f":{i+1}" for i in range(len(columns))])

        # 构建完整的INSERT语句
        insert_sql = f"""
            INSERT INTO {self.table_name} ({column_names})
            VALUES ({placeholders})
        """

        self._log(f"构建INSERT SQL: {insert_sql[:200]}...")
        return insert_sql

    def import_data(self) -> Dict[str, Any]:
        """
        执行数据导入

        功能说明：
            主导入流程：读取Excel -> 转换数据 -> 批量插入数据库

        返回：
            导入结果统计字典
        """
        self.stats['start_time'] = datetime.now()
        self._log("="*80)
        self._log("开始执行Excel数据导入")
        self._log("="*80)

        try:
            # 步骤1: 读取Excel数据
            self._log("\n[步骤1] 读取Excel文件...")
            df = self.read_excel_data()

            if df.empty:
                self._log("Excel文件为空，没有数据需要导入", "WARNING")
                return self.stats

            self.stats['total_rows'] = len(df)

            # 步骤2: 验证列映射
            self._log("\n[步骤2] 验证列映射...")
            missing_cols = [col for col in self.column_mapping.keys() if col not in df.columns]
            if missing_cols:
                raise ValueError(f"Excel文件中缺少以下列: {missing_cols}")

            # 步骤3: 获取表结构
            self._log("\n[步骤3] 获取数据库表结构...")
            db_columns = self.get_table_columns()

            # 验证列映射中的数据库列是否存在
            mapped_db_cols = list(self.column_mapping.values())
            missing_db_cols = [col for col in mapped_db_cols if col.upper() not in [c.upper() for c in db_columns]]
            if missing_db_cols:
                raise ValueError(f"数据库表中缺少以下列: {missing_db_cols}")

            # 步骤4: 构建INSERT SQL
            self._log("\n[步骤4] 构建INSERT SQL语句...")
            insert_sql = self.build_insert_sql(mapped_db_cols)

            # 步骤5: 转换数据格式
            self._log("\n[步骤5] 转换数据格式...")
            data_list = []
            skipped_list = []

            # 使用tqdm显示进度
            for idx, row in tqdm(df.iterrows(), total=len(df), desc="转换数据"):
                data_tuple = self.convert_row_to_tuple(row)
                if data_tuple is None:
                    skipped_list.append(idx + 1)
                    self.stats['skipped_count'] += 1
                else:
                    data_list.append(data_tuple)

            if not data_list:
                self._log("没有有效数据需要导入", "WARNING")
                return self.stats

            self._log(f"数据转换完成，有效数据: {len(data_list)} 条，跳过: {len(skipped_list)} 条")

            # 步骤6: 批量导入数据
            self._log("\n[步骤6] 批量导入数据到数据库...")
            self._import_batch_data(insert_sql, data_list)

            # 步骤7: 验证导入结果
            self._log("\n[步骤7] 验证导入结果...")
            self._verify_import_result()

            self.stats['end_time'] = datetime.now()
            duration = (self.stats['end_time'] - self.stats['start_time']).total_seconds()

            # 输出统计信息
            self._log("\n" + "="*80)
            self._log("导入完成统计")
            self._log("="*80)
            self._log(f"总行数: {self.stats['total_rows']}")
            self._log(f"成功导入: {self.stats['success_count']} 条")
            self._log(f"失败数量: {self.stats['error_count']} 条")
            self._log(f"跳过数量: {self.stats['skipped_count']} 条")
            self._log(f"耗时: {duration:.2f} 秒")
            self._log(f"平均速度: {self.stats['success_count']/duration:.2f} 条/秒" if duration > 0 else "N/A")

            if self.stats['errors']:
                self._log(f"\n错误详情（前10条）:")
                for error in self.stats['errors'][:10]:
                    self._log(f"  {error}", "ERROR")

            self._log("="*80)

            return self.stats

        except Exception as e:
            self._log(f"导入过程发生错误: {str(e)}", "ERROR")
            import traceback
            self._log(traceback.format_exc(), "ERROR")
            raise

        finally:
            # 关闭连接池
            if self.use_connection_pool:
                self.db.close_connection_pool()

    def _import_batch_data(self, insert_sql: str, data_list: List[Tuple]):
        """
        批量导入数据

        功能说明：
            分批导入数据，每批提交一次，提高性能并支持错误恢复

        参数：
            insert_sql: INSERT SQL语句
            data_list: 数据列表
        """
        total_batches = (len(data_list) + self.batch_size - 1) // self.batch_size
        self._log(f"开始批量导入，共 {len(data_list)} 条数据，分 {total_batches} 批，每批 {self.batch_size} 条")

        try:
            with self.db.get_connection() as conn:
                cursor = conn.cursor()

                # 分批处理
                for batch_idx in range(0, len(data_list), self.batch_size):
                    batch = data_list[batch_idx:batch_idx + self.batch_size]
                    batch_num = batch_idx // self.batch_size + 1

                    try:
                        # 执行批量插入
                        cursor.executemany(insert_sql, batch)
                        rows_inserted = cursor.rowcount
                        self.stats['success_count'] += rows_inserted

                        # 提交批次（如果启用自动提交）
                        if self.auto_commit:
                            conn.commit()

                        self._log(f"批次 {batch_num}/{total_batches} 导入成功: {rows_inserted} 条")

                    except Exception as e:
                        # 记录错误
                        error_msg = f"批次 {batch_num} 导入失败: {str(e)}"
                        self.stats['errors'].append(error_msg)
                        self.stats['error_count'] += len(batch)
                        self._log(error_msg, "ERROR")

                        # 如果启用自动提交，回滚当前批次
                        if self.auto_commit:
                            conn.rollback()

                        # 继续处理下一批
                        continue

                # 如果未启用自动提交，最后统一提交
                if not self.auto_commit:
                    conn.commit()
                    self._log("所有批次导入完成，统一提交事务")

                cursor.close()

        except Exception as e:
            self._log(f"批量导入失败: {str(e)}", "ERROR")
            raise

    def _verify_import_result(self):
        """
        验证导入结果

        功能说明：
            查询数据库验证导入的数据量
        """
        try:
            sql = f"SELECT COUNT(*) FROM {self.table_name}"
            result = self.db.execute_query(sql)
            total_count = result[0][0] if result else 0
            self._log(f"数据库表 {self.table_name} 当前总记录数: {total_count}")
        except Exception as e:
            self._log(f"验证导入结果失败: {str(e)}", "WARNING")


def main():
    """
    主函数 - 使用示例

    功能说明：
        演示如何使用ExcelToOracleImporter进行数据导入
    """
    print("="*80)
    print("大数据量Excel导入Oracle数据库 - 使用示例")
    print("="*80)

    # ========== 配置参数 ==========
    # Excel文件路径
    excel_file = "your_data.xlsx"

    # 目标表名
    table_name = "YOUR_TARGET_TABLE"

    # Excel列名到数据库列名的映射
    column_mapping = {
        "Excel列名1": "DB_COLUMN1",
        "Excel列名2": "DB_COLUMN2",
        "Excel列名3": "DB_COLUMN3",
        # ... 添加更多映射
    }

    # Excel工作表名称（None表示使用第一个工作表）
    sheet_name = None

    # 跳过Excel前N行（用于跳过标题行）
    skip_rows = 0

    # 批量插入大小（建议1000-5000，根据数据量和内存调整）
    batch_size = 1000

    # 是否使用连接池（大数据量建议True）
    use_connection_pool = True

    # 是否自动提交（True表示每批提交，False表示最后统一提交）
    auto_commit = True

    # 日志文件路径（None表示不写入文件）
    log_file = f"import_log_{datetime.now().strftime('%Y%m%d_%H%M%S')}.log"

    # ========== 执行导入 ==========
    try:
        # 创建导入器
        importer = ExcelToOracleImporter(
            excel_file=excel_file,
            table_name=table_name,
            column_mapping=column_mapping,
            sheet_name=sheet_name,
            db_config=None,  # None表示从配置文件或环境变量加载
            batch_size=batch_size,
            skip_rows=skip_rows,
            use_connection_pool=use_connection_pool,
            auto_commit=auto_commit,
            log_file=log_file
        )

        # 执行导入
        result = importer.import_data()

        # 输出结果
        print("\n" + "="*80)
        print("导入完成！")
        print("="*80)
        print(f"成功导入: {result['success_count']} 条")
        print(f"失败数量: {result['error_count']} 条")
        print(f"跳过数量: {result['skipped_count']} 条")

    except Exception as e:
        print(f"\n导入失败: {str(e)}")
        import traceback
        traceback.print_exc()
        sys.exit(1)


if __name__ == "__main__":
    main()
