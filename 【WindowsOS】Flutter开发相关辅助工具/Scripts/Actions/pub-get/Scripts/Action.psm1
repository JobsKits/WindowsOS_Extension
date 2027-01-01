# Action.psm1
# JobsFlutterPubGet
# Created by Jobs on 2026年10月18日，星期日.


# Jobs enter-choice emphasis is display-only; input and business decisions stay with callers.

# 源包装与已发布 flat 布局共用路径，兼容旧收据且不跟随包装目录链接。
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
. (Resolve-JobsScriptLayoutPath (Join-Path $PSScriptRoot 'SdkDownloadOutput.ps1'))

# 只装饰 Pub 任务的终端副本。两路 SDK 原始输出继续交给原有解析器和日志。
function Start-JobsPubOutput {
    if (-not ('Jobs.PubOutput' -as [type])) {
        try {
            Add-Type -ErrorAction Stop -TypeDefinition @'
using System;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;
namespace Jobs {
    public sealed class PubOutput : TextWriter {
        readonly TextWriter sink;
        public PubOutput(TextWriter sink) { this.sink = sink; }
        public override Encoding Encoding { get { return sink.Encoding; } }
        public override void Flush() { sink.Flush(); }
        public override void Write(char value) { sink.Write(value); }
        public override void Write(string value) { sink.Write(Render(value)); }
        public override void WriteLine(string value) { sink.WriteLine(Render(value)); }
        static string Render(string value) {
            if (String.IsNullOrEmpty(value)) return value;
            return Regex.Replace(value, @"[^\r\n]+", delegate(Match row) {
                string line = row.Value;
                if (Regex.IsMatch(line, @"^\s*(?:Dart SDK version:\s+\S+.*|Got dependencies!|Changed \d+ dependenc(?:y|ies)!)\s*$")) return "\x1b[92m" + line + "\x1b[0m";
                if (Regex.IsMatch(line, @"^\s*(Resolving dependencies|Downloading packages)\.\.\.\s*$")) return "\x1b[93m" + line + "\x1b[0m";
                if (Regex.IsMatch(line, @"^\s*Failed to (update|get|upgrade) packages\.\s*$")) return "\x1b[91m" + line + "\x1b[0m";
                return line;
            });
        }
    }
}
'@
        } catch { Write-Verbose '当前终端无法启用 Pub 进度配色，继续使用原输出。'; return }
    }
    $previous = @{ Out = [Console]::Out; Error = [Console]::Error }
    try {
        [Console]::SetOut([Jobs.PubOutput]::new($previous.Out))
        [Console]::SetError([Jobs.PubOutput]::new($previous.Error))
        return $previous
    } catch { Stop-JobsPubOutput $previous }
}
# 执行失败或取消也恢复原来的输出流。
function Stop-JobsPubOutput($Previous) {
    if ($null -eq $Previous) { return }
    [Console]::SetOut($Previous.Out)
    [Console]::SetError($Previous.Error)
}
# 纯文本日志与终端状态色分开处理。
function Write-JobsWorkerMessage {
    param([string]$Message, [switch]$AuditOnly, [switch]$Success, [switch]$Intro, [switch]$Running, [switch]$Failure)
    $safe = $Message -replace '(?i)([a-z][a-z0-9+.-]*://)[^\s/@]+@', '$1***@'
    $safe = $safe -replace '(?i)(https?://[^\s?#]+)[?#][^\s]*', '$1?[已省略]'
    $safe = $safe -replace '(?im)(authorization\s*[:=]\s*)[^\r\n]+', '$1[已省略]'
    $safe = $safe -replace '(?im)((?:access[_-]?token|authorization|password|secret)\s*[:=]\s*)\S+', '$1[已省略]'
    if (-not $AuditOnly) {
        if ($Failure) { Write-JobsEnterChoiceText $safe -ForegroundColor Red }
        elseif ($Running) { Write-JobsEnterChoiceText $safe -ForegroundColor Yellow }
        elseif ($Success -or $Intro) { Write-JobsEnterChoiceText $safe -ForegroundColor Green }
        else { Write-Host $safe }
    }
    Write-JobsLog $safe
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

function Assert-JobsOrdinaryFile {
    param([string]$Path)
    if (-not [IO.File]::Exists($Path)) { throw "缺少文件：$Path" }
    $item = Get-Item -LiteralPath $Path -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "不处理重解析文件：$Path"
    }
}

