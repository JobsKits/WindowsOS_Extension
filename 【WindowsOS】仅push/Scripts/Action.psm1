# Action.psm1
# JobsGitPusher
# Created by Jobs on 2026年12月21日，星期一.
# 只推送所选同名本地分支。远端分支查询不依赖本地缓存。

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

# JOBS_FZF_SELECTION_CORE_V1_BEGIN
# 将选择器诊断交给当前业务日志，先剥离控制码并脱敏展示地址。
function Write-JobsFzfStatus {
    [CmdletBinding()]
    param([string]$Text)
    $plain = $Text -replace '\x1b\][^\x07]*(?:\x07|\x1b\\)', '' -replace '\x1b\[[0-?]*[ -/]*[@-~]', ''
    $plain = $plain -replace '(?i)([a-z][a-z0-9+.-]*://)[^\s/@]+@', '$1***@' -replace '(?i)(https?://[^\s?#]+)[?#][^\s]*', '$1?[已省略]'
    if ($plain -match '^(.*退出码[ ：:]*)(-?[0-9]+)(.*)$') {
        $prefix, $digits, $suffix = $Matches[1], $Matches[2], $Matches[3]
        $tone = if ($digits -eq '0') { 'Green' } else { 'Red' }
        Write-Host $prefix -NoNewline
        Write-JobsActionLine $digits $tone -Prompt
        Write-Host $suffix
    } else {
        Write-Host $plain
    }
    Write-JobsLog $plain
}
# 复用现有 Windows argv 引号规则，不通过命令字符串求值。
function ConvertTo-JobsFzfArgument {
    param([AllowNull()][AllowEmptyString()][string]$Value)
    if ($null -eq $Value) { $Value = '' }
    if ($Value.IndexOf([char]0) -ge 0) { throw '参数不能包含空字符。' }
    $quoted = New-Object Text.StringBuilder
    [void]$quoted.Append('"')
    $slashes = 0
    foreach ($character in $Value.ToCharArray()) {
        if ($character -eq [char]92) { $slashes++; continue }
        if ($character -eq [char]34) {
            [void]$quoted.Append([char]92, (2 * $slashes + 1))
            [void]$quoted.Append([char]34)
        } else {
            if ($slashes -gt 0) { [void]$quoted.Append([char]92, $slashes) }
            [void]$quoted.Append($character)
        }
        $slashes = 0
    }
    if ($slashes -gt 0) { [void]$quoted.Append([char]92, (2 * $slashes)) }
    [void]$quoted.Append('"')
    return $quoted.ToString()
}
# 仅清理本次启动的 fzf；探针有单次上限，交互沿原终端运行，不改父进程环境。
function Invoke-JobsFzfProcess {
    param([string]$Executable, [string[]]$NativeArguments, [string[]]$InputLines = @(), [switch]$Probe)
    $start = New-Object Diagnostics.ProcessStartInfo
    $start.FileName = $Executable
    $start.Arguments = (@($NativeArguments | ForEach-Object { ConvertTo-JobsFzfArgument $_ }) -join ' ')
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $false
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = [bool]$Probe
    $utf8 = New-Object Text.UTF8Encoding($false, $true)
    if ($Probe) { $start.StandardErrorEncoding = New-Object Text.UTF8Encoding($false) }
    foreach ($key in @('FZF_DEFAULT_OPTS', 'FZF_DEFAULT_OPTS_FILE', 'FZF_DEFAULT_COMMAND')) { [void]$start.EnvironmentVariables.Remove($key) }
    $process = New-Object Diagnostics.Process
    $process.StartInfo = $start
    $reader = $null
    try {
        # Framework 在创建子进程时用当前控制台编码初始化 stdin，恢复后再写真实输入。
        if ($null -ne $start.PSObject.Properties['StandardInputEncoding']) {
            $start.StandardInputEncoding = $utf8
            [void]$process.Start()
        } else {
            $previousInputEncoding = [Console]::InputEncoding
            try {
                [Console]::InputEncoding = $utf8
                [void]$process.Start()
            } finally { [Console]::InputEncoding = $previousInputEncoding }
        }
        $reader = New-Object IO.StreamReader($process.StandardOutput.BaseStream, $utf8, $false)
        $outputTask = $reader.ReadToEndAsync()
        $errorTask = if ($Probe) { $process.StandardError.ReadToEndAsync() } else { $null }
        $input = $process.StandardInput.BaseStream
        $inputFailure = $null
        try {
            if ($InputLines.Count -gt 0) {
                $bytes = $utf8.GetBytes(($InputLines -join "`n") + "`n")
                $input.Write($bytes, 0, $bytes.Length)
            }
        } catch [IO.IOException] { $inputFailure = $_ }
        finally { $input.Close() }
        if ($Probe) {
            if (-not $process.WaitForExit(10000)) {
                $process.Kill(); $process.WaitForExit()
                return [pscustomobject]@{ Code = 124; Lines = @(); Error = 'fzf 健康探针超时（10 秒）。' }
            }
        } else { $process.WaitForExit() }
        $code = $process.ExitCode
        # 选择或取消可能早于 stdin 写完，已知结束码仍需交由选择器校验返回内容。
        if ($null -ne $inputFailure -and $code -notin @(0, 1, 130)) { throw $inputFailure }
        $output = $outputTask.GetAwaiter().GetResult()
        $errorText = if ($errorTask) { $errorTask.GetAwaiter().GetResult() } else { '' }
        $lines = @()
        if ($output.Length -gt 0) {
            $lines = @([regex]::Split($output, '\r?\n'))
            if ($output.EndsWith("`n")) { $lines = @($lines | Select-Object -First ($lines.Count - 1)) }
        }
        return [pscustomobject]@{ Code = $code; Lines = $lines; Error = $errorText }
    } finally {
        if ($null -ne $reader) { $reader.Dispose() }
        try { if ($process.Id -gt 0 -and -not $process.HasExited) { $process.Kill(); $process.WaitForExit() } } catch { }
        $process.Dispose()
    }
}
# 检验真实路径、版本及实际单选/复选面板选项；不打开界面或获取依赖。
function Test-JobsFzfPath {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path) -or -not [IO.File]::Exists($Path)) { return $false }
    try {
        $version = Invoke-JobsFzfProcess $Path @('--version') -Probe
        if ($version.Code -ne 0) { return $false }
        $marker = '__JOBS_FZF_HEALTH__'
        $probe = Invoke-JobsFzfProcess $Path @('--filter', $marker, '--no-multi', '--sync', '--layout=reverse', '--height=60%', '--border', '--delimiter', "`t", '--with-nth=2..', '--print-query', '--expect=left,shift-left,alt-left,ctrl-left,alt-shift-left,ctrl-shift-left,ctrl-alt-left,ctrl-alt-shift-left,space,enter', '--bind=up:up,down:down,tab:down,shift-tab:up,start:pos(1)') @("P`t$marker") -Probe
        return ($probe.Code -eq 0 -and $probe.Lines.Count -gt 0 -and $probe.Lines[-1] -ceq "P`t$marker")
    } catch [Management.Automation.PipelineStoppedException] { throw } catch { return $false }
}
# 发现当前和常见用户级安装位置，不因别名或损坏路径误判已经就绪。
function Find-JobsFzf {
    $candidates = New-Object 'Collections.Generic.List[string]'
    foreach ($name in @('fzf.exe', 'fzf')) {
        $command = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($command) { $candidates.Add($command.Source) }
    }
    if ($env:LOCALAPPDATA) {
        $candidates.Add((Join-Path $env:LOCALAPPDATA 'Microsoft/WinGet/Links/fzf.exe'))
        $packages = Join-Path $env:LOCALAPPDATA 'Microsoft/WinGet/Packages'
        if ([IO.Directory]::Exists($packages)) {
            foreach ($directory in @(Get-ChildItem -LiteralPath $packages -Directory -Filter 'junegunn.fzf*' -ErrorAction SilentlyContinue)) {
                foreach ($file in @(Get-ChildItem -LiteralPath $directory.FullName -File -Recurse -Filter 'fzf.exe' -ErrorAction SilentlyContinue)) { $candidates.Add($file.FullName) }
            }
        }
    }
    if ($env:USERPROFILE) { $candidates.Add((Join-Path $env:USERPROFILE 'scoop/shims/fzf.exe')) }
    if ($env:ChocolateyInstall) { $candidates.Add((Join-Path $env:ChocolateyInstall 'bin/fzf.exe')) }
    foreach ($candidate in @($candidates | Select-Object -Unique)) { if (Test-JobsFzfPath $candidate) { return $candidate } }
    return $null
}
# 只刷新本次进程的工具搜索路径，不改写用户或系统 PATH。
function Update-JobsProcessPath {
    param([string]$ExecutableDirectory)
    $parts = New-Object 'Collections.Generic.List[string]'
    $separator = [IO.Path]::PathSeparator
    foreach ($value in @($ExecutableDirectory, [Environment]::GetEnvironmentVariable('Path', 'User'), [Environment]::GetEnvironmentVariable('Path', 'Machine'), $env:Path)) {
        foreach ($part in @(([string]$value) -split [regex]::Escape([string]$separator))) {
            if (-not [string]::IsNullOrWhiteSpace($part) -and -not $parts.Contains($part)) { $parts.Add($part) }
        }
    }
    $env:Path = $parts -join [string]$separator
}
# 查找当前用户已就绪的原生包管理器；只读调用不注册或安装组件。
function Find-JobsWinget {
    $command = Get-Command 'winget.exe' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    $candidates = @()
    if ($command) { $candidates += $command.Source }
    if ($env:LOCALAPPDATA) { $candidates += Join-Path $env:LOCALAPPDATA 'Microsoft/WindowsApps/winget.exe' }
    foreach ($candidate in @($candidates | Select-Object -Unique)) {
        if (-not [IO.File]::Exists($candidate)) { continue }
        try { $probe = Invoke-JobsFzfProcess $candidate @('--version') -Probe; if ($probe.Code -eq 0) { return $candidate } } catch [Management.Automation.PipelineStoppedException] { throw } catch { }
    }
    return $null
}
# 必需依赖才恢复当前用户 App Installer 注册或打开一次官方安装界面，并在原流程等待就绪。
function Get-JobsRequiredWinget {
    $winget = Find-JobsWinget
    if ($winget) { return $winget }
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { throw '当前不是 Windows，未调用 App Installer 或安装 Windows 依赖。' }
    Write-JobsFzfStatus '本次需要 Windows 原生 App Installer/winget；仅注册当前用户已有组件，不接受许可或修改系统策略。'
    $registration = Get-Command Add-AppxPackage -ErrorAction SilentlyContinue
    if ($registration -and $registration.Parameters.ContainsKey('RegisterByFamilyName')) {
        try { Add-AppxPackage -RegisterByFamilyName -MainPackage Microsoft.DesktopAppInstaller_8wekyb3d8bbwe -ErrorAction Stop } catch { Write-JobsFzfStatus ('App Installer 注册未就绪：' + $_.Exception.Message) }
        $winget = Find-JobsWinget
        if ($winget) { Update-JobsProcessPath ([IO.Path]::GetDirectoryName($winget)); return $winget }
    }
    Write-JobsFzfStatus '官方 App Installer：https://apps.microsoft.com/detail/9NBLGGH4NNS1；将打开一次官方页面。请按系统要求完成安装/许可，本入口持续复检并续行，Ctrl+C 停止等待。'
    Start-Process -FilePath 'ms-windows-store://pdp/?ProductId=9NBLGGH4NNS1' -ErrorAction Stop | Out-Null
    while ($true) {
        Update-JobsProcessPath
        $winget = Find-JobsWinget
        if ($winget) { return $winget }
        Write-JobsFzfStatus '等待官方 App Installer 安装和当前用户注册；不会重复打开窗口，Ctrl+C 取消。'
        Start-Sleep -Seconds 3
    }
}
# 调用原生包管理器处理精确包，保留许可交互；原输出仅经脱敏展示，不用作选择结果。
function Invoke-JobsWingetPackage {
    param([string]$Winget, [string]$Package, [ValidateSet('install','upgrade','repair')][string]$Mode = 'install')
    $arguments = @($Mode, '--id', $Package, '--exact', '--source', 'winget', '--interactive')
    if ($Package -ceq 'junegunn.fzf') { $arguments += @('--scope', 'user') }
    $text = New-Object 'Collections.Generic.List[string]'
    $previous = $ErrorActionPreference
    $logFailure = $null
    $PSNativeCommandUseErrorActionPreference = $false
    try {
        $ErrorActionPreference = 'Continue'
        $global:LASTEXITCODE = -1
        & $Winget @arguments 2>&1 | ForEach-Object { $line = [string]$_; $text.Add($line); try { Write-JobsFzfStatus $line -ErrorAction Stop } catch { $logFailure = $_.Exception; throw } }
        $code = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previous }
    if ($logFailure) { throw $logFailure }
    return [pscustomobject]@{ Code = $code; Text = $text -join "`n" }
}
# 选择流程才获取必需 fzf；健康环境直接复用，只读与取消不启动安装。
function Ensure-JobsFzf {
    param([switch]$CheckOnly)
    $fzf = Find-JobsFzf
    if ($fzf) { if (-not $CheckOnly) { Update-JobsProcessPath ([IO.Path]::GetDirectoryName($fzf)) }; return $fzf }
    if ($CheckOnly) { throw 'fzf 路径、版本或所需选项尚未就绪；只读检查未安装或修复。' }
    if ([Console]::IsInputRedirected -or [Console]::IsErrorRedirected) { throw '键盘选择需要真实交互终端；未获取依赖或执行业务。' }
    Write-JobsFzfStatus '本次键盘选择需要健康 fzf；来源 https://github.com/microsoft/winget-pkgs（junegunn.fzf）。仅在缺失或损坏时获取，许可证仍由本人确认，Ctrl+C 可结束。'
    $winget = Get-JobsRequiredWinget
    $mode = 'install'
    $existing = Get-Command 'fzf.exe', 'fzf' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($existing) { $mode = 'repair' }
    $attempt = 0; $delay = 1
    while ($true) {
        $attempt++
        Write-JobsFzfStatus ("必需 fzf：$mode，第 $attempt 次；网络失败持续重试，不设总次数，Ctrl+C 结束。")
        $result = Invoke-JobsWingetPackage $winget 'junegunn.fzf' $mode
        if ($result.Code -in @(130, 1223, 1602, -1073741510, -2147023673)) { throw (New-Object OperationCanceledException('已取消 fzf 获取。')) }
        if ($result.Code -eq 0) {
            Update-JobsProcessPath
            $fzf = Find-JobsFzf
            if ($fzf) { Update-JobsProcessPath ([IO.Path]::GetDirectoryName($fzf)); Write-JobsFzfStatus ('fzf 已通过当前进程复检：' + $fzf); return $fzf }
            if ($mode -eq 'install') { $mode = 'repair'; Write-JobsFzfStatus '安装返回成功但选项复检失败，在同一流程尝试官方精确修复。'; continue }
            throw 'fzf 安装及官方修复后仍未通过实际选项复检；保留原错误，未进入业务。'
        }
        if ($result.Text -match '(?i)permission|access.denied|no.space|disk.full|hash|checksum|certificate|unauthor|license|agreement|unsupported|not.supported|unknown.command|unrecognized|no.applicable|not.found|权限|拒绝|空间不足|许可|协议|不支持|未知命令|无法找到|无适用') {
            $safeFailure = $result.Text -replace '\x1b\][^\x07]*(?:\x07|\x1b\\)', '' -replace '\x1b\[[0-?]*[ -/]*[@-~]', ''
            $safeFailure = $safeFailure -replace '(?i)([a-z][a-z0-9+.-]*://)[^\s/@]+@', '$1***@' -replace '(?i)(https?://[^\s?#]+)[?#][^\s]*', '$1?[已省略]'
            throw ('必需 fzf 遇到确定的权限、许可、包或版本阻塞，退出码 ' + $result.Code + '；未继续业务。' + [Environment]::NewLine + $safeFailure)
        }
        Write-JobsFzfStatus ("fzf 获取失败，退出码 $($result.Code)；$delay 秒后继续本次流程。")
        Start-Sleep -Seconds $delay
        $delay = [Math]::Min(30, $delay * 2)
    }
}
# 单选与复选使用同一键盘表面；操作行独立解析，空选不回退为高亮对象。
function Select-JobsFzfItems {
    param([string]$Title, [object[]]$Items, [switch]$Multiple, [switch]$Child, [switch]$RequireConfirmation, [switch]$ConfirmWithSpace, [hashtable]$State = $null)
    if ($Items.Count -eq 0) { return [pscustomobject]@{ Action = 'empty'; Items = @() } }
    if ($Items.Count -eq 1 -and -not $Multiple -and -not $RequireConfirmation -and -not $ConfirmWithSpace) { return [pscustomobject]@{ Action = 'selected'; Items = @($Items[0]) } }
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected -or [Console]::IsErrorRedirected) { throw '键盘菜单需要完整交互终端；未安装依赖或继续业务。' }
    $environment = [Environment]::GetEnvironmentVariables('Process')
    foreach ($key in $environment.Keys) { if ([string]$key -match '^(?i:SOURCE_?TREE)') { throw 'Sourcetree 动作进程不能等待菜单；请按已声明的终端入口或明确参数执行。' } }
    $fzf = Ensure-JobsFzf
    $selected = New-Object 'Collections.Generic.HashSet[int]'
    $query = ''; $position = 1
    if ($null -ne $State) {
        if ($State.ContainsKey('Query')) { $query = [string]$State.Query }
        if ($State.ContainsKey('Position')) { $position = [Math]::Max(1, [int]$State.Position) }
        if ($State.ContainsKey('Checked')) {
            foreach ($savedIndex in @($State.Checked)) {
                if ([int]$savedIndex -ge 0 -and [int]$savedIndex -lt $Items.Count) { [void]$selected.Add([int]$savedIndex) }
            }
        }
    }
    while ($true) {
        $rows = New-Object 'Collections.Generic.List[string]'
        if ($Child) { $rows.Add("B`t← 返回上一层") }
        if ($Multiple) {
            $rows.Add("K`t确认已勾选（$($selected.Count) 项）")
            $rows.Add("A`t全选本轮全部项目")
            $rows.Add("Z`t清空已勾选")
        }
        for ($index = 0; $index -lt $Items.Count; $index++) {
            $display = ([string]$Items[$index]) -replace '[\r\n\t]', ' '
            if ($Multiple) { $display = $(if ($selected.Contains($index)) { '[✓] ' } else { '[ ] ' }) + $display }
            $rows.Add("D$index`t$display")
        }
        $navigation = if ($Child) { '← 返回上一层' } else { '← 取消' }
        $confirmKey = if ($ConfirmWithSpace) { '空格确认' } else { '回车确认' }
        $header = if ($Multiple) { "↑/↓ 或 Tab 导航；回车勾选/取消，空格确认；$navigation；操作行回车执行；Esc / Ctrl+C 取消" } else { "↑/↓ 或 Tab 导航；$confirmKey；$navigation；Esc / Ctrl+C 取消" }
        $position = [Math]::Min($position, $rows.Count)
        $arguments = @('--no-multi', '--sync', '--layout=reverse', '--height=60%', '--border', '--delimiter', "`t", '--with-nth=2..', '--print-query', '--expect=left,shift-left,alt-left,ctrl-left,alt-shift-left,ctrl-shift-left,ctrl-alt-left,ctrl-alt-shift-left,space,enter', ('--bind=up:up,down:down,tab:down,shift-tab:up,start:pos(' + $position + ')'), ('--prompt=' + $Title + ' > '), ('--header=' + $header), ('--query=' + $query))
        if ($environment.Contains('NO_COLOR') -or $env:PLAIN_OUTPUT -eq '1' -or $env:TERM -ieq 'dumb') { $arguments += @('--color=bw', '--no-bold') }
        $result = Invoke-JobsFzfProcess $fzf $arguments @($rows)
        $lines = @($result.Lines)
        $query = if ($lines.Count -gt 0) { [string]$lines[0] } else { '' }
        $key = if ($lines.Count -gt 1) { [string]$lines[1] } else { '' }
        if ($null -ne $State) { $State.Query = $query; $State.Checked = @($selected) }
        if ($key -cmatch '^(?:left|shift-left|alt-left|ctrl-left|alt-shift-left|ctrl-shift-left|ctrl-alt-left|ctrl-alt-shift-left)$') {
            if (-not [Console]::IsInputRedirected) { while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) } }
            return [pscustomobject]@{ Action = $(if ($Child) { 'back' } else { 'cancel' }); Items = @() }
        }
        if ($result.Code -in @(1, 130)) { return [pscustomobject]@{ Action = 'cancel'; Items = @() } }
        if ($result.Code -ne 0) { throw ('fzf 选择失败，退出码：' + $result.Code) }
        $record = if ($lines.Count -eq 3) { [string]$lines[2] } else { '' }
        if (-not $rows.Contains($record)) { throw '选择结果不属于本轮显示清单，未执行业务。' }
        $position = $rows.IndexOf($record) + 1
        if ($null -ne $State) { $State.Position = $position }
        $tag = ($record -split "`t", 2)[0]
        if ($tag -ceq 'B') { return [pscustomobject]@{ Action = 'back'; Items = @() } }
        if ($Multiple) {
            if ($tag -ceq 'K' -or $key -ceq 'space') {
                $chosen = @()
                for ($index = 0; $index -lt $Items.Count; $index++) { if ($selected.Contains($index)) { $chosen += $Items[$index] } }
                return [pscustomobject]@{ Action = $(if ($chosen.Count) { 'selected' } else { 'empty' }); Items = $chosen }
            }
            if ($tag -ceq 'A') { for ($index = 0; $index -lt $Items.Count; $index++) { [void]$selected.Add($index) }; if ($null -ne $State) { $State.Checked = @($selected) }; continue }
            if ($tag -ceq 'Z') { $selected.Clear(); if ($null -ne $State) { $State.Checked = @() }; continue }
        }
        if ($tag -notmatch '^D([0-9]+)$') { throw '选择器返回无效操作行。' }
        $index = [int]$Matches[1]
        if (-not $Multiple) {
            if (($ConfirmWithSpace -and $key -cne 'space') -or (-not $ConfirmWithSpace -and $key -cne 'enter')) { continue }
            return [pscustomobject]@{ Action = 'selected'; Items = @($Items[$index]) }
        }
        if ($selected.Contains($index)) { [void]$selected.Remove($index) } else { [void]$selected.Add($index) }
        if ($null -ne $State) { $State.Checked = @($selected) }
    }
}
# JOBS_FZF_SELECTION_CORE_V1_END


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

