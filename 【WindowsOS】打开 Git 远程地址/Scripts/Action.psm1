# Action.psm1
# JobsGitRemoteOpener
# Created by Jobs on 2026年10月18日，星期日.


# 源包装与已发布 flat 布局共用路径，兼容旧收据且不跟随包装目录链接。
# JOBS_FZF_SELECTION_CORE_V1_BEGIN
# 将选择器诊断交给当前业务日志，先剥离控制码并脱敏展示地址。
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
# 在真实控制台渲染问句后读取输入，降级时保持纯文本。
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
# 将选择器诊断送往当前业务日志，剥离控制码并隐藏敏感地址。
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
    if ($Items.Count -eq 1 -and -not $Multiple -and -not $RequireConfirmation) { return [pscustomobject]@{ Action = 'selected'; Items = @($Items[0]) } }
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
        $header = if ($Multiple) { "↑/↓ 或 Tab 导航；回车勾选/取消，空格确认；$navigation；操作行回车执行；Esc / Ctrl+C 取消" } else { "↑/↓ 或 Tab 导航；回车确认；$navigation；Esc / Ctrl+C 取消" }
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
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'Common.psm1') -DisableNameChecking
Import-Module (Join-Path $PSScriptRoot 'GitHealth.psm1') -DisableNameChecking -ErrorAction Stop

# 解析工作树；单远端直接使用，多远端只接受用户明确选择。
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

    $selectedRemote = $remotes[0]
    if ($remotes.Count -gt 1) {
        if (-not $Interactive) {
            Start-JobsGitRemoteSelector -Directory $targetDirectory
            return $null
        }
        if (-not (Confirm-JobsScriptStart @('在下方选择一个远端并打开，不修改已有配置。'))) { return }
        $selectedRemote = Select-JobsGitRemoteName -Git $git -Directory $targetDirectory -Remotes $remotes
        if ($null -eq $selectedRemote) { return $null }
    }
    # 保持既有地址转换语义，读取配置原值，不应用 insteadOf。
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

