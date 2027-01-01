# Action.psm1 | JobsGitAddCommitPusher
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

function Get-JobsGitConfig {
    param([string]$Git, [string]$Directory, [string]$Key)
    $result = Invoke-JobsProcess -FilePath $Git -Arguments @('config', '--get-all', $Key) -WorkingDirectory $Directory
    if ($result.ExitCode -eq 1 -and -not $result.StdOut -and -not $result.StdErr) { return @() }
    if ($result.ExitCode -ne 0) { throw "Git 配置读取失败：$Key" }
    return @($result.StdOut.TrimEnd("`r", "`n") -split '\r?\n')
}

function Get-JobsGitPushPlan {
    param([string]$Git, [string]$Directory)
    $headRef = (Invoke-JobsCheckedProcess $Git @('symbolic-ref','--quiet','HEAD') $Directory -Quiet).StdOut.Trim()
    if ($headRef -cnotmatch '^refs/heads/.+') { throw '当前为游离 HEAD，禁止提交和推送。' }
    $branch = $headRef.Substring(11)
    $remotes = @(Get-JobsGitConfig $Git $Directory "branch.$branch.remote")
    $merges = @(Get-JobsGitConfig $Git $Directory "branch.$branch.merge")
    $fallback = -not $remotes.Count -and -not $merges.Count
    if ($fallback) {
        $remotes = @('origin')
        $merges = @('refs/heads/' + $branch)
    }
    if ($remotes.Count -ne 1 -or $merges.Count -ne 1 -or $remotes[0] -eq '.' -or $merges[0] -notmatch '^refs/heads/.+') {
        throw '当前分支必须已有唯一的远端 upstream 分支。'
    }
    $remote = $remotes[0]
    $remoteRef = $merges[0]
    if ($remote -match '^-|[\x00-\x20\x7f]') { throw '无效的远端名称。' }
    [void](Invoke-JobsCheckedProcess $Git @('check-ref-format',$remoteRef) $Directory -Quiet)
    foreach ($key in @("branch.$branch.pushRemote", 'remote.pushDefault')) {
        $values = @(Get-JobsGitConfig $Git $Directory $key)
        if ($values.Count -gt 1 -or ($values.Count -eq 1 -and $values[0] -ne $remote)) { throw "推送配置与 upstream 不一致：$key" }
    }
    $mirror = @(Get-JobsGitConfig $Git $Directory "remote.$remote.mirror")
    if (@($mirror | Where-Object { $_ -ne 'false' }).Count -gt 0) { throw '拒绝 mirror 推送配置。' }
    if (@(Get-JobsGitConfig $Git $Directory "remote.$remote.push").Count -gt 0) { throw '存在自定义 remote.push 映射，请先消除推送歧义。' }
    if (@(Get-JobsGitConfig $Git $Directory 'push.pushOption').Count -gt 0) { throw '存在额外 pushOption，请先确认并清理该推送歧义。' }
    $available = (Invoke-JobsCheckedProcess $Git @('remote') $Directory).StdOut -split '\r?\n'
    if ($available -cnotcontains $remote) { throw "未找到远端 $remote。请先通过打开或复制 Git 远程地址配置 origin。" }
    $urls = (Invoke-JobsCheckedProcess $Git @('remote', 'get-url', '--push', '--all', '--', $remote) $Directory -Quiet).StdOut.TrimEnd("`r", "`n") -split '\r?\n'
    if ($urls.Count -ne 1 -or -not $urls[0]) { throw '推送必须只有一个已配置地址。' }
    return @{ Branch = $branch; Remote = $remote; Ref = $remoteRef; Url = $urls[0]; SetUpstream=$fallback }
}

function Assert-JobsGitPushPlan {
    param([string]$Git,[string]$Directory,$Plan)
    $fresh = Get-JobsGitPushPlan $Git $Directory
    foreach ($key in @('Branch','Remote','Ref','Url','SetUpstream')) {
        if ($Plan[$key] -cne $fresh[$key]) { throw '推送目标已变化，请重新检查。' }
    }
}

