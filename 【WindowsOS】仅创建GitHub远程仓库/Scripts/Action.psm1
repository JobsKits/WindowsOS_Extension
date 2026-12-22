# Action.psm1
# JobsGitHubCreator
# Created by Jobs on 2026年12月21日，星期一.
# 通过当前登录的 gh 创建 GitHub 公开空仓，不使用已有同名仓库。

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'Common.psm1') -DisableNameChecking

function Write-JobsActionLine {
    param([string]$Text, [ValidateSet('Red','Green','Url')][string]$Style = 'Green', [switch]$Prompt)
    $environment = [Environment]::GetEnvironmentVariables('Process')
    $plain = $Host.Name -ne 'ConsoleHost' -or [Console]::IsInputRedirected -or [Console]::IsOutputRedirected -or
        [Console]::IsErrorRedirected -or $environment.Contains('NO_COLOR') -or $env:TERM -ieq 'dumb' -or
        $env:PLAIN_OUTPUT -eq '1' -or $env:IS_SOURCETREE_RUNTIME -eq '1' -or @($environment.Keys -match '^SOURCE_?TREE').Count -gt 0
    $vt = $Host.UI.PSObject.Properties['SupportsVirtualTerminal']
    if ($plain) {
        Write-Host $Text -NoNewline:$Prompt
    } elseif ($null -ne $vt -and $vt.Value) {
        $code = @{ Green = '1;32'; Red = '1;31'; Url = '32;4' }[$Style]
        $escape = [string][char]27
        [Console]::Write($escape + '[' + $code + 'm' + $Text + $escape + '[0m')
        if (-not $Prompt) { [Console]::WriteLine() }
    } else {
        $color = if ($Style -eq 'Red') { 'Red' } else { 'Green' }
        Write-Host $Text -ForegroundColor $color -NoNewline:$Prompt
    }
}

function Confirm-JobsScriptStart {
    param([string[]]$Lines)
    foreach ($line in $Lines) { Write-JobsActionLine $line }
    do {
        Write-JobsActionLine '按回车继续，Ctrl+C 取消。' Red -Prompt
        $answer = [Console]::ReadLine()
        if ($null -eq $answer) { return $false }
    } until ($answer.Length -eq 0)
    return $true
}

function Read-JobsGitLine {
    param([string]$Prompt)
    Write-JobsActionLine $Prompt Red -Prompt
    $answer = [Console]::ReadLine()
    if ($null -eq $answer) { throw [OperationCanceledException]::new('输入结束，已停止。') }
    return $answer
}

function Clear-JobsGitPendingKeys {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        if ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
        else { Start-Sleep -Milliseconds 10 }
    } while ($timer.ElapsedMilliseconds -lt 150)
}

function Assert-JobsInitTarget {
    param([string]$Directory)
    $item = Get-Item -LiteralPath $Directory -Force
    if ($item.FullName -match '(?:^|[\\/])\.git(?:[\\/]|$)') {
        throw '不能在 .git 元数据目录或其子目录中建仓。'
    }
    if (-not $item.PSIsContainer -or -not $item.Parent -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw '请选择单个普通文件夹。'
    }
    if ([IO.Directory]::GetFileSystemEntries($Directory, '.git').Length) {
        throw '此文件夹已包含 .git，已停止以保留原仓库。'
    }
}

function Test-JobsGitHubName {
    param([string]$Name)
    return $Name -cmatch '\A[A-Za-z0-9_.-]{1,100}\z' -and $Name -notin @('.','..') -and $Name -notmatch '\.git$'
}

function Read-JobsGitHubName {
    param([string]$Prompt)
    if ([Console]::IsInputRedirected) { return Read-JobsGitLine $Prompt }
    Clear-JobsGitPendingKeys
    Write-JobsActionLine ('← 返回首屏。' + $Prompt) Red -Prompt
    $name = New-Object Text.StringBuilder
    while ($true) {
        $key = [Console]::ReadKey($true)
        if ($key.Key -eq [ConsoleKey]::LeftArrow) { [Console]::WriteLine(); return $null }
        if ($key.Key -eq [ConsoleKey]::Escape -or [int]$key.KeyChar -in @(3,4,26)) {
            throw [OperationCanceledException]::new('已取消。')
        }
        if ($key.Key -eq [ConsoleKey]::Enter) { [Console]::WriteLine(); return $name.ToString() }
        if ($key.Key -eq [ConsoleKey]::Backspace) {
            if ($name.Length) { $name.Length--; [Console]::Write([char]8 + ' ' + [char]8) }
        } elseif (-not [char]::IsControl($key.KeyChar)) {
            [void]$name.Append($key.KeyChar)
            [Console]::Write($key.KeyChar)
        }
    }
}


