---
name: github-repo-publish
description: 把本地项目整理成干净的 GitHub 仓库并建仓推送时使用。覆盖：盘点源目录挑出进仓库的成品、按内容类型定仓库布局（修改器/雷达 Mod/skill 三类）、仓库名与中文简介、中文 README 与 GPL-3.0 LICENSE、.gitignore、提交前敏感信息与串项目扫描、从 Windows 凭据管理器取 GitHub token 调 REST API 新建仓库并设 topics、本地 git init/commit/push、回读验证，以及 sha1/sha256 对象格式不匹配、中文 JSON 编码、auto_init、raw.githubusercontent 503 等坑。当用户说“推 GitHub”“在 GitHub 建仓/建仓库”“整理项目发 GitHub”“写简介推送”“开源协议 GPL3”时触发。
---

# 本地项目整理成 GitHub 仓库并推送

## 定位

把一个（或多个）已完成的本地项目目录，整理成结构干净的仓库目录 `C:\Users\GUGU\Documents\CE\<repo-name>\`，在 GitHub 新建公开仓库（中文简介 + topics），推送 README、GPL-3.0 LICENSE 与成品，并回读验证。适用于“整理项目发 GitHub / 建仓 / 写简介推送”。

不适用于：只改已有仓库的内容（直接 `git add` / `commit` / `push`）；CE 修改器、雷达 Mod、skill 本身的制作（用对应的专用 skill）。

## 默认值（用户未指定时直接用，不要逐项问）

| 项 | 默认 |
| --- | --- |
| 可见性 | public |
| 协议 | GPL-3.0：根目录 `LICENSE`，35149 字节全文（不要用 GitHub 自动生成） |
| 仓库名 | 小写英文 kebab-case `<游戏/主题>-<内容>`：`cultic-radar-and-trainer`、`fear1-ce-trainer`、`radar-mod-skill` |
| 仓库根目录 | `C:\Users\GUGU\Documents\CE\<repo-name>\`（新建，不要把用户原始工作目录直接当仓库，也不改动原目录） |
| 简介 / README | 中文；GitHub 简介 ≤350 字：是什么 + 覆盖什么 + 关键功能 |
| 账号 / git 身份 | GitHub `naiveko`；仓库级 `user.name=naiveko`、`user.email=159749067+naiveko@users.noreply.github.com`（本机无全局 gitconfig） |
| git | niu-git：`%LOCALAPPDATA%\Programs\Niubash\winuxcmd\bin\git.exe`（备选 `...\opt\niugit\mingw64\bin\git.exe`）；设 `GIT_TERMINAL_PROMPT=0`；push 用 `-c credential.helper=wincred` |
| 凭据 | Windows 凭据管理器已存 github.com 的 PAT：`git-credential-wincred.exe get` 读取（见 `references/github-api-recipes.md`），只在内存里用 |

## 不可违反的规则

1. token 只在内存里：不打印（只输出长度）、不写 `.git/config`（用 `-c credential.helper=wincred` 或 `Authorization` 头）、绝不提交进仓库。
2. 建仓前先 `GET /repos/{owner}/{name}` 查重名；已存在就停下问用户换名还是追加，绝不覆盖。
3. 远端仓库必须空（`auto_init=false`，不勾 README/LICENSE）；push 被拒先 `git fetch` 看远端，再决定 `reset --mixed origin/main` 或问用户，不强推。
4. push 报 `fatal: the receiving end does not support this repository's hash algorithm` = 远端是 sha256 对象格式；本地删 `.git` 后 `git init --object-format=sha256 -b main` 重来（仅限刚新建的仓库）。用 `GIT_TRACE_PACKET=1 git ls-remote origin 2>&1 | Select-String object-format` 确认。API 新建的仓库默认 sha1。
5. PowerShell 发中文 JSON：`[Text.Encoding]::UTF8.GetBytes($json)` + `ContentType 'application/json; charset=utf-8'`，并带 `User-Agent` 头（缺了 403）。
6. 不改动、不删除用户原始项目目录；只往新仓库目录拷贝。
7. 不顺手做用户没要求的事（Release、Pages、Issues、改已有仓库描述、删仓库）。
8. 单文件 ≥100 MB 不进 git；`*.zip`、日志、临时文件、测试 Probe/Harness 不入库。

## 流程

### 1. 盘点源目录

- 输入：用户指定的项目目录（可多个）。
- 动作：`Get-ChildItem -Recurse -Force` 列文件 + 大小，分成「进仓库」（最终成品、源码、README、截图）与「不进」（scratch、临时日志、测试 Probe/Harness、旧版备份、`.git`、`*.zip` 打包产物）。已有 zip 交付物默认不入库（`.gitignore` 忽略 `*.zip`），要放安装包走 Release。
- 产出：入库文件清单。

### 2. 建仓库目录、选布局

