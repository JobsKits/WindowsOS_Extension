# Action.psm1
# JobsGitHubInitializer
# Created by Jobs on 2026年12月21日，星期一.
# 通过当前登录的 gh 创建 GitHub 公开空仓，不使用已有同名仓库。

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

function Assert-JobsInitMetadata {
    param($Repository)
    $metadata = Get-Item -LiteralPath (Join-Path $Repository.Directory '.git') -Force
    if (-not $metadata.PSIsContainer -or ($metadata.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
        $metadata.CreationTimeUtc -ne $Repository.Created) {
        throw '本地 .git 已改变，已停止。'
    }
}

function Invoke-JobsInitGit {
    param($Repository, [string[]]$Arguments, [switch]$Probe)
    # 固定元数据和工作树，避免中途删除 .git 后意外回退到父仓。
    if ($Arguments[0] -ne 'init') { Assert-JobsInitMetadata $Repository }
    $parameters = @('--git-dir=.git', '--work-tree=.') + $Arguments
    $timeout = if ($Arguments[0] -eq 'add') { 1800 } else { 180 }
    $result = Invoke-JobsProcess -FilePath $Repository.Git -Arguments $parameters -WorkingDirectory $Repository.Directory -TimeoutSeconds $timeout
    if ($Probe) { return $result }
    if ($result.ExitCode -ne 0) {
        $hint = switch ($Arguments[0]) {
            'commit' { '请检查 Git 姓名、邮箱、签名及提交钩子。' }
            'push' { '请检查远端权限、网络以及远端分支是否已有提交。' }
            default { '请检查当前文件夹及仓库状态。' }
        }
        throw "git $($Arguments[0]) 失败，退出码 $($result.ExitCode)。$hint 已保留本地进度。"
    }
    return $result.StdOut.TrimEnd()
}



# JOBS_GIT_PUSH_PROGRESS_BEGIN
# 三个推送菜单各自携带相同实现。诊断只展示脱敏副本。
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
    param([string]$Git, [string]$Directory, [string]$Ref, [string]$Commit, [string]$ExpectedPush, [scriptblock]$Validate)
    while ($true) {
        # 每次从原计划重新核对仓库与分支，不重复创建仓库、提交或选择目标。
        & $Validate
        $failure = Invoke-JobsPushAttempt $Git $Directory $Ref $Commit $ExpectedPush
        if (-not $failure) { return }
        Request-JobsGitRetry '推送' $failure
    }
}

# 仅 git push 的非零退出和传输超时可以重试。校验失败直接停止。
function Invoke-JobsPushAttempt {
    param([string]$Git, [string]$Directory, [string]$Ref, [string]$Commit, [string]$ExpectedPush)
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
    $target = Invoke-JobsProcess $Git ($base + @('remote','get-url','--push','--all','origin')) $Directory
    $head = Invoke-JobsProcess $Git ($base + @('show-ref','--verify','--hash',$Ref)) $Directory
    if ($target.ExitCode -ne 0 -or $head.ExitCode -ne 0 -or $head.StdOut.TrimEnd() -cne $Commit -or
        -not $target.StdOut.TrimEnd([char]13,[char]10).Equals($ExpectedPush)) { throw '待推送的地址或提交已变化，未推送。' }

    $arguments = $base + @('push','-u','--progress','--no-follow-tags','--recurse-submodules=no','--','origin',($Ref + ':' + $Ref))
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
    Write-JobsPushProgress $state "已检查文件 $($state.Files) | 正在连接 origin | Git 写入速率 等待采样"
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
# JOBS_GIT_PUSH_PROGRESS_END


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

# 只选出 Git 未忽略的顶层例外，目录链接和独立仓库不递归。
function Get-JobsInitialDotPaths {
    param($Repository)
    foreach ($name in @('.gitignore', '.github')) {
        $path = Join-Path $Repository.Directory $name
        if (-not (Test-Path -LiteralPath $path)) { continue }
        $item = Get-Item -LiteralPath $path -Force
        if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $item.PSIsContainer -ne ($name -eq '.github')) { continue }
        if ($item.PSIsContainer -and (Test-Path -LiteralPath (Join-Path $path '.git'))) { continue }
        $files = Invoke-JobsInitGit $Repository @('ls-files','--others','--exclude-standard','-z','--',$name)
        if ($files) { $name }
    }
}