function New-JobsGitHubRepository {
    param([string]$Directory)
    $gh = Find-JobsExecutable -Name 'gh.exe' -Candidates @('gh')
    if (-not $gh) { throw '未找到 GitHub CLI。请安装 gh 并使用 gh auth login --hostname github.com 登录。' }
    $identity = Invoke-JobsProcess $gh @('api','--hostname','github.com','user','--jq','.login') $PSScriptRoot 30
    $login = $identity.StdOut.Trim()
    if ($identity.ExitCode -ne 0 -or $login -cnotmatch '^[A-Za-z0-9][A-Za-z0-9_-]*$') {
        throw '无法确认 GitHub 当前账号，请检查网络和 gh auth status --hostname github.com。'
    }
    Write-JobsActionLine "当前 GitHub 账号 $login。新仓库固定为公开（public），任何人均可查看。"
    Write-Host '仓库名长度为 1 至 100，可用英文字母、数字、点、短横线和下划线。'
    $defaultName = [IO.DirectoryInfo]::new($Directory).Name
    $prompt = if (Test-JobsGitHubName $defaultName) {
        "GitHub 仓库名（默认：$defaultName，直接回车即创建）："
    } else {
        'GitHub 仓库名（文件夹名不符合规则，请手动输入，回车即创建）：'
    }
    while ($true) {
        $name = Read-JobsGitHubName -Prompt $prompt
        if ($null -eq $name) { return }
        if ($name.Length -eq 0) { $name = $defaultName }
        if (-not (Test-JobsGitHubName $name)) {
            Write-JobsActionLine '仓库名无效，请重新输入。不能使用空格或斜杠、单独输入 . 或 ..、以 .git 结尾。' Red
            continue
        }
        Assert-JobsInitTarget $Directory
        $page = "https://github.com/$login/$name"
        Write-Host "正在为 $login 创建 $name…"
        $arguments = @('api','--hostname','github.com','--method','POST','user/repos',
                '--raw-field',('name=' + $name),'--field','private=false','--field','auto_init=false')
        try {
            $result = Invoke-JobsProcess $gh $arguments $PSScriptRoot 60
        } catch [TimeoutException] {
            throw "创建请求超时，结果未确认。请先在 GitHub 检查 $login/$name，未自动重试。"
        }
        if ($result.ExitCode -ne 0) {
            $errorText = $result.StdErr + ' ' + $result.StdOut
            if ($errorText -match '\bHTTP\s+422\b' -and $errorText -match '\bname\b' -and
                $errorText -notmatch 'rate limit|abuse|spam|quota|too many requests') {
                Write-JobsActionLine 'GitHub 拒绝了该名称，可能已被占用。请更换名称，不会使用已有仓库。' Red
                continue
            }
            $status = if ($errorText -match '\bHTTP\s+(\d{3})\b') { 'HTTP ' + $Matches[1] } else { '请检查网络' }
            throw "GitHub 创建请求未成功确认（$status）。请核对权限、限额和 $login/$name 是否已创建，未自动重试。"
        }
        # 只接受明确公开且地址与本次请求一致的回执，避免误用现有仓库或重复发送请求。
        try {
            if (-not $result.StdOut.TrimStart().StartsWith('{')) { throw '创建回执不是对象。' }
            $receipt = $result.StdOut | ConvertFrom-Json -ErrorAction Stop
            if ($receipt.private -isnot [bool] -or $receipt.private -or
                $receipt.visibility -isnot [string] -or $receipt.visibility -cne 'public' -or
                $receipt.html_url -isnot [string] -or -not $page.Equals($receipt.html_url) -or
                $receipt.clone_url -isnot [string] -or -not ($page + '.git').Equals($receipt.clone_url)) {
                throw '回执不一致。'
            }
        } catch {
            throw "GitHub 返回的公开状态或仓库地址无法核实。请先检查 $login/$name，未重试、推送或打开页面。"
        }
        Write-JobsActionLine 'GitHub 公开空仓已创建。'
        Write-JobsActionLine $receipt.html_url Url
        Write-JobsLog '已创建并核对 GitHub 公开空仓。'
        return $receipt
    }
}

function Open-JobsGitHubPage {
    param([string]$Page)
    try { Start-Process -FilePath $Page -ErrorAction Stop }
    catch { Write-JobsActionLine '浏览器启动失败，请手动打开上述网址。' Red }
}

function Invoke-JobsGitAction {
    param([string]$Directory, [string[]]$Intro)
    do {
        $created = New-JobsGitHubRepository $Directory
        if ($null -ne $created) { break }
        if (-not [Console]::IsInputRedirected) { Clear-JobsGitPendingKeys }
        if (-not (Confirm-JobsScriptStart $Intro)) { return }
    } while ($true)
    if (-not [Console]::IsInputRedirected) { Clear-JobsGitPendingKeys }
    Write-JobsActionLine '直接回车打开仓库网页，输入任意字符后回车跳过。' Red -Prompt
    $answer = [Console]::ReadLine()
    if ($null -ne $answer -and $answer.Length -eq 0) { Open-JobsGitHubPage $created.html_url }
}

function Invoke-JobsFeature {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Target)
    $directory = Resolve-JobsTarget -Target $Target
    Assert-JobsInitTarget $directory
    $title = $env:JOBS_CONTEXT_MENU_TITLE
    if ([string]::IsNullOrWhiteSpace($title) -or $title -match '[\p{Cc}\p{Zl}\p{Zp}]') {
        $title = '🐙 仅创建GitHub远程仓库'
    }
    $intro = @(
        $title
        "目标文件夹 $directory"
        '1、使用 gh 当前登录的 GitHub 账号创建公开空仓。仓库名默认用所选文件夹名，也可另填。回车即创建公开仓库。'
        '2、只创建远程仓库，不改动所选文件夹。创建成功后回车打开网页。Ctrl+C 停止。'
        ('操作日志保存在 ' + (Join-Path (Get-JobsInstallRoot) 'logs'))
    )
    if (-not (Confirm-JobsScriptStart $intro)) { return }
    Invoke-JobsGitAction -Directory $directory -Intro $intro
}

Export-ModuleMember -Function Invoke-JobsFeature
