# 仓库整理惯例：布局、README、命名、扫描清单

## 目录

- [1. 仓库名与简介](#1-仓库名与简介)
- [2. 三类仓库布局](#2-三类仓库布局)
- [3. README 模板](#3-readme-模板)
- [4. .gitignore 与 LICENSE](#4-gitignore-与-license)
- [5. 提交前扫描](#5-提交前扫描)
- [6. 六个历史仓库对照](#6-六个历史仓库对照)
- [7. 踩坑记录](#7-踩坑记录)

## 1. 仓库名与简介

- 仓库名：小写英文 kebab-case，`<游戏/主题>-<内容>`。内容常用后缀：`-ce-trainer`（只含 CE 修改器）、`-radar-and-trainer`（雷达 + 修改器）、`-HUD-Radar`（只含雷达）、`-skill` / `-skills`（纯 skill 或技能集）。起名先看第 6 节已有仓库，保持并排风格。
- GitHub 简介（description）：中文，≤350 字（`$desc.Length` 实测 181–230 字为宜），公式 =「是什么（游戏/对象）」+「包含什么（雷达 / CE 修改器 / skill）」+「关键功能用顿号列举」。示例：
  - `CULTIC 雷达 Mod 与 Cheat Engine 修改器：指引最近的敌人、未发现秘密和下一个钥匙/开门/机关；支持血量、护甲、消耗品、升级点、滑铲体力与无限弹药修改。`
  - `面向 AI Agent 的 radar-mod Skill：汇总 CULTIC、DUSK、Quake Enhanced、Agent 64 四个游戏 HUD 雷达 / 顺序指引 Mod 的实战经验，覆盖 Unity Mono（BepInEx 5）、Unity IL2CPP（BepInEx 6）与原生引擎外部覆盖层三条路线，含顺序判定、高 DPI、性能与实机验证。`
- **定位（谁为主）**：内容以实际交付物为主，skill 只作附带时（修改器/雷达仓库），README 先讲主产物，skill 单独一节「附带 Skill（二次开发用）」。纯 skill 仓库反过来，README 先讲覆盖范围。

## 2. 三类仓库布局

**A. 修改器（+雷达 Mod）+ 附带 skill**（见 `cultic-radar-and-trainer`、`quake-enhanced-radar-and-trainer`、`fear1-ce-trainer`）

```
<repo>/
├── README.md
├── LICENSE                 GPL-3.0 全文 35149 B
├── .gitignore              75 B
├── cheat-table/            *.CT 修改器表 + README.md（使用说明，原“使用说明.md”）
├── radar-mod/              仅含雷达时
│   ├── src/<Name>.cs
│   ├── bin/<Name>.dll
│   ├── screenshots/*.png
│   ├── build.ps1
│   └── README.md
├── skill/<skill-name>/     SKILL.md + references/（历史拼法；纯 skill 仓库用 skills/）
└── docs/                   可选，对比/调研记录
```

**B. 纯 skill / 技能集**（见 `radar-mod-skill`、`dsh-zh-book-localization-skills`）

```
<repo>/
├── README.md              覆盖路线/范围、仓库内容表、安装、核心原则、来源、许可
├── LICENSE
└── skills/<skill-name>/
    ├── SKILL.md           frontmatter 只有 name + description
    └── references/*.md
```

**C. 单一产物**（只有雷达 Mod，如 `DUSK 雷达Mod` 目录）

```
<repo>/
├── README.md  LICENSE  preview.png  THIRD_PARTY_NOTICES.md
├── src/  bin/  screenshots/  sdk/  build.ps1
```

拷贝规则：
- 从源目录**拷成品**，不拷 scratch、临时日志、测试 Probe/Harness（BepInEx `plugins` 里只留正式 DLL）、旧版备份。
- `*.zip` 交付包不入库（`.gitignore` 忽略）；单文件 >100 MB 必被 GitHub 拒，>50 MB 有警告，要么排除要么走 Release 附件。
- 库内不出现别的项目的名字/路径（见第 5 节扫描词表）。
- 只读用户原始目录，不移动、不删除、不改名。

## 3. README 模板

**修改器 / 雷达 + 附带 skill 类**（照 fear1 / quake / cultic 的章节）：

```markdown
# <游戏名> <雷达 Mod 与/或> Cheat Engine 修改器

一句话说清：给谁用、版本、核心功能。

## 仓库内容
| 路径 | 内容 |
| --- | --- |
| `radar-mod/` | ... |
| `cheat-table/` | ... |
| `skill/<name>/` | 附带 skill（二次开发用） |

## 雷达 Mod
功能、判定规则、安装与卸载、配置项、验证状态、已知限制。

## Cheat Engine 修改器
功能列表、使用步骤（先开游戏进关卡再勾选等）、版本要求（CE 7.6）。

## 附带 Skill（二次开发用）
说明何时用、怎么用；定位为附带材料。

## 验证状态
已验证 / 未验证两表；没实测的写清楚“未验证”。

## 目录结构
（tree 代码块）

## 许可协议
GPL-3.0，见 `LICENSE`。

## 免责声明
仅限单机 / 自用，不用于联机或商业分发等。
```

**纯 skill 类**（照 radar-mod-skill）：

```markdown
# <skill-name> — 一句话定位
面向谁、把哪些实战经验固化成什么东西（SKILL.md + references）。
## 覆盖的 ……
## 仓库内容
| 路径 | 内容 |
## 安装
（复制到 `.user_skills/<skill-name>/` 等）
## 它解决什么问题
## 核心原则（摘录）
## 来源 / 对照
## 许可
```

写 README 的注意：数字/路径/字段名照实写（与代码和实测一致）；出现作者本机路径时在末尾加一句“为作者本机工作目录示例”。

## 4. .gitignore 与 LICENSE

`.gitignore`（75 B，所有仓库统一）：

```gitignore
# 本地打包与日志
*.zip
*.log
*.tmp

# 编辑器
.vs/
.idea/
.vscode/
```

`LICENSE` = GPL-3.0 完整原文（35149 字节，首行 `GNU GENERAL PUBLIC LICENSE`，第三行 `Version 3, 29 June 2007`）：
- 直接复制：`Copy-Item 'C:\Users\GUGU\Documents\CE\cultic-radar-and-trainer\LICENSE' <repo>\LICENSE`
- 或下载：`Invoke-WebRequest 'https://www.gnu.org/licenses/gpl-3.0.txt' -OutFile <repo>\LICENSE`
- 不要用 GitHub 建仓时的 “Choose a license” 生成（会让仓库带初始 commit，且我们不 `auto_init`）。
- 如果仓库含第三方代码/资料，另加 `THIRD_PARTY_NOTICES.md` 说明（DUSK 仓库有此文件）。

## 5. 提交前扫描

提交前必做（在仓库目录跑）：

```powershell
$repo = 'C:\Users\GUGU\Documents\CE\<repo-name>'
# 1) 敏感信息：必须 0 命中
Get-ChildItem $repo -Recurse -File -Force | Where-Object { $_.FullName -notmatch '\\\.git\\' -and $_.Extension -notin '.png','.jpg','.dll','.exe','.zip' } |
  Select-String -Pattern 'ghp_[A-Za-z0-9]{20,}','github_pat_[A-Za-z0-9_]{20,}','password\s*=','BEGIN [A-Z ]*PRIVATE KEY' |
  Select-Object Path, LineNumber, Line
# 2) 串项目词：只应出现在本仓库对应的项目
Get-ChildItem $repo -Recurse -File -Force | Where-Object { $_.FullName -notmatch '\\\.git\\' -and $_.Extension -notin '.png','.jpg','.dll','.exe','.zip' } |
  Select-String -Pattern 'Quake','CULTIC','DUSK','Agent 64','BepInEx','F\.E\.A\.R','Cheat Engine','radar-mod' |
  Group-Object {$_.Matches[0].Value} | Select-Object Name, Count
# 3) 大文件（>50 MB 警告，>100 MB 必拒）
Get-ChildItem $repo -Recurse -File -Force | Where-Object { $_.FullName -notmatch '\\\.git\\' -and $_.Length -gt 50MB } | Select-Object FullName, Length
# 4) 嵌套 .git / 空文件
Get-ChildItem $repo -Recurse -Force -Filter '.git' | Select-Object FullName
Get-ChildItem $repo -Recurse -File -Force | Where-Object { $_.FullName -notmatch '\\\.git\\' -and $_.Length -eq 0 } | Select-Object FullName
```

二进制（.dll/.exe/.png/zip）不进文本扫描；要另外确认没有把测试版 DLL 拷进 `bin/`（比对 SHA256 与本地正式产物）。

## 6. 六个历史仓库对照

| 仓库 | 内容 | 布局要点 | 远端对象格式 | 首次提交 / 备注 |
| --- | --- | --- | --- | --- |
| `cultic-radar-and-trainer` | CULTIC 雷达 Mod v1.3.0 + CE 修改器 | `radar-mod/` `cheat-table/` README LICENSE .gitignore | sha256 | 先 sha1 推失败后 `--object-format=sha256` 重来 |
| `DUSK-HUD-Radar` | DUSK 雷达 Mod v1.1.0（经典/HD） | 仓库根即产物目录：src/bin/screenshots/sdk/README/preview/build.ps1/THIRD_PARTY_NOTICES.md | sha256 | `fetch origin` → `reset --mixed origin/main` → commit → push |
| `quake-enhanced-radar-and-trainer` | Quake Enhanced 雷达 Mod + CE 修改器 + skill | `radar-mod/` `cheat-table/` `skill/cheat-engine-trainer/` | sha1 | 后续用 blobs/trees/commits API 更新过 README 与 skill |
| `fear1-ce-trainer` | F.E.A.R. 三张 .CT + skill | `cheat-table/` `docs/` `skill/fear1-ce-trainer/` | sha1 | 修改器为主、skill 附带；清理了其他项目内容 |
| `dsh-zh-book-localization-skills` | 翻译类技能集 | `skills/<name>/` + `books/` `docs/` `LICENSES/` + LICENSE.md | sha1 | 多 skill 仓库范例 |
| `radar-mod-skill` | radar-mod 单 skill | `skills/radar-mod/SKILL.md` + references/ | sha1 | 2026-12-26，API 建仓 + topics + push，首个 commit `ccbaaab` |

## 7. 踩坑记录

- **sha256 远端**：用户在网页建仓时选了 “Choose hash algorithm → SHA-256”，本地默认 `git init` 是 sha1 → push 报 `the receiving end does not support this repository's hash algorithm`。修复见 `github-api-recipes.md` 第 8 节。用 API 建的仓库默认 sha1。
- **auto_init**：网页勾了 “Add a README / .gitignore / license” 或 API 传 `auto_init=true`，远端就有初始 commit，首次 push 被拒。统一 `auto_init=false`；已非空走 `fetch` + `reset --mixed origin/main`。
- **本机无全局 gitconfig**：不设仓库级 `user.name/user.email` 直接 commit 会 `Author identity unknown`。
- **没有 gh CLI**：不用找 `gh repo create`，一律 `git-credential-wincred.exe` 取 token + REST API。
- **PowerShell 中文 JSON**：必须 `UTF8.GetBytes`，否则 GitHub 简介/commit message 乱码。
- **raw.githubusercontent.com 503**（`Backend.max_conn reached`）：临时故障，改用 `api.github.com` 读 README/contents，别重试到怀疑人生。
- **zip 不入库**：过去的仓库 `*.zip` 都在 `.gitignore` 里；DUSK 目录里虽留有本地 zip，但新仓库一律不提交压缩包（要安装包就放 Release）。
- **README 不夸大**：没实测的功能写“未验证”；修改器类仓库要有“免责声明”一节。