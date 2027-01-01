# Unified Flutter menu actions. Project-local FVM only; never install or select global Flutter.

# Jobs enter-choice emphasis is display-only; input and business decisions stay with callers.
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
Import-Module (Join-Path $PSScriptRoot 'GitHealth.psm1') -DisableNameChecking -ErrorAction Stop

function Get-JobsToolsFvm {
    param([string]$Project)
    $modern = Join-Path $Project '.fvmrc'
    $legacy = Join-Path $Project '.fvm/fvm_config.json'
    if (-not [IO.File]::Exists($modern) -and -not [IO.File]::Exists($legacy)) { throw '项目尚未通过 FVM 绑定 SDK。请先使用安装/切换Flutter SDK版本；不会回退全局 Flutter。' }
    $configPath = if ([IO.File]::Exists($modern)) { $modern } else { $legacy }
    $config = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $pin = if ($config.PSObject.Properties['flutter']) { $config.flutter } elseif ($config.PSObject.Properties['flutterSdkVersion']) { $config.flutterSdkVersion } else { $null }
    if ($pin -isnot [string] -or [string]::IsNullOrWhiteSpace($pin)) { throw 'FVM 版本声明无效。' }
    $flutter = Join-Path $Project '.fvm/flutter_sdk/bin/flutter.bat'
    $dart = Join-Path $Project '.fvm/flutter_sdk/bin/cache/dart-sdk/bin/dart.exe'
    if (-not [IO.File]::Exists($flutter) -or -not [IO.File]::Exists($dart)) { throw '项目 FVM SDK 不完整，请通过版本管理入口修复。' }
    return [pscustomobject]@{ Flutter = $flutter; Dart = $dart }
}

function Get-JobsDependencyUpgradeSdk {
    param([string]$Project)
    if ([IO.File]::Exists((Join-Path $Project '.fvmrc')) -or [IO.File]::Exists((Join-Path $Project '.fvm/fvm_config.json'))) {
        return Get-JobsToolsFvm $Project
    }
    $setup = Import-Module (Join-Path $PSScriptRoot 'ProjectSetup.psm1') -PassThru -DisableNameChecking
    $profile = & $setup { param($Path) Get-JobsSetupProfile $Path } $Project
    if (-not $profile -or $profile.FlutterMode -cne 'system') { return Get-JobsToolsFvm $Project }

    $flutter = $profile.FlutterPath
    if (-not [IO.Path]::IsPathRooted($flutter) -or [IO.Path]::GetFileName($flutter) -ine 'flutter.bat' -or
        -not [IO.File]::Exists($flutter)) {
        throw '已记录的系统 Flutter SDK 不可用，请先通过现有 Flutter 工具重新绑定。'
    }
    $flutter = [IO.Path]::GetFullPath($flutter)
    $dart = Join-Path (Split-Path -Parent $flutter) 'cache/dart-sdk/bin/dart.exe'
    if (-not [IO.File]::Exists($dart)) { throw '已记录的 Flutter 缺少同源 Dart SDK，请先修复该 SDK。' }
    return [pscustomobject]@{ Flutter = $flutter; Dart = $dart }
}

function Find-JobsUpgradeOhpm {
    if ($env:JOBS_FLUTTER_UPGRADE_OHPM) { return $env:JOBS_FLUTTER_UPGRADE_OHPM }
    $devecoRoot = if ($env:DEVECO_STUDIO_HOME) { $env:DEVECO_STUDIO_HOME } else { $env:TOOL_HOME }
    if (-not $devecoRoot) {
        $homes = @(foreach ($base in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
            if ($base) {
                foreach ($relative in @('Huawei/DevEco Studio', 'Huawei/DevEcoStudio')) {
                    $candidate = Join-Path $base $relative
                    if ([IO.Directory]::Exists($candidate)) { $candidate }
                }
            }
        })
        $homes = @($homes | Select-Object -Unique)
        if ($homes.Count -eq 1) { $devecoRoot = $homes[0] }
    }
    if (-not $devecoRoot -or -not [IO.Path]::IsPathRooted($devecoRoot)) { return }
    foreach ($directory in @('tools/ohpm/bin', 'ohpm/bin')) {
        foreach ($name in @('ohpm.bat', 'ohpm.cmd', 'ohpm.exe')) {
            $file = Join-Path $devecoRoot ($directory + '/' + $name)
            if ([IO.File]::Exists($file)) { return [IO.Path]::GetFullPath($file) }
        }
    }
}

