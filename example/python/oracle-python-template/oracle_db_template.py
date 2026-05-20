"""
Oracle数据库连接模板类
功能：提供标准化的Oracle数据库连接和操作接口
作者：AI Assistant
创建时间：2025-11-03
修改记录：
  2025-11-03 创建初始版本
"""

import os
import sys
from typing import Optional, List, Dict, Any, Tuple
from contextlib import contextmanager

try:
    import oracledb
except ImportError:
    print("❌ oracledb模块未安装")
    print("请运行: pip install oracledb")
    sys.exit(1)


class OracleDBTemplate:
    """
    Oracle数据库连接模板类

    功能说明：
    1. 支持从环境变量或参数初始化连接配置
    2. 支持Thick模式（需要Oracle Client）和Thin模式（纯Python）
    3. 提供连接池管理
    4. 提供常用的数据库操作方法
    5. 支持上下文管理器（with语句）

    使用示例：
        # 方式1：使用环境变量
        db = OracleDBTemplate()
        db.test_connection()

        # 方式2：直接传入参数
        db = OracleDBTemplate(
            username="USERNAME",
            password="PASSWORD",
            host="HOST",
            port=1541,
            service_name="ebs_DEV"
        )

        # 方式3：使用连接字符串
        db = OracleDBTemplate(connection_string="USERNAME/PASSWORD@HOST:PORT/SERVICE_NAME")

        # 使用上下文管理器
        with db.get_connection() as conn:
            with conn.cursor() as cursor:
                cursor.execute("SELECT * FROM dual")
                result = cursor.fetchall()
    """

    def __init__(
        self,
        username: Optional[str] = None,
        password: Optional[str] = None,
        host: Optional[str] = None,
        port: Optional[int] = None,
        service_name: Optional[str] = None,
        connection_string: Optional[str] = None,
        oracle_client_lib_dir: Optional[str] = None,
        use_thick_mode: bool = True,
        pool_min: int = 1,
        pool_max: int = 5,
        pool_increment: int = 1,
        encoding: str = "UTF-8"
    ):
        """
        初始化数据库连接配置

        参数说明：
            username: 数据库用户名
            password: 数据库密码
            host: 数据库主机地址
            port: 数据库端口
            service_name: 数据库服务名
            connection_string: 完整连接字符串（格式：user/pass@host:port/service_name）
            oracle_client_lib_dir: Oracle客户端库路径（Thick模式需要）
            use_thick_mode: 是否使用Thick模式（默认True）
            pool_min: 连接池最小连接数
            pool_max: 连接池最大连接数
            pool_increment: 连接池增长步长
            encoding: 字符编码（默认UTF-8）
        """
        # 日志记录：初始化开始
        self._log("开始初始化Oracle数据库连接配置")

        # 如果提供了连接字符串，解析它
        if connection_string:
            self._parse_connection_string(connection_string)
        else:
            # 从参数或环境变量获取配置
            self.username = username or os.getenv("ORACLE_USERNAME")
            self.password = password or os.getenv("ORACLE_PASSWORD")
            self.host = host or os.getenv("ORACLE_HOST")
            self.port = port or int(os.getenv("ORACLE_PORT", "1521"))
            self.service_name = service_name or os.getenv("ORACLE_SERVICE_NAME")

        # Oracle客户端库配置
        self.oracle_client_lib_dir = oracle_client_lib_dir or os.getenv("ORACLE_CLIENT_LIB_DIR")
        self.use_thick_mode = use_thick_mode

        # 连接池配置
        self.pool_min = pool_min
        self.pool_max = pool_max
        self.pool_increment = pool_increment
        self.encoding = encoding

        # 连接池对象
        self.pool = None

        # 初始化Oracle客户端（如果需要）
        if self.use_thick_mode and self.oracle_client_lib_dir:
            self._init_oracle_client()

        # 验证配置
        self._validate_config()

        # 日志记录：初始化完成
        self._log(f"配置初始化完成 - 用户:{self.username}, 主机:{self.host}:{self.port}/{self.service_name}")

    def _log(self, message: str):
        """
        日志记录方法

        参数：
            message: 日志消息
        """
        # 处理中文和表情符号的编码问题
        try:
            print(f"[OracleDBTemplate] {message}")
        except UnicodeEncodeError:
            print(f"[OracleDBTemplate] {message}".encode('utf-8').decode('gbk', 'ignore'))

    def _parse_connection_string(self, connection_string: str):
        """
        解析连接字符串

        功能说明：
            解析格式为 user/pass@host:port/service_name 的连接字符串

        参数：
            connection_string: 连接字符串
        """
        try:
            # 分离用户名密码和连接信息
            auth_part, conn_part = connection_string.split("@")
            self.username, self.password = auth_part.split("/")

            # 分离主机端口和服务名
            host_port, self.service_name = conn_part.split("/")
            self.host, port_str = host_port.split(":")
            self.port = int(port_str)

            self._log(f"连接字符串解析成功: {self.username}@{self.host}:{self.port}/{self.service_name}")
        except Exception as e:
            raise ValueError(f"连接字符串格式错误: {str(e)}。正确格式：user/pass@host:port/service_name")

    def _validate_config(self):
        """
        验证配置完整性

        功能说明：
            检查必需的配置项是否已设置
        """
        required_fields = {
            "username": self.username,
            "password": self.password,
            "host": self.host,
            "port": self.port,
            "service_name": self.service_name
        }

        missing_fields = [field for field, value in required_fields.items() if not value]

        if missing_fields:
            raise ValueError(f"缺少必需的配置项: {', '.join(missing_fields)}")

        self._log("配置验证通过")

    def _init_oracle_client(self):
        """
        初始化Oracle客户端（Thick模式）

        功能说明：
            初始化Oracle Instant Client库，用于Thick模式连接
        """
        try:
            if os.path.exists(self.oracle_client_lib_dir):
                oracledb.init_oracle_client(lib_dir=self.oracle_client_lib_dir)
                self._log(f"✅ Oracle客户端库初始化成功: {self.oracle_client_lib_dir}")
                self._log("✅ 使用Thick模式（需要Oracle Client）")
            else:
                self._log(f"⚠️  Oracle客户端库路径不存在: {self.oracle_client_lib_dir}")
                self._log("✅ 将使用Thin模式（纯Python实现）")
                self.use_thick_mode = False
        except Exception as e:
            self._log(f"⚠️  Oracle客户端初始化失败: {str(e)}")
            self._log("✅ 将使用Thin模式（纯Python实现）")
            self.use_thick_mode = False

    def get_dsn(self) -> str:
        """
        获取DSN连接字符串

        返回：
            DSN字符串
        """
        return f"{self.host}:{self.port}/{self.service_name}"

    def create_connection_pool(self):
        """
        创建连接池

        功能说明：
            创建数据库连接池，提高连接复用效率

        业务逻辑：
            1. 检查连接池是否已存在
            2. 创建新的连接池
            3. 记录连接池配置
        """
        if self.pool:
            self._log("连接池已存在，跳过创建")
            return

        try:
            self._log("正在创建连接池...")
            self.pool = oracledb.create_pool(
                user=self.username,
                password=self.password,
                dsn=self.get_dsn(),
                min=self.pool_min,
                max=self.pool_max,
                increment=self.pool_increment
            )
            self._log(f"✅ 连接池创建成功 (min={self.pool_min}, max={self.pool_max}, increment={self.pool_increment})")
        except Exception as e:
            self._log(f"❌ 连接池创建失败: {str(e)}")
            raise

    def close_connection_pool(self):
        """
        关闭连接池

        功能说明：
            关闭并释放连接池资源
        """
        if self.pool:
            self._log("正在关闭连接池...")
            self.pool.close()
            self.pool = None
            self._log("✅ 连接池已关闭")

    @contextmanager
    def get_connection(self):
        """
        获取数据库连接（上下文管理器）

        功能说明：
            提供数据库连接的上下文管理器，自动处理连接的打开和关闭

        使用示例：
            with db.get_connection() as conn:
                cursor = conn.cursor()
                cursor.execute("SELECT * FROM dual")
                result = cursor.fetchall()

        返回：
            数据库连接对象
        """
        conn = None
        try:
            # 如果有连接池，从池中获取连接
            if self.pool:
                self._log("从连接池获取连接")
                conn = self.pool.acquire()
            else:
                # 否则创建新连接
                self._log("创建新连接")
                conn = oracledb.connect(
                    user=self.username,
                    password=self.password,
                    dsn=self.get_dsn()
                )

            yield conn

        except Exception as e:
            self._log(f"❌ 连接错误: {str(e)}")
            if conn:
                conn.rollback()
            raise
        finally:
            if conn:
                if self.pool:
                    self.pool.release(conn)
                    self._log("连接已归还连接池")
                else:
                    conn.close()
                    self._log("连接已关闭")

    def test_connection(self) -> bool:
        """
        测试数据库连接

        功能说明：
            测试数据库连接是否正常，并输出数据库基本信息

        返回：
            连接成功返回True，失败返回False
        """
        try:
            self._log("="*60)
            self._log("开始测试数据库连接")
            self._log("="*60)

            with self.get_connection() as conn:
                cursor = conn.cursor()

                # 查询数据库版本
                cursor.execute("SELECT * FROM v$version WHERE ROWNUM = 1")
                version = cursor.fetchone()
                self._log(f"数据库版本: {version[0]}")

                # 查询当前用户
                cursor.execute("SELECT USER FROM DUAL")
                current_user = cursor.fetchone()
                self._log(f"当前用户: {current_user[0]}")

                # 查询当前时间
                cursor.execute("SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') FROM DUAL")
                current_time = cursor.fetchone()
                self._log(f"数据库时间: {current_time[0]}")

                # 测试简单查询
                cursor.execute("SELECT 1+1 FROM DUAL")
                result = cursor.fetchone()
                self._log(f"测试计算: 1+1 = {result[0]}")

                cursor.close()

            self._log("="*60)
            self._log("✅ 数据库连接测试成功！")
            self._log("="*60)
            return True

        except Exception as e:
            self._log("="*60)
            self._log(f"❌ 数据库连接测试失败: {str(e)}")
            self._log("="*60)
            return False

    def execute_query(self, sql: str, params: Optional[Dict[str, Any]] = None) -> List[Tuple]:
        """
        执行查询SQL

        功能说明：
            执行SELECT查询并返回结果

        参数：
            sql: SQL查询语句
            params: 查询参数（可选）

        返回：
            查询结果列表
        """
        self._log(f"执行查询SQL: {sql[:100]}...")

        with self.get_connection() as conn:
            cursor = conn.cursor()

            if params:
                cursor.execute(sql, params)
            else:
                cursor.execute(sql)

            results = cursor.fetchall()
            cursor.close()

            self._log(f"查询完成，返回 {len(results)} 条记录")
            return results

    def execute_dml(self, sql: str, params: Optional[Dict[str, Any]] = None, auto_commit: bool = True) -> int:
        """
        执行DML操作（INSERT/UPDATE/DELETE）

        功能说明：
            执行数据修改操作并返回影响的行数

        参数：
            sql: DML SQL语句
            params: SQL参数（可选）
            auto_commit: 是否自动提交（默认True）

        返回：
            影响的行数
        """
        self._log(f"执行DML操作: {sql[:100]}...")

        with self.get_connection() as conn:
            cursor = conn.cursor()

            if params:
                cursor.execute(sql, params)
            else:
                cursor.execute(sql)

            rowcount = cursor.rowcount

            if auto_commit:
                conn.commit()
                self._log(f"DML执行完成，影响 {rowcount} 行，已提交")
            else:
                self._log(f"DML执行完成，影响 {rowcount} 行，未提交")

            cursor.close()
            return rowcount

    def execute_many(self, sql: str, data: List[Tuple], batch_size: int = 1000, auto_commit: bool = True) -> int:
        """
        批量执行DML操作

        功能说明：
            使用executemany批量执行DML操作，提高性能

        参数：
            sql: DML SQL语句
            data: 数据列表（每个元素是一个元组）
            batch_size: 批量大小（默认1000）
            auto_commit: 是否自动提交（默认True）

        返回：
            总影响的行数
        """
        self._log(f"批量执行DML: {sql[:100]}...")
        self._log(f"数据总量: {len(data)} 条，批量大小: {batch_size}")

        total_rows = 0

        with self.get_connection() as conn:
            cursor = conn.cursor()

            # 分批处理
            for i in range(0, len(data), batch_size):
                batch = data[i:i+batch_size]
                cursor.executemany(sql, batch)
                total_rows += cursor.rowcount
                self._log(f"已处理 {min(i+batch_size, len(data))}/{len(data)} 条记录")

            if auto_commit:
                conn.commit()
                self._log(f"批量执行完成，总计影响 {total_rows} 行，已提交")
            else:
                self._log(f"批量执行完成，总计影响 {total_rows} 行，未提交")

            cursor.close()
            return total_rows

    def call_procedure(self, proc_name: str, params: Optional[List[Any]] = None) -> Any:
        """
        调用存储过程

        功能说明：
            调用Oracle存储过程

        参数：
            proc_name: 存储过程名称
            params: 参数列表（可选）

        返回：
            存储过程返回值
        """
        self._log(f"调用存储过程: {proc_name}")

        with self.get_connection() as conn:
            cursor = conn.cursor()

            if params:
                result = cursor.callproc(proc_name, params)
            else:
                result = cursor.callproc(proc_name)

            cursor.close()
            self._log(f"存储过程调用完成")

            return result

    def get_table_info(self, table_name: str) -> List[Tuple]:
        """
        获取表结构信息

        功能说明：
            查询表的列信息

        参数：
            table_name: 表名

        返回：
            表结构信息列表
        """
        sql = """
            SELECT
                COLUMN_NAME,
                DATA_TYPE,
                DATA_LENGTH,
                NULLABLE,
                DATA_DEFAULT
            FROM USER_TAB_COLUMNS
            WHERE TABLE_NAME = :table_name
            ORDER BY COLUMN_ID
        """

        return self.execute_query(sql, {"table_name": table_name.upper()})

    def __enter__(self):
        """支持with语句"""
        return self

    def __exit__(self, exc_type, exc_val, exc_tb):
        """支持with语句"""
        self.close_connection_pool()
        return False

    def __del__(self):
        """析构函数"""
        if hasattr(self, 'pool') and self.pool:
            self.close_connection_pool()
