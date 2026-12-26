# GitHub API 与凭据调用配方（PowerShell）

## 目录

- [1. 环境常量](#1-环境常量)
- [2. 取 token（Windows 凭据管理器）](#2-取-tokenwindows-凭据管理器)
- [3. 请求头与身份校验](#3-请求头与身份校验)
- [4. 查重名 / 列已有仓库](#4-查重名--列已有仓库)
- [5. 建仓 POST /user/repos](#5-建仓-post-userrepos)
- [6. 设置 topics](#6-设置-topics)
- [7. 本地 git init / commit / push](#7-本地-git-init--commit--push)
- [8. 对象格式：sha1 还是 sha256](#8-对象格式sha1-还是-sha256)
- [9. 建仓后回读验证](#9-建仓后回读验证)
- [10. 往已有仓库追加 / 更新](#10-往已有仓库追加--更新)
- [11. 常见报错速查](#11-常见报错速查)

## 1. 环境常量

| 项 | 值 |
| --- | --- |
| GitHub 账号 | `naiveko` |
| git | `$env:LOCALAPPDATA\Programs\Niubash\winuxcmd\bin\git.exe`（备选 `...\opt\niugit\mingw64\bin\git.exe`，niu-git 2.56） |
| 凭据助手 | `$env:LOCALAPPDATA\Programs\Niubash\winuxcmd\opt\niugit\mingw64\libexec\git-core\git-credential-wincred.exe` |
| git 身份 | `user.name=naiveko`、`user.email=159749067+naiveko@users.noreply.github.com`（本机无全局 `.gitconfig`，要在仓库里设） |
| 仓库本地根 | `C:\Users\GUGU\Documents\CE\<repo-name>\` |
| gh CLI | 本机没有，统一走 REST API |

默认 `$ProgressPreference='SilentlyContinue'`（`Invoke-WebRequest` 否则很慢）。

## 2. 取 token（Windows 凭据管理器）

```powershell
$helper = "$env:LOCALAPPDATA\Programs\Niubash\winuxcmd\opt\niugit\mingw64\libexec\git-core\git-credential-wincred.exe"
$in = "protocol=https`nhost=github.com`n`n"
$kv = @{}
foreach ($l in @($in | & $helper get 2>&1)) { if ($l -match '^([^=]+)=(.*)$') { $kv[$matches[1]] = $matches[2] } }
$username = $kv['username']   # naiveko
$token    = $kv['password']   # PAT，约 93 字符；只放内存，不要打印/落盘
```

- 管道方式如遇读不到，改用 `System.Diagnostics.ProcessStartInfo`（`RedirectStandardInput=$true`，写入 `protocol=https\nhost=github.com\n\n` 后读 `StandardOutput`）。
- 验证 token 有效：`(Invoke-RestMethod 'https://api.github.com/user' -Headers @{'User-Agent'='x';'Authorization'="Bearer $token"}).login` 应为 `naiveko`。

## 3. 请求头与身份校验

```powershell
$h = @{
  'User-Agent'             = 'naiveko-repo-publish'
  'Authorization'          = "Bearer $token"
  'Accept'                 = 'application/vnd.github+json'
  'X-GitHub-Api-Version'   = '2022-11-28'
}
$me = Invoke-RestMethod 'https://api.github.com/user' -Headers $h -TimeoutSec 30
$owner = $me.login
```

## 4. 查重名 / 列已有仓库

```powershell
# 列全部仓库（看命名/简介风格、避免重名）
Invoke-RestMethod 'https://api.github.com/user/repos?per_page=100&sort=created' -Headers $h |
  Select-Object name, visibility, default_branch, description | Format-Table -AutoSize

# 查某个名字：404 可用，200 已被占用
$r = Invoke-WebRequest -Uri "https://api.github.com/repos/$owner/$name" -Headers $h -SkipHttpErrorCheck -TimeoutSec 30
$r.StatusCode   # 404 = 空位；200 = 已存在（停下问用户或改名）
```

## 5. 建仓 POST /user/repos

```powershell
$desc = '面向 AI Agent 的 radar-mod Skill：……'   # ≤350 字，中文一句话
if ($desc.Length -gt 350) { throw '简介超过 350 字' }
$body = [ordered]@{
  name        = 'radar-mod-skill'
  description = $desc
  private     = $false
  has_issues  = $true
  has_wiki    = $false
  has_projects= $false
  auto_init   = $false      # 必须 false：仓库保持空，才能直接 push 首个 commit
} | ConvertTo-Json -Compress
$r = Invoke-RestMethod -Method Post -Uri 'https://api.github.com/user/repos' -Headers $h `
       -Body ([Text.Encoding]::UTF8.GetBytes($body)) -ContentType 'application/json; charset=utf-8' -TimeoutSec 60
$r.full_name; $r.html_url; $r.default_branch; $r.visibility
```

- 不传 `object_format` → GitHub 默认 sha1，本地 `git init -b main` 可直接推（2026-12-26 实测 `naiveko/radar-mod-skill`）。
- 中文必须走 UTF-8 字节（见上），否则简介变乱码。
- 创建后仓库立刻可用，紧接着就可以 push，不用等。

## 6. 设置 topics

```powershell
$tb = '{"names":["agent-skills","game-mod","hud","radar","bepinex","unity","il2cpp","skill"]}'
$t = Invoke-RestMethod -Method Put -Uri "https://api.github.com/repos/$owner/$name/topics" -Headers $h `
       -Body $tb -ContentType 'application/json' -TimeoutSec 30
$t.names
```

规则：只能小写字母、数字、连字符，每个 ≤50 字符，最多 20 个；返回按字母排序。

## 7. 本地 git init / commit / push

```powershell
$git  = "$env:LOCALAPPDATA\Programs\Niubash\winuxcmd\bin\git.exe"
$repo = 'C:\Users\GUGU\Documents\CE\<repo-name>'
Set-Location -LiteralPath $repo
$env:GIT_TERMINAL_PROMPT = '0'
& $git init -b main
& $git config user.name  'naiveko'
& $git config user.email '159749067+naiveko@users.noreply.github.com'
& $git add -A
& $git -c core.quotepath=false status --short
& $git commit -m 'Initial release: <一句话说明>'
& $git remote add origin "https://github.com/$owner/$name.git"
& $git -c credential.helper=wincred push -u origin main
```

- `-c credential.helper=wincred` 只对本次命令生效，不写进 `.git/config`；配合 `GIT_TERMINAL_PROMPT=0` 防止卡在交互输入。
- 直连 github.com 偶发 `fatal: unable to access '...': Recv failure: Connection was reset`（刚建完仓立刻 push 时遇到过，约 1 分钟后恢复）：直接重试即可。怕挂死可加 `-c http.lowSpeedLimit=1024 -c http.lowSpeedTime=30`；`scripts/publish-github-repo.ps1` 已内置 3 次重试与低速超时。
- 直接调 `git.exe` 就行，不需要经 `niu.exe -c`。
- 仓库里已有 `.git` 就别重复 init；先 `git status --short --branch` / `git log --oneline -3` 看状态。

## 8. 对象格式：sha1 还是 sha256

远端与本地对象格式必须一致。症状：

```
fatal: the receiving end does not support this repository's hash algorithm
fatal: the remote end hung up unexpectedly
error: failed to push some refs to 'https://github.com/naiveko/<repo>.git'
```

判定与修复（仅限刚建、尚无历史的本仓库）：

```powershell
& $git -C $repo rev-parse --show-object-format            # 本地格式
$env:GIT_TRACE_PACKET = '1'
& $git -C $repo -c credential.helper=wincred ls-remote origin 2>&1 | Select-String 'object-format'   # git< object-format=sha256
# 远端是 sha256 时：
Remove-Item -LiteralPath "$repo\.git" -Recurse -Force     # 本地还没推过才能删
& $git -C $repo init --object-format=sha256 -b main
# 然后重做 config / add / commit / remote add / push
```

历史：`cultic-radar-and-trainer`、`DUSK-HUD-Radar` 远端是 sha256（网页建仓时 “Choose hash algorithm” 选了 SHA-256）；`quake-enhanced-radar-and-trainer`、`fear1-ce-trainer`、`radar-mod-skill` 是 sha1。用 API 建仓（不传 object_format）默认 sha1；`scripts/publish-github-repo.ps1` 遇到 hash algorithm 报错会自动换 sha256 重试。

## 9. 建仓后回读验证

```powershell
$r = Invoke-RestMethod "https://api.github.com/repos/$owner/$name" -Headers $h -TimeoutSec 30
"visibility=$($r.visibility) branch=$($r.default_branch) license=$($r.license.spdx_id) size=$($r.size)KB"
"desc=$($r.description)"

$t = Invoke-RestMethod "https://api.github.com/repos/$owner/$name/git/trees/main?recursive=1" -Headers $h -TimeoutSec 30
$t.tree | Where-Object { $_.type -eq 'blob' } | ForEach-Object { '{0,7}  {1}' -f $_.size, $_.path }
```

- `license.spdx_id = GPL-3.0` 说明 GitHub 已识别根目录 `LICENSE`。
- 文件大小与本地仓库对一遍（`Get-ChildItem -Recurse -File $repo`，排除 `.git`）。
- `raw.githubusercontent.com` 偶发 `503 Backend.max_conn reached`，别据此判失败，改 API 读。

## 10. 往已有仓库追加 / 更新

**A. 本地目录已是克隆 / 已有 origin（最常见）**

```powershell
& $git -C $repo add -A
& $git -C $repo -c core.quotepath=false status --short
& $git -C $repo commit -m '<改动说明>'
& $git -C $repo -c credential.helper=wincred push
```

**B. 本地目录不是克隆、远端已有初始内容（DUSK 场景）**

```powershell
& $git -C $repo init -b main                # 远端 sha256 就改成 init --object-format=sha256 -b main
& $git -C $repo config user.name 'naiveko'
& $git -C $repo config user.email '159749067+naiveko@users.noreply.github.com'
& $git -C $repo remote add origin "https://github.com/$owner/$name.git"
& $git -C $repo -c credential.helper=wincred fetch origin
& $git -C $repo reset --mixed origin/main   # 以远端为主干，保留本地文件
& $git -C $repo add -A
& $git -C $repo commit -m '<改动说明>'
& $git -C $repo -c credential.helper=wincred push -u origin main
```

**C. 纯 API 提交（不克隆，适合只改 README / 个别文件；Quake 仓库用过一次）**

1. `POST /repos/{owner}/{repo}/git/blobs`：`{"content":"<base64>","encoding":"base64"}` → `sha`
2. `POST /repos/{owner}/{repo}/git/trees`：`{"base_tree":"<父 commit 的 tree sha>","tree":[{"path":"README.md","mode":"100644","type":"blob","sha":"<blob sha>"}]}` → `sha`
3. `POST /repos/{owner}/{repo}/git/commits`：`{"message":"...","tree":"<tree sha>","parents":["<main 当前 sha>"]}` → `sha`
4. `PATCH /repos/{owner}/{repo}/git/refs/heads/main`：`{"sha":"<新 commit sha>","force":false}`

提交前先 `GET /repos/{owner}/{repo}/git/ref/heads/main` 记下父 sha，失败要查清远端是否被别处改过。能用 A 就优先 A。

## 11. 常见报错速查

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| `fatal: the receiving end does not support this repository's hash algorithm` | 远端 sha256、本地 sha1 | 见第 8 节，`--object-format=sha256` 重来 |
| `! [rejected] main -> main (fetch first)` | 远端非空（auto_init 或已初始化） | `git fetch origin` → `reset --mixed origin/main` 后重新提交，别强推 |
| `Author identity unknown` | 本机无全局 gitconfig | 仓库内 `git config user.name` / `user.email` |
| API 403 `rate limit exceeded` | 匿名限额或无 `User-Agent` | 带 `User-Agent` + `Authorization: Bearer` |
| API 422 `name already exists on this account` | 仓库重名 | 换名，或直接往已有仓库 push |
| description 变成乱码 | 中文按默认编码发送 | `[Text.Encoding]::UTF8.GetBytes($json)` + `charset=utf-8` |
| `raw.githubusercontent.com` 503 | 临时故障 | 走 `api.github.com` contents/readme |
| `fatal: unable to access '...': Recv failure: Connection was reset` | 到 github.com 的连接被瞬时重置 | 重试 push（脚本自动重试 3 次）；此时 `api.github.com` 仍可用，建仓/改 topics 不受影响 |
| 空仓库上 `POST /git/blobs` 返回 409 `Git Repository is empty` | Git Data API 要求仓库已有提交 | 先 push 或用 Contents API 放第一个文件；脚本走的是 git push，不受影响 |
| push 一直等输入 | 没设 `GIT_TERMINAL_PROMPT=0` / 没带 `credential.helper=wincred` | 两个都加 |
| `gh` 找不到 | 本机没装 gh CLI | 用绝对路径 `git.exe` + REST API |