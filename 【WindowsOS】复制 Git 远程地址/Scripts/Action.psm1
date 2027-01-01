# Action.psm1
# JobsGitRemoteCopier
# Created by Jobs on 2026年10月18日，星期日.

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'Common.psm1') -DisableNameChecking
Import-Module (Join-Path $PSScriptRoot 'GitHealth.psm1') -DisableNameChecking -ErrorAction Stop

function Start-JobsGitRemoteSelector {
    param([string]$Directory)
    $entry = Join-Path $PSScriptRoot 'Invoke.ps1'
    if ([IO.Directory]::Exists($entry)) { $entry = Join-Path $entry 'Invoke.ps1' }
    $shell = Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::System)) 'WindowsPowerShell/v1.0/powershell.exe'
    if (-not (Test-Path -LiteralPath $shell -PathType Leaf)) { throw '未找到系统 Windows PowerShell，无法显示远端选择器。' }
    $arguments = @('-NoLogo', '-NoProfile', '-STA', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Normal', '-File',
        (Quote-JobsArgument -Value $entry), '-Target', (Quote-JobsArgument -Value $Directory), '-SelectRemote')
    Start-Process -FilePath $shell -ArgumentList ($arguments -join ' ') -WorkingDirectory $Directory -WindowStyle Normal
}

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

function Test-JobsGitHubName {
    param([string]$Name)
    return $Name -cmatch '\A[A-Za-z0-9_.-]{1,100}\z' -and $Name -notin @('.','..') -and $Name -notmatch '\.git$'
}


# 打开和复制只允许补齐未绑定的工作树，不能因用户等待期间的仓库变化覆盖现有配置。
function Get-JobsRemoteRoot {
    param([string]$Git,[string]$Directory)
    $result = Invoke-JobsProcess $Git @('rev-parse','--show-toplevel') $Directory
    if ($result.ExitCode -ne 0 -or -not $result.StdOut.Trim()) { throw '无法确定当前 Git 工作树根目录。' }
    return [IO.Path]::GetFullPath($result.StdOut.TrimEnd([char[]]"`r`n"))
}

function Assert-JobsUnboundRemote {
    param([string]$Git,[string]$Directory,[string]$Metadata)
    if ((Get-JobsRemoteRoot $Git $Directory) -cne $Directory) { throw '工作树已变化，停止配置。' }
    $check = Invoke-JobsProcess $Git @('rev-parse','--absolute-git-dir') $Directory
    if ($check.ExitCode -ne 0 -or $check.StdOut -cne $Metadata) { throw '仓库路径已变化，停止配置。' }
    $remotes = Invoke-JobsProcess $Git @('remote') $Directory
    if ($remotes.ExitCode -ne 0 -or $remotes.StdOut.Trim()) { throw '远端配置已变化，请重新使用右键菜单。' }
}

function Test-JobsRemoteInput {
    param([string]$Value)
    if ($Value -match '[\s\x00-\x1f\x7f\\?#]' -or $Value -match '(^|/)\.{1,2}(/|$)') { return $false }
    if ($Value -cmatch '^(?:https|ssh)://') {
        $uri = $null
        if (-not [uri]::TryCreate($Value,[UriKind]::Absolute,[ref]$uri) -or -not $uri.Host -or
            -not $uri.AbsolutePath.Trim('/') -or $uri.AbsolutePath.Trim('/') -eq '.git') { return $false }
        if ($uri.Scheme -eq 'https') { return $Value -notmatch '^https://[^/]*@' }
        return -not $uri.UserInfo -or $uri.UserInfo -cmatch '^[a-zA-Z0-9._-]+$'
    }
    return $Value -cmatch '^[a-zA-Z0-9._-]+@[A-Za-z0-9][A-Za-z0-9.-]*:(?!:|/*\.git$)/*[^/:].*$'
}