# 缺少 Node.js 时保守探测。没有目录标记的工程不增加运行时依赖。
function Test-JobsInitialTocCandidate {
    param($Repository, [string[]]$DotPaths)
    if (Test-Path -LiteralPath (Join-Path $Repository.Directory '.jobs-markdown-toc')) { return $true }
    $attributes = Join-Path $Repository.Directory '.gitattributes'
    if (Test-Path -LiteralPath $attributes) {
        $item = Get-Item -LiteralPath $attributes -Force
        if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw '.gitattributes 必须是普通文件。' }
        if ([IO.File]::ReadAllText($attributes).Contains('jobs-markdown-toc')) { return $true }
    }
    $pattern = '^(' + [char]0xFEFF + ')?( {0,3}\[toc\][[:space:]]*|<!-- jobs-toc:(start|end) -->[[:space:]]*| {0,3}(>[[:space:]]*)?当前总行数[：:].*)$'
    $paths = @(':(icase)*.md', ':(top,exclude,glob).*', ':(top,exclude,glob).*/**')
    foreach ($folder in @('node_modules','Pods','.dart_tool','build','DerivedData','vendor','ThirdParty','third-party','third_party','third party','generated','dist')) {
        $paths += ':(exclude,icase,glob)**/' + $folder + '/**'
    }
    $grep = @('grep','--untracked','--exclude-standard','-I','-i','-E','-q','-e',$pattern,'--')
    $probe = Invoke-JobsInitGit $Repository ($grep + $paths) -Probe
    if ($probe.ExitCode -eq 1 -and $DotPaths -contains '.github') {
        $probe = Invoke-JobsInitGit $Repository ($grep + ':(top,icase,glob).github/**/*.md') -Probe
    }
    if ($probe.ExitCode -notin @(0,1)) { throw ('无法检查 Markdown 目录标记。' + (Get-JobsGitDiagnostic $probe.StdErr)) }
    return $probe.ExitCode -eq 0
}

function Invoke-JobsInitialToc {
    param($Repository, [string]$Node, [ValidateSet('prepare','check')][string]$Phase)
    Assert-JobsInitMetadata $Repository
    $tool = Join-Path $PSScriptRoot 'MarkdownToc/PrepareMarkdownToc.mjs'
    $result = Invoke-JobsProcess $Node @($tool, $Phase, $Repository.Directory, $Repository.Git) $PSScriptRoot 1800
    if ($result.ExitCode -ne 0) {
        throw ('首次提交的 Markdown 目录处理失败，未提交或推送。' + (Get-JobsGitDiagnostic $result.StdErr))
    }
    if ($result.StdOut.Trim()) { Write-JobsActionLine $result.StdOut.TrimEnd() }
}

