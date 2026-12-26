<#
.SYNOPSIS
  一键把整理好的本地项目目录发到 GitHub：建仓（REST API）→ 设 topics → git init/commit/push → 回读验证。

.DESCRIPTION
  1. 从 Windows 凭据管理器读 github.com 的 PAT（git-credential-wincred.exe get），只放内存、不打印。
  2. GET /user 验证身份（naiveko）。
  3. GET /repos/{owner}/{name} 查重名（已存在就停，不覆盖）。
  4. POST /user/repos 新建公开仓库（auto_init=false，保证远端为空可直接 push）。
  5. PUT /repos/{owner}/{name}/topics。
  6. 在 -RepoDir 里 git init -b main → 设仓库级 user.name/user.email → add -A → commit → remote add → push。
     push 报 hash algorithm（远端是 sha256 对象格式）时，自动删掉新 .git 用 --object-format=sha256 重来一次。
  7. 回读仓库元数据与文件树（文件数/大小/许可证识别）。

  带 -DryRun 时只做只读检查并打印计划：不建仓、不写本地 .git、不推送。

.PARAMETER Name
  GitHub 仓库名，小写英文 kebab-case，如 radar-mod-skill。

.PARAMETER Description
  GitHub 仓库简介（中文，≤350 字）。

.PARAMETER Topics
  主题标签，逗号分隔，如 game-mod,hud,radar（小写字母/数字/连字符，最多 20 个）。

.PARAMETER RepoDir
  已整理好的本地仓库目录（含 README.md、LICENSE 等）。给了才执行 git init/commit/push。

.PARAMETER CommitMessage
  首次 commit 信息，默认 "Initial release: <Name>"。

.PARAMETER Branch
  推送分支，默认 main。

.PARAMETER Private
  建私有仓库，默认公开。

.PARAMETER DryRun
  只读演练，打印将执行的 API 调用与 git 步骤。

.EXAMPLE
  pwsh -NoProfile -File publish-github-repo.ps1 -Name radar-mod-skill -Description "中文简介……" -Topics agent-skills,game-mod -RepoDir "C:\Users\GUGU\Documents\CE\radar-mod-skill" -DryRun
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Name,
    [Parameter(Mandatory = $true)][string]$Description,
    [string[]]$Topics = @(),
    [string]$RepoDir = '',
    [string]$CommitMessage = '',
    [string]$Branch = 'main',
    [string]$GitUserName = 'naiveko',
    [string]$GitUserEmail = '159749067+naiveko@users.noreply.github.com',
    [switch]$Private,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
try { $PSNativeCommandUseErrorActionPreference = $false } catch { }

# ---------- 参数校验 ----------
if ($Name -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,99}$') { throw "仓库名不合法（只能字母/数字/点/下划线/连字符）: $Name" }
if ($Description.Length -gt 350) { throw "GitHub 简介上限 350 字，当前 $($Description.Length) 字" }
# pwsh -File 传入的 "a,b,c" 会当成单个字符串，这里拆开
if ($Topics.Count -eq 1 -and $Topics[0] -match ',') { $Topics = @($Topics[0] -split ',') }
$Topics = @($Topics | ForEach-Object { $_.Trim().ToLowerInvariant() } | Where-Object { $_ })
if ($Topics.Count -gt 20) { throw 'topics 最多 20 个' }
foreach ($t in $Topics) {
    if ($t -notmatch '^[a-z0-9][a-z0-9-]{0,49}$') { throw "topic 不合法（只能小写字母/数字/连字符，≤50 字符）: $t" }
}
if (-not $CommitMessage) { $CommitMessage = "Initial release: $Name" }
if ($RepoDir -and -not (Test-Path -LiteralPath $RepoDir -PathType Container)) { throw "RepoDir 不存在: $RepoDir" }