# 每次调用前复检目录和可写文件，避免跟随工程外的联接或锁文件链接。
function Test-JobsPubWorkspaceMember {
    param([string]$Directory)
    [void](Assert-JobsOrdinaryDirectory $Directory)
    $manifest = Join-Path $Directory 'pubspec.yaml'
    Assert-JobsOrdinaryFile $manifest
    $text = [IO.File]::ReadAllText($manifest)
    foreach ($name in @('pubspec_overrides.yaml','pubspec.lock','.dart_tool')) {
        $item = Get-Item -LiteralPath (Join-Path $Directory $name) -Force -ErrorAction SilentlyContinue
        if ($null -eq $item) { continue }
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw ('依赖路径是链接，已停止：' + $item.FullName) }
        if ($name -eq 'pubspec_overrides.yaml') { $text += [Environment]::NewLine + [IO.File]::ReadAllText($item.FullName) }
    }
    return ($text -match '(?m)^["'']?resolution["'']?[ \t]*:[ \t]*["'']?workspace["'']?[ \t]*(?:#.*)?\r?$')
}
# 限定所选工程，跳过外部仓、工具链、生成物和第三方目录。工作区成员由其根解析。
function Get-JobsPubPlan {
    param([string]$Root)
    $rootPath = Assert-JobsOrdinaryDirectory $Root
    $queue = New-Object 'Collections.Generic.Queue[string]'
    $queue.Enqueue($rootPath)
    $skip = @('build','DerivedData','dist','out','generated','Pods','PodsManual','node_modules','oh_modules',
              'vendor','vendors','third_party','third-party','thirdparty','external','ephemeral','sdk','flutter_sdk',
              'dart-sdk','dart_sdk','flutter-sdk','symlinks','plugin_symlinks','pub-cache')
    while ($queue.Count) {
        $path = $queue.Dequeue()
        $isRoot = $path -ceq $rootPath
        if (-not $isRoot -and ((Test-Path -LiteralPath (Join-Path $path '.git')) -or
            (Test-Path -LiteralPath (Join-Path $path 'bin/flutter.bat')) -or
            (Test-Path -LiteralPath (Join-Path $path 'bin/flutter')))) { continue }
        $manifest = Join-Path $path 'pubspec.yaml'
        if ($isRoot -or [IO.File]::Exists($manifest)) {
            if (-not $isRoot -and ([IO.File]::GetAttributes($manifest) -band [IO.FileAttributes]::ReparsePoint)) { continue }
            if (Test-JobsPubWorkspaceMember $path) {
                if ($isRoot) { throw '当前目录是 Pub workspace 成员，请从 workspace 根目录拉取，避免改动所选目录外的锁文件。' }
            } else { $path }
        }
        foreach ($child in @(Get-ChildItem -LiteralPath $path -Directory -Force -ErrorAction Stop | Sort-Object Name)) {
            if ($child.Name.StartsWith('.') -or $child.Name -in $skip -or $child.Name -like 'ManualBy*Pods*' -or
                $child.FullName -match '[\\/]HarmonyHost[\\/]compat$' -or
                ($child.Attributes -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Hidden))) { continue }
            $queue.Enqueue($child.FullName)
        }
    }
}
# 统一使用根工程 SDK。每个独立单元先升级再解析，单包报错不阻断其他单元，取消立即传播。
function Invoke-JobsPubPlan {
    param([string[]]$Units, [string]$Flutter, [scriptblock]$Run, [scriptblock]$Report)
    $failed = 0
    $firstError = $null
    foreach ($unit in $Units) {
        try {
            foreach ($verb in @('upgrade','get')) {
                if (Test-JobsPubWorkspaceMember $unit) { throw '清单已变为 workspace 成员，请重新选择。' }
                & $Report ('flutter pub ' + $verb + ' --no-example  ' + $unit)
                & $Run $Flutter @('pub',$verb,'--no-example') $unit
            }
        } catch [OperationCanceledException] { throw }
        catch [Management.Automation.PipelineStoppedException] { throw }
        catch {
            if ($_.Exception.Message -match '退出码 (129|130|137|143|1223|-1073741510)$') { throw }
            $failed++
            if ($null -eq $firstError) { $firstError = $_ }
            & $Report ('Pub 失败：' + $unit + ' — ' + $_.Exception.Message) $false $true
        }
    }
    & $Report ('Pub 汇总：成功 {0}，失败 {1}，共 {2} 个独立单元。' -f ($Units.Count - $failed), $failed, $Units.Count) ($failed -eq 0) ($failed -gt 0)
    if ($failed -gt 0) { throw $firstError }
}

