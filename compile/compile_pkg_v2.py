"""
编译 CUX_DATABASE_HEC_PKG_V2.pck 到 Oracle UAT 数据库。
使用 oracledb thick mode + Oracle Instant Client。
"""
import oracledb
import os
import sys

# 1 设置 NLS_LANG 避免中文乱码
os.environ['NLS_LANG'] = 'SIMPLIFIED CHINESE_CHINA.AL32UTF8'

# 2 初始化 thick mode
oracledb.init_oracle_client(lib_dir=r"E:\soft\instantclient_23_9")

# 3 连接参数
CONN_STR = "apps/apps@172.30.65.109:1552/ebs_UAT"
PCK_FILE = r"e:\soft\AIProjects\oracle-sql\projects\2026041501-新费控系统项目\pkg\CUX_DATABASE_HEC_PKG_V2.pck"

print(f"[1] 读取 .pck 文件: {PCK_FILE}")
with open(PCK_FILE, 'r', encoding='utf-8') as f:
    content = f.read()

# 4 分离包规范和包体
#    文件结构：包规范 ... END CUX_DATABASE_HEC_PKG_V2; / 包体 ... END CUX_DATABASE_HEC_PKG_V2; /
#    找到两个 / 的位置来分割
lines = content.split('\n')
slash_positions = []
for i, line in enumerate(lines):
    stripped = line.strip()
    if stripped == '/':
        slash_positions.append(i)

print(f"[2] 文件总行数: {len(lines)}, '/' 分隔符位置: {slash_positions}")

if len(slash_positions) != 2:
    print(f"ERROR: 期望2个 '/' 分隔符，实际找到 {len(slash_positions)} 个")
    sys.exit(1)

# 5 提取包规范（从开头到第一个 / 之前）和包体（从 CREATE OR REPLACE PACKAGE BODY 到第二个 / 之前）
spec_lines = lines[:slash_positions[0]]
spec_content = '\n'.join(spec_lines).strip()

# 找到 PACKAGE BODY 语句的起始行
body_start = None
for i, line in enumerate(lines):
    if 'CREATE OR REPLACE PACKAGE BODY' in line:
        body_start = i
        break

if body_start is None:
    print("ERROR: 未找到 CREATE OR REPLACE PACKAGE BODY 语句")
    sys.exit(1)

body_lines = lines[body_start:slash_positions[1]]
body_content = '\n'.join(body_lines).strip()

print(f"[3] 包规范行数: {len(spec_lines)}, 包体行数: {len(body_lines)}")
print(f"[4] 包规范前50字符: {spec_content[:50]}")
print(f"[5] 包体前50字符: {body_content[:50]}")

# 6 连接数据库并编译
print(f"[6] 连接 Oracle UAT: {CONN_STR.split('@')[1]}")  # 不打印密码
try:
    conn = oracledb.connect(CONN_STR)
    print(f"[7] 连接成功, Oracle 版本: {conn.version}")
    
    cursor = conn.cursor()
    
    # 6.1 编译包规范
    print("[8] 编译包规范...")
    try:
        cursor.execute(spec_content)
        print("[8] 包规范编译成功")
    except oracledb.Error as e:
        print(f"[8] 包规范编译失败: {e}")
        # 查询编译错误
        cursor.execute("""
            SELECT LINE, TEXT FROM ALL_ERRORS 
            WHERE NAME = 'CUX_DATABASE_HEC_PKG_V2' 
            AND TYPE = 'PACKAGE' 
            AND OWNER = 'APPS'
            ORDER BY LINE
        """)
        for row in cursor:
            print(f"  LINE {row[0]}: {row[1]}")
        sys.exit(1)
    
    # 6.2 编译包体
    print("[9] 编译包体...")
    try:
        cursor.execute(body_content)
        print("[9] 包体编译成功")
    except oracledb.Error as e:
        print(f"[9] 包体编译失败: {e}")
        # 查询编译错误
        cursor.execute("""
            SELECT LINE, TEXT FROM ALL_ERRORS 
            WHERE NAME = 'CUX_DATABASE_HEC_PKG_V2' 
            AND TYPE = 'PACKAGE BODY' 
            AND OWNER = 'APPS'
            ORDER BY LINE
        """)
        for row in cursor:
            print(f"  LINE {row[0]}: {row[1]}")
        sys.exit(1)
    
    # 7 验证编译结果
    print("[10] 验证编译结果...")
    cursor.execute("""
        SELECT OBJECT_TYPE, STATUS, LAST_DDL_TIME 
        FROM ALL_OBJECTS 
        WHERE OBJECT_NAME = 'CUX_DATABASE_HEC_PKG_V2' 
        AND OWNER = 'APPS'
        ORDER BY OBJECT_TYPE
    """)
    for row in cursor:
        print(f"  {row[0]}: STATUS={row[1]}, LAST_DDL_TIME={row[2]}")
    
    # 8 检查是否有编译错误
    cursor.execute("""
        SELECT COUNT(*) FROM ALL_ERRORS 
        WHERE NAME = 'CUX_DATABASE_HEC_PKG_V2' 
        AND OWNER = 'APPS'
    """)
    error_count = cursor.fetchone()[0]
    if error_count > 0:
        print(f"[11] WARNING: 发现 {error_count} 个编译错误")
        cursor.execute("""
            SELECT TYPE, LINE, TEXT FROM ALL_ERRORS 
            WHERE NAME = 'CUX_DATABASE_HEC_PKG_V2' 
            AND OWNER = 'APPS'
            ORDER BY TYPE, LINE
        """)
        for row in cursor:
            print(f"  {row[0]} LINE {row[1]}: {row[2]}")
    else:
        print("[11] 编译验证通过，无错误")
    
    cursor.close()
    conn.close()
    print("[12] 编译完成，数据库连接已关闭")

except oracledb.Error as e:
    print(f"ERROR: 数据库连接或操作失败: {e}")
    sys.exit(1)