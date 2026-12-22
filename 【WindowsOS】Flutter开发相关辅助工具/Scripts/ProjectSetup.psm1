# ProjectSetup.psm1 | Flutter 项目环境与 Gradle 插件准备
# Created by Jobs on 2026年10月28日，星期三.
# 仅当前工程和当前用户缓存；系统模式不改全局 SDK、PATH 或代理。

# Jobs enter-choice emphasis is display-only; input and business decisions stay with callers.

# 源包装与已发布 flat 布局共用路径，兼容旧收据且不跟随包装目录链接。
# JOBS_FZF_SELECTION_CORE_V1_BEGIN
# 将选择器诊断交给当前业务日志，先剥离控制码并脱敏展示地址。
function Write-JobsFzfStatus {
    [CmdletBinding()]
    param([string]$Text)
    $plain = $Text -replace '\x1b\][^\x07]*(?:\x07|\x1b\\)', '' -replace '\x1b\[[0-?]*[ -/]*[@-~]', ''
    $plain = $plain -replace '(?i)([a-z][a-z0-9+.-]*://)[^\s/@]+@', '$1***@' -replace '(?i)(https?://[^\s?#]+)[?#][^\s]*', '$1?[已省略]'
    foreach ($name in @('Write-JobsHarmonyMessage', 'Write-JobsPackagerMessage', 'Write-JobsFvmMessage', 'Write-JobsSetupMessage', 'Write-JobsMigrationMessage', 'Write-JobsRollbackMessage', 'Write-JobsLog', 'Write-JobsEnterChoiceText')) {
        $writer = Get-Command $name -CommandType Function -ErrorAction SilentlyContinue
        if ($writer) { & $writer $plain; return }
    }
    Write-Host $plain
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
    param([string]$Title, [object[]]$Items, [switch]$Multiple, [switch]$Child, [switch]$RequireConfirmation, [hashtable]$State = $null)
    if ($Items.Count -eq 0) { return [pscustomobject]@{ Action = 'empty'; Items = @() } }
    if ($Items.Count -eq 1 -and -not $Multiple -and -not $RequireConfirmation -and -not ($Child -and $env:JOBS_SETUP_SESSION)) { return [pscustomobject]@{ Action = 'selected'; Items = @($Items[0]) } }
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected -or [Console]::IsErrorRedirected) { throw '键盘菜单需要完整交互终端；未安装依赖或继续业务。' }
    $environment = [Environment]::GetEnvironmentVariables('Process')
    foreach ($key in $environment.Keys) { if ([string]$key -match '^(?i:SOURCE_?TREE)') { throw 'Sourcetree 动作进程不能等待菜单；请按已声明的终端入口或明确参数执行。' } }
    $fzf = Ensure-JobsFzf
    $selected = New-Object 'Collections.Generic.HashSet[int]'
    $query = ''; $position = if ($Child) { 2 } else { 1 }
    if ($null -ne $State) {
        if ($State.ContainsKey('Query')) { $query = [string]$State.Query }
        if ($query) { $position = 1 }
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
        $navigation = if ($Child) { '← 返回上一层' } elseif ($env:JOBS_SETUP_SESSION) { '← 返回菜单入口' } else { '← 取消' }
        $header = if ($Multiple) { "↑/↓ 或 Tab 导航；回车勾选/取消，空格确认；$navigation；操作行回车执行；Esc / Ctrl+C 取消" } else { "↑/↓ 或 Tab 导航；回车确认；$navigation；Esc / Ctrl+C 取消" }
        $position = [Math]::Min($position, $rows.Count)
        $arguments = @('--no-multi', '--sync', '--layout=reverse', '--height=60%', '--border', '--delimiter', "`t", '--with-nth=2..', '--print-query', '--expect=left,shift-left,alt-left,ctrl-left,alt-shift-left,ctrl-shift-left,ctrl-alt-left,ctrl-alt-shift-left,space,enter', ('--bind=up:up,down:down,tab:down,shift-tab:up,start:pos(' + $position + ')'), ('--prompt=' + $Title + ' > '), ('--header=' + $header), ('--query=' + $query))
        if ($environment.Contains('NO_COLOR') -or $env:PLAIN_OUTPUT -eq '1' -or $env:TERM -ieq 'dumb') { $arguments += @('--color=bw', '--no-bold') }
        $result = Invoke-JobsSetupDecision $Title { Invoke-JobsFzfProcess $fzf $arguments @($rows) }
        $lines = @($result.Lines)
        $query = if ($lines.Count -gt 0) { [string]$lines[0] } else { '' }
        $key = if ($lines.Count -gt 1) { [string]$lines[1] } else { '' }
        if ($null -ne $State) { $State.Query = $query; $State.Checked = @($selected) }
        if ($key -cmatch '^(?:left|shift-left|alt-left|ctrl-left|alt-shift-left|ctrl-shift-left|ctrl-alt-left|ctrl-alt-shift-left)$') {
            if ($env:JOBS_SETUP_SESSION -and -not $Child) {
                Wait-JobsSetupMenu
                $query=''
                $position=1
                continue
            }
            if (-not $env:JOBS_SETUP_SESSION -and -not [Console]::IsInputRedirected) {
                while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
            }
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
        if (-not $Multiple) { return [pscustomobject]@{ Action = 'selected'; Items = @($Items[$index]) } }
        if ($selected.Contains($index)) { [void]$selected.Remove($index) } else { [void]$selected.Add($index) }
        if ($null -ne $State) { $State.Checked = @($selected) }
    }
}
# JOBS_FZF_SELECTION_CORE_V1_END

function Resolve-JobsScriptLayoutPath {
    param([Parameter(Mandatory=$true)][string]$Path)
    if ([IO.Path]::GetExtension($Path) -notin @('.ps1','.cmd','.vbs')) { return $Path }
    if (Test-Path -LiteralPath $Path -PathType Container) {
        $directory = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
        if (($directory.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw ('脚本包装不能是链接：' + $Path) }
        return Join-Path $Path $directory.Name
    }
    return $Path
}
# 仅新源码包装压平到原发布名称；原有 SDK 资源包与 README 布局保持原意。
function Convert-JobsReleaseLayoutRelativePath {
    param([string]$Package, [string]$Relative)
    $parts = @($Relative -split '[\\/]')
    if ($parts.Count -lt 2) { return $Relative }
    $last = $parts[$parts.Count - 1]
    $parent = $parts[$parts.Count - 2]
    if ($last -ceq 'README.md' -and [IO.Path]::GetExtension($parent) -in @('.ps1','.cmd','.vbs')) {
        $sibling = Join-Path (Join-Path $Package (($parts[0..($parts.Count-2)]) -join '/')) $parent
        if ((Test-Path -LiteralPath $sibling -PathType Leaf) -and ([IO.File]::ReadAllText($sibling) -match '(?m)^(?:#|rem|\x27) JOBS_SOURCE_LAYOUT_ROOT_V1')) { return $null }
    }
    if ($last -ceq $parent -and [IO.Path]::GetExtension($last) -in @('.ps1','.cmd','.vbs')) {
        $source = Join-Path $Package $Relative
        if ((Test-Path -LiteralPath $source -PathType Leaf) -and ([IO.File]::ReadAllText($source) -match '(?m)^(?:#|rem|\x27) JOBS_SOURCE_LAYOUT_ROOT_V1')) {
            return (($parts[0..($parts.Count-2)]) -join '/')
        }
    }
    return $Relative
}
# 核验真实控制台和颜色约束，重定向或SourceTree统一使用纯文本。
function Test-JobsEnterChoiceColor {
    param([Collections.IDictionary]$Capabilities = $null)
    if ($null -eq $Capabilities) {
        try {
            $environment = [Environment]::GetEnvironmentVariables('Process')
            $Capabilities = @{ HostName = $Host.Name; InputRedirected = [Console]::IsInputRedirected; OutputRedirected = [Console]::IsOutputRedirected;
                               ErrorRedirected = [Console]::IsErrorRedirected; NoColorPresent = $environment.Contains('NO_COLOR');
                               PlainOutput = $env:PLAIN_OUTPUT; Term = $env:TERM; Windows = ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT); VirtualTerminal = $false; SourceTree = ($env:IS_SOURCETREE_RUNTIME -eq '1') }
            if ($null -ne $Host.UI.PSObject.Properties['SupportsVirtualTerminal']) { $Capabilities.VirtualTerminal = $Host.UI.SupportsVirtualTerminal }
            foreach ($key in $environment.Keys) { if ([string]$key -match '^(?i:SOURCE_?TREE)') { $Capabilities.SourceTree = $true; break } }
        } catch { return $false }
    }
    return ($Capabilities.HostName -eq 'ConsoleHost' -and -not $Capabilities.InputRedirected -and -not $Capabilities.OutputRedirected -and
            -not $Capabilities.ErrorRedirected -and -not $Capabilities.NoColorPresent -and $Capabilities.PlainOutput -ne '1' -and
            $Capabilities.Term -ine 'dumb' -and (-not [string]::IsNullOrEmpty($Capabilities.Term) -or ($Capabilities.Contains('Windows') -and $Capabilities.Windows)) -and -not $Capabilities.SourceTree -and $Capabilities.VirtualTerminal)
}
# Older hosts keep native colors without sending unsupported bold escape sequences.
function Test-JobsEnterChoiceBold {
    $property = $Host.UI.PSObject.Properties['SupportsVirtualTerminal']
    return ($null -ne $property -and [bool]$property.Value)
}
# 识别展示地址边界，保留查询、编码与配对括号。
function Get-JobsUrlRanges {
    param([string]$Text)
    $pattern = '[A-Za-z][A-Za-z0-9+.-]*://[^\s<>"''\x1b]+'
    $punctuation = '，。；：！？、（）【】《》「」『』“”‘’'
    $offset = 0
    while ($offset -lt $Text.Length) {
        $match = [regex]::Match($Text.Substring($offset), $pattern)
        if (-not $match.Success) { break }
        $start = $offset + $match.Index
        $url = $match.Value
        foreach ($mark in $punctuation.ToCharArray()) {
            $at = $url.IndexOf($mark)
            if ($at -ge 0) { $url = $url.Substring(0, $at) }
        }
        while ($url.Length) {
            $last = $url.Substring($url.Length - 1, 1)
            $unmatched = $false
            foreach ($pair in @(@('(', ')'), @('[', ']'), @('{', '}'))) {
                if ($last -eq $pair[1] -and ([regex]::Matches($url, [regex]::Escape($pair[1]))).Count -gt ([regex]::Matches($url, [regex]::Escape($pair[0]))).Count) { $unmatched = $true }
            }
            if ('. , ; : ! ?'.Split(' ') -contains $last -or $unmatched) { $url = $url.Substring(0, $url.Length - 1) }
            else { break }
        }
        [pscustomobject]@{ Start = $start; End = $start + $url.Length }
        $offset = $start + $url.Length
    }
}
# 给可见地址标绿下划线，并恢复原SGR上下文。
function Format-JobsUrlText {
    param([AllowEmptyString()][string]$Text, [switch]$Color)
    $control = '\x1b\][^\x1b\x07]*(?:\x07|\x1b\\)|\x1b\[[0-?]*[ -/]*[@-~]'
    $sgr = '\x1b\[[0-9;:]*m'
    $value = [regex]::Replace($Text, $control, {
        param($match)
        if ($Color -and $match.Value -match ('^' + $sgr + '$')) { return $match.Value }
        return ''
    })
    if (-not $Color) { return $value }
    $styles = @{}; $visible = New-Object Text.StringBuilder; $offset = 0
    foreach ($match in [regex]::Matches($value, $sgr)) {
        [void]$visible.Append($value.Substring($offset, $match.Index - $offset))
        $index = $visible.Length
        if (-not $styles.ContainsKey($index)) { $styles[$index] = '' }
        $styles[$index] += $match.Value
        $offset = $match.Index + $match.Length
    }
    [void]$visible.Append($value.Substring($offset))
    $plain = $visible.ToString(); $starts = @{}; $ends = @{}
    # 仅在显示层为退出码数字着色，保留原样式和纯文本日志。
    $exitStarts = @{}; $exitEnds = @{}
    foreach ($match in [regex]::Matches($plain, '(?i)(?:退出[码碼]|exit[ -]?code)[ \t]*(?:[：:=为][ \t]*)?([+-]?[0-9]+)(?![0-9]|\.[0-9]|[a-z_])')) {
        $number = $match.Groups[1]
        $exitStarts[$number.Index] = if ($number.Value -match '^[+-]?0+$') { '[1;32m' } else { '[1;31m' }
        $exitEnds[$number.Index + $number.Length - 1] = $true
    }
    foreach ($range in @(Get-JobsUrlRanges $plain)) { $starts[$range.Start] = $true; $ends[$range.End - 1] = $true }
    $escape = [string][char]27; $active = ''; $inUrl = $false; $output = New-Object Text.StringBuilder
    for ($index = 0; $index -le $plain.Length; $index++) {
        if ($styles.ContainsKey($index)) {
            $tokens = $styles[$index]; [void]$output.Append($tokens)
            foreach ($match in [regex]::Matches($tokens, $sgr)) {
                $token = $match.Value; $code = $token.Substring(2, $token.Length - 3)
                $fields = $code.Split(';'); $reset = $code -eq ''
                for ($item = 0; $item -lt $fields.Count; $item++) {
                    if ($fields[$item] -eq '0') { $reset = $true }
                    if (@('38', '48', '58') -contains $fields[$item] -and $item + 1 -lt $fields.Count) {
                        if ($fields[$item + 1] -eq '2') { $item += 4 }
                        elseif ($fields[$item + 1] -eq '5') { $item += 2 }
                    }
                }
                if ($reset) { $active = '' }
                $active += $token
            }
            if ($inUrl) { [void]$output.Append($escape + '[32;4m') }
        }
        if ($index -eq $plain.Length) { break }
        if ($starts.ContainsKey($index)) { [void]$output.Append($escape + '[32;4m'); $inUrl = $true }
        if (!$inUrl -and $exitStarts.ContainsKey($index)) { [void]$output.Append($escape + $exitStarts[$index]) }
        [void]$output.Append($plain[$index])
        if (!$inUrl -and $exitEnds.ContainsKey($index)) { [void]$output.Append($escape + '[0m' + $active) }
        if ($ends.ContainsKey($index)) { [void]$output.Append($escape + '[0m' + $active); $inUrl = $false }
    }
    return $output.ToString()
}
# 按现行询问规则合成展示字符串，保持输入原文。
function Format-JobsDisplayText {
    param([AllowEmptyString()][string]$Text, [switch]$Question, [switch]$Color, [string]$BaseStyle = '')
    if (-not $Color) { return (Format-JobsUrlText $Text) }

    $escape = [string][char]27
    if ($Question) {
        $plain = Format-JobsUrlText $Text
        if ($plain.Length -eq 0) { return $plain }
        if ($plain -match '(?i)(?:退出[码碼]|exit[ -]?code)[ \t]*(?:[：:=为][ \t]*)?([+-]?[0-9]+)(?![0-9]|\.[0-9]|[a-z_])') {
            return Format-JobsUrlText ($escape + '[1;31m' + $plain + $escape + '[0m') -Color
        }
        return ($escape + '[1;31m' + $plain + $escape + '[0m')
    }

    $rendered = Format-JobsUrlText ($BaseStyle + $Text) -Color
    if ($BaseStyle) { $rendered += $escape + '[0m' }
    return $rendered
}
# 按调用者明确指定的ConsoleColor计算临时展示色。
function Get-JobsDisplayBaseStyle {
    param([Collections.IDictionary]$Parameters)
    $codes = @{ Black=30; DarkBlue=34; DarkGreen=32; DarkCyan=36; DarkRed=31; DarkMagenta=35; DarkYellow=33; Gray=37; DarkGray=90; Blue=94; Green=92; Cyan=96; Red=91; Magenta=95; Yellow=93; White=97 }
    $style = ''; $escape = [string][char]27
    if ($Parameters.ContainsKey('ForegroundColor')) { $style += $escape + '[' + $codes[[string]$Parameters.ForegroundColor] + 'm' }
    if ($Parameters.ContainsKey('BackgroundColor')) { $style += $escape + '[' + ($codes[[string]$Parameters.BackgroundColor] + 10) + 'm' }
    return $style
}
# 只在人类控制台渲染问句与URL，信息流和日志保持纯文本。
function Write-JobsEnterChoiceText {
    [CmdletBinding()]
    param([Parameter(Position=0)][AllowNull()][object]$Object, [switch]$NoNewline, [ConsoleColor]$ForegroundColor, [ConsoleColor]$BackgroundColor, [object]$Separator = ' ', [switch]$Question)
    $text = if ($Object -is [array]) { $Object -join [string]$Separator } else { [string]$Object }
    $plain = Format-JobsUrlText $text
    if (-not (Test-JobsEnterChoiceColor)) { Write-Host $plain -NoNewline:$NoNewline; return }
    $baseStyle = Get-JobsDisplayBaseStyle $PSBoundParameters
    $rendered = Format-JobsDisplayText $text -Question:$Question -Color -BaseStyle $baseStyle
    $message = New-Object Management.Automation.HostInformationMessage
    $message.Message = $plain
    $message.NoNewLine = [bool]$NoNewline
    if ($PSBoundParameters.ContainsKey('ForegroundColor')) { $message.ForegroundColor = $ForegroundColor }
    if ($PSBoundParameters.ContainsKey('BackgroundColor')) { $message.BackgroundColor = $BackgroundColor }
    Write-Information -MessageData $message -Tags 'JobsDisplay' -InformationAction SilentlyContinue
    [Console]::Write($rendered)
    if (-not $NoNewline) { [Console]::WriteLine() }
}
# Delegate the original reader, including secure input and EOF behavior, after prompt display.
function Read-JobsEnterChoiceHost {
    [CmdletBinding()]
    param([Parameter(Position=0)][string]$Prompt, [switch]$AsSecureString, [switch]$MaskInput)
    if (-not (Test-JobsEnterChoiceColor)) {
        $plainArguments = @{}
        foreach ($key in $PSBoundParameters.Keys) { $plainArguments[$key] = $PSBoundParameters[$key] }
        if ($plainArguments.ContainsKey('Prompt')) { $plainArguments.Prompt = Format-JobsUrlText $Prompt }
        return (Read-Host @plainArguments)
    }
    Write-JobsEnterChoiceText ($Prompt + ': ') -NoNewline -Question
    $readerArguments = @{}
    foreach ($key in $PSBoundParameters.Keys) {
        if ($key -ne 'Prompt') { $readerArguments[$key] = $PSBoundParameters[$key] }
    }
    return (Read-Host @readerArguments)
}

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'Common.psm1') -DisableNameChecking
. (Resolve-JobsScriptLayoutPath (Join-Path $PSScriptRoot 'SdkDownloadOutput.ps1'))
Import-Module (Join-Path $PSScriptRoot 'ProjectSetupProgress.psm1') -DisableNameChecking
. (Resolve-JobsScriptLayoutPath (Join-Path $PSScriptRoot 'ProjectSetupRun.ps1'))
. (Resolve-JobsScriptLayoutPath (Join-Path $PSScriptRoot 'ProjectDependencies.ps1'))
. (Resolve-JobsScriptLayoutPath (Join-Path $PSScriptRoot 'ProjectSetupToolchains.ps1'))
. (Resolve-JobsScriptLayoutPath (Join-Path $PSScriptRoot 'ProjectDependencyArchive.ps1'))

