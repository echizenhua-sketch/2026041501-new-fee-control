"""
Oracle数据库连接模板使用示例
功能：演示如何使用OracleDBTemplate进行各种数据库操作
作者：AI Assistant
创建时间：2025-11-03
"""

from oracle_db_template import OracleDBTemplate
from oracle_config_loader import OracleConfigLoader


def example_1_basic_connection():
    """
    示例1：基本连接测试

    功能说明：
        演示如何直接传入参数创建连接并测试
    """
    print("\n" + "="*80)
    print("示例1：基本连接测试")
    print("="*80)

    # 方式1：直接传入参数
    db = OracleDBTemplate(
        username="USERNAME",
        password="PASSWORD",
        host="HOST",
        port=1541,
        service_name="ebs_DEV",
        oracle_client_lib_dir=r"E:\soft\instantclient_23_9"
    )

    # 测试连接
    db.test_connection()


def example_2_connection_string():
    """
    示例2：使用连接字符串

    功能说明：
        演示如何使用连接字符串创建连接
    """
    print("\n" + "="*80)
    print("示例2：使用连接字符串")
    print("="*80)

    # 使用连接字符串
    db = OracleDBTemplate(
        connection_string="USERNAME/PASSWORD@HOST:PORT/SERVICE_NAME",
        oracle_client_lib_dir=r"E:\soft\instantclient_23_9"
    )

    db.test_connection()


def example_3_from_json_config():
    """
    示例3：从JSON配置文件加载

    功能说明：
        演示如何从JSON配置文件加载配置
    """
    print("\n" + "="*80)
    print("示例3：从JSON配置文件加载")
    print("="*80)

    # 从JSON文件加载配置
    config = OracleConfigLoader.from_json_file("oracle_config.json")

    # 创建数据库连接
    db = OracleDBTemplate(**config)

    db.test_connection()


def example_4_execute_query():
    """
    示例4：执行查询操作

    功能说明：
        演示如何执行SELECT查询
    """
    print("\n" + "="*80)
    print("示例4：执行查询操作")
    print("="*80)

    db = OracleDBTemplate(
        connection_string="USERNAME/PASSWORD@HOST:PORT/SERVICE_NAME",
        oracle_client_lib_dir=r"E:\soft\instantclient_23_9"
    )

    # 示例：查询系统时间
    sql = "SELECT SYSDATE FROM DUAL"
    results = db.execute_query(sql)
    print(f"查询结果: {results}")

    # 示例：带参数的查询
    sql = """
        SELECT TABLE_NAME, NUM_ROWS
        FROM USER_TABLES
        WHERE TABLE_NAME LIKE :pattern
        AND ROWNUM <= 5
    """
    results = db.execute_query(sql, {"pattern": "CUX_%"})
    print(f"\n查询以CUX_开头的表（前5个）：")
    for row in results:
        print(f"  表名: {row[0]}, 行数: {row[1]}")


def example_5_execute_dml():
    """
    示例5：执行DML操作

    功能说明：
        演示如何执行INSERT/UPDATE/DELETE操作
    """
    print("\n" + "="*80)
    print("示例5：执行DML操作")
    print("="*80)

    db = OracleDBTemplate(
        connection_string="USERNAME/PASSWORD@HOST:PORT/SERVICE_NAME",
        oracle_client_lib_dir=r"E:\soft\instantclient_23_9"
    )

    # 注意：以下仅为示例，实际使用时需要确保表存在
    # 示例：创建测试表（如果不存在）
    create_table_sql = """
        BEGIN
            EXECUTE IMMEDIATE 'CREATE TABLE TEST_TEMP (
                ID NUMBER PRIMARY KEY,
                NAME VARCHAR2(100),
                CREATE_DATE DATE
            )';
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE != -955 THEN -- 表已存在错误码
                    RAISE;
                END IF;
        END;
    """

    try:
        # 注意：这里仅作演示，实际使用时需要有相应权限
        print("⚠️  DML操作示例已跳过（需要确保有相应的表和权限）")

        # 插入数据示例（已注释）
        # insert_sql = "INSERT INTO TEST_TEMP (ID, NAME, CREATE_DATE) VALUES (:id, :name, SYSDATE)"
        # db.execute_dml(insert_sql, {"id": 1, "name": "测试数据"})

        # 更新数据示例（已注释）
        # update_sql = "UPDATE TEST_TEMP SET NAME = :name WHERE ID = :id"
        # db.execute_dml(update_sql, {"id": 1, "name": "更新后的数据"})

        # 删除数据示例（已注释）
        # delete_sql = "DELETE FROM TEST_TEMP WHERE ID = :id"
        # db.execute_dml(delete_sql, {"id": 1})

    except Exception as e:
        print(f"DML操作出错（这是正常的）: {str(e)}")