在 `C:\Users\GUGU\Documents\CE\<repo-name>\` 新建并拷贝，按内容类型选布局（完整树见 `references/conventions.md`）：

- 修改器（+雷达 Mod）主产物：根 `README.md` `LICENSE` `.gitignore`；`cheat-table/`（`.CT` + `README.md` 使用说明）；`radar-mod/`（`src/` `bin/` `screenshots/` `build.ps1` `README.md`）；配套 skill 放 `skill/<name>/`；可选 `docs/`。README 主产物在前，skill 放“附带 Skill（二次开发用）”次要一节。
- 纯 skill / 技能集：根 `README.md` `LICENSE`；`skills/<skill-name>/SKILL.md` + `references/` + `scripts/`。
- 单一产物（只一个雷达 Mod 等）：根 `README.md` `LICENSE` `preview.png` + 产物目录。
- 只拷成品，不夹带别的项目内容；`skill/` 与 `skills/` 历史两种拼法都有，新建优先 `skills/<name>/`。

### 3. 写 README.md、LICENSE、.gitignore

- `README.md`：按 `references/conventions.md` 的模板（标题 → 一句话简介 → 仓库内容表 → 主产物章节 → 附带 Skill → 验证状态 → 目录结构 → 许可协议 → 免责声明）。
- `LICENSE`：`Copy-Item` 现有仓库 `C:\Users\GUGU\Documents\CE\cultic-radar-and-trainer\LICENSE`（35149 B）或从 `https://www.gnu.org/licenses/gpl-3.0.txt` 下载；核对 35149 字节、首行 `GNU GENERAL PUBLIC LICENSE`。
- `.gitignore`：复制现有仓库那 75 B 版（`*.zip` `*.log` `*.tmp` `.vs/` `.idea/` `.vscode/`）。

### 4. 提交前扫描（硬性）

- 动作：按 `references/conventions.md` 第 5 节的命令扫描。
- 判定标准：敏感信息（`ghp_`、`github_pat_`、`password=`、`BEGIN .*PRIVATE KEY`）0 命中；串项目词（Quake / CULTIC / DUSK / Agent 64 / BepInEx / F.E.A.R. 等）只出现在对应仓库；无 `.git` 嵌套、无占位空文件、无 ≥100 MB 文件。
- 产出：全部通过才进入下一步。

### 5. 一键建仓 + 推送

先 `-DryRun` 核对（login、重名检查、文件数、将提交的树），再去掉 `-DryRun` 真跑：

```powershell
$skill = 'C:\Users\GUGU\AppData\Local\Doubao\User Data\Default\.doubao\agent_mode\workspace\.user_skills\github-repo-publish'
pwsh -NoProfile -File "$skill\scripts\publish-github-repo.ps1" -Name <repo-name> -Description "<中文简介>" -Topics game-mod,hud -RepoDir "C:\Users\GUGU\Documents\CE\<repo-name>" -DryRun
pwsh -NoProfile -File "$skill\scripts\publish-github-repo.ps1" -Name <repo-name> -Description "<中文简介>" -Topics game-mod,hud -RepoDir "C:\Users\GUGU\Documents\CE\<repo-name>"
```

- 脚本做的事：读 wincred token → `GET /user` → 查重名 → `POST /user/repos`（public、`auto_init=false`）→ `PUT topics` → git init/commit/push（遇到 sha256 远端自动换 `--object-format=sha256` 重试）→ 回读验证。
- 脚本不可用时手动按 `references/github-api-recipes.md` 的 PowerShell 片段走。
- 产出：`[ok]` / `[verify]` 行与仓库链接；失败按脚本报错停下，不绕开。

### 6. 回读验证

`GET /repos/{owner}/{repo}` 看 `visibility=public`、`default_branch=main`、`license.spdx_id=GPL-3.0`、中文 description 无乱码；`GET /repos/{owner}/{repo}/git/trees/main?recursive=1` 对本地文件数/大小。`raw.githubusercontent.com` 偶发 503，用 API 校验，不据此判失败。

### 7. 交付

回复给仓库链接（`present_files` 交付链接）、简介、仓库结构表（路径/大小）、首个 commit 哈希、topics。不贴 README 全文。

## 交付物

- 本地仓库目录 `C:\Users\GUGU\Documents\CE\<repo-name>\`：`README.md`、`LICENSE`（35149 B GPL-3.0）、`.gitignore`、内容目录。
- GitHub 仓库：public、默认分支 `main`、中文 description、topics、`license.spdx_id = GPL-3.0`。
- 回复：仓库链接、简介、结构表、首个 commit、topics。
- 验收：回读 API 的文件数/大小与本地一致，description 为正常中文。

## 参考文件

| 文件 | 内容 | 何时用 |
| --- | --- | --- |
| `scripts/publish-github-repo.ps1` | 一键建仓 + 推送脚本。必需参数 `-Name` `-Description`；可选 `-Topics` `-RepoDir` `-CommitMessage` `-Branch` `-Private` `-GitUserName` `-GitUserEmail` `-DryRun`。产出：stdout 的 `[ok]` / `[verify]` 行与仓库链接 | 第 5 步；先带 `-DryRun`，再执行 |
| `references/github-api-recipes.md` | 取 token、请求头、建仓 / topics / 回读的 PowerShell 原文、sha256 对象格式判定、已有仓库的二次更新（含纯 API 提交）、常见报错速查 | 脚本不可用、要手动调 API 或排错时 |
| `references/conventions.md` | 三类仓库布局、README 模板、简介与仓库名惯例、六个历史仓库对照、`.gitignore` 与 LICENSE 来源、提交前扫描命令、踩坑记录 | 第 2–4 步整理、写文档、扫描时 |