# 无远端或多远端时启动可见控制台，单远端仍由原隐藏入口直接打开。
function Start-JobsGitRemoteSelector {
    param([string]$Directory)
    $entry = Resolve-JobsScriptLayoutPath (Join-Path $PSScriptRoot 'Invoke.ps1')
    $shell = Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::System)) 'WindowsPowerShell/v1.0/powershell.exe'
    if (-not (Test-Path -LiteralPath $shell -PathType Leaf)) { throw '未找到系统 Windows PowerShell，无法显示远端选择器。' }
    $arguments = @('-NoLogo', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Normal', '-File',
        (Quote-JobsArgument -Value $entry), '-Target', (Quote-JobsArgument -Value $Directory), '-SelectRemote')
    Start-Process -FilePath $shell -ArgumentList ($arguments -join ' ') -WorkingDirectory $Directory -WindowStyle Normal
}
# 用远端名与脱敏网页地址展示候选，取消及无效结果均不打开浏览器。
function Select-JobsGitRemoteName {
    param([string]$Git, [string]$Directory, [string[]]$Remotes)
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { throw '远端选择需要可交互控制台，请重新从右键菜单启动。' }
    $entries = @()
    foreach ($name in $Remotes) {
        if ($name -match '[\x00-\x20\x7f]') { throw 'Git 远端名称包含无法显示的字符。' }
        $configured = Invoke-JobsProcess -FilePath $Git -Arguments @('-C', $Directory, 'config', '--null', '--get-all', ('remote.' + $name + '.url'))
        $label = '[无法转换为网页的地址]'
        if ($configured.ExitCode -eq 0) {
            try { $label = ConvertTo-JobsWebUrl -Remote $configured.StdOut.Split([char]0)[0] } catch { }
        }
        $entries += $name + "`t" + $label
    }
    $selection = Select-JobsFzfItems -Title '打开 Git 远端' -Items $entries
    if ($selection.Action -cne 'selected') { return $null }
    return ([string]$selection.Items[0] -split "`t", 2)[0]
}
# 将网络 Git 地址转换为不含凭据的浏览器网页地址。
function ConvertTo-JobsWebUrl {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Remote)

    $value = $Remote.Trim()
    if ([string]::IsNullOrWhiteSpace($value) -or $value -match '[\x00-\x20\x7f\\]') {
        throw '该 Git 远端不能转换为仓库网页地址。'
    }
    $scheme = 'https'
    $hostName = ''
    $repositoryPath = ''
    $portSuffix = ''
    if ($value -match '^[A-Za-z][A-Za-z0-9+.-]*://') {
        $uri = $null
        if (-not [Uri]::TryCreate($value, [UriKind]::Absolute, [ref]$uri)) {
            throw 'Git 远端 URL 格式不正确。'
        }
        if ($uri.Scheme -notin @('https', 'http', 'ssh', 'git')) {
            throw '仅支持 HTTP、HTTPS、SSH 与 Git 协议的仓库网页地址。'
        }
        if ([string]::IsNullOrWhiteSpace($uri.Host)) {
            throw 'Git 远端缺少服务器名称。'
        }
        $hostName = $uri.Host
        if ($hostName.Contains(':') -and -not $hostName.StartsWith('[')) {
            $hostName = '[' + $hostName + ']'
        }
        $repositoryPath = $uri.AbsolutePath
        if ($uri.Scheme -in @('http', 'https')) {
            $scheme = $uri.Scheme
            # 保留用户显式指定的 HTTP 端口，SSH/Git 传输端口不适用于浏览器。
            $authority = [regex]::Match($value, '^[^:]+://(?<authority>[^/?#]+)').Groups['authority'].Value
            $authority = $authority.Substring($authority.LastIndexOf('@') + 1)
            if ($authority -match ':(?<port>[0-9]+)$') {
                $portSuffix = ':' + $Matches['port']
            }
        }
    }
    elseif ($value -match '^[A-Za-z]:' -or $value -match '^(?i:https?|ssh|git|file|ext|local|ftp|ftps|sftp|mailto|data|javascript|powershell):') {
        throw '本地路径和非仓库网络协议不能作为网页打开。'
    }
    elseif ($value -match '^(?:[^@/:\s]+@)?(?<host>\[[^\]]+\]|[^@/:\s]+):(?<path>.+)$') {
        $hostName = $Matches['host']
        $repositoryPath = $Matches['path']
        if ($repositoryPath.StartsWith(':')) {
            throw '不支持 Git 远端的外部命令协议。'
        }
    }
    else {
        throw '该 Git 远端不是可打开的网络仓库地址。'
    }

    $repositoryPath = ($repositoryPath -split '[?#]', 2)[0].TrimEnd('/')
    if ($repositoryPath.EndsWith('.git', [StringComparison]::OrdinalIgnoreCase)) {
        $repositoryPath = $repositoryPath.Substring(0, $repositoryPath.Length - 4)
    }
    $repositoryPath = $repositoryPath.TrimStart('/')
    if ([string]::IsNullOrEmpty($repositoryPath)) {
        throw 'Git 远端缺少仓库路径。'
    }
    if ($hostName -in @('ssh.dev.azure.com', 'vs-ssh.visualstudio.com') -and $repositoryPath -match '^v3/(?<organization>[^/]+)/(?<project>[^/]+)/(?<repository>.+)$') {
        $hostName = 'dev.azure.com'
        $repositoryPath = $Matches['organization'] + '/' + $Matches['project'] + '/_git/' + $Matches['repository']
        $portSuffix = ''
    }

    $webUri = $null
    $webUrl = $scheme + '://' + $hostName + $portSuffix + '/' + $repositoryPath
    if (-not [Uri]::TryCreate($webUrl, [UriKind]::Absolute, [ref]$webUri) -or $webUri.HostNameType -eq [UriHostNameType]::Unknown -or $webUri.UserInfo) {
        throw '转换后的仓库网页地址不合法。'
    }
    # 浏览器地址不保留 userinfo、查询串或片段，避免把凭据带到浏览器及历史记录。
    return $webUrl
}

# 打开选定远端，转交控制台或取消时不启动浏览器。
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
        if ($null -eq $remote) { return }
        $url = ConvertTo-JobsWebUrl -Remote $remote
        Start-Process -FilePath $url
    } finally {
        foreach ($name in $saved.Keys) { [Environment]::SetEnvironmentVariable($name,$saved[$name],'Process') }
    }
}

Export-ModuleMember -Function Invoke-JobsFeature
