"""
Excel导入Oracle快速使用示例
功能：演示如何快速使用ExcelToOracleImporter导入数据
作者：AI Assistant
创建时间：2025-11-07
"""

import os
import sys

# 添加导入器路径
sys.path.insert(0, os.path.dirname(__file__))

from excel_to_oracle_import import ExcelToOracleImporter


def example_1_basic_import():
    """
    示例1：基本导入

    功能说明：
        演示最基本的Excel导入操作
    """
    print("\n" + "="*80)
    print("示例1：基本导入")
    print("="*80)

    # 配置参数
    importer = ExcelToOracleImporter(
        excel_file="your_data.xlsx",           # Excel文件路径
        table_name="YOUR_TARGET_TABLE",         # 目标表名
        column_mapping={                        # 列映射
            "Excel列名1": "DB_COLUMN1",
            "Excel列名2": "DB_COLUMN2",
            "Excel列名3": "DB_COLUMN3"
        },
        sheet_name=None,                        # 使用第一个工作表
        batch_size=1000                         # 批量大小
    )

    # 执行导入
    result = importer.import_data()

    # 输出结果
    print(f"\n导入完成！")
    print(f"成功: {result['success_count']} 条")
    print(f"失败: {result['error_count']} 条")


def example_2_advanced_import():
    """
    示例2：高级导入配置

    功能说明：
        演示使用连接池、自定义批次大小等高级配置
    """
    print("\n" + "="*80)
    print("示例2：高级导入配置")
    print("="*80)

    # 数据库配置（可选，不提供则从配置文件加载）
    db_config = {
        "connection_string": "USERNAME/PASSWORD@HOST:PORT/SERVICE_NAME",
        "oracle_client_lib_dir": r"E:\soft\instantclient_23_9",
        "pool_min": 2,
        "pool_max": 10
    }

    importer = ExcelToOracleImporter(
        excel_file="large_data.xlsx",
        table_name="TARGET_TABLE",
        column_mapping={
            "单位名称": "OU_NAME",
            "编码": "PARTNER_CODE",
            "金额": "AMOUNT",
            "日期": "TRX_DATE"
        },
        sheet_name="Sheet1",
        db_config=db_config,                    # 自定义数据库配置
        batch_size=5000,                        # 大批次提高性能
        skip_rows=0,                            # 跳过前N行
        use_connection_pool=True,                # 使用连接池
        auto_commit=True,                       # 自动提交
        log_file="import_log.log"              # 日志文件
    )

    result = importer.import_data()
    print(f"\n导入完成！成功: {result['success_count']} 条")


def example_3_multiple_sheets():
    """
    示例3：导入多个工作表

    功能说明：
        演示如何导入Excel文件中的多个工作表
    """
    print("\n" + "="*80)
    print("示例3：导入多个工作表")
    print("="*80)

    import pandas as pd

    excel_file = "multi_sheet_data.xlsx"
    xl_file = pd.ExcelFile(excel_file)

    # 遍历所有工作表
    for sheet_name in xl_file.sheet_names:
        print(f"\n处理工作表: {sheet_name}")

        importer = ExcelToOracleImporter(
            excel_file=excel_file,
            table_name="TARGET_TABLE",
            column_mapping={
                "列1": "COL1",
                "列2": "COL2"
            },
            sheet_name=sheet_name              # 指定工作表
        )

        result = importer.import_data()
        print(f"工作表 {sheet_name} 导入完成: {result['success_count']} 条")


def example_4_chunk_import():
    """
    示例4：分块导入大文件

    功能说明：
        演示如何分块读取和导入超大Excel文件
    """
    print("\n" + "="*80)
    print("示例4：分块导入大文件")
    print("="*80)

    import pandas as pd

    excel_file = "very_large_data.xlsx"
    chunk_size = 10000                         # 每次读取10000行

    # 创建导入器
    importer = ExcelToOracleImporter(
        excel_file=excel_file,
        table_name="TARGET_TABLE",
        column_mapping={
            "列1": "COL1",
            "列2": "COL2"
        },
        batch_size=5000,
        use_connection_pool=True
    )

    # 分块读取和导入
    total_imported = 0
    chunk_num = 0

    # 注意：pandas的read_excel不支持chunksize参数
    # 需要手动分批读取或使用其他方法
    print("⚠️  注意：pandas的read_excel不支持chunksize")
    print("建议：将大Excel文件拆分成多个小文件，或使用SQL*Loader")

    # 如果必须处理大文件，可以这样：
    # 1. 使用openpyxl直接读取（内存占用大）
    # 2. 转换为CSV后使用SQL*Loader
    # 3. 使用xlsxwriter等工具分批处理


def example_5_error_handling():
    """
    示例5：错误处理和重试

    功能说明：
        演示如何处理导入错误和重试机制
    """
    print("\n" + "="*80)
    print("示例5：错误处理和重试")
    print("="*80)

    max_retries = 3
    retry_count = 0

    while retry_count < max_retries:
        try:
            importer = ExcelToOracleImporter(
                excel_file="data.xlsx",
                table_name="TARGET_TABLE",
                column_mapping={
                    "列1": "COL1",
                    "列2": "COL2"
                },
                log_file=f"import_retry_{retry_count}.log"
            )

            result = importer.import_data()

            # 检查是否有错误
            if result['error_count'] == 0:
                print("✅ 导入成功，无错误")
                break
            else:
                print(f"⚠️  导入完成，但有 {result['error_count']} 条错误")
                print("请查看日志文件了解详情")
                break

        except Exception as e:
            retry_count += 1
            print(f"❌ 导入失败（尝试 {retry_count}/{max_retries}）: {str(e)}")

            if retry_count < max_retries:
                print("等待5秒后重试...")
                import time
                time.sleep(5)
            else:
                print("达到最大重试次数，导入失败")
                raise


def main():
    """
    主函数

    功能说明：
        运行示例程序
    """
    print("="*80)
    print("Excel导入Oracle数据库 - 使用示例")
    print("="*80)

    examples = [
        ("基本导入", example_1_basic_import),
        ("高级导入配置", example_2_advanced_import),
        ("导入多个工作表", example_3_multiple_sheets),
        ("分块导入大文件", example_4_chunk_import),
        ("错误处理和重试", example_5_error_handling),
    ]

    print("\n可用示例：")
    for i, (name, _) in enumerate(examples, 1):
        print(f"{i}. {name}")

    print("\n" + "="*80)
    choice = input("请选择要运行的示例（输入序号，0运行所有，q退出）: ").strip()

    if choice.lower() == 'q':
        print("退出程序")
        return

    try:
        if choice == '0':
            # 运行所有示例
            for name, func in examples:
                try:
                    func()
                except Exception as e:
                    print(f"❌ 示例 '{name}' 执行失败: {str(e)}")
                print("\n按Enter继续...")
                input()
        else:
            # 运行指定示例
            idx = int(choice) - 1
            if 0 <= idx < len(examples):
                name, func = examples[idx]
                func()
            else:
                print("无效的选择")
    except ValueError:
        print("无效的输入")
    except KeyboardInterrupt:
        print("\n\n程序已中断")


if __name__ == "__main__":
    main()