function Invoke-JobsGitAction {
    param([string]$Directory, [string[]]$Intro)
    Invoke-JobsWindowsGitHealth
    $git = Find-JobsExecutable -Name 'git.exe' -Candidates @('git')
    if (-not $git) { throw 'Git 体检后无法定位 git.exe，已停止。' }
    $version = Invoke-JobsProcess -FilePath $git -Arguments @('--version') -WorkingDirectory $Directory
    if ($version.ExitCode -ne 0 -or $version.StdOut -notmatch '^git version ') { throw 'Git 版本检查失败。' }
    do {
        $created = New-JobsGitHubRepository $Directory
        if ($null -ne $created) { break }
        if (-not [Console]::IsInputRedirected) { Clear-JobsGitPendingKeys }
        if (-not (Confirm-JobsScriptStart $Intro)) { return }
    } while ($true)
    $repo = @{ Git = $git; Directory = $Directory }
    Assert-JobsInitTarget $Directory
    # 先以同卷改名独占 .git，阻止两个启动窗口同时在同一目录建仓。
    $pending = Join-Path $Directory ('.jobs-git-init-' + [guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($pending)
    try {
        [IO.Directory]::Move($pending, (Join-Path $Directory '.git'))
    } catch {
        [IO.Directory]::Delete($pending, $false)
        throw '无法创建 .git。请检查目录权限或是否已有其他操作在建仓。'
    }
    $repo.Created = [IO.Directory]::GetCreationTimeUtc((Join-Path $Directory '.git'))
    [void](Invoke-JobsInitGit $repo @('init'))
    Write-JobsActionLine '已初始化本地仓库。'
    # 先配置仓内过滤器，再暂存普通文件与两个顶层例外。
    $dotPaths = @(Get-JobsInitialDotPaths $repo)
    $node = Find-JobsExecutable -Name 'node.exe' -Candidates @('node')
    if ($node) {
        Invoke-JobsInitialToc $repo $node prepare
    } elseif (Test-JobsInitialTocCandidate $repo $dotPaths) {
        throw '发现 Markdown 目录标记或已有目录工具。请安装 Node.js 后处理，未暂存、提交或推送。'
    }
    [void](Invoke-JobsInitGit $repo @('add', '--', '.', ':(top,exclude,glob).*', ':(top,exclude,glob).*/**'))
    if ($dotPaths.Count) { [void](Invoke-JobsInitGit $repo (@('add','--') + $dotPaths)) }
    if ($node) { Invoke-JobsInitialToc $repo $node check }
    $staged = Invoke-JobsInitGit $repo @('--no-pager', '-c', 'core.quotepath=false', 'diff', '--no-color',
            '--cached', '--stat', '--no-ext-diff', '--exit-code') -Probe
    if ($staged.ExitCode -eq 0) { throw '本地仓库已初始化。没有可暂存的文件，未创建提交或推送。' }
    if ($staged.ExitCode -ne 1) { throw '无法核对暂存区，已停止。' }
    Write-Host '以下内容即将提交。如包含敏感文件，请按 Ctrl+C 停止。'
    Write-Host $staged.StdOut.TrimEnd()
    while ($true) {
        $message = Read-JobsGitLine '首次提交信息（回车使用 first commit）：'
        if ($message.Length -eq 0) { $message = 'first commit' }
        if (-not [string]::IsNullOrWhiteSpace($message)) { break }
        Write-JobsActionLine '提交信息不能全是空白，请重新输入。' Red
    }
    [void](Invoke-JobsInitGit $repo @('commit', '-m', $message))
    $commit = Invoke-JobsInitGit $repo @('rev-parse', '--verify', 'HEAD')
    Write-JobsActionLine "已创建首次提交 $commit"
    Write-JobsLog '已创建首次提交。'
    while ($true) {
        $branch = Read-JobsGitLine '远程分支名（回车使用 main）：'
        if ($branch.Length -eq 0) { $branch = 'main' }
        $check = Invoke-JobsInitGit $repo @('check-ref-format', '--branch', $branch) -Probe
        if ($check.ExitCode -eq 0 -and $branch -ine 'HEAD' -and $check.StdOut.TrimEnd().Equals($branch)) { break }
        Write-JobsActionLine '分支名无效，请重新输入。' Red
    }
    if ((Invoke-JobsInitGit $repo @('rev-parse', '--verify', 'HEAD')) -cne $commit) {
        throw '等待输入期间 HEAD 已变化，已停止。'
    }
    # 创建后的改名无需强制覆盖，保留等待期间由别处创建的同名分支。
    [void](Invoke-JobsInitGit $repo @('branch', '-m', '--', $branch))
    Write-JobsActionLine "本地分支已设为 $branch。"

    $ref = 'refs/heads/' + $branch
    if ((Invoke-JobsInitGit $repo @('symbolic-ref', 'HEAD')) -cne $ref -or
        (Invoke-JobsInitGit $repo @('rev-parse', '--verify', 'HEAD')) -cne $commit) {
        throw '等待输入期间分支或提交已变化，已停止。'
    }
    [void](Invoke-JobsInitGit $repo @('remote','add','origin',$created.clone_url))
    Write-JobsActionLine "已配置 origin，目标分支 $branch。"
    Write-JobsActionLine $created.clone_url Url
    $destination = Invoke-JobsInitGit $repo @('ls-remote','--get-url','--',$created.clone_url)
    if ($destination -cne $created.clone_url) {
        Write-Host '当前 Git 配置将地址改写为'
        Write-JobsActionLine (Protect-JobsGitText $destination) Url
    }
    if (-not [Console]::IsInputRedirected) { Clear-JobsGitPendingKeys }
    $answer = Read-JobsGitLine '是否同步？直接回车推送到公开仓库，输入任意字符后回车保留 origin 并跳过推送。'
    if ($answer.Length) {
        Write-JobsActionLine '已保留 GitHub 仓库、本地提交和 origin，未推送。'
        return
    }
    Invoke-JobsLivePush $git $Directory $ref $commit $destination {
        if ((Invoke-JobsInitGit $repo @('symbolic-ref','HEAD')) -cne $ref -or
            (Invoke-JobsInitGit $repo @('config','--get','remote.origin.url')) -cne $created.clone_url) {
            throw '等待期间本地分支或 origin 地址已变化，未推送。'
        }
    }
    Write-JobsActionLine "已同步到 origin/$branch 并设置上游。"
    Confirm-JobsOpenRemote $destination
}

function Invoke-JobsFeature {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Target)
    $script:JobsPushCompleted = $false
    $directory = Resolve-JobsTarget -Target $Target
    Assert-JobsInitTarget $directory
    $title = $env:JOBS_CONTEXT_MENU_TITLE
    if ([string]::IsNullOrWhiteSpace($title) -or $title -match '[\p{Cc}\p{Zl}\p{Zp}]') {
        $title = '🚀 创建GitHub仓库并同步'
    }
    $intro = @(
        $title
        "目标文件夹 $directory"
        '1、使用 gh 当前登录的 GitHub 账号创建公开空仓。仓库名默认用所选文件夹名，也可另填。回车即创建公开仓库。'
        '2、初始化本地仓库，暂存普通文件、.gitignore 和 .github，排除其余顶层点项及 Git 忽略项。检测到 Markdown 目录或行数标记时另纳入 .gitattributes 和三份目录工具文件，请核对清单。'
        '3、推送失败时直接回车重试推送，Ctrl+C 停止。保留仓库与提交，推送成功后可选择打开远端网页。'
        ('操作日志保存在 ' + (Join-Path (Get-JobsInstallRoot) 'logs'))
    )
    if (-not (Confirm-JobsScriptStart $intro)) { return }
    # 本次调用结束即恢复，不改变启动终端或其它仓库的配置。
    $saved = @{}
    try {
        foreach ($name in @('GIT_DIR','GIT_WORK_TREE','GIT_COMMON_DIR','GIT_INDEX_FILE','GIT_OBJECT_DIRECTORY',
                'GIT_ALTERNATE_OBJECT_DIRECTORIES','GIT_NAMESPACE','GIT_PREFIX','GIT_SHALLOW_FILE','GIT_LITERAL_PATHSPECS','GIT_GLOB_PATHSPECS',
                'GIT_NOGLOB_PATHSPECS','GIT_ICASE_PATHSPECS')) {
            if (Test-Path -LiteralPath ('Env:' + $name)) {
                $saved[$name] = [Environment]::GetEnvironmentVariable($name)
                Remove-Item -LiteralPath ('Env:' + $name)
            }
        }
        Invoke-JobsGitAction -Directory $directory -Intro $intro
    } finally {
        foreach ($name in $saved.Keys) {
            [Environment]::SetEnvironmentVariable($name, $saved[$name], 'Process')
        }
    }
}

Export-ModuleMember -Function Invoke-JobsFeature