function Write-JobsPushProgress {
    param($State, [string]$Text)
    if ($State.Last -ceq $Text) { return }
    if ($State.Interactive) {
        [Console]::Write([char]13 + $Text.PadRight($State.Last.Length))
    } else {
        Write-Host $Text
    }
    $State.Last = $Text
}

function Update-JobsPushProgress {
    param($State, [string]$Chunk)
    # Git 在一次传输中混用 CR 和 LF。保留分段读到的半行，避免等待整行换行。
    $parts = ($State.Pending + $Chunk) -split '[\r\n]'
    $State.Pending = $parts[-1]
    for ($index = 0; $index -lt $parts.Count - 1; $index++) {
        $line = $parts[$index].Trim()
        if (-not $line) { continue }
        # 多个 pushurl 会分别发送对象包，不能把前一个地址的速率当成下一个地址的采样。
        if ($line -match '^(Enumerating|Counting|Compressing) objects:') {
            $State.Size = '等待采样'
            $State.Speed = '等待采样'
        }
        if ($line -match '^Uploading LFS objects:\s*(\d+)%\s+\((\d+)/(\d+)\)(?:,\s*([\d.]+\s*[a-z]+)(?:\s*\|\s*([\d.]+\s*[a-z]+/s))?)?') {
            $stage = if ([int]$Matches[1] -lt 100) { $Matches[1] + '%' } else { '等待 Git 推送' }
            $bytes = if ($Matches[4]) { $Matches[4] } else { '等待采样' }
            $rate = if ($Matches[5]) { $Matches[5] } else { '等待采样' }
            Write-JobsPushProgress $State "已检查文件 $($State.Files) | LFS 对象 $($Matches[2])/$($Matches[3]) $stage | 累计 $bytes | LFS 上传速率 $rate"
        } elseif ($line -match '^Writing objects:\s*(\d+)%\s+\((\d+)/(\d+)\)(?:,\s*([\d.]+ [\w]+)(?:\s*\|\s*([\d.]+ [\w]+/s))?)?') {
            $percent = [int]$Matches[1]
            $State.Objects = $Matches[2] + '/' + $Matches[3]
            if ($Matches[4]) { $State.Size = $Matches[4] }
            if ($Matches[5]) { $State.Speed = $Matches[5] }
            $stage = if ($percent -lt 100) { "$percent%" } else { '等待远端确认' }
            Write-JobsPushProgress $State "已检查文件 $($State.Files) | 写入对象 $($State.Objects) $stage | 累计 $($State.Size) | Git 写入速率 $($State.Speed)"
        } elseif ($line -match '^(Counting|Compressing) objects:\s*\d+%\s+\((\d+)/(\d+)\)') {
            $stage = if ($Matches[1] -eq 'Counting') { '统计对象' } else { '压缩对象' }
            Write-JobsPushProgress $State "已检查文件 $($State.Files) | $stage $($Matches[2])/$($Matches[3]) | Git 写入速率 等待采样"
        } elseif ($line -notmatch '^(?:Enumerating objects:|Total \d+|remote:\s*Resolving deltas:)') {
            if ($State.Diagnostics.Count -ge 20) { $State.Diagnostics.RemoveAt(0) }
            $State.Diagnostics.Add($line)
        }
    }
}