function New-JobsGitHubRepository {
    param([string]$Git,[string]$Directory,[string]$Metadata)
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
        $name = Read-JobsGitLine -Prompt $prompt
        if ($null -eq $name) { return }
        if ($name.Length -eq 0) { $name = $defaultName }
        if (-not (Test-JobsGitHubName $name)) {
            Write-JobsActionLine '仓库名无效，请重新输入。不能使用空格或斜杠、单独输入 . 或 ..、以 .git 结尾。' Red
            continue
        }
        Assert-JobsUnboundRemote $Git $Directory $Metadata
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

function Set-JobsMissingRemote {
    param([string]$Git,[string]$Directory)
    $root = Get-JobsRemoteRoot $Git $Directory
    $identity = Invoke-JobsProcess $Git @('rev-parse','--absolute-git-dir') $root
    if ($identity.ExitCode -ne 0 -or -not $identity.StdOut.Trim()) { throw '无法确认当前仓库。' }
    $metadata = $identity.StdOut
    Assert-JobsUnboundRemote $Git $root $metadata
    Write-JobsActionLine "工作树 $root 暂无远端。仅写入 origin，不提交、不推送。Ctrl+C 取消。"
    while ($true) {
        $url = Read-JobsGitLine '粘贴 Git 远程地址（HTTPS、SSH），直接回车查看建仓选项：'
        if ($url.Length -eq 0) {
            if (-not [Console]::IsInputRedirected) { Clear-JobsGitPendingKeys }
            $consent = Read-JobsGitLine '是否创建 GitHub 公开空仓库并写入 origin？回车同意，输入其他内容取消：'
            if ($consent.Length) { return }
            if (-not [Console]::IsInputRedirected) { Clear-JobsGitPendingKeys }
            $receipt = New-JobsGitHubRepository $Git $root $metadata
            if ($null -eq $receipt) { return }
            $url = $receipt.clone_url
        }
        if (Test-JobsRemoteInput $url) { break }
        Write-JobsActionLine '请输入不带密码、访问令牌或查询参数的 HTTPS 或 SSH 仓库地址。' Red
    }
    Assert-JobsUnboundRemote $Git $root $metadata
    $added = Invoke-JobsProcess $Git @('remote','add','origin',$url) $root
    if ($added.ExitCode -ne 0) { throw '未能添加 origin，请检查本仓库的配置或权限。' }
    $stored = Invoke-JobsProcess $Git @('config','--local','--null','--get-all','remote.origin.url') $root
    if ($stored.ExitCode -ne 0 -or $stored.StdOut -cne ($url + [char]0)) {
        throw '写入后核对 origin 失败，请检查当前仓库的远端配置。'
    }
    Write-JobsActionLine '已写入并核对 origin。'
    return $url
}

function Get-JobsGitRemote {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Directory, [switch]$Interactive)

    $targetDirectory = Get-JobsDirectory -Target $Directory
    Invoke-JobsWindowsGitHealth
    $git = Find-JobsExecutable -Name 'git.exe' -Candidates @('git')
    if (-not $git) {
        throw 'Git 体检后无法定位 git.exe，已停止。'
    }
    $inside = Invoke-JobsProcess -FilePath $git -Arguments @('-C', $targetDirectory, 'rev-parse', '--is-inside-work-tree')
    if ($inside.ExitCode -ne 0 -or $inside.StdOut.Trim() -ne 'true') {
        throw '目标不在 Git 工作树内。'
    }
    $remoteResult = Invoke-JobsProcess -FilePath $git -Arguments @('-C', $targetDirectory, 'remote')
    if ($remoteResult.ExitCode -ne 0) {
        throw '无法读取 Git 远端列表。'
    }
    $remotes = @($remoteResult.StdOut -split '\r?\n' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    if ($remotes.Count -eq 0) {
        if (-not $Interactive) {
            Start-JobsGitRemoteSelector -Directory $targetDirectory
            return
        }
        return Set-JobsMissingRemote $git $targetDirectory
    }

    $selectedRemote = $null
    $branch = Invoke-JobsProcess -FilePath $git -Arguments @('-C', $targetDirectory, 'symbolic-ref', '--quiet', '--short', 'HEAD')
    if ($branch.ExitCode -eq 0) {
        $branchName = $branch.StdOut.TrimEnd([char[]]@([char]13, [char]10))
        $tracking = Invoke-JobsProcess -FilePath $git -Arguments @('-C', $targetDirectory, 'config', '--get', ('branch.' + $branchName + '.remote'))
        if ($tracking.ExitCode -eq 0) {
            $trackingRemote = $tracking.StdOut.TrimEnd([char[]]@([char]13, [char]10))
            if ($remotes -ccontains $trackingRemote) {
                $selectedRemote = $trackingRemote
            }
        }
    }
    if (-not $selectedRemote -and $remotes -ccontains 'origin') {
        $selectedRemote = 'origin'
    }
    if (-not $selectedRemote -and $remotes.Count -eq 1) {
        $selectedRemote = $remotes[0]
    }
    if (-not $selectedRemote) {
        throw '存在多个 Git 远端，且当前分支和 origin 均未指定可用远端，请先配置。'
    }
    # remote get-url 会应用 insteadOf；复制功能必须读取配置中的原始地址。
    $remote = Invoke-JobsProcess -FilePath $git -Arguments @('-C', $targetDirectory, 'config', '--null', '--get-all', ('remote.' + $selectedRemote + '.url'))
    if ($remote.ExitCode -ne 0 -or [string]::IsNullOrWhiteSpace($remote.StdOut)) {
        throw '无法读取选定 Git 远端地址。'
    }
    $configuredUrls = $remote.StdOut.Split([char]0)
    if ([string]::IsNullOrWhiteSpace($configuredUrls[0])) {
        throw '选定 Git 远端尚未配置有效地址。'
    }
    return $configuredUrls[0]
}

function Invoke-JobsFeature {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Target, [switch]$Interactive)

    $saved = @{}
    try {
        foreach ($name in @('GIT_DIR','GIT_WORK_TREE','GIT_COMMON_DIR','GIT_INDEX_FILE','GIT_CONFIG','GIT_CONFIG_COUNT','GIT_CONFIG_PARAMETERS')) {
            if (Test-Path -LiteralPath ('Env:' + $name)) {
                $saved[$name] = [Environment]::GetEnvironmentVariable($name)
                Remove-Item -LiteralPath ('Env:' + $name)
            }
        }
        $directory = Get-JobsDirectory -Target $Target
        $remote = Get-JobsGitRemote -Directory $directory -Interactive:$Interactive
        if ($null -ne $remote) { Set-Clipboard -Value $remote }
    } finally {
        foreach ($name in $saved.Keys) { [Environment]::SetEnvironmentVariable($name,$saved[$name],'Process') }
    }
}

Export-ModuleMember -Function Invoke-JobsFeature