# ---------- 定位 git / 凭据助手 ----------
function Find-WincredHelper {
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA 'Programs\Niubash\winuxcmd\opt\niugit\mingw64\libexec\git-core\git-credential-wincred.exe'),
        (Join-Path $env:LOCALAPPDATA 'Programs\Niubash\winuxcmd\mingw64\libexec\git-core\git-credential-wincred.exe')
    )
    foreach ($c in $candidates) { if (Test-Path -LiteralPath $c) { return $c } }
    $root = Join-Path $env:LOCALAPPDATA 'Programs\Niubash'
    if (Test-Path -LiteralPath $root) {
        $found = Get-ChildItem -LiteralPath $root -Recurse -Filter 'git-credential-wincred.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($found) { return $found.FullName }
    }
    $cmd = Get-Command 'git-credential-wincred.exe' -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    throw '找不到 git-credential-wincred.exe（Windows 凭据管理器 git 助手）'
}

function Find-GitExe {
    foreach ($c in @(
        (Join-Path $env:LOCALAPPDATA 'Programs\Niubash\winuxcmd\bin\git.exe'),
        (Join-Path $env:LOCALAPPDATA 'Programs\Niubash\winuxcmd\opt\niugit\mingw64\bin\git.exe')
    )) { if (Test-Path -LiteralPath $c) { return $c } }
    $cmd = Get-Command 'git.exe' -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    throw '找不到 git.exe（niu-git）'
}

function Get-GitHubCredential([string]$Helper) {
    $psi = [System.Diagnostics.ProcessStartInfo]::new()
    $psi.FileName = $Helper
    $psi.Arguments = 'get'
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $proc = [System.Diagnostics.Process]::new()
    $proc.StartInfo = $psi
    [void]$proc.Start()
    $proc.StandardInput.Write("protocol=https`nhost=github.com`n`n")
    $proc.StandardInput.Close()
    $outText = $proc.StandardOutput.ReadToEnd()
    $errText = $proc.StandardError.ReadToEnd()
    $proc.WaitForExit()
    $kv = @{}
    foreach ($line in ($outText -split "`r?`n")) {
        if ($line -match '^([^=]+)=(.*)$') { $kv[$matches[1]] = $matches[2] }
    }
    if (-not $kv['password']) { throw "Windows 凭据管理器里没有 github.com 的凭据（git-credential-wincred get 为空）。$errText" }
    return $kv
}

function Invoke-GitHub([string]$Method, [string]$Uri, [hashtable]$Headers, $Body = $null) {
    $p = @{ Method = $Method; Uri = $Uri; Headers = $Headers; TimeoutSec = 60 }
    if ($null -ne $Body) {
        $json = if ($Body -is [string]) { $Body } else { $Body | ConvertTo-Json -Depth 10 -Compress }
        $p.ContentType = 'application/json; charset=utf-8'
        $p.Body = [System.Text.Encoding]::UTF8.GetBytes($json)   # 中文必须走 UTF-8 字节
    }
    Invoke-RestMethod @p
}

# ---------- 凭据 + 身份 ----------
$helper = Find-WincredHelper
$cred = Get-GitHubCredential -Helper $helper
$headers = @{
    'User-Agent'           = 'naiveko-repo-publish'
    'Authorization'        = "Bearer $($cred['password'])"
    'Accept'               = 'application/vnd.github+json'
    'X-GitHub-Api-Version' = '2022-11-28'
}

$me = Invoke-GitHub GET 'https://api.github.com/user' $headers
$owner = $me.login
Write-Output "[ok] 凭据验证：$owner（token 长度 $($cred['password'].Length)，不显示内容）"

# ---------- 查重名 ----------
$existing = Invoke-WebRequest -Uri "https://api.github.com/repos/$owner/$Name" -Headers $headers -SkipHttpErrorCheck -TimeoutSec 30
if ($existing.StatusCode -eq 200) {
    throw "仓库 $owner/$Name 已存在（https://github.com/$owner/$Name）。换个名字，或直接往已有仓库 git add/commit/push。"
}
if ($existing.StatusCode -ne 404) {
    throw "查询仓库名失败：HTTP $($existing.StatusCode) $($existing.Content)"
}
Write-Output "[ok] 仓库名 $owner/$Name 可用"