# Git 和 LFS 可使用不同输出流，各自保留半行，并行排空以免管道阻塞。
function Read-JobsPushStreams {
    param($Process, $State)
    $streams = foreach ($reader in @($Process.StandardError, $Process.StandardOutput)) {
        $buffer = New-Object char[] 4096
        @{ Reader = $reader; Buffer = $buffer; Pending = ''; Task = $reader.ReadAsync($buffer, 0, $buffer.Length) }
    }
    $idle = [Diagnostics.Stopwatch]::StartNew()
    $stage = $State.Last
    while ($true) {
        $tasks = [Threading.Tasks.Task[]]@(foreach ($stream in $streams) { if ($stream.Task) { $stream.Task } })
        if (-not $tasks.Length) { break }
        if ([Threading.Tasks.Task]::WaitAny($tasks, 250) -lt 0) {
            $seconds = [int][Math]::Floor($idle.Elapsed.TotalSeconds)
            if ($seconds -ge 180) { throw [TimeoutException]::new('Git 已 180 秒未返回进度，请先核查远端分支。') }
            if ($seconds -gt 0 -and $State.Interactive) {
                $label = $stage -replace ' \| (?:Git 写入速率|LFS 上传速率) .*$', ''
                Write-JobsPushProgress $State "$label | 等待更新 $seconds 秒"
            }
            continue
        }
        foreach ($stream in $streams) {
            if (-not $stream.Task -or -not $stream.Task.IsCompleted) { continue }
            $length = $stream.Task.GetAwaiter().GetResult()
            $State.Pending = $stream.Pending
            if ($length -eq 0) {
                Update-JobsPushProgress $State ([string][char]10)
                $stream.Task = $null
            } else {
                Update-JobsPushProgress $State ([string]::new($stream.Buffer, 0, $length))
                $stream.Pending = $State.Pending
                $stream.Task = $stream.Reader.ReadAsync($stream.Buffer, 0, $stream.Buffer.Length)
            }
            $stage = $State.Last -replace ' \| 等待更新 \d+ 秒$', ''
            $idle.Restart()
        }
    }
}

# 只接受失败提示出现后的空回车，不能把传输期间的连按当成重试请求。
function Request-JobsGitRetry {
    param([string]$Action, [string]$Failure)
    Write-JobsActionLine $Failure Red
    if (-not [Console]::IsInputRedirected) { Clear-JobsGitPendingKeys }
    Write-JobsActionLine "直接回车重试$Action，输入任意字符再回车或按 Ctrl+C 停止。" Red -Prompt
    $answer = if ([Console]::IsInputRedirected) { [Console]::ReadLine() } else { Read-Host }
    if ($null -eq $answer -or $answer.Length) {
        throw [OperationCanceledException]::new("已停止重试$Action，保留已完成的操作。")
    }
    Write-JobsLog "用户确认重试$Action。"
}

function Invoke-JobsLivePush {
    param([string]$Git, [string]$Directory, [string]$Ref, [string]$Commit, $Plan, [scriptblock]$Validate)
    while ($true) {
        # 每次从原计划重新核对仓库与分支，不重复创建仓库、提交或选择目标。
        & $Validate
        $failure = Invoke-JobsPushAttempt $Git $Directory $Ref $Commit $Plan
        if (-not $failure) { return }
        Request-JobsGitRetry '推送' $failure
    }
}