# 输出脱敏来源和步骤，同时保留本次运行日志。
function Write-JobsSetupMessage {
    param([string]$Message, [switch]$AuditOnly, [switch]$Success, [switch]$Warning, [string]$HighlightPath, [switch]$Running)
    $Message = $Message -replace '\x1b\][^\x07]*(?:\x07|\x1b\\)', '' -replace '\x1b\[[0-?]*[ -/]*[@-~]', ''
    $Message = $Message -replace '(?i)([a-z][a-z0-9+.-]*://)[^\s/@]+@', '$1***@' -replace '(?i)(https?://[^\s?#]+)[?#][^\s]*', '$1?[已省略]' -replace '(?im)((?:token|password|secret|authorization)\s*[:=]\s*)\S+', '$1[已省略]'
    $safe = $Message -replace '(?i)(https?://)[^\s/@]+@', '$1***@'
    $safe = $safe -replace '(?i)(https?://[^\s?#]+)[?#][^\s]*', '$1?[已省略]'
    $safe = $safe -replace '(?im)((?:token|password|secret|authorization)\s*[:=]\s*)\S+', '$1[已省略]'
    if (-not $AuditOnly) {
        if ($Warning) { Write-JobsEnterChoiceText $safe -ForegroundColor Red }
        elseif ($Running) { Write-JobsEnterChoiceText $safe -ForegroundColor Yellow }
        elseif ($Success) { Write-JobsEnterChoiceText $safe -ForegroundColor Green }
        elseif ($HighlightPath -and $safe.Contains($HighlightPath) -and (Test-JobsEnterChoiceColor)) {
            $offset = $safe.IndexOf($HighlightPath, [StringComparison]::Ordinal)
            Write-JobsEnterChoiceText $safe.Substring(0, $offset) -NoNewline
            Write-JobsEnterChoiceText $HighlightPath -ForegroundColor Blue -NoNewline
            Write-JobsEnterChoiceText $safe.Substring($offset + $HighlightPath.Length)
        }
        else { Write-JobsEnterChoiceText $safe }
    }
    if (Get-Variable SetupLog -Scope Script -ErrorAction SilentlyContinue) { [IO.File]::AppendAllText($script:SetupLog, $safe + [Environment]::NewLine, (New-Object Text.UTF8Encoding($true))) }
}
# 使用参数数组执行工具；BAT 通过固定环境载体进入 CMD。
function Invoke-JobsSetupProcess {
    param([string]$File, [string[]]$Arguments = @(), [string]$Directory, [int]$TimeoutSeconds = 120)
    $sdk = [IO.Path]::GetFileName($File) -match '^(flutter|dart)(\.(bat|cmd|exe))?$' -and $Arguments.Count -gt 0 -and $Arguments[0] -in @('--version','precache')
    if ($sdk) {
        return Invoke-JobsSdkAcquire -Label ('SDK 初始化：' + $File + ' ' + ($Arguments -join ' ')) -Operation {
            if ([IO.Path]::GetExtension($File) -in @('.bat','.cmd')) { $start = New-JobsSetupBatchStart (Join-Path ([Environment]::GetFolderPath('System')) 'cmd.exe') $File $Arguments $Directory }
            else { $start=New-Object Diagnostics.ProcessStartInfo; $start.FileName=$File; $start.Arguments=(@($Arguments|ForEach-Object{Quote-JobsArgument $_})-join ' '); $start.WorkingDirectory=$Directory }
            $machine=$env:JOBS_SETUP_SESSION -and ('Jobs.SetupDisplay' -as [type]) -and
                [IO.Path]::GetFileName($File) -match '^flutter(\.(bat|cmd|exe))?$' -and '--version' -in $Arguments -and '--machine' -in $Arguments
            if ($machine) { [Jobs.SetupDisplay]::FlutterVersion=$true }
            try { $result = Invoke-JobsSdkLiveProcess $start ([Math]::Max(120,$TimeoutSeconds)) -Sanitize -Acquisition }
            finally { if ($machine) { [Jobs.SetupDisplay]::FlutterVersion=$false } }
            if ($result.ExitCode -eq 0 -and [IO.Path]::GetFileName($File) -match '^flutter(\.(bat|cmd|exe))?$' -and $Arguments[0] -ceq '--version') {
                $root = Split-Path -Parent (Split-Path -Parent $File)
                if (-not [IO.File]::Exists((Join-Path $root 'bin/cache/dart-sdk/bin/dart.exe'))) { throw 'Flutter 返回成功但同源 Dart SDK 尚未完整获取。' }
            }
            return $result
        }
    }
    return Invoke-JobsSetupProcessOnce $File $Arguments $Directory $TimeoutSeconds
}
function Invoke-JobsSetupProcessOnce {
    param([string]$File, [string[]]$Arguments = @(), [string]$Directory, [int]$TimeoutSeconds = 120, [switch]$SdkAcquisitionAttempt, [switch]$AllowInstallerExitCodes)
    if ($File -match '["\x00-\x1f]') { throw '工具路径含不支持的字符。' }
    if ([IO.Path]::GetExtension($File) -in @('.bat', '.cmd')) {
        if (@($Arguments | Where-Object { $_ -match '["\x00-\x1f]' }).Count) { throw 'BAT 参数含双引号或控制字符。' }
        $cmd = Join-Path ([Environment]::GetFolderPath('System')) 'cmd.exe'
        $start = New-JobsSetupBatchStart $cmd $File $Arguments $Directory
        $result = Invoke-JobsSetupBatch $start $TimeoutSeconds
    } elseif ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
        $start=New-Object Diagnostics.ProcessStartInfo
        $start.FileName=$File;$start.Arguments=(@($Arguments|ForEach-Object{Quote-JobsArgument $_})-join ' ');$start.WorkingDirectory=$Directory
        if ($SdkAcquisitionAttempt) { $result=Invoke-JobsSdkLiveProcess $start $TimeoutSeconds -Sanitize -Acquisition } else { $result=Invoke-JobsSetupLiveProcess $start $TimeoutSeconds }
    } else { $result = Invoke-JobsProcess -FilePath $File -Arguments $Arguments -WorkingDirectory $Directory -TimeoutSeconds $TimeoutSeconds }
    if ($result.StdOut) { Write-JobsSetupMessage $result.StdOut.TrimEnd() -AuditOnly:([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) }
    if ($result.StdErr) { Write-JobsSetupMessage $result.StdErr.TrimEnd() -AuditOnly:([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) }
    if ($result.ExitCode -ne 0 -and -not $AllowInstallerExitCodes) {
        $failure = [System.InvalidOperationException]::new(('工具失败：{0}，退出码 {1}' -f $File, $result.ExitCode))
        if ($Arguments.Count -and $Arguments[0] -ceq 'help') {
            $detail = $result.StdOut + "`n" + $result.StdErr
            if ($result.ExitCode -in @(129,130,137,143,1223,-1073741510) -or $detail -match 'Build cancell?ed|已取消') {
                throw [OperationCanceledException]::new('已取消 Gradle 插件解析，退出码 ' + $result.ExitCode)
            }
            $failure.Data['NetworkFailure'] = Test-JobsSetupNetworkFailure $detail
        }
        throw $failure
    }
    return $result
}
# CMD 命令行保持原生引号，不再套一层 Win32 argv 转义。
function New-JobsSetupBatchStart {
    param([string]$Cmd, [string]$File, [string[]]$Arguments, [string]$Directory)
    $start = New-Object Diagnostics.ProcessStartInfo
    $start.FileName = $Cmd
    $placeholders = @()
    for ($index=0; $index -lt $Arguments.Count; $index++) {
        $name = 'JOBS_SETUP_ARGUMENT_' + $index
        $start.EnvironmentVariables[$name] = $Arguments[$index]
        $placeholders += ('"%' + $name + '%"')
    }
    $start.Arguments = '/d /v:off /s /c ""%JOBS_SETUP_TOOL%" ' + ($placeholders -join ' ') + '"'
    $start.EnvironmentVariables['JOBS_SETUP_TOOL'] = $File
    $start.WorkingDirectory = $Directory
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardOutputEncoding = New-Object Text.UTF8Encoding($false)
    $start.StandardErrorEncoding = New-Object Text.UTF8Encoding($false)
    return $start
}
# 同时排空输出；超时只停止本次 CMD/Flutter/Gradle 子树。
function Invoke-JobsSetupBatch {
    param($Start, [int]$TimeoutSeconds)
    return Invoke-JobsSetupLiveProcess $Start $TimeoutSeconds
}
# Gradle 常把对端断连也包装为 SSLHandshakeException，优先排除需要人工处理的错误。
function Test-JobsSetupNetworkFailure {
    param([string]$Text)
    if ($Text -match 'cancelled|canceled|已取消|Unauthorized|Forbidden|Authentication failed|credentials|PKIX|certificate|CertPath|trust anchor|hostname verification|handshake_failure|protocol_version|权限|证书' -or
        $Text -match '(?:HTTP[\d./]*|status(?: code)?|response code)\s*[:=]?\s*4(?!08|29)\d\d\b|\b404 Not Found|Could not find |version.+(?:not found|does not exist)|incompatible (?:version|class|plugin|Java|Kotlin)|requires Java|Unsupported class file|Compilation failed|syntax error|access denied|permission denied|read-only file system|no space left|disk.+full|verification failed|checksum mismatch|磁盘空间不足') { return $false }
    $requests = [regex]::Matches($Text,'(?i)Could not (?:GET|HEAD|get resource)\s+[''"]?(https?://[^\s''"]+)')
    if (-not $requests.Count) { return $false }
    foreach ($request in $requests) {
        if ($request.Groups[1].Value -notmatch '^https://(?:(?:repo\.maven\.apache\.org|repo1\.maven\.org)/maven2/|dl\.google\.com/(?:dl/)?android/maven2/|maven\.google\.com/|plugins\.gradle\.org/m2/|maven\.aliyun\.com/repository/(?:google|public|gradle-plugin)/)') { return $false }
    }
    return $Text -match 'Remote host terminated the handshake|Connection (?:reset|refused|timed out)|(?:read|connect) timed? out|SocketTimeoutException|UnknownHostException|Could not resolve host|Temporary failure in name resolution|Network is unreachable|(?:HTTP[\d./]*|status(?: code)?)\s*[:=]?\s*(?:408|429|500|502|503|504)\b|连接超时'
}
# 验证目标是普通目录，避免配置/归档写入穿过链接。
function Assert-JobsSetupDirectory {
    param([string]$Path)
    if (-not [IO.Path]::IsPathRooted($Path)) { throw '必须提供绝对目录。' }
    $current = New-Object IO.DirectoryInfo ([IO.Path]::GetFullPath($Path))
    while ($null -ne $current) {
        if ($current.Exists -and ($current.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw ('目录含链接或联接：' + $current.FullName) }
        $current = $current.Parent
    }
}
# 拒绝链接配置，读取前后都保留明确边界。
function Assert-JobsSetupFile {
    param([string]$Path)
    Assert-JobsSetupDirectory (Split-Path -Parent $Path)
    if (Test-Path -LiteralPath $Path) {
        $item = Get-Item -LiteralPath $Path -Force
        if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw ('配置必须是普通文件：' + $Path) }
    }
}
# 首个菜单前验证 fzf，不因选择系统模式强制安装 FVM。
function Get-JobsSetupFzf {
    param([string]$Project)
    return Ensure-JobsFzf
}
# 根层左键只离开当前选择器，不重新执行平台准备、下载或写入。
function Wait-JobsSetupMenu {
    param([scriptblock]$ReadKey={ [Console]::ReadKey($true) })
    $prompt='已返回菜单入口。按回车重新进入菜单，Esc / Ctrl+C 取消本次配置。'
    Invoke-JobsSetupDecision $prompt {
        Write-JobsSetupMessage $prompt
        while ($true) {
            $key=& $ReadKey
            if ($key.Key -eq 'Enter') { return }
            if ($key.Key -eq 'Escape' -or [int]$key.KeyChar -eq 3) {
                throw [OperationCanceledException]::new('已取消选择，后续步骤未执行。')
            }
        }
    }
}
# 单选支持真实左键回上一层，取消不会返回默认项。
function Select-JobsSetupChoice {
    param([string]$Fzf, [string]$Title, [string[]]$Choices, [switch]$Back, [switch]$RequireConfirmation)
    while ($true) {
        $selection = Select-JobsFzfItems -Title $Title -Items $Choices -Child -RequireConfirmation:$RequireConfirmation
        if ($selection.Action -cne 'back') { break }
        if ($Back) { return $null }
        Write-JobsEnterChoiceText ("Flutter 工程配置｜" + $Title) -ForegroundColor Green
        Write-JobsEnterChoiceText '返回时保留已完成的步骤。按回车重新选择，Ctrl+C 可取消。' -ForegroundColor Green
        do {
            $reply = Read-JobsEnterChoiceHost '按回车继续'
            if ($null -eq $reply) { throw [OperationCanceledException]::new('已取消选择。') }
        } until ($reply.Length -eq 0)
    }
    if ($selection.Action -cne 'selected') { throw [OperationCanceledException]::new('已取消选择，后续步骤未执行。') }
    return $selection.Items[0]
}
# 复用已有管理器；文本FVM先补实际Dart运行时，取消不作为版本未知处理。
function Get-JobsSetupManagerVersion {
 param([ValidateSet('fvm','jenv')][string]$Manager,[string]$Project)
 if($Manager-ceq'fvm'){
  $tool=$null
  foreach($name in @('fvm.exe','fvm.bat','fvm.cmd')){if(-not$tool){$tool=Find-JobsExecutable $name}}
  $pointer=Join-Path (Get-JobsInstallRoot) 'tools/fvm-path.txt'
  if(-not$tool-and[IO.File]::Exists($pointer)){$candidate=[IO.File]::ReadAllText($pointer).Trim();if([IO.File]::Exists($candidate)){$tool=$candidate}}
  if($tool){
   try{
    Import-JobsSdkDownloadRoute
    $runtimeEnvironment=Get-JobsSdkRouteEnvironment
    Initialize-JobsSdkFvmRuntime $tool $Project $runtimeEnvironment
    $text=Read-JobsSdkLocalToolMetadata $tool @('--version') $Project $runtimeEnvironment
    if($text-match'(?m)(?:FVM\s+)?v?(\d+\.\d+\.\d+(?:[-+][A-Za-z0-9.]+)?)'){return 'FVM '+$Matches[1]}
   }catch [OperationCanceledException]{throw}
   catch [Management.Automation.PipelineStoppedException]{throw}
   catch{}
  }
  return 'FVM 版本未检测'
 }
 $cache=Join-Path (Get-JobsInstallRoot) 'toolchains/JEnv-for-Windows'
 $main=Join-Path $cache 'src/jenv.ps1';$revision='';$version='版本未检测'
 if([IO.File]::Exists($main)){$source=[IO.File]::ReadAllText($main);if($source-match'(?im)^\s*\$JENV_VERSION\s*=\s*["'']([^"'']+)["'']'){$version=$Matches[1]}}
 $git=Find-JobsExecutable 'git.exe'
 if($git-and[IO.Directory]::Exists((Join-Path $cache '.git'))){try{$probe=Invoke-JobsSetupProcess $git @('rev-parse','HEAD') $cache 30;if($probe.StdOut.Trim()-match'^[a-fA-F0-9]{40,64}$'){$revision=' @'+$probe.StdOut.Trim()}}catch{}}
 return 'jEnv Windows '+$version+$revision
}
# 检查同源 Flutter 与 Dart 实际可运行。
function Get-JobsSetupFlutter {
    param([string]$Path, [string]$Project, [string]$Mode, [switch]$PubDisplay)
    $root = Split-Path -Parent (Split-Path -Parent $Path)
    $dart = Join-Path $root 'bin/cache/dart-sdk/bin/dart.exe'
    if (-not [IO.File]::Exists($Path)) { throw 'Flutter SDK 缺少 bin/flutter，无法启动 SDK 自举。' }
    $terminalOut = $null
    if ($PubDisplay) {
        Write-JobsSetupMessage ('Flutter 命令：' + $Path) -HighlightPath $Path
        Write-JobsSetupMessage '▶ 开始：检查项目 Flutter SDK' -Running
        # SDK 的原始管道负责解析和记录，只有版本探测的终端副本需要配色。
        if (Test-JobsEnterChoiceColor) {
            try {
                if (-not ('Jobs.SetupDisplay' -as [type])) { Add-Type -Path (Join-Path $PSScriptRoot 'ProjectSetupProcess.cs') }
                $terminalOut = [Console]::Out
                [Console]::SetOut([Jobs.SetupDisplay]::new($terminalOut, $true))
            } catch { Write-Verbose '当前终端无法启用版本配色，继续输出纯文本。' }
        }
    }
    try { $probe = Invoke-JobsSetupProcess $Path @('--version','--machine') $Project }
    finally { if ($terminalOut) { [Console]::SetOut($terminalOut) } }
    $json=$probe.StdOut;$first=$json.IndexOf('{');$last=$json.LastIndexOf('}')
    if($first-lt0-or$last-le$first){throw 'Flutter --version --machine 未返回版本 JSON。'}
    $versions=$json.Substring($first,$last-$first+1)|ConvertFrom-Json
    foreach($name in @('frameworkVersion','dartSdkVersion')){if($null-eq$versions.PSObject.Properties[$name]-or$versions.$name-isnot[string]-or[string]::IsNullOrWhiteSpace($versions.$name)){throw 'Flutter 版本 JSON 缺少实际 Flutter / Dart SDK 版本。'}}
    if ($PubDisplay) {
        Write-JobsSetupMessage '✔ 完成：检查项目 Flutter SDK' -Success
        Write-JobsSetupMessage '▶ 开始：检查项目 Dart runtime' -Running
    }
    $dartProbe=Invoke-JobsSetupProcess $dart @('--version') $Project
    if(($dartProbe.StdOut+$dartProbe.StdErr)-notmatch'Dart SDK version:\s*([^\s]+)'){throw '同源 Dart SDK 未返回实际版本。'}
    $dartVersion=$Matches[1]
    if ($PubDisplay) { Write-JobsSetupMessage '✔ 完成：检查项目 Dart runtime' -Success }
    $architecture=if(($dartProbe.StdOut+$dartProbe.StdErr)-match 'on\s+["'']?(windows_[A-Za-z0-9_-]+)'){$Matches[1]}else{'unknown'}
    $manager=if($Mode-ceq'fvm'){Get-JobsSetupManagerVersion 'fvm' $Project}else{'FVM 不适用（系统模式）'}
    return [pscustomobject]@{Mode=$Mode;Flutter=$Path;Dart=$dart;Root=$root;FrameworkVersion=$versions.frameworkVersion;DartVersion=$dartVersion;Architecture=$architecture;VersionText=('Flutter '+$versions.frameworkVersion+' / Dart '+$dartVersion+' / '+$manager)}
}
# FVM 为默认首项，系统模式可选择现有 SDK 或由官方归档安装。
function Select-JobsSetupFlutter {
    param([string]$Project, [string]$Fzf, [string]$Platform)
    :management while ($true) {
        $mode = Select-JobsSetupChoice $Fzf 'Flutter 管理方式' @('FVM（推荐，项目隔离）','系统 Flutter（本次使用，不改全局）')
        if ($mode.StartsWith('FVM')) {
            while ($true) {
                $choice = Select-JobsSetupChoice $Fzf '项目 FVM' @('安装/切换项目 Flutter SDK','复用当前项目 FVM SDK') -Back
                if ($null -eq $choice) { continue management }
                $manager = Import-Module (Join-Path $PSScriptRoot 'Actions/sdk-manage/Scripts/Action.psm1') -PassThru -DisableNameChecking
                if ($choice.StartsWith('安装')) {
                    $navigation=@{Back=$false}
                    & $manager {
                        param($p,$menu)
                        Invoke-JobsFlutterVersionAction -Directory $p -RequireCompletion -SetupMenu $menu
                    } $Project $navigation
                    if ($navigation.Back) { continue }
                }
                break
            }
            $path = Join-Path $Project '.fvm/flutter_sdk/bin/flutter.bat'
            $config = & $manager { param($p) Get-JobsProjectFvmConfig $p } $Project
            $pin = if ($config.PSObject.Properties['flutter']) { [string]$config.flutter } else { '' }
            if ($pin -cnotmatch '^\d+\.\d+\.\d+(?:[-+][A-Za-z0-9.+-]+)?$') { return Get-JobsSetupFlutter $path $Project 'fvm' }
            if ([IO.File]::Exists($path)) {
                $actual = Get-JobsSetupFlutter $path $Project 'fvm'
                if ($actual.FrameworkVersion -ceq $pin) { return $actual }
            }
            Write-JobsSetupMessage ('正在按项目固定版本恢复 FVM 绑定：'+$pin)
            & $manager { param($p,$version) Invoke-JobsFlutterVersionAction -Directory $p -DeclaredVersion $version -RequireCompletion } $Project $pin
            $actual = Get-JobsSetupFlutter $path $Project 'fvm'
            if ($actual.FrameworkVersion -cne $pin) { throw ('恢复 FVM 绑定后实测 Flutter 仍不是 '+$pin) }
            return $actual
        }
        $options = @('手动指定现有 Flutter SDK 目录','从 Flutter 官方归档安装 SDK 到用户缓存')
        $system = Find-JobsExecutable 'flutter.bat'
        if ($system -and $system -notmatch '[\\/]\.fvm[\\/]|[\\/]fvm[\\/]default[\\/]') { $options = @('使用 PATH 中的 Flutter：' + $system) + $options }
        while ($true) {
            $choice = Select-JobsSetupChoice $Fzf '系统 Flutter' $options -Back
            if ($null -eq $choice) { continue management }
            if ($choice.StartsWith('使用 PATH')) { return Get-JobsSetupFlutter $system $Project 'system' }
            if ($choice.StartsWith('手动')) {
                $sdk = (Read-JobsSetupInput '输入 Flutter SDK 根目录（空输入取消）' sdk.flutter).Trim().Trim('"')
                if (-not $sdk) { throw '已取消。' }
                return Get-JobsSetupFlutter (Join-Path $sdk 'bin/flutter.bat') $Project 'system'
            }
            $sdk = Install-JobsSetupFlutter $Project $Fzf
            if ($null -ne $sdk) { return $sdk }
        }
    }
}
# 保留自定义 Wrapper 和显式选择，自动模式只切换已知归档并核验 SHA-256。
function Get-JobsSetupArchiveSources {
    param([string[]]$Urls,[string]$Sha256,[switch]$AutoGradle)
    if ($Sha256 -notmatch '^[a-fA-F0-9]{64}$' -or !$Urls.Count) { return $Urls }
    if ($AutoGradle -and $Urls[0] -cmatch '^https://(?:services|downloads)\.gradle\.org/distributions/(gradle-[0-9]+\.[0-9]+(?:\.[0-9]+)?-(?:all|bin)\.zip)$') {
        $candidate = 'https://mirrors.cloud.tencent.com/gradle/' + $Matches[1]
    } elseif ($Urls[0] -cmatch '^https://nodejs\.org/dist/(v[0-9]+\.[0-9]+\.[0-9]+/node-v[0-9]+\.[0-9]+\.[0-9]+-win-(?:x64|arm64)\.zip)$') {
        $candidate = 'https://cdn.npmmirror.com/binaries/node/' + $Matches[1]
    } else { return $Urls }
    $Urls = @($Urls | Where-Object { $_ -cne $candidate })
    $direct = $Urls
    Import-JobsSdkDownloadRoute
    $environment = Get-JobsSdkRouteEnvironment
    $policy = Get-JobsSdkRoutePolicy $Urls[0] $environment
    $region = Get-JobsSdkRegion $environment $policy.Proxies[0]
    if ($region -ceq 'CN') { $direct += $candidate }
    $requests = foreach ($url in $direct) {
        [pscustomobject]@{ Uri=$url; Proxy=$policy.Proxies[0]; Kind='archive' }
    }
    $dir = Join-Path ([IO.Path]::GetTempPath()) ('JobsGradleProbe-' + [guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($dir)
    try {
        $valid = @(Invoke-JobsSdkRouteProbeBatch $requests $environment $dir | ForEach-Object { ConvertFrom-JobsSdkRouteProbe $_ } | Where-Object { $_.Valid })
    } finally { if ([IO.Directory]::Exists($dir)) { [IO.Directory]::Delete($dir,$true) } }
    if (!$valid.Count) { return $Urls }
    $ranked = foreach ($probe in $valid) {
        $preferred = ($region -ceq 'CN') -eq ($probe.Request.Uri -ceq $candidate)
        $rank = if ($region -ceq 'unknown') { 0 } elseif ($probe.Metrics[6] -lt 131072) { 2 } elseif ($preferred) { 0 } else { 1 }
        [pscustomobject]@{ Url=$probe.Request.Uri; Rank=$rank; Score=$probe.Score }
    }
    $order = @($ranked | Sort-Object Rank,Score | ForEach-Object { $_.Url })
    return @($order + $Urls | Select-Object -Unique)
}

# 来源逐轮轮换；每条来源保留独立续传文件，成功或用户中断才结束。
function Receive-JobsSetupFile {
    param([string[]]$Urls, [string]$Destination, [int]$TimeoutSeconds = 600, [string]$Sha256 = '', [switch]$AutoGradle)
    if (-not $Urls.Count -or @($Urls | Where-Object { $_ -cnotmatch '^https://[^\s]+$' }).Count) { throw '只接受非空 HTTPS 下载源。' }
    $savedTls = [Net.ServicePointManager]::SecurityProtocol
    try {
        [Net.ServicePointManager]::SecurityProtocol = $savedTls -bor [Net.SecurityProtocolType]::Tls12
        return Invoke-JobsSdkAcquire -Label ('SDK/工具链文件：' + $Destination) -Operation {
            $routes = @(Get-JobsSetupArchiveSources $Urls $Sha256 -AutoGradle:$AutoGradle)
            for ($index=0; $index -lt $routes.Count; $index++) {
                $url = $routes[$index]
                $part = $Destination + '.source' + $index + '.part'
                Write-JobsSetupMessage ('下载来源：{0}；目标：{1}' -f $url,$Destination)
                try {
                    Receive-JobsSdkWebFile $url $part $TimeoutSeconds -SingleAttempt -ExpectedSha256 $Sha256
                    Move-Item -LiteralPath $part -Destination $Destination -Force
                    return $url
                } catch [Management.Automation.PipelineStoppedException] { throw }
                catch {
                    if ($_.Exception -is [UnauthorizedAccessException] -or $_.Exception.Message -match '已取消|access denied|permission denied|no space left|disk.+full') { throw }
                    Write-JobsSetupMessage ('此线路失败，保留续传文件：' + $_.Exception.Message)
                    if ($index -eq $routes.Count - 1) { throw }
                }
            }
        }
    } finally { [Net.ServicePointManager]::SecurityProtocol = $savedTls }
}
# 防止 ZIP 越界及链接文件写入当前用户缓存。
function Expand-JobsSetupZip {
    param([string]$Archive, [string]$Destination)
    Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($Archive)
    try {
        foreach ($entry in $zip.Entries) {
            if ($entry.FullName -match '(^[/\\]|(^|[/\\])\.\.([/\\]|$)|:)' -or (($entry.ExternalAttributes -shr 16) -band 61440) -eq 40960) { throw 'ZIP 含越界路径或链接。' }
        }
    } finally { $zip.Dispose() }
    Assert-JobsSetupDirectory $Destination
    [IO.Compression.ZipFile]::ExtractToDirectory($Archive, $Destination)
}
# 官方 Flutter 归档使用官方元数据摘要，独立系统安装不绑定 FVM。
function Install-JobsSetupFlutter {
    param([string]$Project, [string]$Fzf)
    $cache = Join-Path (Get-JobsInstallRoot) ('toolchains/flutter-' + [guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($cache)
    $metadata = Join-Path $cache 'releases.json'
    $sources=@('https://storage.googleapis.com/flutter_infra_release/releases')
    # 清单和归档统一交给 SdkDownloadRoute 按实际出口选路，外层不预置大陆地址。
    $manifestUrls=@($sources | ForEach-Object { $_+'/releases_windows.json' })
    [void](Receive-JobsSetupFile $manifestUrls $metadata 60)
    $manifest = Get-Content -LiteralPath $metadata -Raw -Encoding UTF8 | ConvertFrom-Json
    $choices = @($manifest.releases | Where-Object { $_.channel -ceq 'stable' -and $_.version -match '^\d+\.\d+\.\d+$' } | Select-Object -First 80)
    $labels = @($choices | ForEach-Object { $_.version + ' | ' + $_.archive })
    $selected = Select-JobsSetupChoice $Fzf '安装官方系统 Flutter（Stable）' $labels -Back
    if ($null -eq $selected) { return $null }
    $release = $choices[[array]::IndexOf($labels, $selected)]
    if ($release.archive -cnotmatch '^stable/windows/flutter_windows_[A-Za-z0-9.+_-]+\.zip$' -or $release.sha256 -cnotmatch '^[a-fA-F0-9]{64}$') { throw '官方 Flutter 归档元数据无效。' }
    $zip = Join-Path $cache 'flutter.zip'
    $archiveUrls=@($sources | ForEach-Object { $_+'/'+$release.archive })
    [void](Receive-JobsSetupFile $archiveUrls $zip 1800 -Sha256 $release.sha256)
    if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ine $release.sha256) { throw 'Flutter SHA-256 校验失败，未解压。' }
    Expand-JobsSetupZip $zip (Join-Path $cache 'sdk')
    return Get-JobsSetupFlutter (Join-Path $cache 'sdk/flutter/bin/flutter.bat') $Project 'system'
}
# 读取完整 JDK 的真实主版本，不能把只有 JRE 的路径当作 SDK。
function Get-JobsSetupJava {
    param([string]$JavaHome, [string]$Project)
    $java = Join-Path $JavaHome 'bin/java.exe'
    $javac = Join-Path $JavaHome 'bin/javac.exe'
    if (-not [IO.File]::Exists($java) -or -not [IO.File]::Exists($javac)) { throw ('不是完整 JDK：' + $JavaHome) }
    $result = Invoke-JobsSetupProcess $java @('-version') $Project 30
    $text = $result.StdOut + $result.StdErr
    if ($text -notmatch 'version\s+"(?:1\.)?(\d+)') { throw '无法读取 Java 主版本。' }
    $major = [int]$Matches[1]
    $runtime=if($text-match'version\s+"([^"]+)"'){$Matches[1]}else{'未检测'}
    $build=if($text-match'(?im)^.*Runtime Environment.*$'){$Matches[0].Trim()}else{''}
    $compiler = Invoke-JobsSetupProcess $javac @('-version') $Project 30
    if (($compiler.StdOut + $compiler.StdErr) -notmatch 'javac\s+(?:1\.)?(\d+)' -or [int]$Matches[1] -ne $major) { throw 'java 与 javac 主版本不一致，不能作为完整 JDK 使用。' }
    $compilerVersion=if(($compiler.StdOut+$compiler.StdErr)-match'javac\s+([^\s]+)'){$Matches[1]}else{'未检测'}
    return [pscustomobject]@{Home=[IO.Path]::GetFullPath($JavaHome);Major=$major;Java=$java;VersionText=('Java '+$runtime+' / javac '+$compilerVersion+' / '+$build).TrimEnd(' ','/')}
}
# 从已有 JDK、手动目录或官方 Temurin 安装中选择，左键回管理方式。
function Select-JobsSetupJava {
    param([string]$Project, [string]$Fzf)
    :management while ($true) {
        $mode = Select-JobsSetupChoice $Fzf 'Java 管理方式' @('jEnv（推荐，Windows 原生实现）','系统 Java（本次使用，不改全局）')
        $roots = @()
        if ($env:JAVA_HOME) { $roots += $env:JAVA_HOME }
        $command = Find-JobsExecutable 'java.exe'
        if ($command) { $roots += Split-Path -Parent (Split-Path -Parent $command) }
        foreach ($base in @($env:ProgramFiles, $env:LOCALAPPDATA)) {
            if (-not $base) { continue }
            foreach ($relative in @('Java','Eclipse Adoptium','Microsoft','Jobs/WindowsExtension/extensions/flutter-tools/toolchains')) {
                $parent = Join-Path $base $relative
                if ([IO.Directory]::Exists($parent)) { $roots += @(Get-ChildItem -LiteralPath $parent -Directory | ForEach-Object { $_.FullName }) }
            }
            $roots += Join-Path $base 'Android/Android Studio/jbr'
        }
        $jdkRoots = @($roots | Select-Object -Unique | Where-Object { [IO.File]::Exists((Join-Path $_ 'bin/java.exe')) -and [IO.File]::Exists((Join-Path $_ 'bin/javac.exe')) })
        $labels = @($jdkRoots | ForEach-Object { '使用 JDK：' + $_ }) + @('手动指定 JDK 目录','安装官方 Temurin JDK（用户缓存）')
        while ($true) {
        $choice = Select-JobsSetupChoice $Fzf '选择 Java SDK' $labels -Back
        if ($null -eq $choice) { continue management }
        if ($choice.StartsWith('手动')) { $jdk = (Read-JobsSetupInput '输入 JDK 根目录（空输入取消）' sdk.java).Trim().Trim('"'); if (-not $jdk) { throw '已取消。' } }
        elseif ($choice.StartsWith('安装')) { $jdk = Install-JobsSetupJava $Project $Fzf; if ($null -eq $jdk) { continue } }
        else { $jdk = $choice.Substring('使用 JDK：'.Length) }
        $java = Get-JobsSetupJava $jdk $Project
        $java | Add-Member -NotePropertyName Mode -NotePropertyValue $(if ($mode.StartsWith('jEnv')) { 'jenv' } else { 'system' })
        if ($java.Mode -eq 'jenv') { Set-JobsSetupJenv $Project $java.Home }
        return $java
        }
    }
}
# Temurin ZIP 遵循所选主版本，不一律安装最高 Java。
function Install-JobsSetupJava {
    param([string]$Project, [string]$Fzf)
    $version = Select-JobsSetupChoice $Fzf 'Temurin 主版本（须兼容工程 Gradle/AGP）' @('17','21','25','27','26','11','8') -Back
    if ($null -eq $version) { return $null }
    $architecture = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64' -or $env:PROCESSOR_ARCHITEW6432 -eq 'ARM64') { 'aarch64' } else { 'x64' }
    $cache = Join-Path (Get-JobsInstallRoot) ('toolchains/jdk-' + $version + '-' + [guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($cache)
    $metadata = Join-Path $cache 'temurin.json'
    $url = 'https://api.adoptium.net/v3/assets/latest/' + $version + '/hotspot?architecture=' + $architecture + '&image_type=jdk&os=windows&vendor=eclipse'
    [void](Receive-JobsSetupFile @($url) $metadata 60)
    $assets = Get-Content -LiteralPath $metadata -Raw -Encoding UTF8 | ConvertFrom-Json
    $selected = @($assets | Where-Object { $_.version.major -eq [int]$version -and $_.binary.os -ceq 'windows' -and $_.binary.architecture -ceq $architecture -and $_.binary.image_type -ceq 'jdk' })
    if ($selected.Count -ne 1) { throw '没有唯一匹配的官方 Temurin JDK；不自动改用其它架构或版本。' }
    $package = $selected[0].binary.package
    if ($package.link -cnotmatch '^https://github\.com/adoptium/temurin[0-9]+-binaries/releases/download/' -or $package.checksum -cnotmatch '^[a-fA-F0-9]{64}$') { throw 'Temurin 来源或 SHA-256 无效。' }
    $zip = Join-Path $cache 'jdk.zip'
    [void](Receive-JobsSetupFile @([string]$package.link) $zip 1200 -Sha256 $package.checksum)
    if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ine $package.checksum) { throw 'JDK SHA-256 校验失败，未安装。' }
    Expand-JobsSetupZip $zip (Join-Path $cache 'sdk')
    $roots = @(Get-ChildItem -LiteralPath (Join-Path $cache 'sdk') -Directory)
    if ($roots.Count -ne 1) { throw 'JDK ZIP 目录不唯一。' }
    $java = Get-JobsSetupJava $roots[0].FullName $Project
    if ($java.Major -ne [int]$version) { throw 'JDK 安装后版本复检失败。' }
    return $java.Home
}
# 复用 Windows 官方 jEnv 的 add/local 模块，避开会改全局 PATH 的主初始化。
function Set-JobsSetupJenv {
    param([string]$Project, [string]$JavaHome)
    $cache = Join-Path (Get-JobsInstallRoot) 'toolchains/JEnv-for-Windows'
    $source = 'https://github.com/FelixSelter/JEnv-for-Windows.git'
    if (-not [IO.Directory]::Exists($cache)) {
        $git = Find-JobsExecutable 'git.exe'
        if (-not $git) {
            $chain=Import-Module (Join-Path $PSScriptRoot 'Actions/sdk-manage/Scripts/Action.psm1') -PassThru -DisableNameChecking
            & $chain { param($p) Install-JobsWingetTool 'Git.Git' $p } $Project
            $git=Find-JobsExecutable 'git.exe'
            if(-not $git){throw 'Git 安装后复检失败，未安装 jEnv。'}
        }
        [void](Invoke-JobsSetupProcess $git @('--version') $Project)
        Write-JobsSetupMessage ('jEnv 来源：' + $source + '；用户安装位置：' + $cache)
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $cache))
        [void](Invoke-JobsSetupProcess $git @('clone','--depth','1','--', $source, $cache) $Project 300)
    }
    $addPath = Join-Path $cache 'src/jenv-add.psm1'
    $localPath = Join-Path $cache 'src/jenv-local.psm1'
    foreach ($modulePath in @($addPath,$localPath)) { Assert-JobsSetupFile $modulePath; if (-not [IO.File]::Exists($modulePath)) { throw 'jEnv 缓存不完整，未写配置。' } }
    $git = Find-JobsExecutable 'git.exe'
    if (-not $git) { throw '复核 jEnv 官方来源需要 Git。' }
    $origin = Invoke-JobsSetupProcess $git @('remote','get-url','origin') $cache
    if ($origin.StdOut.Trim() -cne $source) { throw 'jEnv 缓存来源与官方不符。' }
    $status = Invoke-JobsSetupProcess $git @('status','--porcelain') $cache
    if (-not [string]::IsNullOrWhiteSpace($status.StdOut)) { throw 'jEnv 缓存源码存在改动，未执行。' }
    $commit = Invoke-JobsSetupProcess $git @('rev-parse','HEAD') $cache
    Write-JobsSetupMessage ('jEnv 固定源码提交：' + $commit.StdOut.Trim())
    $configPath = Join-Path $env:APPDATA 'JEnv/jenv.config.json'
    Assert-JobsSetupFile $configPath
    $before = if ([IO.File]::Exists($configPath)) { [IO.File]::ReadAllText($configPath) } else { '' }
    $config = if ($before.Trim()) { $before | ConvertFrom-Json } else { [pscustomobject]@{ jenvs = @(); locals = @(); global = '' } }
    foreach ($field in @('jenvs','locals','global')) { if ($null -eq $config.PSObject.Properties[$field]) { throw '已有 jEnv 配置缺字段，未覆盖。' } }
    $name = 'jobs-' + [guid]::NewGuid().ToString('N')
    $existing = @($config.jenvs | Where-Object { $_.path -ieq $JavaHome })
    if ($existing.Count -eq 1) { $name = $existing[0].name }
    else { $add = Import-Module $addPath -PassThru; & $add { param($c,$n,$p) Invoke-Add $c $false $n $p } $config $name $JavaHome | ForEach-Object { Write-JobsSetupMessage $_ } }
    $local = Import-Module $localPath -PassThru
    Push-Location -LiteralPath $Project
    try { & $local { param($c,$n) Invoke-Local $c $false $n } $config $name | ForEach-Object { Write-JobsSetupMessage $_ } } finally { Pop-Location }
    if (@($config.jenvs | Where-Object { $_.name -ceq $name -and $_.path -ieq $JavaHome }).Count -ne 1 -or @($config.locals | Where-Object { $_.path -ieq $Project -and $_.name -ceq $name }).Count -ne 1) { throw 'jEnv 官方模块结果复检失败，未保存配置。' }
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $configPath))
    if ([IO.File]::Exists($configPath)) { Copy-Item -LiteralPath $configPath -Destination ($configPath + '.jobs-' + [guid]::NewGuid().ToString('N') + '.bak') }
    if ([IO.File]::Exists($configPath) -and [IO.File]::ReadAllText($configPath) -cne $before) { throw 'jEnv 配置被并发修改，已停止。' }
    [IO.File]::WriteAllText($configPath, ($config | ConvertTo-Json -Depth 100), (New-Object Text.UTF8Encoding($true)))
    Write-JobsSetupMessage 'jEnv 已登记当前项目 local 映射；保留 global，未安装全局 shim 或修改系统 PATH。'
}
# 兼容矩阵只做门禁，不因 Java 选择修改项目 Gradle/AGP。
function Assert-JobsSetupCompatibility {
    param([version]$Gradle, [int]$Java, [string]$Agp)
    $minimums = @{ 8='2.0'; 9='4.3'; 10='4.7'; 11='5.0'; 12='5.4'; 13='6.0'; 14='6.3'; 15='6.7'; 16='7.0'; 17='7.3'; 18='7.5'; 19='7.6'; 20='8.3'; 21='8.5'; 22='8.8'; 23='8.10'; 24='8.14'; 25='9.1'; 26='9.4'; 27='9.8' }
    if (-not $minimums.ContainsKey($Java) -or $Gradle -lt [version]$minimums[$Java] -or ($Gradle.Major -ge 9 -and $Java -lt 17)) { throw ('Java {0} 与 Gradle {1} 运行时不兼容或尚未验证；请重新选择 JDK。' -f $Java,$Gradle) }
    if ($Agp) {
        $major = ([version]$Agp).Major
        if (($major -ge 8 -and $Java -lt 17) -or ($major -eq 7 -and $Java -lt 11)) { throw ('AGP {0} 不支持当前 Java {1}。' -f $Agp,$Java) }
    }
}
# 解析项目 Wrapper 固定版本和 AGP 声明，不跟随 latest。
function Get-JobsSetupGradleSpec {
    param([string]$Project)
    $properties = Join-Path $Project 'android/gradle/wrapper/gradle-wrapper.properties'
    Assert-JobsSetupFile $properties
    if (-not [IO.File]::Exists($properties)) { throw '缺少 Android Gradle Wrapper；不生成或升级工程。' }
    $text = [IO.File]::ReadAllText($properties)
    $urls = [regex]::Matches($text, '(?m)^\s*distributionUrl\s*=\s*(.+?)\s*$')
    if ($urls.Count -ne 1) { throw 'Wrapper distributionUrl 缺失或重复。' }
    $url = $urls[0].Groups[1].Value.Replace('\:',':').Replace('\/','/')
    $uri = $null
    if (-not [uri]::TryCreate($url,[UriKind]::Absolute,[ref]$uri) -or $uri.Scheme -cne 'https' -or $uri.UserInfo -or $uri.Query -or $uri.Fragment -or $uri.AbsolutePath -cnotmatch '/(gradle-([0-9]+\.[0-9]+(?:\.[0-9]+)?)-(bin|all)\.zip)$') { throw '仅支持明确固定版本的 HTTPS Gradle 分发 URL。' }
    $name = $Matches[1]; $version = $Matches[2]
    $checksums = [regex]::Matches($text, '(?m)^\s*distributionSha256Sum\s*=\s*(\S+)\s*$')
    if ($checksums.Count -gt 1 -or ($checksums.Count -eq 1 -and $checksums[0].Groups[1].Value -cnotmatch '^[a-fA-F0-9]{64}$')) { throw 'Wrapper SHA-256 声明无效。' }
    $checksum = if ($checksums.Count -eq 1) { $checksums[0].Groups[1].Value } else { $null }
    $agp = $null
    foreach ($relative in @('android/settings.gradle','android/settings.gradle.kts','android/build.gradle','android/build.gradle.kts')) {
        $file = Join-Path $Project $relative
        if ([IO.File]::Exists($file)) {
            $source = [IO.File]::ReadAllText($file)
            if ($source -match 'com\.android\.tools\.build:gradle:([0-9]+\.[0-9]+(?:\.[0-9]+)?)' -or $source -match 'com\.android\.application["'']\s*\)?\s*version\s*["'']([0-9]+\.[0-9]+(?:\.[0-9]+)?)') { $agp = $Matches[1]; break }
        }
    }
    return [pscustomobject]@{ Url=$url; Name=$name; Version=[version]$version; Checksum=$checksum; Agp=$agp; Properties=$text }
}
# 与 Gradle PathAssembler 一致：原 distributionUrl 的无符号 MD5 转 base36。
function Get-JobsSetupWrapperHash {
    param([string]$Url)
    if ($Url -cmatch '[^\x21-\x7e]') { throw 'Wrapper URL 请使用 ASCII / 百分号编码形式，避免与 Java URI 缓存 hash 不一致。' }
    Add-Type -AssemblyName System.Numerics
    $md5 = [Security.Cryptography.MD5]::Create()
    try { $digest = $md5.ComputeHash([Text.Encoding]::UTF8.GetBytes($Url)) } finally { $md5.Dispose() }
    [array]::Reverse($digest)
    $unsigned = New-Object byte[] 17
    [array]::Copy($digest,$unsigned,16)
    $number = New-Object Numerics.BigInteger (,$unsigned)
    $alphabet = '0123456789abcdefghijklmnopqrstuvwxyz'
    $hash = ''
    while ($number -gt [Numerics.BigInteger]::Zero) {
        $remainder = [Numerics.BigInteger]::Zero
        $number = [Numerics.BigInteger]::DivRem($number,[Numerics.BigInteger]36,[ref]$remainder)
        $hash = $alphabet[[int]$remainder] + $hash
    }
    return $hash
}
# 读取 Wrapper 两种 base 与相对路径，特殊/越界配置拒绝猜测。
function Get-JobsSetupWrapperZip {
    param([string]$Project,$Spec)
    $user = $env:GRADLE_USER_HOME
    if (-not $user) { $user = Join-Path ([Environment]::GetFolderPath('UserProfile')) '.gradle' }
    if (-not [IO.Path]::IsPathRooted($user)) { throw 'GRADLE_USER_HOME 必须是绝对目录。' }
    $values = @{}
    foreach ($pair in @(@('distributionBase','GRADLE_USER_HOME'),@('zipStoreBase','GRADLE_USER_HOME'),@('distributionPath','wrapper/dists'),@('zipStorePath','wrapper/dists'))) {
        $found = [regex]::Matches($Spec.Properties,('(?m)^\s*' + $pair[0] + '\s*=\s*(.*?)\s*$'))
        if ($found.Count -gt 1) { throw ('Wrapper 配置重复：' + $pair[0]) }
        $values[$pair[0]] = if ($found.Count) { $found[0].Groups[1].Value.Replace('\/','/').Replace('\\','\') } else { $pair[1] }
    }
    foreach ($key in @('distributionBase','zipStoreBase')) { if ($values[$key] -cnotin @('GRADLE_USER_HOME','PROJECT')) { throw ('不支持的 Wrapper base：' + $key) } }
    foreach ($key in @('distributionPath','zipStorePath')) {
        if ([IO.Path]::IsPathRooted($values[$key]) -or $values[$key] -match '(^|[/\\])\.\.([/\\]|$)|:') { throw ('不安全的 Wrapper 相对目录：' + $key) }
    }
    $base = if ($values.zipStoreBase -ceq 'PROJECT') { Join-Path $Project 'android' } else { $user }
    $hash = Get-JobsSetupWrapperHash $Spec.Url
    $relative = $Spec.Name.Substring(0,$Spec.Name.Length - 4) + '/' + $hash + '/' + $Spec.Name
    $zip = Join-Path (Join-Path $base $values.zipStorePath) $relative
    Assert-JobsSetupFile $zip
    # 同时校验展开位置，避免 Wrapper 自行写入不安全目标。
    $distBase = if ($values.distributionBase -ceq 'PROJECT') { Join-Path $Project 'android' } else { $user }
    Assert-JobsSetupDirectory (Join-Path (Join-Path $distBase $values.distributionPath) ($Spec.Name.Substring(0,$Spec.Name.Length - 4) + '/' + $hash))
    return $zip
}
# 将已校验 ZIP 放入 Wrapper 真正缓存，在 Wrapper 的同一锁下原子发布。
function Publish-JobsSetupWrapperZip {
    param([string]$Project,$Spec,[string]$Archive,[string]$Checksum)
    $destination = Get-JobsSetupWrapperZip $Project $Spec
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $destination))
    $lockPath = $destination + '.lck'
    Assert-JobsSetupFile $lockPath
    $lock = $null
    try { $lock = New-Object IO.FileStream ($lockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None) }
    catch { throw ('Wrapper 缓存正在被其它进程使用，请等构建结束重试：' + $destination) }
    $stage = $destination + '.jobs-' + [guid]::NewGuid().ToString('N')
    try {
        if ([IO.File]::Exists($destination) -and (Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash -ieq $Checksum) { return }
        Copy-Item -LiteralPath $Archive -Destination $stage
        if ((Get-FileHash -LiteralPath $stage -Algorithm SHA256).Hash -ine $Checksum) { throw 'Wrapper 缓存复制后的 SHA-256 不符。' }
        Assert-JobsSetupFile $destination
        if ([IO.File]::Exists($destination)) { [IO.File]::Replace($stage,$destination,$null) }
        else { [IO.File]::Move($stage,$destination) }
        Write-JobsSetupMessage ('已验证 ZIP 写入标准 Wrapper 缓存：' + $destination)
    } finally {
        if ([IO.File]::Exists($stage)) { [IO.File]::Delete($stage) }
        if ($lock) { $lock.Dispose() }
    }
}
$script:SetupMavenMode = 'official'
$script:SetupMavenMirror = $false
$script:SetupGradleSpec = $null
# 官方失败可切换官方备用及用户已选择的腾讯镜像，摘要始终取项目或官方。
function Install-JobsSetupGradle {
    param([string]$Project, $Java, [string]$Fzf)
    $spec = Get-JobsSetupGradleSpec $Project
    Assert-JobsSetupCompatibility $spec.Version $Java.Major $spec.Agp
    $choice = Select-JobsSetupChoice $Fzf 'Gradle 下载线路' @('自动（大陆优先腾讯分发和阿里云插件镜像，境外或地区未知只用官方线路）','官方 + 官方备用','官方 + 官方备用 + 腾讯分发/阿里云插件镜像回退')
    $script:SetupMavenMode = if ($choice -match '^自动') { 'auto' }
        elseif ($choice -match '阿里云插件镜像回退') { 'fallback' }
        else { 'official' }
    $script:SetupMavenMirror = $false
    $cache = Join-Path (Get-JobsInstallRoot) ('toolchains/gradle/' + $spec.Name.Replace('.zip',''))
    Assert-JobsSetupDirectory $cache
    [void][IO.Directory]::CreateDirectory($cache)
    $checksum = $spec.Checksum
    if (-not $checksum) {
        $sum = Join-Path $cache 'official.sha256'
        [void](Receive-JobsSetupFile @(('https://services.gradle.org/distributions/' + $spec.Name + '.sha256'), ('https://downloads.gradle.org/distributions/' + $spec.Name + '.sha256')) $sum 60)
        $checksum = [IO.File]::ReadAllText($sum).Trim()
        if ($checksum -cnotmatch '^[a-fA-F0-9]{64}$') { throw '官方 Gradle SHA-256 无效，不使用镜像自报摘要。' }
    }
    $zip = Join-Path $cache $spec.Name
    $urls = @($spec.Url, ('https://downloads.gradle.org/distributions/' + $spec.Name), ('https://services.gradle.org/distributions/' + $spec.Name)) | Select-Object -Unique
    if ($script:SetupMavenMode -ceq 'fallback') { $urls += 'https://mirrors.cloud.tencent.com/gradle/' + $spec.Name }
    if (-not [IO.File]::Exists($zip) -or (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ine $checksum) {
        [void](Receive-JobsSetupFile $urls $zip 900 -Sha256 $checksum -AutoGradle:($script:SetupMavenMode -ceq 'auto'))
    }
    if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ine $checksum) { throw 'Gradle 分发 SHA-256 校验失败，未执行。' }
    $gradle = Join-Path $Project 'android/gradlew.bat'
    $jar = Join-Path $Project 'android/gradle/wrapper/gradle-wrapper.jar'
    foreach ($file in @($gradle,$jar)) { Assert-JobsSetupFile $file; if (-not [IO.File]::Exists($file)) { throw '工程 Wrapper 脚本或 JAR 缺失，未伪造生成文件。' } }
    if ([IO.File]::ReadAllText((Join-Path $Project 'android/gradle/wrapper/gradle-wrapper.properties')) -cne $spec.Properties) { throw '下载期间 Wrapper 声明已变化，请重新确认工程。' }
    Publish-JobsSetupWrapperZip $Project $spec $zip $checksum
    # 由工程自己的 Wrapper 解压、校验并创建 .ok；后续 flutter build 复用相同缓存。
    $actual = Invoke-JobsSetupProcess $gradle @('--version','--no-daemon') (Join-Path $Project 'android') 120
    if (($actual.StdOut + $actual.StdErr) -notmatch ('(?m)^Gradle ' + [regex]::Escape($spec.Version.ToString()) + '\s*$')) { throw 'Wrapper 实际 Gradle 版本与固定分发声明不符。' }
    Set-JobsSetupProgress deps.gradle done '工程 Wrapper 实际版本已复核' -Version ('Gradle '+$spec.Version.ToString())
    $script:SetupGradleSpec = $spec
    return $gradle
}
# 保存本工具本次选择；配置原文有备份，不删既有 FVM/jEnv 绑定。
function Save-JobsSetupProfile {
    param([string]$Project, $Flutter, $Java)
    $directory = Join-Path $Project '.jobs'
    $file = Join-Path $directory 'flutter-environment.json'
    Assert-JobsSetupFile $file
    [void][IO.Directory]::CreateDirectory($directory)
    if ([IO.File]::Exists($file)) { Copy-Item -LiteralPath $file -Destination ($file + '.' + [guid]::NewGuid().ToString('N') + '.bak') }
    $javaMode = 'none'; $javaHome = ''
    if ($null -ne $Java) { $javaMode = $Java.Mode; $javaHome = $Java.Home }
    elseif ([IO.File]::Exists($file)) {
        # Web / Windows 不需要 Java，保存 SDK 选择时仍保留先前的 Android Java 记录。
        $prior = Get-Content -LiteralPath $file -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($prior.PSObject.Properties['Platform'] -and $prior.Platform -ceq 'Windows' -and
            $prior.PSObject.Properties['JavaMode'] -and $prior.JavaMode -cin @('jenv','system') -and
            $prior.PSObject.Properties['JavaHome'] -and $prior.JavaHome -is [string]) {
            $javaMode = $prior.JavaMode; $javaHome = $prior.JavaHome
        }
    }
    $profile = [ordered]@{ Platform='Windows'; FlutterMode=$Flutter.Mode; FlutterPath=$Flutter.Flutter; JavaMode=$javaMode; JavaHome=$javaHome }
    [IO.File]::WriteAllText($file, ($profile | ConvertTo-Json), (New-Object Text.UTF8Encoding($false)))
    Write-JobsSetupMessage ('本工程环境选择已保存：' + $file)
}
# 读取 Windows 本机配置，跨系统绝对路径不能静默沿用。
function Get-JobsSetupProfile {
    param([string]$Project)
    $file = Join-Path $Project '.jobs/flutter-environment.json'
    if (-not [IO.File]::Exists($file)) { return $null }
    Assert-JobsSetupFile $file
    $value = Get-Content -LiteralPath $file -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($null -eq $value.PSObject.Properties['Platform'] -or $value.Platform -cne 'Windows') { Write-JobsSetupMessage '工程环境选择来自其它平台，请重新选择当前电脑的 SDK。'; return $null }
    foreach ($name in @('FlutterMode','FlutterPath','JavaMode','JavaHome')) { if ($null -eq $value.PSObject.Properties[$name] -or $value.$name -isnot [string]) { throw '工程环境选择配置无效。' } }
    if ($value.FlutterMode -cnotin @('fvm','system') -or $value.JavaMode -cnotin @('jenv','system','none')) { throw '工程环境管理模式无效。' }
    return $value
}
# 进程级绑定 JVM 并阻断会覆盖它的 Gradle daemon criteria。
function Set-JobsSetupJavaProcess {
    param([string]$Project, $Java)
    $criteria = Join-Path $Project 'android/gradle/gradle-daemon-jvm.properties'
    if ([IO.File]::Exists($criteria)) { throw '工程存在 Gradle daemon JVM criteria，会优先于 JAVA_HOME；请先人工核对该文件，本工具不擅自覆盖。' }
    $env:JAVA_HOME = $Java.Home
    $env:PATH = (Join-Path $Java.Home 'bin') + [IO.Path]::PathSeparator + $env:PATH
    # 通过 JVM 系统属性阻止工程/用户 gradle.properties 的 org.gradle.java.home 覆盖。
    $env:GRADLE_OPTS = $env:GRADLE_OPTS + ' -Dorg.gradle.java.home="' + $Java.Home + '" -Dorg.gradle.internal.http.connectionTimeout=15000 -Dorg.gradle.internal.http.socketTimeout=30000'
}
# 可选 Maven 回退只通过本次 init script 增加，不覆盖工程或用户仓库配置。
function New-JobsSetupMirrorInit {
    param([string]$Directory)
    $path = Join-Path $Directory ('jobs-gradle-mirrors-' + [guid]::NewGuid().ToString('N') + '.gradle')
    $text = @'
if (gradle.gradleVersion.tokenize('.')[0].toInteger() < 6) { return }
// 仅在真实声明的公共仓库前插入匿名镜像，保留私库顺序和凭据。
def sources = [
    'https://dl.google.com/dl/android/maven2': 'google',
    'https://maven.google.com': 'google',
    'https://repo.maven.apache.org/maven2': 'public',
    'https://repo1.maven.org/maven2': 'public',
    'https://plugins.gradle.org/m2': 'gradle-plugin'
]
def mirrorPublic = { repos ->
    def added = [] as Set
    repos.whenObjectAdded { repo ->
        if (!(repo instanceof MavenArtifactRepository)) return
        def source = sources[repo.url?.toString()?.replaceFirst('/+$', '')]
        if (!source || !added.add(source)) return
        def mirror = repos.maven {
            url = 'https://maven.aliyun.com/repository/' + source
            content {
                if (source == 'google') {
                    includeGroupByRegex 'com[.]android([.].*)?'
                    includeGroupByRegex 'androidx[.].*'
                    includeGroup 'com.google.testing.platform'
                } else if (source == 'public') {
                    includeGroupByRegex 'org[.]jetbrains([.].*)?'
                    includeGroupByRegex 'org[.]ow2[.]asm([.].*)?'
                    includeGroupByRegex 'com[.]google[.](guava|protobuf|code[.]gson|errorprone)([.].*)?'
                } else {
                    includeGroupByRegex 'org[.]gradle[.].*'
                    includeGroupByRegex 'org[.]jetbrains[.]kotlin([.].*)?'
                }
            }
        }
        repos.remove(mirror)
        repos.add(repos.indexOf(repo), mirror)
    }
}
gradle.beforeSettings { s ->
    def flutterTools = s.settingsDir.name == 'gradle' && s.settingsDir.parentFile?.name == 'flutter_tools'
    if (flutterTools || s.settingsDir.name == 'android') {
        mirrorPublic(s.pluginManagement.repositories)
    }
    // Flutter 的 included build 禁止项目级仓库。
    if (flutterTools && s.metaClass.hasProperty(s, 'dependencyResolutionManagement')) {
        mirrorPublic(s.dependencyResolutionManagement.repositories)
    }
}
gradle.beforeProject { p ->
    if (p.rootDir.name == 'android') mirrorPublic(p.buildscript.repositories)
}
'@
    [IO.File]::WriteAllText($path,$text,(New-Object Text.UTF8Encoding($false)))
    Write-JobsSetupMessage ('本次插件镜像：阿里云 Maven；init script：' + $path + '；退出后不再生效。插件仍遵循工程已有依赖校验规则。')
    return $path
}
# Java 独立管理也保留可复用选择，不伪装成已经更改整个系统 JAVA_HOME。
function Save-JobsSetupJavaProfile {
    param([string]$Project, $Java)
    $file = Join-Path $Project '.jobs/java-environment.json'
    Assert-JobsSetupFile $file
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $file))
    if ([IO.File]::Exists($file)) { Copy-Item -LiteralPath $file -Destination ($file + '.' + [guid]::NewGuid().ToString('N') + '.bak') }
    $data = [ordered]@{ Platform='Windows'; JavaMode=$Java.Mode; JavaHome=$Java.Home }
    [IO.File]::WriteAllText($file,($data | ConvertTo-Json),(New-Object Text.UTF8Encoding($false)))
}
# 临时只读版本探针，与插件解析在同一 Gradle 进程，取实际已应用插件版本。
function New-JobsSetupVersionInit {
 param([string]$Directory)
 $path=Join-Path $Directory ('jobs-gradle-version-'+[guid]::NewGuid().ToString('N')+'.gradle')
 $text=@'
gradle.projectsEvaluated {
    gradle.rootProject.allprojects.each { project ->
        project.plugins.each { plugin ->
            if (plugin.class.name.startsWith('com.android.')) {
                ['com.android.Version', 'com.android.builder.model.Version'].each { name ->
                    try {
                        def type = plugin.class.classLoader.loadClass(name)
                        def value = type.getField('ANDROID_GRADLE_PLUGIN_VERSION').get(null)
                        println('JOBS_TOOL_VERSION|AGP|' + value)
                    } catch (ReflectiveOperationException ignored) { }
                }
            }
        }
    }
}
'@
 [IO.File]::WriteAllText($path,$text,(New-Object Text.UTF8Encoding($false)))
 return $path
}
function Get-JobsSetupPluginVersion {
 param([string]$Text)
 $values=@([regex]::Matches($Text,'(?m)^JOBS_TOOL_VERSION\|AGP\|([^\r\n]+)')|ForEach-Object{$_.Groups[1].Value.Trim()}|Select-Object -Unique)
 if($values.Count){return 'AGP '+($values-join', ')}
 return 'AGP 实际版本未检测（未应用或插件未公开版本）'
}
# 自动线路逐次核对当前出口，不沿用分发下载时的大陆判断。
function Get-JobsSetupMavenRegion {
    Import-JobsSdkDownloadRoute
    $environment = Get-JobsSdkRouteEnvironment
    $mode = if (@('HTTPS_PROXY','https_proxy','HTTP_PROXY','http_proxy','ALL_PROXY','all_proxy') | Where-Object { $environment.Contains($_) }) { 'explicit' } else { 'direct' }
    return Get-JobsSdkRegion $environment ([pscustomobject]@{Mode=$mode;Url=''})
}
# 只重入插件预热。Pub、环境写入和后续平台任务都在循环外。
function Invoke-JobsSetupPluginProbe {
    param([string]$Project, [string]$Gradle, [string]$Temporary)
    $base = @('help','--no-daemon','--stacktrace','--init-script',(New-JobsSetupVersionInit $Temporary))
    $mirrorInit = $null
    $delay = 2
    $wrapper = Join-Path $Project 'android/gradle/wrapper/gradle-wrapper.properties'
    $version = if ($script:SetupGradleSpec) { $script:SetupGradleSpec.Version } else { $null }
    for ([long]$attempt=1; ; $attempt++) {
        if ($script:SetupGradleSpec) {
            Assert-JobsSetupFile $wrapper
            if ([IO.File]::ReadAllText($wrapper) -cne $script:SetupGradleSpec.Properties) { throw 'Wrapper 声明已变化，请重新确认工程。' }
        }
        $region = if ($script:SetupMavenMode -ceq 'auto') { Get-JobsSetupMavenRegion } else { '手动选择' }
        $mirror = if ($version -and $version.Major -lt 6) { $false }
            elseif ($script:SetupMavenMode -ceq 'auto') { $region -ceq 'CN' -and $attempt % 2 -eq 1 }
            else { $script:SetupMavenMode -ceq 'fallback' -and $attempt % 2 -eq 0 }
        $parameters = $base
        if ($mirror) {
            if (-not $mirrorInit) { $mirrorInit = New-JobsSetupMirrorInit $Temporary }
            $parameters += @('--init-script',$mirrorInit)
        }
        $source = if ($mirror) { '阿里云公共镜像优先' } else { '工程原有仓库' }
        Write-JobsSetupMessage ('Gradle {0} help 第 {1} 次，{2}，{3}。' -f $version,$attempt,$region,$source)
        try {
            $probe = Invoke-JobsSetupProcess $Gradle $parameters (Join-Path $Project 'android') 600
            $script:SetupMavenMirror = $mirror
            return $probe
        } catch [Management.Automation.PipelineStoppedException] { throw }
          catch [OperationCanceledException] { throw }
          catch {
            # 仅穿过 PowerShell 的异常包装，仍须由工具层明确判定网络错误。
            $cause = $_.Exception
            while ($cause -is [System.Management.Automation.RuntimeException] -and
                   -not $cause.Data.Contains('NetworkFailure') -and $null -ne $cause.InnerException) {
                $cause = $cause.InnerException
            }
            if ($cause.Data['NetworkFailure'] -ne $true) { throw }
            $cache = if ($env:GRADLE_USER_HOME) { $env:GRADLE_USER_HOME } else { [Environment]::GetFolderPath('UserProfile') }
            if ($cache -match '^[a-z]:[\\/]') {
                $volume = [IO.DriveInfo]::new([IO.Path]::GetPathRoot($cache))
                if (-not $volume.IsReady -or $volume.AvailableFreeSpace -le 0) { throw 'Gradle 缓存卷不可用或空间不足。' }
            }
            Write-JobsSetupMessage ('{0}。公共 Maven 仓库连接中断，保留缓存，{1} 秒后自动重试插件解析。按 Ctrl+C 停止。' -f $_.Exception.Message,$delay)
            Start-Sleep -Seconds $delay
            $delay = [Math]::Min(30,2*$delay)
        }
    }
}
# 用选定 Flutter 解析依赖，再以固定 Gradle 预热构建插件。
function Invoke-JobsSetupDependencies {
    param([string]$Project, $Flutter, [string]$Gradle, [string]$Fzf)
    Set-JobsSetupProgress deps.pub running '解析工程 pub 依赖，复用已有凭证'
    try { [void](Invoke-JobsSetupProcess $Flutter.Flutter @('pub','get') $Project 900) } catch {
        Set-JobsSetupProgress deps.pub waiting '依赖获取失败；请在原始终端核对私库认证、VPN、网络与 SDK 约束'
        if (-not $Fzf) { throw }
        $retry = Select-JobsSetupChoice $Fzf 'pub get 未完成' @('已处理网络/认证问题，重试一次','停止本次配置')
        if ($retry.StartsWith('停止')) { throw '依赖尚未获取，已停止；已有准备结果保留。' }
        [void](Invoke-JobsSetupProcess $Flutter.Flutter @('pub','get') $Project 900)
    }
    Set-JobsSetupProgress deps.pub done 'pub get 成功'
    if (-not $Gradle) { Set-JobsSetupProgress deps.plugins skipped; return }
    $local = Join-Path $Project 'android/local.properties'
    Assert-JobsSetupFile $local
    $before = if ([IO.File]::Exists($local)) { [IO.File]::ReadAllText($local) } else { '' }
    $escaped = $Flutter.Root.Replace('\','\\').Replace(':','\:').Replace(' ','\ ')
    $next = [regex]::Replace($before,'(?m)^\s*flutter\.sdk\s*=.*(?:\r?\n|$)','').TrimEnd("`r","`n") + "`r`nflutter.sdk=" + $escaped + "`r`n"
    if ($next -cne $before) {
        if ([IO.File]::Exists($local)) { Copy-Item -LiteralPath $local -Destination ($local + '.jobs-' + [guid]::NewGuid().ToString('N') + '.bak') }
        [IO.File]::WriteAllText($local,$next,(New-Object Text.UTF8Encoding($false)))
    }
    Set-JobsSetupProgress deps.plugins running '解析工程 AGP / Kotlin 插件'
    Write-JobsSetupMessage '开始解析项目原有 AGP/Kotlin/构建插件；不改仓库地址或插件版本。'
    $temporary=Join-Path ([IO.Path]::GetTempPath()) ('JobsGradleProbe-'+[guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($temporary)
    try {
        $probe = Invoke-JobsSetupPluginProbe $Project $Gradle $temporary
        Set-JobsSetupProgress deps.plugins done '构建插件已解析' -Version (Get-JobsSetupPluginVersion ($probe.StdOut+$probe.StdErr))
    } finally { try{if([IO.Directory]::Exists($temporary)){[IO.Directory]::Delete($temporary,$true)}}catch{Write-JobsSetupMessage ('临时版本探针清理失败，路径：'+$temporary)} }
}
# doctor 与设备只读诊断，准备成功不等于应用已经可运行。
function Get-JobsSetupReadiness {
    param([string]$Project, $Flutter, [string]$Platform)
    if ($Platform) {
        Invoke-JobsSetupScopedDoctor $Project $Flutter $Platform
        return [pscustomobject]@{ Ready=$true; Issues=@(); Platforms=@($Platform) }
    }
    $issues = New-Object 'System.Collections.Generic.List[string]'
    $platforms = @(@('android','windows','web','ohos') | Where-Object { [IO.Directory]::Exists((Join-Path $Project $_)) })
    if (-not $platforms.Count) { $issues.Add('工程没有当前 Windows 可用的 android/windows/web/ohos 平台目录。') }
    try {
        $doctor = Invoke-JobsSetupProcess $Flutter.Flutter @('doctor','-v') $Project 180
        if (($doctor.StdOut + $doctor.StdErr) -match '\[!\]|\[x\]|\[✗\]') { $issues.Add('flutter doctor 仍有缺项；按日志核对 Android SDK/许可证、Java、Visual Studio 或其它工具。') }
    } catch { $issues.Add('flutter doctor 未通过或超时，请检查日志。') }
    try {
        $devices = Invoke-JobsSetupProcess $Flutter.Flutter @('devices','--machine') $Project 90
        $parsed = $devices.StdOut | ConvertFrom-Json -ErrorAction Stop
        $usable = @($parsed | Where-Object { $_.isSupported -ne $false -and (($_.targetPlatform -like 'android*' -and 'android' -in $platforms) -or ($_.targetPlatform -like 'windows*' -and 'windows' -in $platforms) -or ($_.targetPlatform -like 'web*' -and 'web' -in $platforms) -or ($_.targetPlatform -match '^(ohos|openharmony)' -and 'ohos' -in $platforms)) })
        if (-not $usable.Count) { $issues.Add('没有与当前工程平台匹配的已连接设备/桌面/Web 目标；需要启动模拟器、连接设备或补齐目标平台。') }
    } catch { $issues.Add('设备列表读取或解析失败，未验证运行目标。') }
    if ($issues.Count) {
        Write-JobsSetupMessage '环境准备结束，运行前仍需处理：'
        foreach ($issue in $issues) { Write-JobsSetupMessage ('- ' + $issue) }
    } else { Write-JobsSetupMessage 'doctor 与匹配设备只读检查通过。' }
    Write-JobsSetupMessage '下载入口仅检查工具链和依赖，SDK 许可证须由本人确认。'
    return [pscustomobject]@{ Ready=($issues.Count -eq 0); Issues=@($issues); Platforms=$platforms }
}
# Windows 环境键不区分大小写，.NET Framework 返回的字典却区分；按宿主语义保存存在性。
function Get-JobsSetupEnvironmentSnapshot {
    param([string[]]$Names)
    $environment = [Environment]::GetEnvironmentVariables('Process')
    $comparison = [StringComparison]::Ordinal
    if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) { $comparison = [StringComparison]::OrdinalIgnoreCase }
    $snapshot = @{}
    foreach ($name in $Names) {
        $exists = $false
        foreach ($actualName in $environment.Keys) {
            if ([string]::Equals([string]$actualName, $name, $comparison)) { $exists = $true; break }
        }
        $snapshot[$name] = @{ Exists=$exists; Value=[Environment]::GetEnvironmentVariable($name,'Process') }
    }
    return $snapshot
}
# 区分未设置与空字符串；旧 Framework 的 .NET API 会把空值当成删除。
function Restore-JobsSetupEnvironment {
    param([hashtable]$Snapshot)
    foreach ($key in $Snapshot.Keys) {
        $item = $Snapshot[$key]
        if (-not $item.Exists) { Remove-Item ('Env:' + $key) -ErrorAction SilentlyContinue }
        elseif ($item.Value -ceq '' -and [Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
            if (-not ('Jobs.SetupEnvironment' -as [type])) {
                Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; namespace Jobs { public static class SetupEnvironment { [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)] [return:MarshalAs(UnmanagedType.Bool)] public static extern bool SetEnvironmentVariable(string name, string value); } }'
            }
            if (-not [Jobs.SetupEnvironment]::SetEnvironmentVariable($key,'')) { throw ('恢复空环境变量失败：' + $key) }
        } else { Set-Item ('Env:' + $key) -Value $item.Value }
    }
}
# 无 TTY 的 CLI 不允许把 EOF 当成默认确认。
function Test-JobsSetupInteractive { return -not [Console]::IsInputRedirected }
# 独立入口负责自述、防误触、步骤停止和环境精确恢复。
function Invoke-JobsProjectSetupAction {
    param([string]$Target, [ValidateSet('project-setup','gradle-download','java-manage')][string]$Action, [hashtable]$Notices = @{}, [switch]$LiveSelection)
    $introStyle = @{}
    if (Test-JobsEnterChoiceColor) { $introStyle.ForegroundColor = 'Green' }
    if ($Action -eq 'project-setup' -and $LiveSelection) {
        Write-Host @introStyle 'Flutter 项目配置'
        Write-Host @introStyle '按所选平台安装或切换 SDK、绑定工程环境、获取 Pub 依赖并检查配置。不编译、安装或启动应用，保留原版本声明和全局设置。'
        Write-Host @introStyle '未选平台时只准备公共 Dart/Flutter SDK 并保存环境，不获取项目依赖。平台专属步骤开始前可随时增删，单选鸿蒙使用独立 SDK。'
        foreach ($key in @(([string]$env:JOBS_SETUP_TARGETS).Split(',') | ForEach-Object { $_.Trim() } | Select-Object -Unique)) {
            switch ($key) {
                Android { Write-Host @introStyle 'Android：选择 Java 来源（默认 jEnv），准备 Android SDK、固定 Gradle 分发、构建插件和 Maven 依赖。公共仓库临时断连时自动重试插件解析，Ctrl+C 停止。' }
                Windows { Write-Host @introStyle 'WindowsOS：应用缺少 windows/ 时仅生成该目录。检查 Visual Studio C++、Windows SDK、CMake，预缓存 Windows 引擎。安装器可能请求管理员权限，由本人确认。' }
                Web { Write-Host @introStyle 'Web：准备 Flutter Web 平台资源，并按工程锁文件获取前端依赖。' }
                Ohos { Write-Host @introStyle 'HarmonyOS：检查适配版 Flutter、DevEco、OHPM 和 Hvigor。无匹配正式版时可单独安装 SDK，工程仍需适配。' }
            }
        }
        Write-Host @introStyle '按 ← 返回上一层，Esc 或 Ctrl+C 取消。已完成的安装和绑定会保留，日志位于本包 logs。'
    } else {
        Write-Host @introStyle 'Flutter 项目环境与 Gradle 插件准备'
        Write-Host @introStyle '影响：可安装所选 Flutter/JDK/jEnv 与平台工具、绑定工程 SDK、获取依赖并检查配置，不编译、安装或启动应用；选择 WindowsOS 可为应用补齐缺失的 windows/，Windows C++ 安装可能请求管理员 UAC，由本人确认。保留原版本声明，不改全局 SDK/PATH、代理或持久镜像。'
        if ($Action -ne 'java-manage') { Write-Host @introStyle 'Gradle 自动模式仅在中国大陆优先使用阿里云公共插件镜像。公共仓库临时断连时自动重试插件解析，Ctrl+C 停止。' }
        Write-Host @introStyle 'FVM/jEnv 优先，可用 fzf 选择系统 SDK；Esc/Ctrl+C 取消，← 返回上一层。已完成的安装/绑定会保留，取消仅停止后续步骤。日志位于本包 logs。'
    }
    if ($env:JOBS_SETUP_SESSION) { Write-Host @introStyle '圆键可暂停或继续本次任务，关闭窗口时可结束任务。菜单和键盘输入时间不计入用时。' }
    if (-not (Test-JobsSetupInteractive)) { throw '当前无可交互控制台，请从右键仪表盘或真实终端运行。' }
    $prompt = '按回车继续，Ctrl+C 取消'
    do {
        $introAnswer = Invoke-JobsSetupDecision $prompt { Read-JobsEnterChoiceHost $prompt } overall
        if ($null -eq $introAnswer) { throw [OperationCanceledException]::new('输入已结束，未执行。') }
    } until ($introAnswer.Length -eq 0)
    if ($Action -ne 'project-setup' -or (-not $LiveSelection -and [string]::IsNullOrWhiteSpace($env:JOBS_SETUP_TARGETS))) {
        Invoke-JobsSetupTargetAction $Target $Action -Notices $Notices
        return
    }
    $project = Resolve-JobsTarget $Target
    $available = @(Get-JobsDependencyPlatforms $project) + @('Windows','Ohos')
    $platforms = @()
    $sessionSdk = $null
    if ($LiveSelection) {
        $sessionSdk = @{}
    } else {
        foreach ($key in $env:JOBS_SETUP_TARGETS.Split(',')) {
            $requested = if ($key.Trim() -ieq 'WindowsOS') { 'Windows' } else { $key.Trim() }
            $platform = $available | Where-Object { $_ -ieq $requested } | Select-Object -First 1
            if (-not $platform) { throw ('当前工程无法配置所选平台：' + $key) }
            if ($platform -notin $platforms) { $platforms += $platform }
        }
    }
    $failed = @()
    $index = 0
    while ($LiveSelection -or $index -lt $platforms.Count) {
        if ($LiveSelection) {
            $platform = Request-JobsSetupStage $index
            if ($platform -ceq 'Done') { break }
            if ($platform -cin $platforms -or ($platform -cne 'Common' -and $platform -cnotin $available)) {
                throw ('窗口返回了重复或不可用的平台：' + $platform)
            }
            $platforms += $platform
        } else {
            $platform = $platforms[$index]
        }
        $index++
        $node = 'targets.' + $platform.ToLowerInvariant()
        Set-JobsSetupProgress $node running $platform
        try {
            Invoke-JobsSetupTargetAction $project $Action $platform -Notices $Notices -SessionSdk $sessionSdk
            if ($Notices[$platform]) {
                Set-JobsSetupProgress $node attention $Notices[$platform]
                continue
            }
            Set-JobsSetupProgress $node succeeded $platform
        } catch {
            $reason = $_.Exception.Message
            $stage = Get-JobsSetupActiveNode
            $state = if ($_.Exception.Data['JobsSetupState'] -ceq 'attention') { 'attention' } else { 'failed' }
            if ($stage -and $stage -ne $node) { Set-JobsSetupProgress $stage $state $reason }
            Set-JobsSetupProgress $node $state $reason
            if ($platform -ceq 'Common' -or $_.Exception -is [OperationCanceledException] -or $reason -match '^已取消|用户取消|用户已取消') { throw }
            $failed += ($platform + '：' + $reason)
            Write-JobsSetupMessage $failed[-1]
        }
    }
    if ($failed.Count) { throw ($failed -join [Environment]::NewLine) }
}

function Invoke-JobsSetupTargetAction {
    param([string]$Target, [string]$Action, [string]$SelectedPlatform, [hashtable]$Notices = @{}, [hashtable]$SessionSdk)
    $project = Resolve-JobsTarget $Target
    Assert-JobsSetupDirectory $project
    $worker = Import-Module (Join-Path $PSScriptRoot 'Actions/sdk-manage/Scripts/Action.psm1') -PassThru -DisableNameChecking
    & $worker { param($p) Assert-JobsFlutterProject $p } $project
    $logs = Join-Path (Get-JobsInstallRoot) 'logs'
    [void][IO.Directory]::CreateDirectory($logs)
    $script:SetupLog = Join-Path $logs ('project-setup-' + [guid]::NewGuid().ToString('N') + '.log')
    Write-JobsSetupMessage ('工程：' + $project + '；动作：' + $Action + '；日志：' + $script:SetupLog)
    $saved = Get-JobsSetupEnvironmentSnapshot @('JAVA_HOME','PATH','GRADLE_OPTS','ANDROID_HOME','ANDROID_SDK_ROOT','TOOL_HOME','DEVECO_STUDIO_HOME','DEVECO_SDK_HOME','OHOS_SDK_HOME','FLUTTER_ROOT','NO_COLOR','FORCE_COLOR','CLICOLOR','ANSI_COLORS_DISABLED','npm_config_color')
    try {
        $fzf = Get-JobsSetupFzf $project
        if ($SelectedPlatform -ceq 'Common') {
            Set-JobsSetupProgress sdk.flutter running '选择或安装公共 Flutter SDK'
            $flutter = Select-JobsSetupFlutter $project $fzf ''
            Save-JobsSetupProfile $project $flutter $null
            $SessionSdk.Flutter = $flutter
            Set-JobsSetupProgress sdk.java skipped
            Set-JobsSetupProgress sdk.flutter done $flutter.Mode -Version (Get-JobsSetupDetectedVersion $flutter)
            Write-JobsSetupMessage '公共 Dart/Flutter SDK 与工程环境已准备。' -Success
            return
        }
        $platform = $null
        if ($Action -eq 'project-setup') { Set-JobsSetupProgress platform.select running '选择本次配置的平台'; $platform = if ($SelectedPlatform) { $SelectedPlatform } else { Select-JobsSetupPlatform $project $fzf }; Set-JobsSetupProgress platform.select done $platform }
        $profile = if ($Action -eq 'gradle-download') { Get-JobsSetupProfile $project } else { $null }
        if ($Action -eq 'java-manage') {
            $java = Select-JobsSetupJava $project $fzf
            Set-JobsSetupProgress sdk.java done ('Java '+$java.Major) -Version ((Get-JobsSetupDetectedVersion $java)+' / '+$(if($java.Mode-ceq'jenv'){Get-JobsSetupManagerVersion 'jenv' $project}else{'jEnv 不适用（系统模式）'}))
            Save-JobsSetupJavaProfile $project $java
            Write-JobsSetupMessage ('Java 已检查：' + $java.Home + '；模式：' + $java.Mode + '。系统模式仅本次选择；完整保存请运行一键配置。')
            return
        }
        $needsJava = $Action -eq 'gradle-download' -or $platform -ceq 'Android'
        $java = $null
        if ($platform -ceq 'Ohos') {
            Set-JobsSetupProgress sdk.flutter running '核对工程要求及鸿蒙 Flutter 正式版'
            $flutter = Initialize-JobsSetupHarmonyEnvironment $project $null $fzf
            if ($flutter.PSObject.Properties['SdkOnlyNotice']) {
                $Notices[$platform] = $flutter.SdkOnlyNotice
                return
            }
        } elseif ($profile) {
            $flutter = Get-JobsSetupFlutter $profile.FlutterPath $project $profile.FlutterMode
            if ($needsJava) { $java = Get-JobsDependencyJava $project $fzf }
        } else {
            if ($null -ne $SessionSdk) {
                if (-not $SessionSdk.Flutter) { throw '本轮尚未准备公共 Flutter SDK。' }
                Set-JobsSetupProgress sdk.flutter running '复用本轮已配置的公共 Flutter SDK'
                $flutter = $SessionSdk.Flutter
            } else {
                Set-JobsSetupProgress sdk.flutter running '选择或安装 Flutter SDK'
                $flutter = Select-JobsSetupFlutter $project $fzf $platform
            }
            Set-JobsSetupProgress sdk.flutter done $flutter.Mode -Version (Get-JobsSetupDetectedVersion $flutter)
            if ($needsJava) {
            $javaFile = Join-Path $project '.jobs/java-environment.json'
            $java = $null
            if ([IO.File]::Exists($javaFile)) {
                Assert-JobsSetupFile $javaFile
                $javaSaved = Get-Content -LiteralPath $javaFile -Raw -Encoding UTF8 | ConvertFrom-Json
                if ($javaSaved.Platform -ceq 'Windows' -and $javaSaved.JavaMode -cin @('jenv','system')) {
                    Set-JobsSetupProgress sdk.java running '核对已保存的 Java SDK'
                    $reuse = Select-JobsSetupChoice $fzf 'Java 已保存选择' @('复用已保存的 Java SDK','重新安装/切换 Java SDK')
                    if ($reuse.StartsWith('复用')) { $java = Get-JobsSetupJava $javaSaved.JavaHome $project; $java | Add-Member -NotePropertyName Mode -NotePropertyValue $javaSaved.JavaMode }
                }
            }
            if ($null -eq $java) { Set-JobsSetupProgress sdk.java running '选择或安装 Java SDK'; $java = Select-JobsSetupJava $project $fzf }
            }
        }
        Set-JobsSetupProgress sdk.flutter done $flutter.Mode -Version (Get-JobsSetupDetectedVersion $flutter)
        if ($needsJava) {
            $javaVersion=Get-JobsSetupDetectedVersion $java
            $javaManager=if($java.Mode-ceq'jenv'){Get-JobsSetupManagerVersion 'jenv' $project}else{'jEnv 不适用（系统模式）'}
            Set-JobsSetupProgress sdk.java done ('Java '+$java.Major+'；'+$java.Mode) -Version ($javaVersion+' / '+$javaManager)
            Set-JobsSetupJavaProcess $project $java
        } elseif ($platform -cne 'Ohos') {
            # 鸿蒙已在 DevEco 工具链内报告实际 Java 版本。
            Set-JobsSetupProgress sdk.java skipped
        }
        if ($Action -eq 'project-setup') { Initialize-JobsSetupPlatform $project $flutter $java $fzf $platform }
        $gradle = $null
        if ($needsJava) {
            Set-JobsSetupProgress deps.gradle running '准备工程固定 Gradle 分发'
            if (-not [IO.Directory]::Exists((Join-Path $project 'android'))) { throw '当前工程没有 Android 平台，下载 Gradle 插件不适用。' }
            $gradle = Install-JobsSetupGradle $project $java $fzf
            Set-JobsSetupProgress deps.gradle done 'Gradle 分发阶段结束'
        } else {
            Set-JobsSetupProgress deps.gradle skipped
        }
        if ($platform -cne 'Ohos' -and ($null -eq $SessionSdk -or $needsJava)) { Save-JobsSetupProfile $project $flutter $java }
        Invoke-JobsSetupDependencies $project $flutter $gradle $fzf
        if ($Action -eq 'project-setup') { Invoke-JobsSetupTargetDependencies $project $flutter $java $fzf $platform $gradle }
        if ($gradle) { Write-JobsSetupMessage '所选 SDK 与 Pub 依赖准备完成，固定 Gradle 分发和构建插件已解析。' -Success }
        else { Write-JobsSetupMessage ($platform+' SDK 与工程依赖准备完成。') -Success }
        Set-JobsSetupProgress run.doctor running '正在检查所选环境'
        try { $readiness = Get-JobsSetupReadiness $project $flutter $platform }
        catch { Set-JobsSetupProgress run.doctor failed $_.Exception.Message; throw }
        Set-JobsSetupProgress run.doctor $(if($readiness.Ready){'done'}else{'waiting'}) '环境诊断已完成，详情见原始终端'
        if (-not $readiness.Ready) { throw ('环境诊断仍有缺项，请查看日志：' + $script:SetupLog) }
        if ($Action -eq 'project-setup') {
            Write-JobsSetupMessage ($platform+' 配置检查完成。未构建、安装或启动应用。') -Success
        }
    } finally {
        Restore-JobsSetupEnvironment $saved
        Remove-Variable SetupLog -Scope Script -ErrorAction SilentlyContinue
    }
}
Export-ModuleMember -Function Get-JobsSetupHarmonyRecordPath, Invoke-JobsProjectSetupAction, Invoke-JobsProjectDependencyAction, Invoke-JobsProjectDependencyArchiveAction