# 仅接受版本检查和固定的 Pub 参数。
function Invoke-JobsFlutterProcess {
    param([string]$Flutter, [string[]]$Arguments, [string]$Directory, [int]$TimeoutSeconds = 30)
    # cmd 只接收受控的工具路径和固定参数，项目路径始终通过 WorkingDirectory 传递。
    if ($Flutter -match '["\r\n]' -or @($Arguments | Where-Object { $_ -notin @('--version', 'pub', 'get', 'upgrade', '--no-example') }).Count -gt 0) {
        throw 'Flutter 安装路径含非法控制字符或双引号，或请求了未允许的参数。'
    }
    $cmd = Join-Path ([Environment]::GetFolderPath('System')) 'cmd.exe'
    $start = New-Object Diagnostics.ProcessStartInfo
    $start.FileName = $cmd
    $start.Arguments = '/d /v:off /s /c ""%JOBS_FLUTTER_EXECUTABLE%" ' + ($Arguments -join ' ') + '"'
    $start.EnvironmentVariables['JOBS_FLUTTER_EXECUTABLE'] = $Flutter
    $start.WorkingDirectory = $Directory
    $start.UseShellExecute = $false
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    Write-JobsWorkerMessage ("执行：Flutter {0}；目录：{1}" -f ($Arguments -join ' '), $Directory) -Running
    if ($Arguments -contains '--version') { $result = Invoke-JobsSdkAcquireProcess $start ([Math]::Max(120,$TimeoutSeconds)) -Sanitize -Label 'Flutter/Dart 首次初始化' }
    else { $result = Invoke-JobsSdkLiveProcess $start $TimeoutSeconds -Sanitize }
    if ($result.StdOut) { Write-JobsWorkerMessage $result.StdOut.TrimEnd() -AuditOnly }
    if ($result.StdErr) { Write-JobsWorkerMessage $result.StdErr.TrimEnd() -AuditOnly }
    if ($result.ExitCode -in @(129,130,137,143,1223,-1073741510)) { throw [OperationCanceledException]::new('Flutter 已取消。') }
    if ($result.ExitCode -ne 0) { throw "Flutter 操作失败（退出码 $($result.ExitCode)）。" }
}

# 根目录和锁文件均在确认前后复检。保存的是本次看到的文件状态，不缓存用户的选择。
function Get-JobsPubLockSnapshot {
    param([string]$Directory)
    $path = Join-Path (Assert-JobsOrdinaryDirectory $Directory) 'pubspec.lock'
    try { $item = Get-Item -LiteralPath $path -Force -ErrorAction Stop }
    catch [Management.Automation.ItemNotFoundException] { return 'absent' }
    if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
        ($item.PSObject.Properties['LinkType'] -and $item.LinkType)) {
        throw ('锁文件必须是普通文件且不能是链接：' + $path)
    }
    return ('{0}:{1}:{2}' -f $item.CreationTimeUtc.Ticks,$item.LastWriteTimeUtc.Ticks,$item.Length)
}

function Confirm-JobsPubLock {
    param([string]$Directory, [scriptblock]$ReadAnswer)
    if (Test-JobsPubWorkspaceMember $Directory) { throw '请从 workspace 根目录执行，未处理锁文件。' }
    $path = Join-Path $Directory 'pubspec.lock'
    $before = Get-JobsPubLockSnapshot $Directory
    $display = $path
    if (Test-JobsEnterChoiceColor) { $display = [string][char]27 + '[34;4m' + $path + [char]27 + '[0m' }
    Write-Host ('工程锁文件：' + $display)
    if ($before -ceq 'absent') { Write-Host '当前没有 pubspec.lock。' }
    $answer = & $ReadAnswer '是否直接删除根目录 pubspec.lock？回车保留，输入任意字符（含空格）再回车删除，Ctrl+C 取消'
    if ($null -eq $answer -or $answer -match '[\x03\x04\x1a\x1b]') { throw [OperationCanceledException]::new('已取消，未拉取依赖。') }
    if ((Get-JobsPubLockSnapshot $Directory) -cne $before) { throw '锁文件在确认期间发生变化，未拉取依赖。' }
    if ($before -ceq 'absent') { Write-Host '没有锁文件需要删除。' }
    elseif ($answer.Length -eq 0) { Write-Host '保留根目录 pubspec.lock，后续 Pub 解析仍可能更新它。' }
    else {
        [IO.File]::Delete($path)
        if ((Get-JobsPubLockSnapshot $Directory) -cne 'absent') { throw '删除 pubspec.lock 失败，未拉取依赖。' }
        Write-JobsEnterChoiceText '已删除根目录 pubspec.lock。' -ForegroundColor Green
    }
}

