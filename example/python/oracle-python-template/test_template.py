"""
Oracle数据库连接模板测试脚本
功能：快速测试OracleDBTemplate的基本功能
作者：AI Assistant
创建时间：2025-11-03
"""

from oracle_db_template import OracleDBTemplate


def main():
    """
    主测试函数

    功能说明：
        测试OracleDBTemplate的基本功能
    """
    print("="*80)
    print("Oracle数据库连接模板功能测试")
    print("="*80)

    # 测试1：使用连接字符串创建连接
    print("\n【测试1】使用连接字符串创建连接")
    print("-" * 80)

    db = OracleDBTemplate(
        connection_string="USERNAME/PASSWORD@HOST:PORT/SERVICE_NAME",
        oracle_client_lib_dir=r"E:\soft\instantclient_23_9"
    )

    # 测试连接
    if db.test_connection():
        print("✅ 连接测试通过")
    else:
        print("❌ 连接测试失败")
        return

    # 测试2：执行简单查询
    print("\n【测试2】执行简单查询")
    print("-" * 80)

    try:
        # 查询系统时间
        sql = "SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS CURRENT_TIME FROM DUAL"
        results = db.execute_query(sql)
        print(f"✅ 查询成功 - 当前时间: {results[0][0]}")

        # 查询当前用户
        sql = "SELECT USER FROM DUAL"
        results = db.execute_query(sql)
        print(f"✅ 查询成功 - 当前用户: {results[0][0]}")

    except Exception as e:
        print(f"❌ 查询失败: {str(e)}")

    # 测试3：使用上下文管理器
    print("\n【测试3】使用上下文管理器")
    print("-" * 80)

    try:
        with db.get_connection() as conn:
            cursor = conn.cursor()
            cursor.execute("SELECT 1+1 AS RESULT FROM DUAL")
            result = cursor.fetchone()
            print(f"✅ 上下文管理器测试成功 - 1+1 = {result[0]}")
            cursor.close()
    except Exception as e:
        print(f"❌ 上下文管理器测试失败: {str(e)}")

    # 测试4：连接池功能
    print("\n【测试4】连接池功能")
    print("-" * 80)

    try:
        db.create_connection_pool()
        print("✅ 连接池创建成功")

        # 使用连接池执行查询
        for i in range(3):
            results = db.execute_query("SELECT 'Test ' || :num AS MSG FROM DUAL", {"num": i+1})
            print(f"   查询 {i+1}: {results[0][0]}")

        db.close_connection_pool()
        print("✅ 连接池关闭成功")

    except Exception as e:
        print(f"❌ 连接池测试失败: {str(e)}")

    # 测试总结
    print("\n" + "="*80)
    print("✅ 所有测试完成！")
    print("="*80)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print("\n\n程序已中断")
    except Exception as e:
        print(f"\n❌ 测试过程中出现错误: {str(e)}")
        import traceback
        traceback.print_exc()