def example_6_batch_operations():
    """
    示例6：批量操作

    功能说明：
        演示如何使用executemany进行批量操作
    """
    print("\n" + "="*80)
    print("示例6：批量操作")
    print("="*80)

    db = OracleDBTemplate(
        connection_string="USERNAME/PASSWORD@HOST:PORT/SERVICE_NAME",
        oracle_client_lib_dir=r"E:\soft\instantclient_23_9"
    )

    print("⚠️  批量操作示例已跳过（需要确保有相应的表和权限）")

    # 批量插入示例（已注释）
    # insert_sql = "INSERT INTO TEST_TEMP (ID, NAME, CREATE_DATE) VALUES (:1, :2, SYSDATE)"
    # data = [
    #     (1, "数据1"),
    #     (2, "数据2"),
    #     (3, "数据3"),
    # ]
    # db.execute_many(insert_sql, data, batch_size=1000)


def example_7_connection_pool():
    """
    示例7：使用连接池

    功能说明：
        演示如何使用连接池提高性能
    """
    print("\n" + "="*80)
    print("示例7：使用连接池")
    print("="*80)

    db = OracleDBTemplate(
        connection_string="USERNAME/PASSWORD@HOST:PORT/SERVICE_NAME",
        oracle_client_lib_dir=r"E:\soft\instantclient_23_9",
        pool_min=2,
        pool_max=10,
        pool_increment=2
    )

    # 创建连接池
    db.create_connection_pool()

    # 使用连接池执行多次查询
    for i in range(3):
        print(f"\n执行第 {i+1} 次查询...")
        results = db.execute_query("SELECT SYSDATE FROM DUAL")
        print(f"查询结果: {results[0][0]}")

    # 关闭连接池
    db.close_connection_pool()


def example_8_context_manager():
    """
    示例8：使用上下文管理器

    功能说明：
        演示如何使用with语句进行数据库操作
    """
    print("\n" + "="*80)
    print("示例8：使用上下文管理器")
    print("="*80)

    db = OracleDBTemplate(
        connection_string="USERNAME/PASSWORD@HOST:PORT/SERVICE_NAME",
        oracle_client_lib_dir=r"E:\soft\instantclient_23_9"
    )

    # 使用with语句自动管理连接
    with db.get_connection() as conn:
        cursor = conn.cursor()

        # 执行查询
        cursor.execute("SELECT USER, SYSDATE FROM DUAL")
        result = cursor.fetchone()

        print(f"当前用户: {result[0]}")
        print(f"系统时间: {result[1]}")

        cursor.close()

    print("连接已自动关闭")


def example_9_table_info():
    """
    示例9：获取表结构信息

    功能说明：
        演示如何获取表的结构信息
    """
    print("\n" + "="*80)
    print("示例9：获取表结构信息")
    print("="*80)

    db = OracleDBTemplate(
        connection_string="USERNAME/PASSWORD@HOST:PORT/SERVICE_NAME",
        oracle_client_lib_dir=r"E:\soft\instantclient_23_9"
    )

    # 获取DUAL表的结构（示例）
    try:
        table_info = db.get_table_info("DUAL")
        print("\nDUAL表结构：")
        print(f"{'列名':<20} {'数据类型':<15} {'长度':<10} {'可空':<10}")
        print("-" * 60)
        for col in table_info:
            print(f"{col[0]:<20} {col[1]:<15} {col[2]:<10} {col[3]:<10}")
    except Exception as e:
        print(f"获取表信息出错: {str(e)}")


def example_10_transaction():
    """
    示例10：事务处理

    功能说明：
        演示如何进行事务处理（手动提交/回滚）
    """
    print("\n" + "="*80)
    print("示例10：事务处理")
    print("="*80)

    db = OracleDBTemplate(
        connection_string="USERNAME/PASSWORD@HOST:PORT/SERVICE_NAME",
        oracle_client_lib_dir=r"E:\soft\instantclient_23_9"
    )

    print("事务处理示例（演示概念）：")

    # 使用上下文管理器进行事务处理
    try:
        with db.get_connection() as conn:
            cursor = conn.cursor()

            # 执行多个DML操作
            print("1. 开始事务")

            # 示例SQL（已注释）
            # cursor.execute("INSERT INTO TEST_TEMP VALUES (1, 'test1', SYSDATE)")
            # cursor.execute("INSERT INTO TEST_TEMP VALUES (2, 'test2', SYSDATE)")

            # 如果一切正常，提交事务
            # conn.commit()
            print("2. 事务提交成功")

            cursor.close()
    except Exception as e:
        print(f"3. 事务回滚: {str(e)}")
        # 连接会自动回滚


def main():
    """
    主函数

    功能说明：
        运行所有示例
    """
    print("\n" + "="*80)
    print("Oracle数据库连接模板使用示例集合")
    print("="*80)

    examples = [
        ("基本连接测试", example_1_basic_connection),
        ("使用连接字符串", example_2_connection_string),
        ("从JSON配置文件加载", example_3_from_json_config),
        ("执行查询操作", example_4_execute_query),
        ("执行DML操作", example_5_execute_dml),
        ("批量操作", example_6_batch_operations),
        ("使用连接池", example_7_connection_pool),
        ("使用上下文管理器", example_8_context_manager),
        ("获取表结构信息", example_9_table_info),
        ("事务处理", example_10_transaction),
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