function Read-JobsPubGetConsent {
    do {
        Write-JobsEnterChoiceText '按回车继续，Ctrl+C 取消。' -NoNewline -Question
        $answer = [Console]::ReadLine()
        if ($null -eq $answer) { return $false }
    } until ($answer.Length -eq 0)
    return $true
}

function Invoke-JobsFlutterAction {
    param([string]$Directory)
    $pubspec = Join-Path $Directory 'pubspec.yaml'
    Assert-JobsOrdinaryFile $pubspec
    [void](Assert-JobsOrdinaryDirectory (Join-Path $Directory 'lib'))
    if ((Get-Content -LiteralPath $pubspec -Raw -Encoding UTF8) -notmatch '(?m)^\s+sdk\s*:\s*flutter\s*(?:#.*)?$') {
        throw '当前同层 pubspec.yaml 未声明 sdk: flutter。'
    }
    Write-JobsWorkerMessage "Flutter 安装依赖 · $Directory" -Intro
    Write-JobsWorkerMessage '仅使用项目 FVM。先询问是否直接删除根目录 pubspec.lock，再逐包执行 pub upgrade 和 pub get，按现有约束取最新兼容依赖。会联网并更新锁文件和 .dart_tool。' -Intro
    if ([Console]::IsInputRedirected) { throw '需要真实交互终端。' }
    if (-not (Read-JobsPubGetConsent)) { throw '输入已结束，未执行 flutter pub get。' }
    Invoke-JobsWindowsGitHealth
    Confirm-JobsPubLock $Directory {
        param($prompt)
        Write-JobsEnterChoiceText ($prompt + '：') -NoNewline -Question
        [Console]::ReadLine()
    }
    $units = @(Get-JobsPubPlan $Directory)
    foreach ($unit in $units) { Write-JobsWorkerMessage ('  ' + $unit) -Intro }
    [void](Assert-JobsOrdinaryDirectory $Directory)
    $fvm = Join-Path $Directory '.fvm\flutter_sdk\bin\flutter.bat'
    if (Test-Path -LiteralPath $fvm -PathType Leaf) { $flutter = $fvm }
    else { throw '项目 FVM SDK 缺失；不会回退全局 Flutter。' }
    if (-not $flutter) {
        Write-JobsWorkerMessage '缺少现成 Flutter SDK；请先按官方说明安装，扩展不会自动下载 Flutter。'
        Start-Process -FilePath 'https://docs.flutter.dev/get-started/install/windows'
        throw 'Flutter SDK 未就绪。'
    }
    Write-JobsWorkerMessage "Flutter SDK：$flutter"
    $previous = if (Test-JobsEnterChoiceColor) { Start-JobsPubOutput }
    try {
        Invoke-JobsFlutterProcess $flutter @('--version') $Directory
        [void](Assert-JobsOrdinaryDirectory $Directory)
        Invoke-JobsPubPlan $units $flutter {
            param($sdk,$arguments,$path)
            Invoke-JobsFlutterProcess $sdk $arguments $path 900
        } {
            param($message, [bool]$completed, [bool]$failed)
            Write-JobsWorkerMessage $message -Success:$completed -Failure:$failed -Running:(-not ($completed -or $failed))
        }
    } finally { Stop-JobsPubOutput $previous }
    Write-JobsWorkerMessage 'Flutter 依赖处理完成。' -Success
}

function Invoke-JobsFeature {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Target)

    $setup = Import-Module (Join-Path $PSScriptRoot '../../../ProjectSetup.psm1') -PassThru -DisableNameChecking
    & $setup { param($p) Invoke-JobsProjectDependencyAction -Target $p -Action 'pub-get' } $Target
}

Export-ModuleMember -Function Invoke-JobsFeature