# ---------- 本地目录检查 ----------
$repoFiles = @()
if ($RepoDir) {
    if (Test-Path -LiteralPath (Join-Path $RepoDir '.git')) {
        throw "RepoDir 下已有 .git：这是已有仓库，不要用本脚本；直接 git add/commit/push 即可。"
    }
    $repoFiles = @(Get-ChildItem -LiteralPath $RepoDir -Recurse -File -Force | Where-Object { $_.FullName -notmatch '\\\.git\\' })
    if ($repoFiles.Count -eq 0) { throw "RepoDir 是空目录: $RepoDir" }
    $oversize = @($repoFiles | Where-Object { $_.Length -ge 100MB })
    if ($oversize.Count -gt 0) { throw ("有文件 >=100MB，GitHub 会拒收: " + ($oversize.FullName -join '; ')) }
    $totalKB = [math]::Round((($repoFiles | Measure-Object Length -Sum).Sum) / 1KB, 1)
    Write-Output "[ok] 仓库目录 $RepoDir ：$($repoFiles.Count) 个文件，共 $totalKB KB"
    if (-not ($repoFiles | Where-Object { $_.Name -eq 'README.md' })) { Write-Output '[warn] 目录里没有 README.md' }
    if (-not ($repoFiles | Where-Object { $_.Name -eq 'LICENSE' })) { Write-Output '[warn] 目录里没有 LICENSE' }
}

# ---------- 建仓参数 ----------
$payload = [ordered]@{
    name         = $Name
    description  = $Description
    private      = [bool]$Private
    has_issues   = $true
    has_wiki     = $false
    has_projects = $false
    auto_init    = $false
}
$remoteUrl = "https://github.com/$owner/$Name.git"

# ---------- DryRun：只打印计划 ----------
if ($DryRun) {
    Write-Output '[dry-run] 未做任何写操作，计划如下：'
    Write-Output ('  1) POST /user/repos  ' + ($payload | ConvertTo-Json -Compress))
    if ($Topics.Count) { Write-Output ('  2) PUT  /repos/' + $owner + '/' + $Name + '/topics  ' + (@{ names = $Topics } | ConvertTo-Json -Compress)) }
    if ($RepoDir) {
        Write-Output ("  3) git init -b $Branch → config user.name/email → add -A → commit -m `"$CommitMessage`" → remote add origin $remoteUrl → push -u origin $Branch（若报 hash algorithm 自动改 --object-format=sha256 重来）")
    } else {
        Write-Output '  3) 未给 -RepoDir：只建空仓库，不做 git 步骤'
    }
    Write-Output '  4) 回读 /repos 与 /git/trees 验证'
    Write-Output '去掉 -DryRun 即执行。'
    exit 0
}

# ---------- 建仓 + topics ----------
$created = Invoke-GitHub POST 'https://api.github.com/user/repos' $headers $payload
Write-Output "[ok] 已建仓: $($created.html_url)  private=$($created.private)  default_branch=$($created.default_branch)"

if ($Topics.Count) {
    $t = Invoke-GitHub PUT "https://api.github.com/repos/$owner/$Name/topics" $headers ([ordered]@{ names = $Topics })
    Write-Output "[ok] topics: $($t.names -join ', ')"
}

# ---------- git init / commit / push ----------
if ($RepoDir) {
    $git = Find-GitExe
    $env:GIT_TERMINAL_PROMPT = '0'

    function Invoke-GitRaw([string[]]$GitArgs) {
        $out = & $git -c core.quotepath=false -c credential.helper=wincred @GitArgs 2>&1 | ForEach-Object { "$_" }
        return @{ Code = $LASTEXITCODE; Lines = @($out) }
    }

    $pushed = $false
    $commitHash = ''
    for ($attempt = 1; $attempt -le 2; $attempt++) {
        if ($attempt -eq 2) {
            Write-Output '[retry] 远端是 sha256 对象格式：删除刚建的 .git，改用 --object-format=sha256 重来'
            Remove-Item -LiteralPath (Join-Path $RepoDir '.git') -Recurse -Force
        }
        $initArgs = if ($attempt -eq 2) { @('-C', $RepoDir, 'init', '--object-format=sha256', '-b', $Branch) } else { @('-C', $RepoDir, 'init', '-b', $Branch) }
        $r = Invoke-GitRaw $initArgs
        if ($r.Code -ne 0) { $r.Lines | ForEach-Object { Write-Output "  $_" }; throw "git init 失败（exit=$($r.Code)）" }

        foreach ($pair in @(@('user.name', $GitUserName), @('user.email', $GitUserEmail))) {
            $r = Invoke-GitRaw @('-C', $RepoDir, 'config', $pair[0], $pair[1])
            if ($r.Code -ne 0) { throw "git config $($pair[0]) 失败: $($r.Lines -join ' ')" }
        }
        $r = Invoke-GitRaw @('-C', $RepoDir, 'add', '-A')
        if ($r.Code -ne 0) { $r.Lines | ForEach-Object { Write-Output "  $_" }; throw 'git add 失败' }
        $r = Invoke-GitRaw @('-C', $RepoDir, 'commit', '-m', $CommitMessage)
        if ($r.Code -ne 0) { $r.Lines | ForEach-Object { Write-Output "  $_" }; throw 'git commit 失败' }
        $commitHash = (& $git -C $RepoDir rev-parse --short HEAD)
        $r = Invoke-GitRaw @('-C', $RepoDir, 'remote', 'add', 'origin', $remoteUrl)
        if ($r.Code -ne 0) { $r.Lines | ForEach-Object { Write-Output "  $_" }; throw 'git remote add 失败' }

        # push：网络抖动自动重试（最多 3 次，间隔 3 秒）；hash algorithm 交给外层换 sha256 重来
        $joined = ''
        $pushOk = $false
        for ($tr = 1; $tr -le 3; $tr++) {
            $r = Invoke-GitRaw @('-C', $RepoDir, '-c', 'http.lowSpeedLimit=1024', '-c', 'http.lowSpeedTime=30', 'push', '-u', 'origin', $Branch)
            if ($r.Code -eq 0) { $pushOk = $true; break }
            $joined = ($r.Lines -join "`n")
            if ($joined -match 'hash algorithm') { break }
            $transient = $joined -match 'Connection was reset|Recv failure|Send failure|Failed to connect|Connection timed out|Operation timed out|RPC failed|early EOF|remote end hung up|Could not resolve host|TLS|SSL|Empty reply'
            if ($tr -lt 3 -and $transient) {
                Write-Output "[retry] push 网络错误（第 $tr/3 次），3 秒后重试"
                Start-Sleep -Seconds 3
                continue
            }
            break
        }
        if ($pushOk) { $pushed = $true; break }
        if ($attempt -eq 1 -and $joined -match 'hash algorithm') { continue }
        $r.Lines | ForEach-Object { Write-Output "  $_" }
        throw "git push 失败（exit=$($r.Code)）"
    }
    if (-not $pushed) { throw 'git push 两次尝试都失败' }
    Write-Output "[ok] 已推送 $remoteUrl 分支 $Branch，首个 commit $commitHash"
} else {
    Write-Output '[info] 未给 -RepoDir：已建空仓库，尚未推送任何内容'
}

