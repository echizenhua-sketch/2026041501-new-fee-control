# 项目初始化与 GitHub 同步通用流程

本文档用于记录从既有项目目录初始化为独立 GitHub 仓库的通用处理流程。适用于 Oracle SQL / PLSQL 项目，也可作为其它代码项目拆分、裁剪、换仓库时的操作模板。

## 一、适用场景

- 从旧项目复制或裁剪出一个新项目目录。
- 当前目录仍绑定旧 GitHub 仓库，需要切换到新仓库。
- 项目内文档、规则文件或脚本说明仍包含旧项目名、旧路径或旧仓库地址。
- 需要创建新的 GitHub 仓库，并把当前本地状态推送为新仓库初始版本。

## 二、变量约定

执行前先明确以下变量，后续命令中的占位符都按实际项目替换。

```text
<PROJECT_NAME>          新项目名称
<LOCAL_PROJECT_DIR>     本地项目目录绝对路径
<OLD_PROJECT_NAME>      旧项目名称
<OLD_PROJECT_DIR>       旧项目目录绝对路径
<GITHUB_OWNER>          GitHub 用户或组织名
<OLD_REPO_NAME>         旧 GitHub 仓库名
<NEW_REPO_NAME>         新 GitHub 仓库名
<DEFAULT_BRANCH>        默认分支，通常为 main
```

示例命令中的 `origin` 默认表示当前本地 Git remote 名称。如项目使用其它 remote 名称，应同步替换。

## 三、处理目标

- 明确当前目录的 Git 状态和远端绑定关系。
- 清理项目内旧项目名称、旧本地路径、旧 GitHub 仓库地址等指向。
- 创建新的 GitHub 仓库。
- 将本地 remote 从旧仓库切换到新仓库。
- 提交当前项目状态并推送到新仓库。
- 验证本地工作区、远端地址、默认分支和旧指向清理结果。

## 四、执行流程

### 1. 进入项目目录

```powershell
Set-Location -LiteralPath '<LOCAL_PROJECT_DIR>'
```

确认当前位置：

```powershell
Get-Location
```

### 2. 核对 Git 现场

先确认当前分支、远端、最近提交和工作区状态：

```powershell
git status --short --branch
git remote -v
git log --oneline -5 --decorate
```

检查重点：

- 当前分支是否是预期的 `<DEFAULT_BRANCH>`。
- `origin` 是否仍指向旧仓库。
- 工作区是否存在未确认的新增、修改、删除。
- 删除状态是否属于新项目裁剪后的预期结果。
- 是否存在用户未确认的本地改动；如果存在，先暂停确认，不能直接覆盖或回滚。

### 3. 查找旧项目指向

搜索旧项目名、旧路径、旧仓库名，以及可能需要替换的新项目信息：

```powershell
rg -n "<OLD_PROJECT_NAME>|<OLD_REPO_NAME>|<OLD_PROJECT_DIR>|<PROJECT_NAME>|<NEW_REPO_NAME>|GitHub：|适用仓库" -S .
```

常见命中文件：

```text
AGENTS.md
CLAUDE.md
README.md
compile\objectslist.cfg
compile\code\sql\README.md
docs\*.md
sql\README.md
```

只修改确实属于项目指向的信息，不借机改业务逻辑、SQL 执行顺序或包代码。

### 4. 修改项目指向

按实际项目替换以下信息：

```text
旧项目名称：<OLD_PROJECT_NAME>
新项目名称：<PROJECT_NAME>

旧项目路径：<OLD_PROJECT_DIR>
新项目路径：<LOCAL_PROJECT_DIR>

旧 GitHub：https://github.com/<GITHUB_OWNER>/<OLD_REPO_NAME>
新 GitHub：https://github.com/<GITHUB_OWNER>/<NEW_REPO_NAME>
```

建议优先检查并修改：

- `AGENTS.md`：项目规则、Git 工作流、适用仓库、GitHub 地址。
- `CLAUDE.md`：如果存在，同步修改项目规则和路径。
- `README.md`：项目标题、目录说明、仓库地址。
- `compile\objectslist.cfg`：上线对象清单标题。
- `compile\code\sql\README.md`：上线 SQL 执行目录标题和说明。
- 其它 `docs/`、`sql/`、`pkg/` 下的说明文件：只改旧项目指向，不改业务内容。

修改后复查旧指向：

```powershell
rg -n "<OLD_PROJECT_NAME>|<OLD_REPO_NAME>|<OLD_PROJECT_DIR>" -S .
```

预期结果：除本流程文档或迁移记录中有意保留的说明外，不应再有旧项目指向。

### 5. 检查 GitHub 登录状态

```powershell
gh auth status
```

确认点：

- 当前登录账号是否为预期的 `<GITHUB_OWNER>` 或具备该组织建仓权限的账号。
- Token 是否具备 `repo` 权限。
- Git 操作协议是否符合本机约定，通常为 `https`。

### 6. 确认新仓库是否已存在

```powershell
gh repo view <GITHUB_OWNER>/<NEW_REPO_NAME> --json nameWithOwner,visibility,url,defaultBranchRef
```

处理规则：

- 如果仓库不存在，可以继续创建。
- 如果仓库已存在，先确认是否就是本项目目标仓库。
- 如果仓库已存在且已有内容，不要直接强推；先核对分支、提交历史和差异。

### 7. 创建新 GitHub 仓库

创建私有仓库：