# 仅 git push 的非零退出和传输超时可以重试。校验失败直接停止。
function Invoke-JobsPushAttempt {
    param([string]$Git, [string]$Directory, [string]$Ref, [string]$Commit, $Plan)
    # 文件数是本次提交的完整目录树清单，Git 传输对象数由 push 单独报告。
    $base = @('--git-dir=.git','--work-tree=.')
    $tree = Invoke-JobsProcess $Git ($base + @('ls-tree','-r','-z','--full-tree',$Commit)) $Directory 180
    if ($tree.ExitCode -ne 0) { throw ('无法检查提交文件。' + (Get-JobsGitDiagnostic $tree.StdErr)) }
    # 子模块 gitlink 指向另一份提交，不是当前提交的文件。
    $entries = @($tree.StdOut.Split([char]0, [StringSplitOptions]::RemoveEmptyEntries) -cmatch '^[0-7]{6} blob ')
    $state = @{
        Files = "0/$($entries.Length)"; Last = ''; Pending = ''; Objects = ''; Size = '等待采样'; Speed = '等待采样'
        Diagnostics = New-Object 'Collections.Generic.List[string]'
        Interactive = ($Host.Name -eq 'ConsoleHost' -and -not [Console]::IsOutputRedirected -and -not [Console]::IsInputRedirected)
    }
    Write-Host '正在核对所选提交中的全部文件路径。Git 传输按对象计数。'
    Write-JobsPushProgress $state "已检查文件 $($state.Files)"
    $timer = [Diagnostics.Stopwatch]::StartNew()
    for ($index = 0; $index -lt $entries.Length; $index++) {
        if ($entries[$index] -match '(?:\t|/)\.\.(?:/|$)') { throw '提交包含异常相对路径，已停止。' }
        if ($timer.ElapsedMilliseconds -ge 120) {
            Write-JobsPushProgress $state "已检查文件 $($index + 1)/$($entries.Length)"
            $timer.Restart()
        }
    }
    $state.Files = "$($entries.Length)/$($entries.Length)"
    $target = Invoke-JobsProcess $Git ($base + @('remote','get-url','--push','--all','--',$Plan.Remote)) $Directory
    $head = Invoke-JobsProcess $Git ($base + @('show-ref','--verify','--hash',('refs/heads/' + $Plan.Branch))) $Directory
    if ($target.ExitCode -ne 0 -or $head.ExitCode -ne 0 -or $head.StdOut.TrimEnd() -cne $Commit -or
        -not $target.StdOut.TrimEnd([char]13,[char]10).Equals($Plan.Url)) { throw '待推送的地址或提交已变化，未推送。' }

    $arguments = $base + @('push','--progress','--no-follow-tags','--recurse-submodules=no')
    # 首次关联必须提供本地分支名。已有关联使用确认过的提交号，支持上下游不同名。
    $source = $Commit
    if ($Plan.SetUpstream) {
        $source = 'refs/heads/' + $Plan.Branch
        $arguments += '-u'
    }
    $arguments += @('--',$Plan.Remote,($source + ':' + $Ref))
    $start = New-Object Diagnostics.ProcessStartInfo
    $start.FileName = $Git
    $start.WorkingDirectory = $Directory
    $start.Arguments = @($arguments | ForEach-Object { Quote-JobsArgument $_ }) -join ' '
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardError = $true
    $start.RedirectStandardOutput = $true
    $start.StandardErrorEncoding = [Text.Encoding]::UTF8
    $start.StandardOutputEncoding = [Text.Encoding]::UTF8
    $start.EnvironmentVariables['LC_ALL'] = 'C'
    $process = New-Object Diagnostics.Process
    $process.StartInfo = $start
    $started = $false
    Write-JobsPushProgress $state "已检查文件 $($state.Files) | 正在连接 $($Plan.Remote) | Git 写入速率 等待采样"
    try {
        $started = $process.Start()
        if (-not $started) { throw '无法启动 Git 推送。' }
        Read-JobsPushStreams $process $state
        if (-not $process.WaitForExit(10000)) { throw [TimeoutException]::new('Git 退出超时，请先核查远端分支。') }
        $exitCode = $process.ExitCode
    } catch [TimeoutException] {
        $message = '推送失败。' + $_.Exception.Message
        Write-JobsLog $message
        return $message
    } finally {
        if ($state.Interactive) { [Console]::WriteLine() }
        try {
            if ($started -and -not $process.HasExited) {
                if ($process.GetType().GetMethod('Kill', [type[]]@([bool]))) { $process.Kill($true) }
                else {
                    & (Join-Path ([Environment]::SystemDirectory) 'taskkill.exe') /PID $process.Id /T /F | Out-Null
                    if (-not $process.HasExited) { $process.Kill() }
                }
            }
        } finally { $process.Dispose() }
    }
    if ($exitCode -in @(130, -1073741510)) { throw [OperationCanceledException]::new('已取消推送。') }
    if ($exitCode -ne 0) {
        $details = Get-JobsGitDiagnostic ($state.Diagnostics -join [Environment]::NewLine)
        return "推送失败，Git 退出码 $exitCode。请核对网络、权限和远端分支。$([Environment]::NewLine)$details"
    }
    Write-JobsActionLine "推送完成 100% | 已检查文件 $($state.Files)"
    Write-JobsLog "推送完成，已检查文件 $($state.Files)。"
    $script:JobsPushCompleted = $true
}