function Invoke-JobsDependencyUpgrade {
    param([string]$Project, [string]$Group)
    $identity = Import-Module (Join-Path $PSScriptRoot 'Actions/sdk-manage/Scripts/Action.psm1') -PassThru -DisableNameChecking -Scope Local
    & $identity { param($Path) Assert-JobsFlutterProject $Path } $Project
    $worker = Join-Path $PSScriptRoot 'DependencyUpgrade/FlutterDependencyUpgrade.dart'
    if (-not [IO.File]::Exists($worker)) { throw '安装包缺少依赖升级脚本，请重新安装 Flutter 辅助工具。' }
    $sdk = Get-JobsDependencyUpgradeSdk $Project
    $start = New-Object Diagnostics.ProcessStartInfo
    $start.FileName = $sdk.Dart
    $start.Arguments = (@($worker, $Project, $Group, $sdk.Flutter) | ForEach-Object { Quote-JobsArgument $_ }) -join ' '
    $start.WorkingDirectory = $Project
    $start.UseShellExecute = $false
    if ($Group -in @('all', 'harmony') -and [IO.Directory]::Exists((Join-Path $Project 'ohos'))) {
        $ohpm = Find-JobsUpgradeOhpm
        if ($ohpm) { $start.EnvironmentVariables['JOBS_FLUTTER_UPGRADE_OHPM'] = $ohpm }
    }

    # 继承 CMD 的输入输出，使 Dart 直接显示分组日志及确认提示。
    $beforeEncoding = $null
    $process = $null
    try {
        if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT -and -not [Console]::IsOutputRedirected) {
            $beforeEncoding = [Console]::OutputEncoding
            [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
        }
        $process = [Diagnostics.Process]::Start($start)
        if (-not $process) { throw '无法启动当前 Flutter SDK 的 Dart。' }
        $process.WaitForExit()
        return $process.ExitCode
    } finally {
        if ($process) { $process.Dispose() }
        if ($beforeEncoding) { [Console]::OutputEncoding = $beforeEncoding }
    }
}

