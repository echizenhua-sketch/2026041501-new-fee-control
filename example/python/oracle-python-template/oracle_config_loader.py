"""
Oracle配置加载器
功能：从不同来源加载Oracle数据库配置
作者：AI Assistant
创建时间：2025-11-03
"""

import os
import json
from typing import Dict, Optional


class OracleConfigLoader:
    """
    Oracle配置加载器

    功能说明：
        支持从多种来源加载配置：
        1. 环境变量
        2. JSON配置文件
        3. .env文件（需要python-dotenv）
        4. 直接传入的字典
    """

    @staticmethod
    def from_env() -> Dict:
        """
        从环境变量加载配置

        返回：
            配置字典
        """
        config = {
            "username": os.getenv("ORACLE_USERNAME"),
            "password": os.getenv("ORACLE_PASSWORD"),
            "host": os.getenv("ORACLE_HOST"),
            "port": int(os.getenv("ORACLE_PORT", "1521")),
            "service_name": os.getenv("ORACLE_SERVICE_NAME"),
            "connection_string": os.getenv("ORACLE_CONNECTION_STRING"),
            "oracle_client_lib_dir": os.getenv("ORACLE_CLIENT_LIB_DIR"),
            "use_thick_mode": os.getenv("ORACLE_USE_THICK_MODE", "true").lower() == "true",
            "pool_min": int(os.getenv("ORACLE_POOL_MIN", "1")),
            "pool_max": int(os.getenv("ORACLE_POOL_MAX", "5")),
            "pool_increment": int(os.getenv("ORACLE_POOL_INCREMENT", "1")),
            "encoding": os.getenv("ORACLE_ENCODING", "UTF-8")
        }
        return config

    @staticmethod
    def from_json_file(filepath: str) -> Dict:
        """
        从JSON文件加载配置

        参数：
            filepath: JSON配置文件路径

        返回：
            配置字典
        """
        with open(filepath, 'r', encoding='utf-8') as f:
            data = json.load(f)

        config = {
            "username": data["database"]["username"],
            "password": data["database"]["password"],
            "host": data["database"]["host"],
            "port": data["database"]["port"],
            "service_name": data["database"]["service_name"],
            "oracle_client_lib_dir": data["oracle_client"].get("lib_dir"),
            "use_thick_mode": data["oracle_client"].get("use_thick_mode", True),
            "pool_min": data["connection_pool"].get("min", 1),
            "pool_max": data["connection_pool"].get("max", 5),
            "pool_increment": data["connection_pool"].get("increment", 1),
            "encoding": data["options"].get("encoding", "UTF-8")
        }
        return config

    @staticmethod
    def from_dotenv(filepath: str = ".env") -> Dict:
        """
        从.env文件加载配置

        参数：
            filepath: .env文件路径（默认为当前目录的.env）

        返回：
            配置字典
        """
        try:
            from dotenv import load_dotenv
            load_dotenv(filepath)
            return OracleConfigLoader.from_env()
        except ImportError:
            print("⚠️  python-dotenv模块未安装")
            print("请运行: pip install python-dotenv")
            return {}

    @staticmethod
    def from_dict(config_dict: Dict) -> Dict:
        """
        从字典加载配置

        参数：
            config_dict: 配置字典

        返回：
            标准化的配置字典
        """
        return {
            "username": config_dict.get("username"),
            "password": config_dict.get("password"),
            "host": config_dict.get("host"),
            "port": config_dict.get("port", 1521),
            "service_name": config_dict.get("service_name"),
            "connection_string": config_dict.get("connection_string"),
            "oracle_client_lib_dir": config_dict.get("oracle_client_lib_dir"),
            "use_thick_mode": config_dict.get("use_thick_mode", True),
            "pool_min": config_dict.get("pool_min", 1),
            "pool_max": config_dict.get("pool_max", 5),
            "pool_increment": config_dict.get("pool_increment", 1),
            "encoding": config_dict.get("encoding", "UTF-8")
        }