function Invoke-JobsPushGit {
    param($Repo, [string[]]$Arguments, [string]$Failure, [switch]$Probe)
    $result = Invoke-JobsProcess -FilePath $Repo.Git -Arguments $Arguments -WorkingDirectory $Repo.Root -TimeoutSeconds 180
    if ($Probe) { return $result }
    if ($result.ExitCode -ne 0) { throw "$Failure（Git 退出码 $($result.ExitCode)）$([Environment]::NewLine)$(Get-JobsGitDiagnostic $result.StdErr)" }
    return $result.StdOut.TrimEnd([char]13, [char]10)
}

function Get-JobsPushPlan {
    param($Repo)
    $item = Get-Item -LiteralPath $Repo.Root -Force
    if (-not $item.PSIsContainer -or -not $item.Parent -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
        $item.FullName -match '(?:^|[\\/])\.git(?:[\\/]|$)') { throw '请选择普通 Git 仓库根文件夹。' }
    $marker = Join-Path $Repo.Root '.git'
    if (-not (Test-Path -LiteralPath $marker)) { throw '目标文件夹本层缺少 .git。' }
    $metadata = Get-Item -LiteralPath $marker -Force
    if ($metadata.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw '不使用重解析点作为 .git。' }

    # 查询实际工作树，不能把父仓、裸仓或损坏的指针文件当成目标仓库。
    $state = Invoke-JobsPushGit $Repo @('rev-parse','--is-inside-work-tree','--show-prefix') '无法读取本层 Git 工作树。'
    if ($state -cne 'true') { throw '目标不是 Git 工作树根目录。' }
    $gitDir = Invoke-JobsPushGit $Repo @('rev-parse','--absolute-git-dir') '无法确定 Git 元数据位置。'
    $fetch = Invoke-JobsPushGit $Repo @('remote','get-url','origin') '请先配置远端 origin。'
    $push = Invoke-JobsPushGit $Repo @('remote','get-url','--push','--all','origin') '无法读取 origin 的推送地址。'
    if ([string]::IsNullOrWhiteSpace($fetch) -or [string]::IsNullOrWhiteSpace($push)) { throw 'origin 地址为空。' }
    return @{ GitDir = $gitDir; Created = $metadata.CreationTimeUtc; Fetch = $fetch; Push = $push }
}