function Repair-JobsToolsAndroidSdk {
    param([string]$Project, [switch]$Confirmed)
    if (-not [IO.Directory]::Exists((Join-Path $Project 'android'))) { throw '本项目没有 android/ 平台目录。' }
    $introStyle = @{}
    if (Test-JobsEnterChoiceColor) { $introStyle.ForegroundColor = 'Green' }
    Write-Host @introStyle ('修复 Android SDK / platforms 缺失；项目：' + $Project)
    Write-Host @introStyle '补齐官方 SDK、Java 与构建组件；许可由本人确认，只更新项目 local.properties，不修改全局 Flutter 或 PATH。'
    if (-not $Confirmed) {
        do {
            $introAnswer = Read-JobsEnterChoiceHost '按回车继续，Ctrl+C 取消'
            if ($null -eq $introAnswer) { return }
        } until ($introAnswer.Length -eq 0)
    }
    $support = Import-Module (Join-Path $PSScriptRoot 'Actions/android-support/Scripts/Action.psm1') -PassThru -DisableNameChecking
    & $support {
        param($Project)
        [void](Get-JobsAndroidArchitecture)
        $sdk = Get-JobsAndroidSdk
        $localConfig = Join-Path $Project 'android/local.properties'
        if ([IO.File]::Exists($localConfig)) {
            if ((Get-Item -LiteralPath $localConfig).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'local.properties 是链接。' }
            if ([IO.File]::ReadAllText($localConfig) -match '(?m)^\s*sdk\.dir\s*=\s*(.+)$') {
                $sdk = [regex]::Replace($Matches[1].TrimEnd("`r"), '\\([\\:=#! ])', '$1')
                if (-not [IO.Path]::IsPathRooted($sdk)) { throw '项目 sdk.dir 必须是绝对路径。' }
            }
        }
        [void][IO.Directory]::CreateDirectory($sdk)
        $java = Get-JobsAndroidJava
        $tools = Get-JobsAndroidHealthyTools $sdk $java
        $listing = Invoke-JobsAndroidTool $java $tools 'sdkmanager' @(('--sdk_root=' + $sdk), '--list', '--channel=0') -TimeoutSeconds 120
        $api = $null
        foreach ($relative in @('android/app/build.gradle', 'android/app/build.gradle.kts', '.fvm/flutter_sdk/packages/flutter_tools/gradle/src/main/kotlin/FlutterExtension.kt')) {
            $source = Join-Path $Project $relative
            if ([IO.File]::Exists($source) -and [IO.File]::ReadAllText($source) -match 'compileSdk(?:Version)?\s*(?:=\s*)?(\d+)') { $api = $Matches[1]; break }
        }
        if (-not $api) {
            $apis = @([regex]::Matches($listing, '(?m)^\s*platforms;android-(\d+)\s*\|') | ForEach-Object { [int]$_.Groups[1].Value } | Sort-Object)
            if ($apis.Count -eq 0) { throw '无法确定稳定 Android platform。' }
            $api = [string]$apis[-1]
        }
        $builds = @([regex]::Matches($listing, '(?m)^\s*build-tools;(\d+\.\d+\.\d+)\s*\|') | ForEach-Object { [version]$_.Groups[1].Value } | Sort-Object)
        if ($builds.Count -eq 0) { throw '无法确定稳定 build-tools。' }
        $build = [string]$builds[-1]
        foreach ($relative in @('android/app/build.gradle', 'android/app/build.gradle.kts')) {
            $source = Join-Path $Project $relative
            if ([IO.File]::Exists($source) -and [IO.File]::ReadAllText($source) -match 'buildToolsVersion\s*(?:=\s*)?["''](\d+\.\d+\.\d+)') { $build = $Matches[1]; break }
        }
        $required = @{
            'platform-tools' = 'platform-tools/adb.exe'
            ('platforms;android-' + $api) = ('platforms/android-' + $api + '/android.jar')
            ('build-tools;' + $build) = ('build-tools/' + $build + '/aapt2.exe')
        }
        foreach ($package in ($required.Keys | Sort-Object)) {
            if (-not [IO.File]::Exists((Join-Path $sdk $required[$package]))) {
                Invoke-JobsAndroidTool $java $tools 'sdkmanager' @(('--sdk_root=' + $sdk), '--install', $package, '--channel=0') -Interactive
            }
            if (-not [IO.File]::Exists((Join-Path $sdk $required[$package]))) { throw ('组件安装后复检失败：' + $package) }
        }
        $config = Join-Path $Project 'android/local.properties'
        $before = ''
        if ([IO.File]::Exists($config)) {
            if ((Get-Item -LiteralPath $config).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'local.properties 是链接，未写入。' }
            $before = [IO.File]::ReadAllText($config)
        }
        $backup = Join-Path $Project ('android/.jobs-sdk-backup-' + [guid]::NewGuid().ToString('N'))
        [void][IO.Directory]::CreateDirectory($backup)
        [IO.File]::WriteAllText((Join-Path $backup 'local.properties'), $before, (New-Object Text.UTF8Encoding($false)))
        $next = [regex]::Replace($before, '(?m)^sdk\.dir\s*=.*(?:\r?\n|$)', '')
        $escaped = $sdk.Replace('\', '\\').Replace(':', '\:').Replace(' ', '\ ')
        $next = $next.TrimEnd("`r", "`n") + "`r`nsdk.dir=" + $escaped + "`r`n"
        [IO.File]::WriteAllText($config, $next, (New-Object Text.UTF8Encoding($false)))
        Write-Host ('SDK 组件已验证，项目 sdk.dir 已修复；备份：' + $backup)
    } $Project
}

# Only run native Dart executables before the user authorizes SDK preparation.
function Find-JobsDoctorRunner {
    param([string]$Project)
    $native = Import-Module (Join-Path $PSScriptRoot 'Actions/import-dependencies/Scripts/Action.psm1') -PassThru -DisableNameChecking
    $migration = Import-Module (Join-Path $PSScriptRoot 'FlutterDependencyMigration.psm1/FlutterDependencyMigration.psm1') -PassThru -DisableNameChecking
    $candidates = @((Join-Path $Project '.fvm/flutter_sdk/bin/cache/dart-sdk/bin/dart.exe'))
    $candidates += @(& $migration { Get-JobsMigrationSystemDartCandidates })
    foreach ($cache in @($env:FVM_CACHE_PATH,(Join-Path $env:USERPROFILE 'fvm')) | Where-Object { $_ -and [IO.Path]::IsPathRooted($_) } | Select-Object -Unique) {
        $versions = Join-Path $cache 'versions'
        if ([IO.Directory]::Exists($versions)) {
            foreach ($sdk in Get-ChildItem -LiteralPath $versions -Directory) { $candidates += Join-Path $sdk.FullName 'bin/cache/dart-sdk/bin/dart.exe' }
        }
    }
    foreach ($file in $candidates | Select-Object -Unique) {
        if (-not (& $native {param($f) Test-JobsImporterNativeExecutable $f} $file)) { continue }
        try { $probe = Invoke-JobsProcess -FilePath $file -Arguments @('--version') -WorkingDirectory $Project -TimeoutSeconds 15 }
        catch { continue }
        if ($probe.ExitCode -eq 0 -and ($probe.StdOut+$probe.StdErr) -match 'Dart SDK version:') { return $file }
    }
}

function Invoke-JobsDoctor {
    param([string]$Project,[string]$Action)
    $previous = $env:JOBS_FLUTTER_DOCTOR_CONFIRMED
    $previousRecord = $env:JOBS_HARMONY_TOOLCHAIN_RECORD
    $previousSdk = $env:JOBS_HARMONY_FLUTTER_SDK
    try {
        $dart = $null
        if ($Action -eq 'harmony-doctor') {
            $setup = Import-Module (Join-Path $PSScriptRoot 'ProjectSetup.psm1') -PassThru -DisableNameChecking
            $record = & $setup { param($p) Get-JobsSetupHarmonyRecordPath $p } $Project
            $env:JOBS_HARMONY_TOOLCHAIN_RECORD = $null
            $env:JOBS_HARMONY_FLUTTER_SDK = $null
            if (Test-Path -LiteralPath $record) {
                $recordItem = Get-Item -LiteralPath $record -Force -ErrorAction Stop
                if ($recordItem.PSIsContainer) { throw '鸿蒙工具链记录必须为普通文件。' }
                $entry = $recordItem
                while ($null -ne $entry) {
                    if (($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw '鸿蒙工具链记录路径含重解析点。' }
                    $entry = if ($entry -is [IO.DirectoryInfo]) { $entry.Parent } else { $entry.Directory }
                }
                $saved = Get-Content -LiteralPath $record -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
                if ($saved.Project -ine $Project -or $saved.FlutterSdk -isnot [string] -or -not [IO.Path]::IsPathRooted($saved.FlutterSdk)) { throw '鸿蒙环境回执的项目或 SDK 路径无效，请重新执行一键配置。' }
                $dart = Join-Path $saved.FlutterSdk 'bin/cache/dart-sdk/bin/dart.exe'
                if ([IO.File]::Exists($dart)) {
                    try {
                        $probe = Invoke-JobsProcess -FilePath $dart -Arguments @('--version') -WorkingDirectory $Project -TimeoutSeconds 15
                        if ($probe.ExitCode -ne 0 -or ($probe.StdOut+$probe.StdErr) -notmatch 'Dart SDK version:') { $dart = $null }
                    } catch { $dart = $null }
                } else { $dart = $null }
                $env:JOBS_HARMONY_TOOLCHAIN_RECORD = $record
                $env:JOBS_HARMONY_FLUTTER_SDK = $saved.FlutterSdk
            }
        }
        if (-not $dart) { $dart = Find-JobsDoctorRunner $Project }
        if (-not $dart) {
            if ($Action -in @('ios-doctor','macos-doctor','linux-doctor')) { throw ('Windows 无法运行该目标的本机构建体检，请在对应系统打开：'+$Action) }
            Write-JobsEnterChoiceText "缺少 Dart，将按需准备 Git、FVM 和稳定版 Flutter，再体检项目：$Project。修复前另行确认。" -ForegroundColor Green
            do {
                Write-JobsEnterChoiceText '按回车继续，Ctrl+C 取消。' -NoNewline -Question
                $answer = [Console]::ReadLine()
                if ($null -eq $answer) { return }
            } until ($answer.Length -eq 0)
            $manager = Import-Module (Join-Path $PSScriptRoot 'Actions/sdk-manage/Scripts/Action.psm1') -PassThru -DisableNameChecking
            $dart = & $manager {
                $scratch = Join-Path ([IO.Path]::GetTempPath()) ('JobsFlutterDoctor-' + [guid]::NewGuid().ToString('N'))
                [void][IO.Directory]::CreateDirectory($scratch)
                $chain = Get-JobsFvmToolchain $scratch $scratch -SkipSelector
                $install = Invoke-JobsFvmTool $chain.Fvm @('install','stable','--skip-pub-get') $scratch -TimeoutSeconds 3600 -LiveCapture
                if ($install.ExitCode -ne 0) { throw 'FVM 准备体检运行器失败。' }
                $sdk = Join-Path $chain.Context.versionsCachePath 'stable'
                $flutter = Join-Path $sdk 'bin/flutter.bat'
                $version = Invoke-JobsFvmTool $flutter @('--version','--machine') $scratch -TimeoutSeconds 1800 -LiveCapture
                $dart = Join-Path $sdk 'bin/cache/dart-sdk/bin/dart.exe'
                if ($version.ExitCode -ne 0 -or -not [IO.File]::Exists($dart)) { throw 'FVM 缓存中的体检 Dart 尚未就绪。' }
                return $dart
            }
            $env:JOBS_FLUTTER_DOCTOR_CONFIRMED = '1'
        } elseif ($Action -notin @('ios-doctor','macos-doctor','linux-doctor')) {
            if (-not (Confirm-JobsScriptStart @('Flutter 项目体检', '检查 Git for Windows，按需安装或升级，再运行 Flutter 诊断。'))) { return }
            Invoke-JobsWindowsGitHealth
            $env:JOBS_FLUTTER_DOCTOR_CONFIRMED = '1'
        }
        & $dart (Join-Path $PSScriptRoot 'FlutterProjectTools.dart') $Action $Project
        if ($LASTEXITCODE -ne 0) { throw ('Flutter 体检失败，退出码：'+$LASTEXITCODE) }
    } finally {
        $env:JOBS_FLUTTER_DOCTOR_CONFIRMED = $previous
        $env:JOBS_HARMONY_TOOLCHAIN_RECORD = $previousRecord
        $env:JOBS_HARMONY_FLUTTER_SDK = $previousSdk
    }
}

# 仅交互入口确认一次，后台任务和业务选择不重复等待。
function Confirm-JobsScriptStart {
    param([string[]]$Lines)
    foreach ($line in $Lines) { Write-JobsEnterChoiceText $line -ForegroundColor Green }
    do {
        Write-JobsEnterChoiceText '按回车继续，Ctrl+C 取消。' -NoNewline -Question
        $answer = [Console]::ReadLine()
        if ($null -eq $answer) { return $false }
    } until ($answer.Length -eq 0)
    return $true
}

function Invoke-JobsFeature {
    param([string]$Target, [ValidateSet('run','pub-get','extract','export-private-dependencies','import-private-dependencies','export-all-dependencies','import-all-dependencies','import-dependencies','sdk-version','sdk-manage','ohos-sdk-manage','java-manage','android-dependencies','ohos-dependencies','native-dependencies','flutter-precache','web-dependencies','export-gradle-dependencies','import-gradle-dependencies','export-ohos-dependencies','import-ohos-dependencies','export-native-dependencies','import-native-dependencies','export-precache-dependencies','import-precache-dependencies','export-web-dependencies','import-web-dependencies','gradle-download','project-setup','package','build-harmony','codegen','native-doctor','harmony-doctor','android-doctor','ios-doctor','web-doctor','macos-doctor','windows-doctor','linux-doctor','maintenance','maint-global','maint-clean','maint-ios','maint-android','maint-ohos','maint-web','maint-macos','maint-windows','maint-linux','maint-clean-get','maint-get','maint-upgrade','maint-repair','maint-pub','maint-gradle','maint-sdk','repair-android','repair-imports','repair-namespace','upgrade-dependencies','upgrade-pub','upgrade-android','upgrade-harmony','upgrade-web','upgrade-windows','upgrade-native','repair-package-imports','upgrade-linux','package-android')][string]$Action)
    $project = Resolve-JobsTarget $Target
    if ($Action -eq 'run') {
        $runner = Import-Module (Join-Path $PSScriptRoot 'Actions/run/Scripts/Action.psm1') -PassThru -DisableNameChecking
        & $runner { param($Path) Invoke-JobsFeature -Target $Path } $project
        return
    }
    if (-not [IO.File]::Exists((Join-Path $project 'pubspec.yaml')) -or ($Action -notin @('import-dependencies','import-private-dependencies','export-all-dependencies','import-all-dependencies') -and -not [IO.Directory]::Exists((Join-Path $project 'lib')))) { throw '请选择 Flutter 工程根目录。' }
    # 直接交给命令行引擎的动作在此等待，独立脚本自行展示和确认。
    $menuTitle = 'Flutter 开发辅助工具'
    if ($Action -like 'maint-*') {
        Import-Module (Join-Path $PSScriptRoot 'FeatureActions.psm1') -DisableNameChecking -Scope Local
        $menuTitle = Get-JobsFlutterMaintenanceTitle -Action $Action
    }
    $intro = switch -Wildcard ($Action) {
        'maint-*' { '用 fzf 核对本次命令和范围。共享缓存（多个项目共用的依赖包或 SDK 文件）清理后可能需要重新下载。' }
        'upgrade-*' { '检查可升级的依赖并列出计划，输入大写 YES 后才按计划修改工程。' }
        'ohos-sdk-manage' { '为当前项目选择鸿蒙 Flutter SDK，可能下载工具并切换项目绑定。' }
        'repair-imports' { '检查 Dart URI 中的中文路径，确认后可能改写项目源码。' }
        'repair-package-imports' { '检查 Dart 相对 import，确认后改用 package 引用。' }
        'repair-namespace' { '检查 Android 命名空间，修复前核对变更。' }
        'repair-android' { '修复当前工程所需的 Android 工具链，可能下载和安装组件。' }
        'maintenance' { '用 fzf 选择依赖维护或缓存清理。共享缓存（多个项目共用的依赖包或 SDK 文件）清理后可能需要重新下载。执行前请核对范围。' }
    }
    if ($intro -and -not (Confirm-JobsScriptStart @($menuTitle, $intro))) { return }
    if ($Action.StartsWith('upgrade-', [StringComparison]::Ordinal)) {
        Invoke-JobsWindowsGitHealth
        $group = if ($Action -ceq 'upgrade-dependencies') { 'all' } else { $Action.Substring('upgrade-'.Length) }
        return (Invoke-JobsDependencyUpgrade -Project $project -Group $group)
    }
    if ($Action -in @('export-all-dependencies','import-all-dependencies')) {
        $migration = Import-Module (Join-Path $PSScriptRoot 'FlutterDependencyMigration.psm1/FlutterDependencyMigration.psm1') -PassThru -DisableNameChecking
        & $migration { param($p,$a) Invoke-JobsFlutterMigration -Project $p -Action $a } $project $Action
        return
    }
    if ($Action -in @('export-private-dependencies','import-private-dependencies')) {
        $workerAction = if ($Action -eq 'export-private-dependencies') { 'extract' } else { 'import-dependencies' }
        $worker = Import-Module (Join-Path $PSScriptRoot ('Actions/' + $workerAction + '/Scripts/Action.psm1')) -PassThru -DisableNameChecking
        & $worker { param($Path) Invoke-JobsFeature -Target $Path -PrivateOnly } $project
        return
    }
    if ($Action -cmatch '^(export|import)-(gradle|ohos|native|precache|web)-dependencies$') {
        $setup = Import-Module (Join-Path $PSScriptRoot 'ProjectSetup.psm1') -PassThru -DisableNameChecking
        & $setup { param($p,$a) Invoke-JobsProjectDependencyArchiveAction -Target $p -Action $a } $project $Action
        return
    }
    if ($Action -in @('pub-get','android-dependencies','ohos-dependencies','native-dependencies','flutter-precache','web-dependencies')) {
        $setup = Import-Module (Join-Path $PSScriptRoot 'ProjectSetup.psm1') -PassThru -DisableNameChecking
        & $setup { param($p,$a) Invoke-JobsProjectDependencyAction -Target $p -Action $a } $project $Action
        return
    }
    if ($Action -in @('project-setup','gradle-download','java-manage')) {
        $setup = Import-Module (Join-Path $PSScriptRoot 'ProjectSetup.psm1') -PassThru -DisableNameChecking
        & $setup { param($p,$a) Invoke-JobsProjectSetupAction -Target $p -Action $a } $project $Action
        return
    }
    if ($Action -eq 'package-android') {
        $packager = Import-Module (Join-Path $PSScriptRoot 'Actions/package/Scripts/Action.psm1') -PassThru -DisableNameChecking
        & $packager { param($Path) Invoke-JobsFlutterPackageAction -Target $Path -AndroidOnly } $project
        return
    }
    if ($Action -eq 'build-harmony') {
        $packager = Import-Module (Join-Path $PSScriptRoot 'Actions/package/Scripts/Action.psm1') -PassThru -DisableNameChecking
        & $packager { param($Path) Invoke-JobsFlutterHarmonyAction -Target $Path } $project
        return
    }
    if ($Action -eq 'ohos-sdk-manage') {
        $harmony = Import-Module (Join-Path $PSScriptRoot 'HarmonySdk.psm1') -PassThru -DisableNameChecking
        & $harmony { param($Path) Invoke-JobsHarmonySdkAction -Target $Path } $project
        return
    }
    if ($Action -eq 'sdk-manage') {
        $harmony = Import-Module (Join-Path $PSScriptRoot 'HarmonySdk.psm1') -PassThru -DisableNameChecking
        if (& $harmony { param($Path) Test-JobsManagedHarmonyBinding $Path } $project) {
            if (-not (Confirm-JobsScriptStart @('切换 Flutter SDK', '从当前项目的鸿蒙绑定切回官方 Flutter SDK，安装和切换前另行确认。'))) { return }
            & $harmony { param($Path) Invoke-JobsNativeSdkFromHarmony -Target $Path } $project
            return
        }
    }
    if ($Action.EndsWith('-doctor', [StringComparison]::Ordinal)) { Invoke-JobsDoctor $project $Action; return }
    if ($Action -ceq 'repair-package-imports') {
        $dart = Find-JobsDoctorRunner $project
        if (-not $dart) { $dart = (Get-JobsToolsFvm $project).Dart }
        & $dart (Join-Path $PSScriptRoot 'RepairPackageImports.dart/RepairPackageImports.dart') $Action $project
        if ($LASTEXITCODE -ne 0) { throw ('Dart 导入修复失败，退出码 ' + $LASTEXITCODE) }
        return
    }
    if ($Action -eq 'maintenance' -or $Action -clike 'maint-*') { Invoke-JobsWindowsGitHealth }
    if ($Action -ne 'sdk-manage') { $sdk = Get-JobsToolsFvm $project }
    if ($Action -in @('repair-imports','repair-namespace','maintenance') -or $Action -clike 'maint-*') {
        & $sdk.Dart (Join-Path $PSScriptRoot 'FlutterProjectTools.dart') $Action $project
        if ($LASTEXITCODE -ne 0) { throw ('Flutter 工具返回失败：' + $LASTEXITCODE) }
        return
    }
    if ($Action -eq 'repair-android') { Repair-JobsToolsAndroidSdk $project; return }
    $modulePath = Join-Path $PSScriptRoot ('Actions/' + $Action + '/Scripts/Action.psm1')
    $worker = Import-Module $modulePath -PassThru -DisableNameChecking
    & $worker { param($Path) Invoke-JobsFeature -Target $Path } $project
}
Export-ModuleMember -Function Invoke-JobsFeature
