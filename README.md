# github-repo-publish — 本地项目整理并推送到 GitHub 的 Skill

面向 AI Agent 的 Skill：把一个（或多个）本地项目目录整理成结构干净的仓库目录，在 GitHub 新建公开仓库（中文简介 + topics），推送 README、GPL-3.0 LICENSE 与成品，并回读验证。`SKILL.md` + 1 个 PowerShell 一键脚本 + 2 个 references。

## 仓库内容

| 路径 | 内容 |
| --- | --- |
| `skills/github-repo-publish/SKILL.md` | 主文件：定位、默认值、8 条不可违反的规则、7 步流程、交付物、参考文件 |
| `skills/github-repo-publish/scripts/publish-github-repo.ps1` | 一键脚本：wincred 读 token（不打印）→ `GET /user` → 查重名 → `POST /user/repos` → `PUT topics` → git init/commit/push（遇到 sha256 远端自动 `--object-format=sha256` 重试）→ 回读验证 |
| `skills/github-repo-publish/references/github-api-recipes.md` | 取 token、请求头、建仓 / topics / 回读的 PowerShell 原文、sha256 对象格式判定、已有仓库的二次更新（含纯 API 提交）、常见报错速查 |
| `skills/github-repo-publish/references/conventions.md` | 三类仓库布局、README 模板、命名与简介公式、`.gitignore` / LICENSE 来源、提交前扫描命令、六个历史仓库对照、踩坑记录 |
| `LICENSE` | GNU General Public License v3.0 |

## 一条命令

```powershell
pwsh -NoProfile -File skills/github-repo-publish/scripts/publish-github-repo.ps1 `
  -Name <repo-name> -Description "<中文简介>" -Topics game-mod,hud `
  -RepoDir "C:\Users\GUGU\Documents\CE\<repo-name>" -DryRun   # 先演练；去掉 -DryRun 即执行
```

参数：`-Name` `-Description` 必需；`-Topics` `-RepoDir` `-CommitMessage` `-Branch` `-Private` `-GitUserName` `-GitUserEmail` `-DryRun` 可选。

## 它解决什么问题

- 本地一堆成品 / 源码 / scratch / 测试插件：哪些该进仓库、怎么摆目录（修改器 + 雷达 Mod、纯 skill、单一产物三类布局）、README 写哪些章节。
- 没有 gh CLI 时怎么建仓：从 Windows 凭据管理器取 GitHub PAT、`POST /user/repos` 的字段、中文简介的 UTF-8 编码、topics 规则。
- 首次推送的坑：`auto_init` 导致远端非空、远端 sha256 与本地 sha1 不匹配（`the receiving end does not support this repository's hash algorithm`）、无全局 gitconfig、交互式输入卡住。
- 建完怎么回读验证（description、license 识别、文件树对照），以及已有仓库的二次更新。

## 来源

整理自本账号 2026-12 连续 6 个 GitHub 仓库的建仓实践：`cultic-radar-and-trainer`、`DUSK-HUD-Radar`、`quake-enhanced-radar-and-trainer`、`fear1-ce-trainer`、`dsh-zh-book-localization-skills`、`radar-mod-skill`。

> 说明：SKILL.md 与 references 中出现的 `C:\Users\GUGU\...` 等路径是作者本机工作目录示例，换机器时按对应结构调整。

## 许可

[GNU General Public License v3.0](LICENSE)