function Show-JobsOriginAddress {
    param([string]$Address)
    Write-JobsActionLine (Protect-JobsGitText $Address) Url
}

function Assert-JobsPushPlan {
    param($Repo, $Plan)
    $fresh = Get-JobsPushPlan $Repo
    foreach ($key in $Plan.Keys) {
        if (-not $fresh[$key].Equals($Plan[$key])) { throw '等待期间仓库或 origin 地址有变化，已停止。' }
    }
}

function Get-JobsOriginBranches {
    param($Repo, $Plan)
    while ($true) {
        try {
            $result = Invoke-JobsPushGit $Repo @('ls-remote','--heads','origin') -Probe
            if ($result.ExitCode -eq 0) {
                $listing = $result.StdOut.TrimEnd([char]13, [char]10)
                break
            }
            if ($result.ExitCode -in @(130, -1073741510)) { throw [OperationCanceledException]::new('已取消查询。') }
            $failure = "查询 origin 失败，Git 退出码 $($result.ExitCode)。$([Environment]::NewLine)$(Get-JobsGitDiagnostic $result.StdErr)"
        } catch [TimeoutException] {
            $failure = '查询 origin 超时，请检查网络和访问权限。'
            Write-JobsLog $failure
        }
        Request-JobsGitRetry '查询' $failure
        Assert-JobsPushPlan $Repo $Plan
    }
    if ($listing.Length -eq 0) { return }
    foreach ($line in ($listing -split '\r?\n')) {
        if ($line -cnotmatch '^(?:[0-9a-f]{40}|[0-9a-f]{64})\trefs/heads/([^\p{Cc}]+)$') {
            throw '远端分支响应格式异常，已停止。'
        }
        $Matches[1]
    }
}