# ---------- 回读验证 ----------
$repo = Invoke-GitHub GET "https://api.github.com/repos/$owner/$Name" $headers
$lic = if ($repo.license) { $repo.license.spdx_id } else { 'none' }
Write-Output ("[verify] {0}  visibility={1}  default_branch={2}  license={3}  size={4}KB" -f $repo.full_name, $repo.visibility, $repo.default_branch, $lic, $repo.size)
Write-Output ("[verify] description: " + $repo.description)

$treeUri = 'https://api.github.com/repos/' + $owner + '/' + $Name + '/git/trees/' + $Branch + '?recursive=1'
try {
    $tree = Invoke-GitHub GET $treeUri $headers
    $blobs = @($tree.tree | Where-Object { $_.type -eq 'blob' })
    if ($blobs.Count -gt 0) {
        $bytes = ($blobs | Measure-Object size -Sum).Sum
        Write-Output ("[verify] 远端文件 $($blobs.Count) 个，共 $bytes 字节")
        $blobs | Sort-Object path | ForEach-Object { Write-Output ("  {0,8}  {1}" -f $_.size, $_.path) }
        if ($tree.truncated) { Write-Output '[warn] git tree 被截断（仓库过大），只显示了部分文件' }
    } else {
        Write-Output '[verify] 远端分支还是空的'
    }
} catch {
    Write-Output "[warn] 读取远端文件树失败（仓库可能还是空的）: $($_.Exception.Message)"
}
Write-Output ("[done] " + $repo.html_url)