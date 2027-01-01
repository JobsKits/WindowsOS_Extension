# Action.psm1
# JobsGitFilter
# Created by Jobs on 2026年12月21日，星期一.
# 只在所选目录预置或启用过滤器，不借用父仓。

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'Common.psm1') -DisableNameChecking
Import-Module (Join-Path $PSScriptRoot 'GitHealth.psm1') -DisableNameChecking -ErrorAction Stop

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

# 交互终端用宿主读入以立即响应 Ctrl+C，重定向保留空行与 EOF 的差别。
function Read-JobsFilterAnswer {
    if ([Console]::IsInputRedirected) { return [Console]::ReadLine() }
    return Read-Host
}

function Confirm-JobsScriptStart {
    param([string[]]$Lines)
    foreach ($line in $Lines) { Write-JobsActionLine $line }
    do {
        Write-JobsActionLine '按回车继续，Ctrl+C 取消。' Red -Prompt
        $answer = Read-JobsFilterAnswer
        if ($null -eq $answer) { return $false }
    } until ($answer.Length -eq 0)
    return $true
}

function Assert-JobsFilterTarget {
    param([string]$Directory)
    $item = Get-Item -LiteralPath $Directory -Force
    if (-not $item.PSIsContainer -or -not $item.Parent -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
        $item.FullName -match '(?:^|[\\/])\.git(?:[\\/]|$)') {
        throw '请选择普通文件夹或工作树根目录，不能选择 Git 元数据目录。'
    }
    return $item.CreationTimeUtc
}

function Invoke-JobsFilterTool {
    param([ValidateSet('probe','configure')][string]$Mode, [string]$Directory, [string]$Node, [string]$Git)
    $tool = Join-Path $PSScriptRoot 'MarkdownToc/PrepareMarkdownToc.mjs'
    $result = Invoke-JobsProcess $Node @($tool, $Mode, $Directory, $Git) $PSScriptRoot 1800
    if ($result.ExitCode -ne 0) {
        $detail = $result.StdErr.Trim() -replace '[\p{Cc}\p{Zl}\p{Zp}]', ' '
        throw ('配置 Git 过滤器失败。' + $detail)
    }
    return $result.StdOut
}

function Invoke-JobsFeature {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Target)
    $directory = Resolve-JobsTarget -Target $Target
    $created = Assert-JobsFilterTarget $directory
    $title = $env:JOBS_CONTEXT_MENU_TITLE
    if ([string]::IsNullOrWhiteSpace($title) -or $title -match '[\p{Cc}\p{Zl}\p{Zp}]') {
        $title = '🧰 配置 Git 过滤器'
    }
    $intro = @(
        $title
        "目标文件夹 $directory"
        '1、Markdown 目录。整文件 git add 时把独占行 [toc] 转为可折叠目录，检出或拉取实际写入文件时还原为 [toc]。'
        '2、前言行数。整文件暂存和检出时，按本地 [toc] 形态更新已有的「当前总行数」。'
        '   不计空行、以 # 开头的行和代码围栏行，代码正文计入。'
        '3、本层无 .git 时只预置工具和属性，已有仓库时仅配置并验证本仓过滤器。'
        '4、本次不会初始化仓库、暂存、提交或推送。Ctrl+C 停止，保留已完成的操作。'
        ('操作日志保存在 ' + (Join-Path (Get-JobsInstallRoot) 'logs'))
    )
    if (-not (Confirm-JobsScriptStart $intro)) { return }
    Invoke-JobsWindowsGitHealth
    $git = Find-JobsExecutable -Name 'git.exe' -Candidates @('git')
    $node = Find-JobsExecutable -Name 'node.exe' -Candidates @('node')
    if (-not $git) { throw 'Git 体检后无法定位 git.exe，已停止。' }
    if (-not $node) { throw '请安装 Node.js 后重试。' }
    if ((Assert-JobsFilterTarget $directory) -ne $created) { throw '目标目录已改变，请重新选择。' }

    $saved = @{}
    try {
        foreach ($name in @('GIT_DIR','GIT_WORK_TREE','GIT_COMMON_DIR','GIT_INDEX_FILE','GIT_OBJECT_DIRECTORY',
                'GIT_ALTERNATE_OBJECT_DIRECTORIES','GIT_NAMESPACE','GIT_PREFIX','GIT_SHALLOW_FILE','GIT_LITERAL_PATHSPECS',
                'GIT_NOGLOB_PATHSPECS','GIT_GLOB_PATHSPECS','GIT_ICASE_PATHSPECS')) {
            if (Test-Path -LiteralPath ('Env:' + $name)) {
                $saved[$name] = [Environment]::GetEnvironmentVariable($name)
                Remove-Item -LiteralPath ('Env:' + $name)
            }
        }
        $state = (Invoke-JobsFilterTool probe $directory $node $git) -creplace '\r?\n\z', ''
        if ($state -ceq 'existing') {
            Write-JobsActionLine '已有 Git 过滤器配置，输入大写 YES 覆盖本工具的配置，直接回车或其它输入取消。' Red -Prompt
            $answer = Read-JobsFilterAnswer
            if (-not [string]::Equals('YES', $answer, [StringComparison]::Ordinal)) {
                Write-JobsActionLine '已取消，原配置保持不变。'
                return
            }
        } elseif ($state -cne 'new') {
            throw '无法确认是否已有 Git 过滤器配置，已停止。'
        }
        if ((Assert-JobsFilterTarget $directory) -ne $created) { throw '目标目录已改变，请重新选择。' }
        $message = Invoke-JobsFilterTool configure $directory $node $git
        if ($message) { Write-JobsActionLine $message.TrimEnd() }
        Write-JobsLog 'Git 过滤器检查完成。'
    } finally {
        foreach ($name in $saved.Keys) {
            [Environment]::SetEnvironmentVariable($name, $saved[$name], 'Process')
        }
    }
}

Export-ModuleMember -Function Invoke-JobsFeature