```powershell
gh repo create <GITHUB_OWNER>/<NEW_REPO_NAME> --private --description "<PROJECT_NAME> 交付仓库"
```

如果项目要求公开仓库，将 `--private` 改为 `--public`，但需要先确认是否允许公开。

创建后复查：

```powershell
gh repo view <GITHUB_OWNER>/<NEW_REPO_NAME> --json nameWithOwner,visibility,url,defaultBranchRef
```

### 8. 切换本地 remote

将本地 `origin` 从旧仓库切换到新仓库：

```powershell
git remote set-url origin https://github.com/<GITHUB_OWNER>/<NEW_REPO_NAME>.git
git remote -v
```

预期结果：

```text
origin  https://github.com/<GITHUB_OWNER>/<NEW_REPO_NAME>.git (fetch)
origin  https://github.com/<GITHUB_OWNER>/<NEW_REPO_NAME>.git (push)
```

如果当前目录没有 `origin`，则新增：

```powershell
git remote add origin https://github.com/<GITHUB_OWNER>/<NEW_REPO_NAME>.git
```

### 9. 提交当前项目状态

提交前先看差异摘要：

```powershell
git status --short --branch
git diff --stat
```

确认无误后提交：

```powershell
git add -A
git commit -m "Initialize <PROJECT_NAME> repository" -m "Co-authored-by: OmX <omx@oh-my-codex.dev>"
```

注意：

- 如果工作区只有 remote 切换，没有文件变化，则可能无需提交，只需要推送现有分支。
- 如果存在大量删除，必须确认这些删除是新项目裁剪后的预期结果。
- 不要把临时文件、日志、`.omx/`、本地密钥、数据库连接密码等提交到仓库。

### 10. 推送到新仓库

```powershell
git push -u origin <DEFAULT_BRANCH>
```

如果本地默认分支不是 `<DEFAULT_BRANCH>`，先确认是否需要改名：

```powershell
git branch --show-current
```

必要时再执行：

```powershell
git branch -M <DEFAULT_BRANCH>
git push -u origin <DEFAULT_BRANCH>
```

### 11. 收尾验证

执行以下命令验证最终状态：

```powershell
git status --short --branch
git remote -v
gh repo view <GITHUB_OWNER>/<NEW_REPO_NAME> --json nameWithOwner,visibility,url,defaultBranchRef
rg -n "<OLD_PROJECT_NAME>|<OLD_REPO_NAME>|<OLD_PROJECT_DIR>" -S .
```

预期结果：

```text
git status: 工作区干净，当前分支跟踪 origin/<DEFAULT_BRANCH>
remote: 指向 https://github.com/<GITHUB_OWNER>/<NEW_REPO_NAME>.git
GitHub visibility: 符合预期，通常为 PRIVATE
GitHub default branch: <DEFAULT_BRANCH>
旧指向搜索: 无业务文件残留
```

## 五、特殊处理

### 1. README 需要清空

如果新项目要求清空 `README.md`，执行：

```powershell
Clear-Content -LiteralPath 'README.md'
Get-Item -LiteralPath 'README.md' | Select-Object Name,Length,LastWriteTime
```

预期 `Length` 为 `0`。

### 2. 需要新增初始化说明

如果需要保留初始化过程，建议新增通用文档：

```text
init.md
```

文档内容应使用占位符描述流程，不绑定某个具体项目、具体仓库或具体提交号。

### 3. 有旧项目残留但需要保留说明

如果流程文档需要解释“从旧项目迁移到新项目”，可以在文档中使用占位符：

```text
<OLD_PROJECT_NAME>
<OLD_REPO_NAME>
<OLD_PROJECT_DIR>
```

不要写死真实旧项目名称、仓库地址或本机路径，避免模板复用时产生误导。

## 六、Oracle SQL / PLSQL 项目额外检查

如果是 Oracle SQL / PLSQL 项目，初始化后还要确认：

- `AGENTS.md` / `CLAUDE.md` 中的数据库编译前置规则仍然有效。
- `.pck`、`.sql`、`.pls`、`.pks`、`.pkb` 编译进数据库前，源码必须已提交并推送到 GitHub。
- SQLPlus 脚本文件名应包含 `_sqlplus`，文件末尾应有 `EXIT;`。
- 包源码不要误带当前环境不支持的 `EDITIONABLE` 关键字。
- 编译包含中文注释、中文日志或中文字符串的文件前，应确认 `NLS_LANG`。
- 数据库对象验证应以 `ALL_OBJECTS`、`ALL_ERRORS`、`ALL_TAB_COLUMNS` 等实际查询结果为准。

## 七、禁止事项

- 不要在未确认的情况下回滚用户本地改动。
- 不要把旧仓库 remote 留在新项目中。
- 不要把旧项目名、旧路径、旧仓库地址残留在规则文件和交付文档中。
- 不要将密钥、账号密码、临时日志、大文件缓存提交到 Git。
- 不要使用 Apifox 调用 prod 环境接口。
- 不要在源码未推送 GitHub 前执行会编译或发布到数据库的操作。

## 八、最终交付清单

完成后应能给出以下结果：

```text
本地目录：<LOCAL_PROJECT_DIR>
GitHub： https://github.com/<GITHUB_OWNER>/<NEW_REPO_NAME>
远端名： origin
默认分支：<DEFAULT_BRANCH>
仓库类型：PRIVATE 或 PUBLIC
工作区状态：干净或仅剩用户明确保留的未提交改动
旧指向残留：无业务文件残留
```