# 在确认页识别方向键，左键回到首屏，不能当作默认 main 处理。
function Read-JobsEmptyOriginBranch {
    $prompt = 'origin 暂无分支，输入要推送的本地分支名（回车 main）：'
    if ([Console]::IsInputRedirected) { return Read-JobsGitLine $prompt }
    Clear-JobsGitPendingKeys
    Write-JobsActionLine ('← 返回首屏。' + $prompt) Red -Prompt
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

function Select-JobsOriginBranch {
    param($Repo, [string[]]$Branches)
    if ($Branches.Count) {
        $choice = Select-JobsFzfItems -Title '选择 origin 分支并推送' -Items $Branches -Child -RequireConfirmation -State @{ Position = 2 }
        if ($choice.Action -in @('cancel', 'back')) { return $choice }
        if ($choice.Action -cne 'selected' -or $choice.Items.Count -ne 1 -or $Branches -cnotcontains $choice.Items[0]) {
            throw '选择结果无效，已停止。'
        }
        return $choice
    }
    while ($true) {
        $branch = Read-JobsEmptyOriginBranch
        if ($null -eq $branch) { return @{ Action = 'back' } }
        if ($branch.Length -eq 0) { $branch = 'main' }
        $check = Invoke-JobsPushGit $Repo @('check-ref-format','--branch',$branch) -Probe
        if ($check.ExitCode -eq 0 -and $branch -ine 'HEAD' -and $check.StdOut.TrimEnd().Equals($branch)) {
            return @{ Action = 'selected'; Items = @($branch) }
        }
        Write-JobsActionLine '分支名无效，请重新输入。' Red
    }
}

function Invoke-JobsGitAction {
    param([string]$Directory, [string[]]$Intro)
    Invoke-JobsWindowsGitHealth
    $git = Find-JobsExecutable -Name 'git.exe' -Candidates @('git')
    if (-not $git) { throw 'Git 体检后无法定位 git.exe，已停止。' }
    $repo = @{ Git = $git; Root = $Directory }
    while ($true) {
        $plan = Get-JobsPushPlan $repo
        Write-Host 'origin 分支查询地址'
        Show-JobsOriginAddress $plan.Fetch
        Write-Host 'origin 推送地址'
        foreach ($url in ($plan.Push -split '\r?\n')) { Show-JobsOriginAddress $url }
        $branches = @(Get-JobsOriginBranches $repo $plan)
        $choice = Select-JobsOriginBranch $repo $branches
        if ($choice.Action -eq 'cancel') { Write-Host '已取消推送。'; return }
        if ($choice.Action -eq 'back') {
            if (-not [Console]::IsInputRedirected) { Clear-JobsGitPendingKeys }
            if (-not (Confirm-JobsScriptStart $Intro)) { return }
            continue
        }
        $branch = $choice.Items[0]
        Assert-JobsPushPlan $repo $plan
        # 明确指定两端完整引用，避免匹配同名标签或把 + 解释成强制推送。
        $ref = 'refs/heads/' + $branch
        $commit = Invoke-JobsPushGit $repo @('show-ref','--verify','--hash',$ref) "未找到同名本地分支 $branch，请先检查本地分支。"
        Write-Host "正在推送 $branch ($commit) → origin/$branch"
        Invoke-JobsLivePush $git $Directory $ref $commit $plan.Push {
            Assert-JobsPushPlan $repo $plan
        }
        Write-JobsActionLine "已推送至 origin/$branch 并设置上游。"
        Write-JobsLog '同名分支推送完成，已设置上游。'
        Confirm-JobsOpenRemote $plan.Push
        return
    }
}

function Invoke-JobsFeature {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Target)
    $script:JobsPushCompleted = $false
    $directory = Resolve-JobsTarget -Target $Target
    $title = $env:JOBS_CONTEXT_MENU_TITLE
    if ([string]::IsNullOrWhiteSpace($title) -or $title -match '[\p{Cc}\p{Zl}\p{Zp}]') {
        $title = '⏫ 仅push'
    }
    $intro = @(
        $title
        "工作目录 $directory"
        '1、实时查询 origin。用方向键选择远程分支，回车即推送同名本地分支并设置上游。'
        '2、若远端没有分支，输入本地分支名，直接回车推送 main。'
        '3、不会切换分支或提交文件。← 重新查询。查询或推送失败时，直接回车重试当前步骤，Ctrl+C 停止。'
        '4、推送成功后可选择打开远端网页。'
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