# 仅从已经核对的实际推送地址生成网页。移除凭据、查询串和片段，SSH 不沿用传输端口。
function Get-JobsPushPage {
    param([string]$Address)
    if ($Address -match '[\s\p{Cc}\p{Cf}\\]' -or $Address -match '^[a-z]:') { return }
    $url = $Address -replace '[?#].*$', ''
    if ($url -match '^(?:[\w.-]+@|(?=[\w-]+\.))(?<server>\[[\da-f:]+\]|[\w.-]+):/?(?<repo>[^/].*)$') {
        $url = 'ssh://' + $Matches.server + '/' + $Matches.repo
    }
    if ($url -notmatch '^(?:https?|ssh|git)://(?:[^/@]+@)?(?<server>\[[\da-f:]+\]|[\p{L}\d](?:[\p{L}\d.-]*[\p{L}\d])?)(?::\d{1,5})?/(?<repo>[^/].*)$') { return }
    if ($Matches.server.Contains('..') -or $Matches.repo -match '//|(?:^|/)(?:\.|%2e){1,2}(?:/|$)|%(?![a-f0-9]{2})') { return }
    $uri = $null
    if (-not [Uri]::TryCreate($url, [UriKind]::Absolute, [ref]$uri) -or $uri.Port -eq 0) { return }
    $path = $uri.AbsolutePath.TrimEnd('/') -replace '\.git$', ''
    if ($path.Length -lt 2 -or $path -match '/\.{0,2}$') { return }
    if ($uri.Scheme -in @('ssh','git')) { return 'https://' + $uri.Host + $path }
    return $uri.Scheme + '://' + $uri.Authority + $path
}

function Confirm-JobsOpenRemote {
    param([string]$Address)
    if ($Address -match '[\r\n]') {
        Write-Host '存在多个推送地址，已跳过打开网页。'
        return
    }
    $page = Get-JobsPushPage $Address
    if (-not $page) {
        Write-Host '推送地址没有可安全打开的仓库网页。'
        return
    }
    Write-JobsActionLine $page Url
    # 推送可能持续很久，忽略这期间积压的回车。
    if (-not [Console]::IsInputRedirected) { Clear-JobsGitPendingKeys }
    Write-JobsActionLine '是否打开远端？直接回车打开，输入任意字符再回车跳过。' Red -Prompt
    $answer = [Console]::ReadLine()
    if ($null -eq $answer -or $answer.Length) { return }
    try { Start-Process -FilePath $page -ErrorAction Stop }
    catch { Write-JobsActionLine '推送成功，浏览器启动失败，请手动打开上述网址。' Red }
}
function Invoke-JobsGitAction {
    param([string]$Directory)
    Invoke-JobsWindowsGitHealth
    $git = Find-JobsExecutable -Name 'git.exe' -Candidates @('git')
    if (-not $git) { throw 'Git 体检后无法定位 git.exe，已停止。' }
    $Directory = Get-JobsGitRoot $git $Directory
    $title = $env:JOBS_CONTEXT_MENU_TITLE
    if (-not $title -or $title -match '[\p{Cc}\p{Zl}\p{Zp}]') { $title = '🚀 add+commit+push' }
    $snapshot = Get-JobsGitSnapshot $git $Directory
    $plan = Get-JobsGitPushPlan $git $Directory
    $intro = @(
        $title
        "工作树根目录 $Directory"
        '将暂存整个工作树的新增、修改和删除，包括未忽略的隐藏项。遵守 Git 忽略规则。'
        '将询问提交说明。直接回车提交空说明，暂存区没有变化时也允许空提交。'
        ("推送 $($plan.Branch) → $($plan.Remote)/$($plan.Ref.Substring(11))  " + (Protect-JobsGitText $plan.Url))
        '提交后另行确认推送。无上游时关联 origin 同名分支。失败后回车只重试推送。'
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
    Assert-JobsGitPushPlan $git $Directory $plan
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
    Write-JobsActionLine ("$($plan.Branch) → $($plan.Remote)/$($plan.Ref.Substring(11))  " + (Protect-JobsGitText $plan.Url))
    if (-not [Console]::IsInputRedirected) { Clear-JobsGitPendingKeys }
    $answer = Read-JobsGitLine '是否推送？直接回车推送，输入其他内容再回车保留本地提交：'
    if ($answer.Length) { Write-JobsActionLine '已跳过推送。'; return }
    Invoke-JobsLivePush $git $Directory $plan.Ref $commit $plan {
        Assert-JobsGitSnapshot $git $Directory $committed
        Assert-JobsGitPushPlan $git $Directory $plan
    }
    Write-JobsActionLine "已推送 $commit。"
    Confirm-JobsOpenRemote $plan.Url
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
