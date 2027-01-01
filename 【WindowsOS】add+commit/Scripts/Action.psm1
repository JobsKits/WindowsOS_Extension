# Action.psm1 | JobsGitAddCommitter
# Created by Jobs on 2026年12月22日，星期二.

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

function Assert-JobsOrdinaryDirectory {
    param([string]$Path)
    if (-not [IO.Path]::IsPathRooted($Path) -or -not [IO.Directory]::Exists($Path)) {
        throw "目标必须是已存在的绝对目录：$Path"
    }
    $directory = New-Object IO.DirectoryInfo ([IO.Path]::GetFullPath($Path))
    $current = $directory
    while ($null -ne $current) {
        if (($current.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw "不处理符号链接、目录联接或其它重解析目录：$($current.FullName)"
        }
        $current = $current.Parent
    }
    return $directory.FullName
}

function Protect-JobsGitText {
    param([string]$Text)
    $safe = $Text -replace '\x1b\[[0-?]*[ -/]*[@-~]', '' -replace '[\p{Cc}\p{Zl}\p{Zp}]',' '
    $safe = $safe -replace '([a-z][a-z0-9+.-]*://)[^\s/]*@','$1***@' -replace '(^|\s)[^/:\s]+@(?=[^/\s]+:)','$1***@'
    $safe = $safe -replace '([a-z][a-z0-9+.-]*://[^\s?#]+)[?#]\S*','$1?[已省略]'
    $safe = $safe -replace '((?:proxy-)?authorization|cookie|password|(?:access[_-]?)?token|secret)\s*[:=].*','$1=[已省略]'
    $safe = $safe -replace '(?:gh[pousr]_|github_pat_|glpat-)[a-z0-9_-]+','[已省略]'
    return $safe.Trim()
}

function Get-JobsGitDiagnostic {
    param([string]$Text)
    $lines = @($Text -split '[\r\n]+' | Where-Object { $_.Trim() } | Select-Object -Last 8)
    $safe = @($lines | ForEach-Object { Protect-JobsGitText $_ }) -join [Environment]::NewLine
    if ($Text -match 'Empty reply from server') {
        $safe = 'Empty reply from server：远端或中间链路在返回结果前断开。请先核查远端分支，再决定是否重试。' + [Environment]::NewLine + $safe
    }
    if (-not $safe) { $safe = '未收到 Git 诊断，请检查地址、网络和权限。' }
    Write-JobsLog $safe
    return $safe
}

function Invoke-JobsCheckedProcess {
    param([string]$Executable,[string[]]$Arguments,[string]$Directory,[int]$TimeoutSeconds=30,[switch]$Quiet)
    $result = Invoke-JobsProcess $Executable $Arguments $Directory $TimeoutSeconds
    if ($result.ExitCode -ne 0) { throw ('Git 执行失败。' + (Get-JobsGitDiagnostic $result.StdErr)) }
    return $result
}

function Get-JobsGitRoot {
    param([string]$Git,[string]$Directory)
    $root = (Invoke-JobsCheckedProcess $Git @('rev-parse','--show-toplevel') $Directory).StdOut.TrimEnd([char]13,[char]10)
    if (-not $root) { throw '选择的文件夹不在 Git 工作树中。' }
    return Assert-JobsOrdinaryDirectory $root
}

function Get-JobsGitSnapshot {
    param([string]$Git,[string]$Directory)
    $root = Get-JobsGitRoot $Git $Directory
    if ($root -cne $Directory) { throw '工作树根已变化，请重新选择。' }
    $metadata = (Invoke-JobsCheckedProcess $Git @('rev-parse','--absolute-git-dir') $Directory).StdOut.TrimEnd([char]13,[char]10)
    foreach ($state in @('MERGE_HEAD','CHERRY_PICK_HEAD','REVERT_HEAD','rebase-merge','rebase-apply','sequencer')) {
        if (Test-Path -LiteralPath (Join-Path $metadata $state)) { throw '请先处理正在进行的合并、变基或拣选。' }
    }
    if ((Invoke-JobsCheckedProcess $Git @('ls-files','--unmerged','-z') $Directory).StdOut.Length) {
        throw '暂存区存在冲突，请先手动处理。'
    }
    $branch = (Invoke-JobsCheckedProcess $Git @('symbolic-ref','--quiet','HEAD') $Directory).StdOut.Trim()
    $id = Invoke-JobsProcess $Git @('rev-parse','--verify','--quiet','HEAD') $Directory
    if ($id.ExitCode -notin 0,1) { throw '无法读取 HEAD。' }
    # 首屏及取消前只读索引，不因预检新增 Git 对象或写缓存树。
    $index = (Invoke-JobsCheckedProcess $Git @('ls-files','--stage','-z') $Directory).StdOut
    return [pscustomobject]@{ Metadata=$metadata; Branch=$branch; Head=$id.StdOut.Trim(); Index=$index }
}

function Assert-JobsGitSnapshot {
    param([string]$Git,[string]$Directory,$Expected)
    $now = Get-JobsGitSnapshot $Git $Directory
    foreach ($key in @('Metadata','Branch','Head','Index')) {
        if ($now.$key -cne $Expected.$key) { throw '工作树、分支、HEAD 或暂存区发生变化，已停止。' }
    }
}

function Invoke-JobsGitAction {
    param([string]$Directory)
    Invoke-JobsWindowsGitHealth
    $git = Find-JobsExecutable -Name 'git.exe' -Candidates @('git')
    if (-not $git) { throw 'Git 体检后无法定位 git.exe，已停止。' }
    $Directory = Get-JobsGitRoot $git $Directory
    $title = $env:JOBS_CONTEXT_MENU_TITLE
    if (-not $title -or $title -match '[\p{Cc}\p{Zl}\p{Zp}]') { $title = '📝 add+commit' }
    $snapshot = Get-JobsGitSnapshot $git $Directory
    $intro = @(
        $title
        "工作树根目录 $Directory"
        '将暂存整个工作树的新增、修改和删除，包括未忽略的隐藏项。遵守 Git 忽略规则。'
        '将询问提交说明。直接回车提交空说明，暂存区没有变化时也允许空提交。'
        ('日志 ' + (Join-Path (Get-JobsInstallRoot) 'logs'))
    )
    if (-not (Confirm-JobsScriptStart $intro)) { return }
    Assert-JobsGitSnapshot $git $Directory $snapshot
    [void](Invoke-JobsCheckedProcess $git @('add','-A','--','.') $Directory 300)
    Write-JobsActionLine '已执行 git add -A -- .。'
    Write-JobsLog '已暂存工作树变更。'
    $afterAdd = Get-JobsGitSnapshot $git $Directory
    if ($afterAdd.Metadata -cne $snapshot.Metadata -or $afterAdd.Head -cne $snapshot.Head -or $afterAdd.Branch -cne $snapshot.Branch) {
        throw '暂存期间工作树、分支或 HEAD 发生变化，已停止。'
    }
    $snapshot = $afterAdd
    $stat = (Invoke-JobsCheckedProcess $git @('diff','--cached','--shortstat') $Directory).StdOut.Trim()
    if ($stat) { Write-JobsActionLine $stat } else { Write-JobsActionLine '暂存区没有变更，本次将创建空提交。' }
    if (-not [Console]::IsInputRedirected) { Clear-JobsGitPendingKeys }
    $message = Read-JobsGitLine '提交说明（直接回车使用空说明，Ctrl+C 停止）：'
    Assert-JobsGitSnapshot $git $Directory $snapshot
    $expectedTree = (Invoke-JobsCheckedProcess $git @('write-tree') $Directory).StdOut.Trim()
    [void](Invoke-JobsCheckedProcess $git @('commit','--allow-empty','--allow-empty-message','-m',$message) $Directory 180)
    $committed = Get-JobsGitSnapshot $git $Directory
    $commit = $committed.Head
    $tree = (Invoke-JobsCheckedProcess $git @('rev-parse','HEAD^{tree}') $Directory).StdOut.Trim()
    if (-not $commit -or $commit -ceq $snapshot.Head -or $tree -cne $expectedTree -or
        $committed.Metadata -cne $snapshot.Metadata -or $committed.Branch -cne $snapshot.Branch) {
        throw '提交后的仓库状态与确认前不符，保留本地结果并停止。'
    }
    Write-JobsActionLine "已提交 $commit。"
    Write-JobsLog "已提交 $commit。"
}

function Invoke-JobsFeature {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Target)
    $script:JobsPushCompleted = $false
    $directory = Resolve-JobsTarget -Target $Target
    # 本次调用结束即恢复，不改变启动终端或其它仓库的配置。
    $saved = @{}
    try {
        foreach ($name in @('GIT_DIR','GIT_WORK_TREE','GIT_COMMON_DIR','GIT_INDEX_FILE','GIT_OBJECT_DIRECTORY',
                'GIT_ALTERNATE_OBJECT_DIRECTORIES','GIT_NAMESPACE','GIT_PREFIX','GIT_SHALLOW_FILE','GIT_LITERAL_PATHSPECS','GIT_GLOB_PATHSPECS',
                'GIT_NOGLOB_PATHSPECS','GIT_ICASE_PATHSPECS','GIT_CONFIG','GIT_CONFIG_COUNT','GIT_CONFIG_PARAMETERS')) {
            if (Test-Path -LiteralPath ('Env:' + $name)) {
                $saved[$name] = [Environment]::GetEnvironmentVariable($name)
                Remove-Item -LiteralPath ('Env:' + $name)
            }
        }
        Invoke-JobsGitAction -Directory $directory
    } finally {
        foreach ($name in $saved.Keys) {
            [Environment]::SetEnvironmentVariable($name, $saved[$name], 'Process')
        }
    }
}

Export-ModuleMember -Function Invoke-JobsFeature
