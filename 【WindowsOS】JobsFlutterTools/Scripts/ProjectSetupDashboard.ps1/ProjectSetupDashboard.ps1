# ProjectSetupDashboard.ps1 | 里程碑与原生交互控制台。
# Created by Jobs on 2026年10月28日，星期三.
param([string]$Target=$env:JOBS_SETUP_TARGET,[switch]$Preview)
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

# JOBS_SOURCE_LAYOUT_ROOT_V1：只解析本文件逻辑目录，发布 flat 副本保持原资源基准。
$script:JobsLayoutProjectSetupDashboardRoot = $(if ([IO.Path]::GetFileName($PSScriptRoot) -ceq 'ProjectSetupDashboard.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot })

# 状态文案与点数独立计算，终态不保留执行动画。
# BEGIN JOBS_TERMINAL_STYLE_V1 - session-only colors; no profile or registry changes.
function New-JobsTerminalStyleState {
    if ($PSVersionTable.PSVersion.Major -lt 5) { return @{ JobsTerminalPlainFallback = $true; Before = @{} } }
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT -or $Host.Name -ne 'ConsoleHost') { return $null }
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected -or [Console]::IsErrorRedirected) { return $null }
    if ((Test-Path Env:NO_COLOR) -or $env:TERM -ieq 'dumb' -or $env:PLAIN_OUTPUT -eq '1') { return $null }
    foreach ($key in [Environment]::GetEnvironmentVariables().Keys) {
        if ([string]$key -match '^(?i:SOURCE_?TREE)') { return $null }
    }
    if (-not ('Jobs.TerminalStyleV1.Native' -as [type])) {
        try {
        Add-Type -ErrorAction Stop -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
namespace Jobs.TerminalStyleV1 {
    public static class Native {
        [StructLayout(LayoutKind.Explicit, Size=20, CharSet=CharSet.Unicode)]
        public struct InputRecord {
            [FieldOffset(0)] public ushort Kind;
            [FieldOffset(4)] public int Down;
            [FieldOffset(8)] public ushort Repeat;
            [FieldOffset(10)] public ushort Key;
            [FieldOffset(12)] public ushort Scan;
            [FieldOffset(14)] public char Character;
            [FieldOffset(16)] public uint Modifiers;
        }
        [DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int n);
        [DllImport("kernel32.dll")] static extern IntPtr GetConsoleWindow();
        [DllImport("kernel32.dll")] static extern bool GetConsoleMode(IntPtr h, out uint mode);
        [DllImport("kernel32.dll")] static extern bool SetConsoleMode(IntPtr h, uint mode);
        [DllImport("kernel32.dll")] static extern uint WaitForSingleObject(IntPtr h, uint milliseconds);
        [DllImport("kernel32.dll")] static extern bool GetNumberOfConsoleInputEvents(IntPtr h, out uint count);
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, ExactSpelling=true)] static extern bool ReadConsoleInputW(IntPtr h, [Out] InputRecord[] records, uint count, out uint read);
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, ExactSpelling=true)] static extern bool WriteConsoleInputW(IntPtr h, InputRecord[] records, uint count, out uint written);
        const string OwnerName = "JOBS_TERMINAL_STYLE_WINDOWS_OWNER";
        static readonly string[] Keys = { "10", "11", "4;0", "4;1", "4;2", "4;3", "4;4", "4;5", "4;6", "4;7", "4;8", "4;9", "4;10", "4;11", "4;12", "4;13", "4;14", "4;15" };
        static readonly string[] Hex = { "000000", "ff5f56", "5fd787", "ffd75f", "5fafff", "d787ff", "5fd7ff", "eeeeee", "9e9e9e", "ff8787", "87ffaf", "ffff87", "87bfff", "ffafff", "afffff", "ffffff" };
        static readonly Regex Reply = new Regex("\\x1b\\](?<key>10|11|4;[0-9]{1,2});(?<rgb>rgb:[0-9a-f]{1,4}/[0-9a-f]{1,4}/[0-9a-f]{1,4})(?:\\x07|\\x1b\\\\)", RegexOptions.IgnoreCase);
        public sealed class State {
            public IntPtr Input, Output;
            public uint OutputMode;
            public ConsoleColor Foreground, Background;
            public Dictionary<string,string> Original, Applied;
            public string Owner, PreviousOwner, Recovery;
            public bool Active, ModeChanged, Fallback;
            public Dictionary<string,string> EnvironmentBefore = new Dictionary<string,string>();
        }
        static string Escape(string key, string value) { return "\x1b]" + key + ";" + value + "\x07"; }
        static string Rgb(string hex) { return "rgb:" + hex.Substring(0,2) + "/" + hex.Substring(2,2) + "/" + hex.Substring(4,2); }
        static string Normal(string rgb) {
            string[] parts = rgb.Substring(4).Split('/');
            for (int n=0; n<3; n++) {
                int maximum = (1 << (4 * parts[n].Length)) - 1;
                int value = Convert.ToInt32(parts[n],16);
                parts[n] = ((value * 65535L + maximum/2) / maximum).ToString("x4");
            }
            return String.Join("/",parts);
        }
        // Preserve unrelated key/window records instead of consuming user input during color queries.
        static Dictionary<string,string> Query(State state) {
            uint pending;
            if (!GetNumberOfConsoleInputEvents(state.Input,out pending) || pending != 0) { return null; }
            StringBuilder commands = new StringBuilder();
            foreach (string key in Keys) { commands.Append(Escape(key,"?")); }
            Console.Write(commands.ToString());
            List<InputRecord> records = new List<InputRecord>();
            List<int> characterIndices = new List<int>();
            StringBuilder text = new StringBuilder();
            Dictionary<string,string> result = new Dictionary<string,string>();
            Stopwatch timer = Stopwatch.StartNew();
            try {
                while (timer.ElapsedMilliseconds < 600) {
                    if (result.Count == Keys.Length && GetNumberOfConsoleInputEvents(state.Input,out pending) && pending == 0) { break; }
                    if (WaitForSingleObject(state.Input,20) != 0) { continue; }
                    InputRecord[] item = new InputRecord[1]; uint read;
                    if (!ReadConsoleInputW(state.Input,item,1,out read) || read != 1) { break; }
                    int index = -1;
                    if (item[0].Kind == 1 && item[0].Character != '\0') {
                        if (item[0].Down != 0) { index = text.Length; text.Append(item[0].Character); }
                        else if (text.Length != 0 && text[text.Length-1] == item[0].Character) { index = text.Length-1; }
                    }
                    records.Add(item[0]); characterIndices.Add(index);
                    foreach (Match match in Reply.Matches(text.ToString())) {
                        string key = match.Groups["key"].Value;
                        if (Array.IndexOf(Keys,key) >= 0) { result[key] = match.Groups["rgb"].Value; }
                    }
                }
            } finally {
                bool[] used = new bool[text.Length];
                foreach (Match match in Reply.Matches(text.ToString())) {
                    for (int n=match.Index; n<match.Index+match.Length; n++) { used[n] = true; }
                }
                List<InputRecord> replay = new List<InputRecord>();
                for (int n=0; n<records.Count; n++) {
                    int index = characterIndices[n];
                    if (index < 0 || !used[index]) { replay.Add(records[n]); }
                }
                if (replay.Count != 0) {
                    uint written;
                    if (!WriteConsoleInputW(state.Input,replay.ToArray(),(uint)replay.Count,out written) || written != replay.Count) {
                        Console.Error.WriteLine("[Jobs] Could not replay terminal input; color protection is unavailable.");
                        result.Clear();
                    }
                }
            }
            return result.Count == Keys.Length ? result : null;
        }
        static void Plain(State state) {
            foreach (string key in new string[] { "NO_COLOR", "PLAIN_OUTPUT", "FORCE_COLOR", "CLICOLOR", "ANSI_COLORS_DISABLED" }) {
                state.EnvironmentBefore[key] = Environment.GetEnvironmentVariable(key);
                Environment.SetEnvironmentVariable(key, key == "FORCE_COLOR" || key == "CLICOLOR" ? "0" : "1");
            }
            state.Fallback = true;
        }
        public static void Enter(State state) {
            try {
                state.Input = GetStdHandle(-10); state.Output = GetStdHandle(-11);
                uint inputMode;
                if (!GetConsoleMode(state.Input,out inputMode) || !GetConsoleMode(state.Output,out state.OutputMode)) { Plain(state); return; }
                IntPtr window = GetConsoleWindow();
                if (window == IntPtr.Zero) { Plain(state); return; }
                string identity = window.ToInt64().ToString("x");
                state.PreviousOwner = Environment.GetEnvironmentVariable(OwnerName);
                if (!String.IsNullOrEmpty(state.PreviousOwner)) {
                    string[] owner = state.PreviousOwner.Split(':');
                    int pid; long started;
                    if (owner.Length == 3 && owner[0] == identity && Int32.TryParse(owner[1],out pid) && Int64.TryParse(owner[2],out started)) {
                        try { if (Process.GetProcessById(pid).StartTime.ToUniversalTime().Ticks == started) { return; } } catch {}
                    }
                }
                state.Foreground = Console.ForegroundColor; state.Background = Console.BackgroundColor;
                if ((state.OutputMode & 4) == 0) {
                    if (!SetConsoleMode(state.Output,state.OutputMode | 4)) { Plain(state); return; }
                    state.ModeChanged = true;
                }
                state.Original = Query(state);
                if (state.Original == null) { Restore(state); Plain(state); return; }
                state.Applied = new Dictionary<string,string>();
                state.Applied["10"] = "rgb:ff/ff/ff"; state.Applied["11"] = "rgb:00/00/00";
                for (int n=0; n<16; n++) { state.Applied["4;"+n] = Rgb(Hex[n]); }
                StringBuilder restore = new StringBuilder();
                foreach (string key in Keys) { restore.Append(Escape(key,state.Original[key])); }
                string encoded = Convert.ToBase64String(Encoding.UTF8.GetBytes(restore.ToString()));
                state.Recovery = Path.Combine(Path.GetTempPath(),"JobsTerminalStyle-"+Process.GetCurrentProcess().Id+"-"+Guid.NewGuid().ToString("N")+".ps1");
                string manual = "# Restore only the session colors saved by this Jobs script.\r\n"+
                    "if ([Console]::IsOutputRedirected) { throw 'Run in the original console.' }\r\n"+
                    "Add-Type -Namespace Jobs -Name RecoveryConsole -MemberDefinition '[System.Runtime.InteropServices.DllImport(\"kernel32.dll\")] public static extern System.IntPtr GetStdHandle(int n); [System.Runtime.InteropServices.DllImport(\"kernel32.dll\")] public static extern bool GetConsoleMode(System.IntPtr h, out uint m); [System.Runtime.InteropServices.DllImport(\"kernel32.dll\")] public static extern bool SetConsoleMode(System.IntPtr h, uint m);'\r\n"+
                    "$h = [Jobs.RecoveryConsole]::GetStdHandle(-11); [uint32]$m = 0\r\n"+
                    "if (-not [Jobs.RecoveryConsole]::GetConsoleMode($h, [ref]$m)) { throw 'Run in the original console.' }\r\n"+
                    "try {\r\nif (-not [Jobs.RecoveryConsole]::SetConsoleMode($h, ($m -bor 4))) { throw 'Cannot enable terminal recovery.' }\r\n"+
                    "[Console]::Write([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('"+encoded+"')))\r\n"+
                    "[Console]::ForegroundColor = [ConsoleColor]"+((int)state.Foreground)+"\r\n"+
                    "[Console]::BackgroundColor = [ConsoleColor]"+((int)state.Background)+"\r\n"+
                    "[Console]::Write([string][char]27 + '[39;49m')\r\n"+
                    "} finally { [void][Jobs.RecoveryConsole]::SetConsoleMode($h, $m) }\r\n";
                File.WriteAllText(state.Recovery,manual,new UTF8Encoding(false));
                state.Owner = identity+":"+Process.GetCurrentProcess().Id+":"+Process.GetCurrentProcess().StartTime.ToUniversalTime().Ticks;
                Environment.SetEnvironmentVariable(OwnerName,state.Owner);
                state.Active = true;
                foreach (string key in Keys) { Console.Write(Escape(key,state.Applied[key])); }
                Console.ForegroundColor = ConsoleColor.White; Console.BackgroundColor = ConsoleColor.Black;
                Dictionary<string,string> check = Query(state);
                foreach (string key in Keys) {
                    if (check == null || Normal(check[key]) != Normal(state.Applied[key])) { Restore(state); Plain(state); return; }
                }
            } catch (Exception error) {
                Restore(state); Plain(state);
                Console.Error.WriteLine("[Jobs] Terminal style unavailable: " + error.Message);
            }
        }
        public static void Restore(State state) {
            if (state == null) { return; }
            try {
                if (state.Active) {
                    Dictionary<string,string> current = Query(state);
                    bool complete = current != null;
                    if (current != null) {
                        bool restoreForeground = Console.ForegroundColor == ConsoleColor.White && Normal(current["10"]) == Normal(state.Applied["10"]) && Normal(current["4;15"]) == Normal(state.Applied["4;15"]);
                        bool restoreBackground = Console.BackgroundColor == ConsoleColor.Black && Normal(current["11"]) == Normal(state.Applied["11"]) && Normal(current["4;0"]) == Normal(state.Applied["4;0"]);
                        foreach (string key in Keys) {
                            if (Normal(current[key]) == Normal(state.Applied[key])) { Console.Write(Escape(key,state.Original[key])); }
                            else if (Normal(current[key]) != Normal(state.Original[key])) {
                                complete = false; Console.Error.WriteLine("[Jobs] Kept a concurrent color change: " + key);
                            }
                        }
                        if (restoreForeground) { Console.ForegroundColor = state.Foreground; Console.Write("\x1b[39m"); }
                        if (restoreBackground) { Console.BackgroundColor = state.Background; Console.Write("\x1b[49m"); }
                    }
                    if (complete) {
                        Dictionary<string,string> check = Query(state);
                        foreach (string key in Keys) { if (check == null || Normal(check[key]) != Normal(state.Original[key])) { complete = false; } }
                    }
                    if (complete) { File.Delete(state.Recovery); }
                    else { Console.Error.WriteLine("[Jobs] Color restore needs review. Manual recovery: powershell -NoProfile -File \""+state.Recovery+"\""); }
                }
            } catch (Exception error) {
                Console.Error.WriteLine("[Jobs] Color restore failed: "+error.Message+"; recovery: "+state.Recovery);
            } finally {
                if (state.Owner != null && Environment.GetEnvironmentVariable(OwnerName) == state.Owner) { Environment.SetEnvironmentVariable(OwnerName,state.PreviousOwner); }
                state.Active = false;
                uint currentMode;
                if (state.ModeChanged && GetConsoleMode(state.Output,out currentMode) && currentMode == (state.OutputMode | 4)) { SetConsoleMode(state.Output,state.OutputMode); }
                state.ModeChanged = false;
                if (state.Fallback) {
                    foreach (KeyValuePair<string,string> pair in state.EnvironmentBefore) {
                        string applied = pair.Key == "FORCE_COLOR" || pair.Key == "CLICOLOR" ? "0" : "1";
                        if (Environment.GetEnvironmentVariable(pair.Key) == applied) { Environment.SetEnvironmentVariable(pair.Key,pair.Value); }
                    }
                    state.Fallback = false;
                }
            }
        }
    }
}
'@
        } catch {
            [Console]::Error.WriteLine('[Jobs] Terminal style setup failed; using plain output: ' + $_.Exception.Message)
            return @{ JobsTerminalPlainFallback = $true; Before = @{} }
        }
    }
    return New-Object Jobs.TerminalStyleV1.Native+State
}
# Guard setup is optional; failure keeps business behavior and the user's original terminal settings.
function Start-JobsTerminalStyle {
    param($State)
    if ($State -is [Collections.IDictionary] -and $State.Contains('JobsTerminalPlainFallback')) {
        foreach ($key in @('NO_COLOR', 'PLAIN_OUTPUT', 'FORCE_COLOR', 'CLICOLOR', 'ANSI_COLORS_DISABLED')) {
            $State.Before[$key] = [Environment]::GetEnvironmentVariable($key)
            [Environment]::SetEnvironmentVariable($key, $(if (@('FORCE_COLOR', 'CLICOLOR') -contains $key) { '0' } else { '1' }))
        }
        return
    }
    if ($null -ne $State) { [Jobs.TerminalStyleV1.Native]::Enter($State) }
}
# A finally block also runs for script exit and Ctrl+C; direct .NET calls avoid stopped pipelines.
function Stop-JobsTerminalStyle {
    param($State)
    if ($State -is [Collections.IDictionary] -and $State.Contains('JobsTerminalPlainFallback')) {
        foreach ($key in $State.Before.Keys) {
            $applied = if (@('FORCE_COLOR', 'CLICOLOR') -contains $key) { '0' } else { '1' }
            if ([Environment]::GetEnvironmentVariable($key) -ceq $applied) { [Environment]::SetEnvironmentVariable($key, $State.Before[$key]) }
        }
        return
    }
    if ($null -ne $State) { [Jobs.TerminalStyleV1.Native]::Restore($State) }
}
# END JOBS_TERMINAL_STYLE_V1

$__jobsTerminalStyleState = $null
try {
    if ($MyInvocation.InvocationName -ne '.') {
        $__jobsTerminalStyleState = New-JobsTerminalStyleState
        Start-JobsTerminalStyle $__jobsTerminalStyleState
    }
# BEGIN JOBS_TERMINAL_STYLE_ORIGINAL_BODY
function Get-JobsSetupChildCaption {
 param([string]$Key,[string]$State,[string]$Language)
 $mark=switch ($State) {
    'running' { '◉' }
    'done' { '✓' }
    'waiting' { return (Get-JobsSetupText $Key $Language) }
    'attention' { return (Get-JobsSetupText $Key $Language) }
    'failed' { '✕' }
    'skipped' { '−' }
    default { '○' }
 }
 return $mark+' '+(Get-JobsSetupText $Key $Language)
}

# 组合探针只取本节点对应的实测短版本，完整字符串保留在提示内。
function Get-JobsSetupInlineVersion {
 param([string]$Key,[string]$Version)
 if ([string]::IsNullOrWhiteSpace($Version)) { return }
 $parts=$Version -split '\s+/\s+'
 if ($Key -eq 'sdk.java') { $parts=@($parts | Where-Object { $_ -match '^(?:Java\b|JDK\b|v?\d)' }) }
 if ($Key -eq 'sdk.flutter') { $parts=@($parts | Where-Object { $_ -match '^(?:Flutter\b|v?\d)' }) }
 foreach ($part in $parts) {
    $text=$part.Trim()
    if ($text.Length -gt 30 -or $text -notmatch '^(?:(?<tool>[A-Za-z][A-Za-z0-9.+#-]*(?: [A-Za-z]+)?)\s+)?(?<version>v?\d+(?:\.\d+){1,3}(?:[-+][\w.-]+)?)$') { continue }
    if (($Key -eq 'sdk.flutter' -and $Matches['tool'] -eq 'Flutter') -or ($Key -eq 'sdk.java' -and $Matches['tool'] -eq 'Java')) { return $Matches['version'] }
    return $text
 }
}

# 所有站共享线路坐标，各自只绘制落在本列内的尾迹。
function Get-JobsSetupFlowSegment {
 param([int[]]$Widths,[int]$Index,[int]$Active,[double]$Phase,[bool]$Motion)
 if (-not $Motion -or $Active -lt 0 -or $Active -ge $Widths.Count -or $Index -lt 0 -or $Index -gt $Active) { return }
 $origin=0.0
 $destination=$Widths[$Active]/2.0
 for ($i=0;$i -lt $Active;$i++) {
    $destination+=$Widths[$i]
    if ($i -lt $Index) { $origin+=$Widths[$i] }
 }
 $start=if ($Active -eq 0) { 0.0 } else { $Widths[0]/2.0 }
 $span=$destination-$start
 if ($span -lt 2) { return }
 $length=[Math]::Min(104.0,[Math]::Max(14.0,$span*0.28))
 $peak=$start+($Phase%1.0)*($span+$length)
 $tail=$peak-$length
 $left=[Math]::Max($origin,[Math]::Max($start,$tail))
 $right=[Math]::Min($origin+$Widths[$Index],[Math]::Min($destination,$peak))
 if ($right -le $left) { return }
 [pscustomobject]@{Left=[single]($left-$origin);Right=[single]($right-$origin);Tail=[single]($tail-$origin);Peak=[single]($peak-$origin)}
}

# 将问号和文字作为一组居中，窄列优先保留按钮。
function Get-JobsSetupHelpBounds {
 param([int]$Width,[int]$TextWidth,[int]$ButtonWidth)
 $text=[Math]::Max(0,[Math]::Min($TextWidth,$Width-$ButtonWidth))
 $left=[Math]::Max(0,[int][Math]::Floor(($Width-$text-$ButtonWidth)/2.0))
 [pscustomobject]@{ButtonLeft=$left;LabelLeft=$left+$ButtonWidth;LabelWidth=$text}
}
function Set-JobsSetupHelpLayout {
 param($Label,$Button)
 $width=$Label.Parent.ClientSize.Width
 if ($Label.Name -eq 'stageCaption' -and $Label.Tag.Text) {
    # 帮助图标和状态各留一格，右侧时间列的位置与具体状态和文案无关。
    $clock=$Label.Tag
    $clock.Width=[Windows.Forms.TextRenderer]::MeasureText('00:00:00',$clock.Font).Width
    $slot=[Math]::Min($width, $Button.Width+$clock.Width+[int]($Label.Font.Height*3.4))
    $Button.Left=[int](($width-$slot)/2)
    $clock.Left=[Math]::Max(0,$Button.Left+$slot-$clock.Width)
    $Label.Left=if ($Button.Visible) { $Button.Right } else { $Button.Left }
    $Label.Width=[Math]::Max(0,$clock.Left-$Label.Left)
    $Label.TextAlign='MiddleRight'
    return
 }
 if ($Button.Visible) {
    $text=[Windows.Forms.TextRenderer]::MeasureText($Label.Text,$Label.Font).Width
    $bounds=Get-JobsSetupHelpBounds $width $text $Button.Width
    $Button.Left=$bounds.ButtonLeft
    $Label.Left=$bounds.LabelLeft
    $Label.Width=$bounds.LabelWidth
    $Label.TextAlign='MiddleLeft'
 } else {
    $Label.Left=0
    $Label.Width=$width
    $Label.TextAlign='MiddleCenter'
 }
}

# 使用 WinForms 实际分配给每个站的像素宽度，保留不同 DPI 和余数像素。
function Set-JobsSetupStationWidth {
 param($Column)
 $width=[Math]::Max(1,$Column.ClientSize.Width-$Column.Padding.Horizontal)
 foreach ($row in $Column.Controls) {
    $row.Width=$width
    $help=$null
    $caption=$null
    foreach ($field in $row.Controls) {
       if ($field.PSObject.Properties['Name'] -and $field.Name -eq 'stageHelp') {
          $field.Width=$field.Height
          $help=$field
       } elseif ($field.PSObject.Properties['Name'] -and $field.Name -eq 'stageTime') {
          continue
       } else {
          $field.Width=$width
          $caption=$field
       }
    }
    if ($help -and $caption) { Set-JobsSetupHelpLayout $caption $help }
 }
}

# 三圈共用中心，按行进距离连续降低不透明度和线宽。
function Get-JobsSetupRippleRings {
 param([double]$Phase, [double]$Height, [string]$State, [bool]$Motion)
 if ($State -ne 'running' -or -not $Motion) { return }
 foreach ($offset in @(0,1,2)) {
    $distance=($Phase+$offset/3.0)%1.0
    [pscustomobject]@{
       Radius=[single]($Height*(0.13+0.33*$distance))
       Opacity=[int](155*(1-$distance))
       Width=[single]($Height*(0.014+0.048*(1-$distance)))
    }
 }
}

function Get-JobsSetupHelpKey {
 param([string]$Node,[string]$Detail)
 switch -Regex ($Detail) {
    '^鸿蒙 SDK 已就绪，工程待适配' { return 'harmonyReadyHelp' }
    '\bhdc\b' { return 'hdcHelp' }
    'ohpm|hvigor|deveco' { return 'devHelp' }
    'timed? ?out|network|proxy|download url|网络|鏡像|网络连接|超时' { return 'networkHelp' }
    'licen[cs]e|许可' { return 'licenseHelp' }
 }
 switch -Regex ($Node) {
    '^deps\.harmonyPlugins$' { return 'pluginHelp' }
    '^run\.device$' { return 'deviceHelp' }
    '^sdk\.|^platform\.tools$' { return 'sdkHelp' }
    '^platform\.licenses$' { return 'licenseHelp' }
    default { return 'terminalHelp' }
 }
}

function Get-JobsSetupStationCaption {
 param($Group,$State,$Starts,$Ends,[DateTimeOffset]$Now,[string]$Language,[switch]$ClockOnly)
 $text=if ($ClockOnly) { '' } else { Get-JobsSetupText $State $Language }
 $start=$null
 $end=$null
 for ($i=1; $i -lt $Group.Count; $i+=2) {
    $key=$Group[$i]
    if ($Starts.ContainsKey($key) -and ($null -eq $start -or $Starts[$key] -lt $start)) { $start=$Starts[$key] }
    if ($Ends.ContainsKey($key) -and ($null -eq $end -or $Ends[$key] -gt $end)) { $end=$Ends[$key] }
 }
 if ($null -eq $start) { return $text }
 if ($State -in @('running','waiting')) { $end=$Now }
 if ($null -eq $end) { return $text }
 if ($ClockOnly) { return Format-JobsSetupDuration $start $end }
 return ($text+'  '+(Format-JobsSetupDuration $start $end))
}

# 依实际内容保留高度，窗口扩大时把额外空间交给终端。
function Get-JobsSetupMilestoneHeight {
 param([int[]]$ColumnHeights,[int]$AvailableHeight,[int]$TerminalMinimum=180,[int]$DividerWidth=8)
 $contentHeight=64
 foreach($height in $ColumnHeights){$contentHeight=[Math]::Max($contentHeight,$height)}
 return [Math]::Min($contentHeight,[Math]::Max(64,$AvailableHeight-$TerminalMinimum-$DividerWidth))
}
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { throw '运行仪表盘需要 Windows 图形桌面。' }
Import-Module (Join-Path ${script:JobsLayoutProjectSetupDashboardRoot} 'ProjectSetupLogTail.psm1') -DisableNameChecking
Import-Module (Join-Path ${script:JobsLayoutProjectSetupDashboardRoot} 'ProjectSetupProgress.psm1') -DisableNameChecking
Import-Module (Join-Path ${script:JobsLayoutProjectSetupDashboardRoot} 'SelectionPanel.psm1') -DisableNameChecking
Import-Module (Join-Path ${script:JobsLayoutProjectSetupDashboardRoot} 'ProjectSetupPresentation.psm1') -DisableNameChecking
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class JobsEmbeddedConsole {
 [DllImport("user32.dll",EntryPoint="SystemParametersInfoW")]
 private static extern bool SystemParametersInfo(uint action,uint parameter,out int value,uint flags);
 [DllImport("dwmapi.dll")]
 private static extern int DwmSetWindowAttribute(IntPtr hwnd,int attribute,ref int value,int size);
 // DWMSBT_TRANSIENTWINDOW enables Desktop Acrylic on supported Windows 11 frames.
 public static bool SetGlassFrame(IntPtr hwnd,bool enabled,bool dark) {
    int theme = dark ? 1 : 0;
    int backdrop = enabled ? 3 : 1;
    try {
       DwmSetWindowAttribute(hwnd,20,ref theme,sizeof(int));
       return DwmSetWindowAttribute(hwnd,38,ref backdrop,sizeof(int)) == 0;
    } catch (DllNotFoundException) { return false; }
      catch (EntryPointNotFoundException) { return false; }
 }
 public static bool ClientAnimationsEnabled() {
    int enabled;
    return SystemParametersInfo(0x1042,0,out enabled,0) && enabled != 0;
 }
 [DllImport("user32.dll",SetLastError=true)] public static extern IntPtr SetParent(IntPtr child,IntPtr parent);
 [DllImport("user32.dll")] public static extern IntPtr GetParent(IntPtr child);
 [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr window);
 [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr window);
 [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr window);
 [StructLayout(LayoutKind.Sequential)] public struct ClientRectangle { public int Left,Top,Right,Bottom; }
 [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr window,out ClientRectangle rectangle);
 // ConPTY may return a message-only HWND: it cannot serve as a visible console.
 public static bool HasDrawableClient(IntPtr window) { ClientRectangle rectangle; return IsWindow(window) && IsWindowVisible(window) && !IsIconic(window) && GetClientRect(window,out rectangle) && rectangle.Right > rectangle.Left && rectangle.Bottom > rectangle.Top; }
 [DllImport("user32.dll",EntryPoint="GetWindowLongW")] public static extern int GetStyle(IntPtr window,int index);
 [DllImport("user32.dll",EntryPoint="SetWindowLongW")] public static extern int SetStyle(IntPtr window,int index,int style);
 [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr window,int x,int y,int width,int height,bool repaint);
 [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr window,int action);
 public static int ChildStyle(int style) { return unchecked((int)(((uint)style & ~(0x80000000u | 0x00C00000u | 0x00040000u)) | 0x40000000u)); }
}
'@
$session=Join-Path ([IO.Path]::GetTempPath()) ('JobsFlutterSetup-'+[guid]::NewGuid().ToString('N'))
if (-not $Preview) { [void][IO.Directory]::CreateDirectory($session) }
$form=New-Object Windows.Forms.Form
$toolVersion=Get-JobsSetupVersion
$form.Text='一键配置 Flutter 项目'
$workArea=[Windows.Forms.Screen]::FromPoint([Windows.Forms.Cursor]::Position).WorkingArea
$form.Size=New-Object Drawing.Size([Math]::Min(1240,[Math]::Max(900,$workArea.Width-40)),[Math]::Min(850,[Math]::Max(650,$workArea.Height-40)))
$form.MinimumSize=New-Object Drawing.Size(900,650)
$form.StartPosition='CenterScreen'
$form.Font=New-Object Drawing.Font('Microsoft YaHei UI',9)
$toolTips=New-Object Windows.Forms.ToolTip
$heading=New-Object Windows.Forms.Panel;$heading.Dock='Top';$heading.Height=52
$title=New-Object Windows.Forms.Label;$title.Text='一键配置 Flutter 项目';$title.Left=16;$title.Top=12;$title.Height=28;$title.Width=700;$title.Font=New-Object Drawing.Font($form.Font.FontFamily,15,[Drawing.FontStyle]::Bold)
$projectName=if([string]::IsNullOrWhiteSpace($Target)){'未指定项目'}else{Split-Path -Leaf $Target}
$heading.Controls.Add($title)
$projectLabel=New-Object Windows.Forms.Label
$projectLabel.Text=$projectName
$projectLabel.UseMnemonic=$false
$projectLabel.AutoEllipsis=$true
$projectLabel.TextAlign='MiddleLeft'
$projectLabel.Top=$title.Top
$projectLabel.Height=$title.Height
$toolTips.SetToolTip($projectLabel,$Target)
$heading.Controls.Add($projectLabel)
$preferences = Read-JobsPanelPreferences
$languageCodes = @('system','zh-Hans','zh-Hant','bo','en','ja','fr','es','de','ru','ko')
$languageNames = @('🌐','🇨🇳 简体中文','🇨🇳 繁體中文','🇨🇳 བོད་ཡིག','🇬🇧 English','🇯🇵 日本語','🇫🇷 Français','🇪🇸 Español','🇩🇪 Deutsch','🇷🇺 Русский','🇰🇷 한국어')
$themeCodes = @('system','light','dark','glass')
$glassRegistry='HKEY_CURRENT_USER\Software\Jobs\WindowsExtension\FlutterProjectSetup'
$script:glassSelected=1 -eq [Microsoft.Win32.Registry]::GetValue($glassRegistry,'GlassTheme',0)
$getTransparency={
    0 -ne [Microsoft.Win32.Registry]::GetValue('HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize','EnableTransparency',1)
}
$themeChoice = New-Object Windows.Forms.ComboBox
$langChoice = New-Object Windows.Forms.ComboBox
foreach ($box in @($themeChoice,$langChoice)) {
    $box.DropDownStyle = 'DropDownList'
    $box.FlatStyle = 'Flat'
    $box.Anchor = 'Top,Right'
    $box.Top = 12
    $heading.Controls.Add($box)
    $box.BringToFront()
}
$langChoice.Width = 145
$themeChoice.Width = 120
$placeControls = {
    $langChoice.Left = $heading.ClientSize.Width - $langChoice.Width - 12
    $themeChoice.Left = $langChoice.Left - $themeChoice.Width - 8
    $space = [Math]::Max(80, $themeChoice.Left - $title.Left - 12)
    $title.Width = [Math]::Min([int]($space * 0.68), [Windows.Forms.TextRenderer]::MeasureText($title.Text,$title.Font).Width)
    $projectLabel.Left = $title.Right + 10
    $projectLabel.Width = $space - $title.Width - 10
}
$heading.Add_Resize($placeControls)
$title.AutoEllipsis = $true
$selector = New-Object Windows.Forms.FlowLayoutPanel
$selector.Dock = 'Left'
$selector.FlowDirection = 'TopDown'
$selector.AutoScroll = $true
$selector.WrapContents = $false
$selector.Width = 196
$selector.Padding = New-Object Windows.Forms.Padding(12,8,6,4)
$selectorHead = New-Object Windows.Forms.Button
$selectorHead.Width = 166
$selectorHead.Height = 34
$selectorHead.TextAlign = 'MiddleLeft'
$selectorHead.AutoEllipsis = $true
$selectorHead.Font = New-Object Drawing.Font($form.Font.FontFamily,10,[Drawing.FontStyle]::Bold)
$script:expanded = $true
$updateSelector = {
    $marker=if ($script:expanded) { '▼' } else { '▶' }
    $selectorHead.Text=$marker+'  '+(Get-JobsSetupText platforms $script:language)
    $selectorHead.AccessibleName=Get-JobsSetupText platforms $script:language
}
$selectorHead.Add_Click({
    $script:expanded = -not $script:expanded
    foreach ($check in $targetChecks.Values) { $check.Visible=$script:expanded }
    & $updateSelector
    & $fitMilestones
})
$selector.Controls.Add($selectorHead)
$targetChecks = [ordered]@{}
foreach ($targetId in @('Android','iOS','Web','Windows','macOS','Linux','Ohos')) {
    $check = New-Object Windows.Forms.CheckBox
    $check.AutoSize = $true
    $check.Tag = $targetId
    $check.Text = if ($targetId -ceq 'Ohos') { 'HarmonyOS' } elseif ($targetId -ceq 'macOS') { 'MacOS' } else { $targetId }
    $check.Enabled = $targetId -ceq 'Ohos' -or ($targetId -cin @('Android','Web','Windows') -and
        ($Preview -or ($Target -and [IO.Directory]::Exists((Join-Path $Target $targetId.ToLowerInvariant())))))
    $selector.Controls.Add($check)
    $targetChecks[$targetId] = $check
}
$startButton = New-Object Windows.Forms.Button
$startButton.Enabled = $false
$startButton.FlatStyle='Flat'
$startButton.FlatAppearance.BorderSize=0
$startButton.Cursor=[Windows.Forms.Cursors]::Hand
$startButton.Add_SizeChanged({
    param($button,$event)
    $path=New-Object Drawing.Drawing2D.GraphicsPath
    try {
        $path.AddEllipse($button.ClientRectangle)
        $button.Region=New-Object Drawing.Region($path)
    } finally { $path.Dispose() }
})
$startButton.Add_Paint({
    param($button,$event)
    $graphics=$event.Graphics
    $graphics.SmoothingMode='AntiAlias'
    $d=[single]$button.ClientSize.Width
    $ink=if (-not $button.Enabled) { $colors.pending } elseif ($script:runStarted) { $colors.failed } else { $button.ForeColor }
    $paper=$button.BackColor
    $accent=[Drawing.Color]::FromArgb(45,$ink)
    $fill=New-Object Drawing.Drawing2D.LinearGradientBrush($button.ClientRectangle,$paper,$accent,[single]90)
    $edge=New-Object Drawing.Pen($accent,[single]1.5)
    $symbol=New-Object Drawing.Pen($ink,[single]($d*0.052))
    try {
        if (-not $script:highContrast) { $graphics.FillEllipse($fill,$button.ClientRectangle) }
        $graphics.DrawEllipse($edge,[single]2,[single]2,($d-4),($d-4))
        $graphics.DrawArc($symbol,($d*0.33),($d*0.35),($d*0.34),($d*0.34),[single]310,[single]280)
        $graphics.DrawLine($symbol,($d*0.5),($d*0.28),($d*0.5),($d*0.53))
        if ($button.Focused) { $graphics.DrawEllipse($symbol,($d*0.07),($d*0.07),($d*0.86),($d*0.86)) }
    } finally {
        $fill.Dispose()
        $edge.Dispose()
        $symbol.Dispose()
    }
})
$powerHost=New-Object Windows.Forms.Panel
$powerHost.Anchor='None'
$powerHost.Width=180
$powerLabel=New-Object Windows.Forms.Label
$powerLabel.TextAlign='MiddleCenter'
$powerLabel.AutoEllipsis=$true
$powerHost.Controls.Add($startButton)
$powerHost.Controls.Add($powerLabel)
$updatePower = {
    if ($script:done) {
        $startButton.Enabled=$false
        $powerHost.Visible=$false
        return
    }
    $action=if ($script:runStarted) { 'cancel' } else { 'start' }
    $powerLabel.Text=$startButton.AccessibleName=Get-JobsSetupText $action $script:language
    $toolTips.SetToolTip($startButton,$powerLabel.Text)
    if ($script:runStarted) {
        $powerHost.Height=54
        $startButton.SetBounds(0,0,54,54)
        $powerLabel.SetBounds(58,0,122,54)
    } else {
        $powerHost.Height=138
        $startButton.SetBounds(36,0,108,108)
        $powerLabel.SetBounds(0,110,180,28)
    }
    $startButton.Invalidate()
}
foreach ($check in $targetChecks.Values) {
    $check.Add_CheckedChanged({ $startButton.Enabled = -not $script:worker -and @($targetChecks.Values | Where-Object Checked).Count -gt 0 })
}
$top=New-Object Windows.Forms.TableLayoutPanel
$top.Dock='Top';$top.ColumnCount=5;$top.RowCount=1;$top.Margin=New-Object Windows.Forms.Padding(0)
for ($i=0; $i -lt $top.ColumnCount; $i++) {
 [void]$top.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle([Windows.Forms.SizeType]::Percent,20)))
}
$groups=@(
 @('环境','sdk.flutter','Flutter SDK','sdk.java','Java / jEnv'),
 @('平台工具链','platform.select','选择平台','platform.tools','SDK / C++ / 浏览器','platform.licenses','许可 / 私库'),
 @('依赖','deps.gradle','Gradle 分发','deps.pub','Pub 依赖','deps.plugins','构建插件','deps.harmonyPlugins','鸿蒙业务插件'),
 @('设备与启动参数','run.device','设备 / 模拟器','run.arguments','入口 / Flavor / Defines'),
 @('运行验收','run.doctor','Doctor 检查','run.launch','编译 / 安装 / 启动','run.started','app.started 确认')
)
$labels=@{};$nodeVersions=@{};$helpButtons=@{};$eventDetails=@{};$heads=@();$columns=@();$stations=@();$stationCaptions=@();$stationStates=@{}
$script:motionAllowed=$false
$script:highContrast=[Windows.Forms.SystemInformation]::HighContrast
$script:runningStation=-1
$rippleClock=[Diagnostics.Stopwatch]::new()
$stationHelpButtons=@()
$newHelp={
  param([string]$Key,[int]$Top,[int]$Height)
  $help=New-Object Windows.Forms.Button
  $help.Name='stageHelp'
  $help.Tag=$Key
  $help.Top=$Top
  $help.Size=New-Object Drawing.Size($Height,$Height)
  $help.FlatStyle='Flat'
  $help.FlatAppearance.BorderSize=0
  $help.AccessibleRole='PushButton'
  $help.Visible=$false
  $help.Add_Paint({
     param($button,$paint)
     $bounds=$button.ClientRectangle
     $inset=[Math]::Max(2,[int]($bounds.Height*0.13))
     $bounds.Inflate(-$inset,-$inset)
     $paint.Graphics.SmoothingMode=[Drawing.Drawing2D.SmoothingMode]::AntiAlias
     $paint.Graphics.FillEllipse([Drawing.Brushes]::Firebrick,$bounds)
     [Windows.Forms.TextRenderer]::DrawText($paint.Graphics,'?',$button.Font,$bounds,[Drawing.Color]::White,
          [Windows.Forms.TextFormatFlags]'HorizontalCenter,VerticalCenter,NoPadding,SingleLine')
     if ($button.Focused) {
         [Windows.Forms.ControlPaint]::DrawFocusRectangle($paint.Graphics,$button.ClientRectangle,$button.ForeColor,$button.BackColor)
     }
  })
  $help.Add_Click({
     param($button,$eventArgs)
     $key=[string]$button.Tag
     $reason=[string]$eventDetails[$key]
     $tipKey=Get-JobsSetupHelpKey $key $reason
     if ([string]::IsNullOrWhiteSpace($reason)) { $reason=Get-JobsSetupText noReason $script:language }
     if ($nodeVersions.ContainsKey($key)) { $reason+=[Environment]::NewLine+$nodeVersions[$key] }
     $logPath=Join-Path $session 'raw.log'
     $helpTitle.Text=Get-JobsSetupText $key $script:language
     $helpBody.Text=(Get-JobsSetupText reason $script:language)+"`r`n"+$reason+"`r`n`r`n"+
         (Get-JobsSetupText nextStep $script:language)+"`r`n"+(Get-JobsSetupText $tipKey $script:language)+"`r`n`r`n"+$logPath
     $helpBody.Select(0,0)
     $helpLogs.Text=Get-JobsSetupText logs $script:language
     $helpPopup.Show($button,(New-Object Drawing.Point(0,$button.Height)))
  })
  return $help
}
for($g=0;$g-lt$groups.Count;$g++){
 $column=New-Object Windows.Forms.FlowLayoutPanel
 $column.Dock='Fill';$column.FlowDirection='TopDown';$column.WrapContents=$false;$column.Padding=New-Object Windows.Forms.Padding(0,10,0,8);$column.Margin=New-Object Windows.Forms.Padding(0)
 $station=New-Object Windows.Forms.Panel
 $station.Height=36
 $station.Margin=New-Object Windows.Forms.Padding(0)
 $station.Tag=$g
 $station.Add_Paint({
    param($surface,$paint)
    $w=$surface.ClientSize.Width
    $h=$surface.ClientSize.Height
    $x=[single]($w / 2.0)
    $y=[single]($h / 2.0)
    $radius=[single]($h * 0.13)
    $pen=New-Object Drawing.Pen($surface.ForeColor, [single][Math]::Max(1.0,$h * 0.05))
    $fill=New-Object Drawing.SolidBrush($surface.ForeColor)
    try {
       $paint.Graphics.SmoothingMode=[Drawing.Drawing2D.SmoothingMode]::AntiAlias
       $left=if ($surface.Tag -eq 0) { $x } else { [single]0 }
       $right=if ($surface.Tag -eq $groups.Count-1) { $x } else { [single]$w }
       $paint.Graphics.DrawLine($pen,[single]$left,$y,[single]$right,$y)
       if ($script:runningStation -ge 0 -and $surface.Tag -le $script:runningStation) {
          $routeStart=if ($script:runningStation -eq 0) { 0 } else { $left }
          $routeEnd=if ($surface.Tag -eq $script:runningStation) { $x } else { $right }
          $routePen=[Drawing.Pen]::new($colors.done,$pen.Width)
          try { $paint.Graphics.DrawLine($routePen,[single]$routeStart,$y,[single]$routeEnd,$y) }
          finally { $routePen.Dispose() }
       }
       $motion=$script:motionAllowed -and -not $script:done -and $rippleClock.IsRunning
       if ($motion -and $script:runningStation -ge $surface.Tag) {
          $widths=@(foreach ($item in $stations) { $item.ClientSize.Width })
          $flow=Get-JobsSetupFlowSegment $widths $surface.Tag $script:runningStation (($rippleClock.Elapsed.TotalSeconds/1.65)%1.0) $motion
          if ($null -ne $flow) {
             $peakColor=if ($script:theme -eq 'dark') { [Drawing.Color]::PaleGreen } else { [Drawing.Color]::FromArgb(0,158,87) }
             $gradient=[Drawing.Drawing2D.LinearGradientBrush]::new(
                 [Drawing.PointF]::new($flow.Tail,$y),[Drawing.PointF]::new($flow.Peak,$y),
                 [Drawing.Color]::FromArgb(0,$peakColor),$peakColor)
             $wavePen=[Drawing.Pen]::new($gradient,[single]($pen.Width+1.4))
             try { $paint.Graphics.DrawLine($wavePen,$flow.Left,$y,$flow.Right,$y) }
             finally { $wavePen.Dispose(); $gradient.Dispose() }
          }
       }
       $phase=($rippleClock.Elapsed.TotalSeconds/1.8)%1.0
       foreach ($ring in (Get-JobsSetupRippleRings $phase $h $stationStates[$surface.Tag] ($motion -and $script:runningStation -eq $surface.Tag))) {
          $brushColor=[Drawing.Color]::FromArgb($ring.Opacity,$surface.ForeColor)
          $ripplePen=New-Object Drawing.Pen($brushColor,$ring.Width)
          try {
             $r=$ring.Radius
             $paint.Graphics.DrawEllipse($ripplePen,[single]($x-$r),[single]($y-$r),[single](2*$r),[single](2*$r))
          } finally { $ripplePen.Dispose() }
       }
       $paint.Graphics.FillEllipse($fill,[single]($x-$radius),[single]($y-$radius),[single](2*$radius),[single](2*$radius))
    } finally { $pen.Dispose(); $fill.Dispose() }
 })
 $head=New-Object Windows.Forms.Label
 $head.TextAlign='MiddleCenter'
 $head.Text=$groups[$g][0];$head.AutoSize=$false;$head.Width=169;$head.Height=26;$head.AutoEllipsis=$true;$head.Margin=New-Object Windows.Forms.Padding(0);$head.Font=New-Object Drawing.Font($form.Font,[Drawing.FontStyle]::Bold);$head.ForeColor=[Drawing.Color]::Gray
 $toolTips.SetToolTip($head,$head.Text)
 $column.Controls.Add($head);$heads+=$head;$columns+=$column
 $column.Controls.Add($station);$stations+=$station
 $caption=New-Object Windows.Forms.Label
 $caption.TextAlign='MiddleCenter'
 $caption.Height=22
 $caption.AutoEllipsis=$true
 $summary=New-Object Windows.Forms.Panel
 $summary.Height=$caption.Height
 $summary.Margin=New-Object Windows.Forms.Padding(0,0,0,6)
 $summary.Controls.Add($caption)
 $stageTime=New-Object Windows.Forms.Label
 $stageTime.Name='stageTime'
 $stageTime.Visible=$false
 $stageTime.Height=$caption.Height
 $stageTime.TextAlign='MiddleLeft'
 $stageTime.Font=New-Object Drawing.Font('Consolas',9)
 $caption.Name='stageCaption'
 $caption.Tag=$stageTime
 $summary.Controls.Add($stageTime)
 $stationHelp=& $newHelp '' 0 $caption.Height
 $summary.Controls.Add($stationHelp)
 $stationHelp.BringToFront()
 $stationHelpButtons+=$stationHelp
 $column.Controls.Add($summary);$stationCaptions+=$caption
 $stationStates[$g]='pending'
 for($j=1;$j-lt$groups[$g].Count;$j+=2){
  $node=$groups[$g][$j]
  $nodeView=New-Object Windows.Forms.Panel
  $nodeView.Height=22
  $nodeView.Margin=New-Object Windows.Forms.Padding(0,0,0,2)
  $label=New-Object Windows.Forms.Label
  $label.TextAlign='MiddleCenter'
  $label.Height=$nodeView.Height
  $label.AutoEllipsis=$true
  $label.Text=$groups[$g][$j+1]
  $nodeView.Controls.Add($label)
  $column.Controls.Add($nodeView)
  $help=& $newHelp $node $label.Top $label.Height
  $nodeView.Controls.Add($help)
  $help.BringToFront()
  $helpButtons[$node]=$help
  $labels[$node]=$label
 }
 $top.Controls.Add($column,$g,0)
 $column.Add_SizeChanged({ param($surface,$eventArgs) Set-JobsSetupStationWidth $surface })
}
$resizeTop={ foreach ($column in $columns) { Set-JobsSetupStationWidth $column } }
# 锚定触发按钮，保留原始诊断文字和本次会话的日志入口。
$helpPopup=New-Object Windows.Forms.ToolStripDropDown
$helpPopup.Padding=New-Object Windows.Forms.Padding(0)
$helpCard=New-Object Windows.Forms.TableLayoutPanel
$helpCard.Font=$form.Font
$helpCard.Size=New-Object Drawing.Size(416,270)
$helpCard.Padding=New-Object Windows.Forms.Padding(20,16,20,16)
$helpCard.ColumnCount=1
$helpCard.RowCount=3
[void]$helpCard.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('Percent',100))
foreach ($size in @('AutoSize','Percent','AutoSize')) {
    [void]$helpCard.RowStyles.Add([Windows.Forms.RowStyle]::new($size,100))
}
$helpTitle=New-Object Windows.Forms.Label
$helpTitle.AutoSize=$true
$helpTitle.Font=New-Object Drawing.Font($form.Font.FontFamily,12,[Drawing.FontStyle]::Bold)
$helpTitle.Margin=New-Object Windows.Forms.Padding(0,0,0,8)
$helpBody=New-Object Windows.Forms.TextBox
$helpBody.Multiline=$true
$helpBody.ReadOnly=$true
$helpBody.ScrollBars='Vertical'
$helpBody.Dock='Fill'
$helpBody.BorderStyle='None'
$helpBody.Margin=New-Object Windows.Forms.Padding(0)
$helpLogs=New-Object Windows.Forms.Button
$helpLogs.AutoSize=$true
$helpLogs.Anchor='Left'
$helpLogs.Margin=New-Object Windows.Forms.Padding(0,12,0,0)
$helpCard.Controls.Add($helpTitle,0,0)
$helpCard.Controls.Add($helpBody,0,1)
$helpCard.Controls.Add($helpLogs,0,2)
$helpHost=New-Object Windows.Forms.ToolStripControlHost($helpCard)
$helpHost.Margin=New-Object Windows.Forms.Padding(0)
$helpHost.Padding=New-Object Windows.Forms.Padding(0)
[void]$helpPopup.Items.Add($helpHost)
$helpLogs.Add_Click({ $helpPopup.Close(); $logButton.PerformClick() })
$bottom=New-Object Windows.Forms.Panel;$bottom.Dock='Bottom';$bottom.Height=48
$status=New-Object Windows.Forms.Label;$status.AutoSize=$false;$status.Dock='Fill';$status.Text='下方为真实 CMD / PowerShell 交互控制台；点击终端后使用键盘。';$status.Padding=New-Object Windows.Forms.Padding(10)
$logButton=New-Object Windows.Forms.Button;$logButton.Text='打开完整日志';$logButton.Dock='Right';$logButton.Width=130
$logButton.Add_Click({if(Test-Path -LiteralPath $session){Start-Process explorer.exe -ArgumentList ('"'+$session+'"')}})
$status.AutoEllipsis=$true
$bottom.Controls.Add($status);$bottom.Controls.Add($logButton);$form.Controls.Add($bottom)
$console=New-Object Windows.Forms.Panel;$console.Dock='Fill';$console.BackColor=[Drawing.Color]::Black
$fallback=New-Object Windows.Forms.RichTextBox;$fallback.Dock='Fill';$fallback.ReadOnly=$true;$fallback.BackColor=[Drawing.Color]::Black;$fallback.ForeColor=[Drawing.Color]::Gainsboro;$fallback.Font=New-Object Drawing.Font('Consolas',10)
$fallback.ShortcutsEnabled=$true
$fallback.HideSelection=$false
$fallback.Text=if($Preview){'仅预览界面：不会启动控制台、安装 SDK 或写配置。'}else{'正在建立原生交互控制台。若系统阻止嵌入，会明确切换到独立终端，并在此同步完整工具输出。'}
$console.Controls.Add($fallback)
# 真实可拖动上下分隔，终端维持原生控件并在调整时同步尺寸。
$split=New-Object Windows.Forms.SplitContainer
$split.Dock='Fill';$split.Orientation=[Windows.Forms.Orientation]::Horizontal;$split.SplitterWidth=8
$split.Size=New-Object Drawing.Size($form.ClientSize.Width,($form.ClientSize.Height-$bottom.Height-$heading.Height))
$split.Panel1MinSize=64;$split.Panel2MinSize=180
$split.FixedPanel=[Windows.Forms.FixedPanel]::Panel1;$split.IsSplitterFixed=$false
$split.BackColor=[Drawing.Color]::DimGray;$split.Panel1.BackColor=$form.BackColor;$split.Panel1.AutoScroll=$true
$routeHost = New-Object Windows.Forms.Panel
$routeHost.Dock = 'Fill'
$routeHost.AutoScroll = $true
$platformBar=New-Object Windows.Forms.TableLayoutPanel
$platformBar.Height=156
$platformBar.Dock='Top'
$platformBar.ColumnCount=3
$platformBar.RowCount=1
$top.Visible=$false
foreach ($size in @('Percent','AutoSize','Percent')) {
    [void]$platformBar.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new($size,50))
}
$platformRow=New-Object Windows.Forms.FlowLayoutPanel
$platformRow.AutoSize=$true
$platformRow.WrapContents=$false
$platformRow.Anchor='None'
$platformRow.Margin=New-Object Windows.Forms.Padding(0)
$platformTitle=New-Object Windows.Forms.Label
$platformTitle.Font=New-Object Drawing.Font($form.Font.FontFamily,15,[Drawing.FontStyle]::Bold)
$platformDot=New-Object Windows.Forms.Label
$platformDot.Text='●'
$platformTime=New-Object Windows.Forms.Label
$platformTime.Font=New-Object Drawing.Font('Consolas',10)
foreach ($part in @($platformTitle,$platformDot,$platformTime)) {
    $part.AutoSize=$true
    $part.Anchor='Left'
    $part.Margin=New-Object Windows.Forms.Padding(3,0,3,0)
    $part.TabStop=$false
    $platformRow.Controls.Add($part)
}
$platformBar.Controls.Add($platformRow,1,0)
$platformBar.Controls.Add($powerHost,2,0)
$routeHost.Controls.Add($top)
$routeHost.Controls.Add($platformBar)
$split.Panel1.Controls.Add($routeHost)
$split.Panel1.Controls.Add($selector)
$split.Panel2.Controls.Add($console)
$form.Controls.Add($split);$form.Controls.Add($heading);$split.BringToFront()
$script:dividerManuallySized=$false
$fitMilestones={
 $heights=@(foreach($column in $columns){
  $height=$column.Padding.Vertical
  foreach($control in $column.Controls){$height+=$control.Height+$control.Margin.Vertical}
  $height
 })
 $top.Height=($heights|Measure-Object -Maximum).Maximum
 if ($top.Visible) { $heights+=$top.Height+$platformBar.Height } else { $heights=@($platformBar.Height) }
 $heights += $selector.GetPreferredSize((New-Object Drawing.Size($selector.Width,0))).Height
 if(-not $script:dividerManuallySized){$split.SplitterDistance=Get-JobsSetupMilestoneHeight $heights $split.ClientSize.Height $split.Panel2MinSize $split.SplitterWidth}
}
$split.Add_SplitterMoving({$script:dividerManuallySized=$true})
$split.Add_Resize($fitMilestones)
$script:consoleHandle=[IntPtr]::Zero;$script:consoleStyle=0;$script:embedded=$false;$script:worker=$null;$script:done=$false;$script:processed=0;$script:rawTail=New-JobsSetupLogTailState -Path (Join-Path $session 'raw.log');$script:consoleParent=[IntPtr]::Zero;$script:embedAttempts=0
$states=@{}
$colors=@{pending=[Drawing.Color]::Gray;running=[Drawing.Color]::RoyalBlue;waiting=[Drawing.Color]::DarkOrange;done=[Drawing.Color]::ForestGreen;failed=[Drawing.Color]::Firebrick;skipped=[Drawing.Color]::Gray;attention=[Drawing.Color]::DarkOrange}
$refreshGroupHeads={
 $script:runningStation=-1
 $blocked=$false
 for($g=0;$g-lt$groups.Count;$g++){
  $groupStates=@();for($k=1;$k-lt$groups[$g].Count;$k+=2){$node=$groups[$g][$k];$groupStates+=if($states.ContainsKey($node)){$states[$node]}else{'pending'}}
  $groupState=if('failed'-in$groupStates){'failed'}elseif('attention'-in$groupStates){'attention'}elseif('waiting'-in$groupStates){'waiting'}elseif('running'-in$groupStates){'running'}elseif(@($groupStates|Where-Object{$_-notin@('done','skipped')}).Count-eq0){'done'}else{'pending'}
  $heads[$g].ForeColor=$colors[$groupState]
  $stations[$g].ForeColor=$colors[$groupState]
  $stationStates[$g]=$groupState
  if ($groupState -eq 'running') { $script:runningStation=$g }
  if ($groupState -in @('waiting','attention','failed')) { $blocked=$true }
  $stationCaptions[$g].ForeColor=$colors[$groupState]
 }
 if ($blocked) { $script:runningStation=-1 }
}
# 控制台尺寸跟随下半面板，保留原生 TTY 和 fzf。
$resize={if($script:embedded-and[JobsEmbeddedConsole]::IsWindow($script:consoleHandle)){[void][JobsEmbeddedConsole]::MoveWindow($script:consoleHandle,0,0,$console.ClientSize.Width,$console.ClientSize.Height,$true)}}
$console.Add_Resize($resize)
$split.Add_SplitterMoved($resize)
$startedAt = @{}
$finishedAt = @{}
$targetStates = @{}
$script:runStarted = $false
$script:runEnd = $null
$clock = @{PausedAt=$null;Excluded=[TimeSpan]::Zero}
$script:currentTarget = ''
$script:restyling = $false
$script:language = ''
$script:theme = ''
$rippleTimer=New-Object Windows.Forms.Timer
$rippleTimer.Interval=45
$rippleTimer.Add_Tick({
 foreach ($station in $stations) { $station.Invalidate() }
})
$stopActivity={
 param([DateTimeOffset]$End=[DateTimeOffset]::Now)
 $rippleTimer.Stop()
 $rippleClock.Reset()
 foreach($node in @($states.Keys)){
  if($states[$node]-in@('running','waiting')){$finishedAt[$node]=$End;$states[$node]='attention';$labels[$node].Text=Get-JobsSetupChildCaption $node attention $script:language;$labels[$node].ForeColor=$colors.attention}
 }
 & $refreshGroupHeads
}
$timer=New-Object Windows.Forms.Timer;$timer.Interval=200
$timer.Add_Tick({
 if($Preview){return}
 try{
  $hwndPath=Join-Path $session 'console-hwnd.txt'
  if(-not$script:done-and-not$script:embedded-and(Test-Path -LiteralPath $hwndPath)-and$script:embedAttempts-lt30){
   $script:embedAttempts++
   $handle=[IntPtr][long]([IO.File]::ReadAllText($hwndPath))
   # 必须在 reparent 前验证可见且 client rect 非零，消息专用 HWND 不进入嵌入。
   if([JobsEmbeddedConsole]::HasDrawableClient($handle)){
    $script:consoleHandle=$handle;$script:consoleStyle=[JobsEmbeddedConsole]::GetStyle($handle,-16)
    $script:consoleParent=[JobsEmbeddedConsole]::GetParent($handle)
    [void][JobsEmbeddedConsole]::SetStyle($handle,-16,[JobsEmbeddedConsole]::ChildStyle($script:consoleStyle))
    [void][JobsEmbeddedConsole]::SetParent($handle,$console.Handle)
    if([JobsEmbeddedConsole]::GetParent($handle)-eq$console.Handle){
     [void][JobsEmbeddedConsole]::MoveWindow($handle,0,0,$console.ClientSize.Width,$console.ClientSize.Height,$true)
     [void][JobsEmbeddedConsole]::ShowWindow($handle,5)
     if([JobsEmbeddedConsole]::HasDrawableClient($handle)){$script:embedded=$true;$fallback.Visible=$false;$status.Text=Get-JobsSetupText terminal $script:language}
    }
    if(-not $script:embedded){[void][JobsEmbeddedConsole]::SetParent($handle,$script:consoleParent);[void][JobsEmbeddedConsole]::SetStyle($handle,-16,$script:consoleStyle);[void][JobsEmbeddedConsole]::ShowWindow($handle,5);$status.Text=Get-JobsSetupText external $script:language}
   }else{# HWND 不可见或无客户区，系统未允许嵌入时保留独立 CMD。
    $fallback.Visible=$true;$status.Text=Get-JobsSetupText external $script:language}
  }
  if(-not $script:done -and -not $script:embedded -and $script:embedAttempts -ge 30){$status.Text=Get-JobsSetupText external $script:language}
  $events=Join-Path $session 'events.jsonl'
  if(Test-Path -LiteralPath $events){
   $lines=[IO.File]::ReadAllLines($events)
   while($script:processed-lt$lines.Count){
    $event=$lines[$script:processed]|ConvertFrom-Json
    $script:processed++
    $signal=if ($event.PSObject.Properties['userInput'] -and $event.userInput) { [string]$event.state } else { '' }
    $stamp=Get-JobsSetupClockTime $clock ([DateTimeOffset]$event.time) $signal
    # 兼容版本选择沿用 Flutter SDK 阶段显示，在终端等待回车或 fzf 输入时同步状态。
    if ($event.node -ceq 'sdk.flutter.compatibility') { $event.node = 'sdk.flutter' }
    $key = [string]$event.node
    if ($key.StartsWith('targets.')) {
        $targetStates[$key] = [string]$event.state
        if ($event.state -ceq 'running') {
            $script:currentTarget = $key.Substring(8)
            $helpPopup.Close()
            foreach ($subKey in $labels.Keys) {
                $states[$subKey]='pending'; $eventDetails.Remove($subKey); $helpButtons[$subKey].Visible=$false; $startedAt.Remove($subKey); $finishedAt.Remove($subKey)
                $nodeVersions.Remove($subKey)
            }
        }
    }
    if ($event.state -in @('running','waiting')) {
        if (-not $startedAt.ContainsKey($key)) { $startedAt[$key]=$stamp }
        $finishedAt.Remove($key)
    }
    if ($event.state -in @('done','succeeded','skipped','failed','attention')) { $finishedAt[$key]=$stamp }
    if ($key -ceq 'overall') {
        $status.Text = $event.detail
        $script:done = $event.state -in @('done','failed','attention')
        if ($script:done) { $script:runEnd=$stamp }
    }
    elseif($labels.ContainsKey($event.node)){
     $states[$event.node]=$event.state;$label=$labels[$event.node]
     $eventDetails[$event.node]=[string]$event.detail
     if ($event.PSObject.Properties['version'] -and -not [string]::IsNullOrWhiteSpace([string]$event.version)) {
         $nodeVersions[$event.node]=[string]$event.version
     }
     $label.Text=Get-JobsSetupChildCaption $event.node $event.state $script:language
     $label.ForeColor=$colors[$event.state]
     & $refreshGroupHeads
     $status.Text=$event.detail
    }
   }
  }
  if($script:worker -and $script:worker.HasExited -and -not $script:done){$script:runEnd=Get-JobsSetupClockTime $clock ([DateTimeOffset]::Now);$status.Text='本次控制台已退出；请检查完整日志确认最后成功阶段。';$script:done=$true}
  if ($script:done -and $startButton.Enabled) {
    & $stopActivity $script:runEnd
    & $updatePower
  }
  if(-not$script:embedded){
   $chunk=Read-JobsSetupLogTail -State $script:rawTail
   if($chunk.Changed){
    $selectedStart=$fallback.SelectionStart
    $selectedLength=$fallback.SelectionLength
    $trim=0
    if($chunk.Reset){$fallback.Clear();$selectedLength=0}
    if($chunk.Text.Length){$fallback.AppendText($chunk.Text)}
    if($fallback.TextLength-gt$script:rawTail.MaxDisplayChars){
     $trim=$fallback.TextLength-$script:rawTail.MaxDisplayChars
     $visible=$fallback.Text
     if($trim-gt0-and$trim-lt$visible.Length-and[char]::IsLowSurrogate($visible[$trim])-and[char]::IsHighSurrogate($visible[$trim-1])){$trim++}
     $fallback.Select(0,$trim);$fallback.SelectedText=''
    }
    if ($selectedLength -and $selectedStart -ge $trim) {
        $fallback.Select(($selectedStart-$trim),$selectedLength)
    } else {
        $fallback.SelectionStart=$fallback.TextLength
        $fallback.ScrollToCaret()
    }
   }
  }
 }catch{# 写入中的最后一行或窗口创建尚未完成，下一轮读取同一游标。
 }
})
$applyStyle = {
 $script:restyling = $true
 try {
    $script:language = Resolve-JobsPanelLanguage $preferences.Language
    $requestedTheme=if ($script:glassSelected) { 'system' } else { $preferences.Theme }
    $script:theme = Resolve-JobsPanelTheme $requestedTheme
    $script:highContrast=[Windows.Forms.SystemInformation]::HighContrast
    $script:transparent=$script:glassSelected -and (& $getTransparency) -and -not $script:highContrast
    $dark = $script:theme -ceq 'dark'
    $paper = if ($dark) { [Drawing.Color]::FromArgb(34,37,42) } else { [Drawing.Color]::WhiteSmoke }
    $ink = if ($dark) { [Drawing.Color]::WhiteSmoke } else { [Drawing.Color]::FromArgb(28,33,40) }
    $nativeGlass=[JobsEmbeddedConsole]::SetGlassFrame($form.Handle,$script:transparent,$dark)
    if ($script:transparent -and $nativeGlass) {
        $paper=if ($dark) { [Drawing.Color]::FromArgb(31,43,58) } else { [Drawing.Color]::FromArgb(235,243,250) }
    }
    if ($script:highContrast) { $paper=[Drawing.SystemColors]::Window; $ink=[Drawing.SystemColors]::WindowText }
    $stack = New-Object Collections.Stack
    foreach ($popupControl in @($helpPopup,$helpHost,$helpCard,$helpTitle,$helpBody,$helpLogs)) {
        $popupControl.BackColor=$paper
        $popupControl.ForeColor=$ink
    }
    $stack.Push($form)
    while ($stack.Count) {
        $control = $stack.Pop()
        if ($control -eq $console) { continue }
        $control.ForeColor=$ink; $control.BackColor=$paper
        foreach ($child in $control.Controls) { $stack.Push($child) }
    }
    $colors.running = if ($dark) { [Drawing.Color]::SkyBlue } else { [Drawing.Color]::RoyalBlue }
    $colors.done = if ($dark) { [Drawing.Color]::LightGreen } else { [Drawing.Color]::ForestGreen }
    $colors.failed = if ($dark) { [Drawing.Color]::Salmon } else { [Drawing.Color]::Firebrick }
    $colors.pending = $colors.skipped = if ($dark) { [Drawing.Color]::Silver } else { [Drawing.Color]::DimGray }
    $colors.waiting = $colors.attention = if ($dark) { [Drawing.Color]::Gold } else { [Drawing.Color]::SaddleBrown }
    if ($script:highContrast) {
        foreach ($key in @($colors.Keys)) { $colors[$key]=[Drawing.SystemColors]::WindowText }
    }
    $lang=$script:language
    $title.Text=Get-JobsSetupText title $lang
    $form.Text=$title.Text
    & $placeControls
    & $updateSelector
    & $updatePower
    $toolTips.SetToolTip($logButton,$toolVersion.Label)
    $logButton.Text=Get-JobsSetupText logs $lang
    $themeChoice.AccessibleName=Get-JobsPanelText '主题' $lang
    $langChoice.AccessibleName=Get-JobsPanelText '语言' $lang
    $toolTips.SetToolTip($themeChoice,$themeChoice.AccessibleName)
    $toolTips.SetToolTip($langChoice,$langChoice.AccessibleName)
    $themeChoice.Items.Clear()
    foreach ($mode in @('跟随系统','白天','黑夜')) { [void]$themeChoice.Items.Add((Get-JobsPanelText $mode $lang)) }
    [void]$themeChoice.Items.Add((Get-JobsSetupText glass $lang))
    $themeChoice.SelectedIndex=if ($script:glassSelected) { 3 } else { [Array]::IndexOf($themeCodes,$preferences.Theme) }
    $languageNames[0]='🌐 '+(Get-JobsPanelText '跟随系统' $lang)
    $langChoice.Items.Clear()
    $langChoice.Items.AddRange($languageNames)
    $langChoice.SelectedIndex=[Array]::IndexOf($languageCodes,$preferences.Language)
    for ($i=0;$i -lt $heads.Count;$i++) {
        $heads[$i].Text=Get-JobsSetupText ('group'+$i) $lang
        $toolTips.SetToolTip($heads[$i],$heads[$i].Text)
    }
    foreach ($key in $labels.Keys) {
        $helpButtons[$key].AccessibleName=(Get-JobsSetupText help $lang)+' · '+(Get-JobsSetupText $key $lang)
        $toolTips.SetToolTip($helpButtons[$key],$helpButtons[$key].AccessibleName)
        $state=if ($states.ContainsKey($key)) { $states[$key] } else { 'pending' }
        $labels[$key].Text=Get-JobsSetupChildCaption $key $state $lang
    }
    foreach ($check in $targetChecks.Values) {
        if (-not $check.Enabled -and -not $script:runStarted) { $toolTips.SetToolTip($check,(Get-JobsSetupText unavailable $lang)) }
    }
    if (-not $script:runStarted) {
        $status.Text=Get-JobsSetupText choose $lang
        $fallback.Text=Get-JobsSetupText terminal $lang
    }
    & $refreshGroupHeads
 } finally { $script:restyling = $false }
}
$changePreference = {
 if ($script:restyling -or $themeChoice.SelectedIndex -lt 0 -or $langChoice.SelectedIndex -lt 0) { return }
 $wasGlass=$script:glassSelected
 $script:glassSelected=$themeCodes[$themeChoice.SelectedIndex] -ceq 'glass'
 if (-not $script:glassSelected) { $preferences.Theme=$themeCodes[$themeChoice.SelectedIndex] }
 $preferences.Language=$languageCodes[$langChoice.SelectedIndex]
 & $applyStyle
 if (-not $Preview) {
    try {
        Save-JobsPanelPreferences $preferences.Theme $preferences.Language
        if ($wasGlass -ne $script:glassSelected) {
            [Microsoft.Win32.Registry]::SetValue($glassRegistry,'GlassTheme',[int]$script:glassSelected)
        }
    }
    catch { $status.Text=$_.Exception.Message }
 }
}
$themeChoice.Add_SelectedIndexChanged($changePreference)
$langChoice.Add_SelectedIndexChanged($changePreference)
$clockTimer=New-Object Windows.Forms.Timer
$clockTimer.Interval=500
$clockTimer.Add_Tick({
 $requestedTheme=if ($script:glassSelected) { 'system' } else { $preferences.Theme }
 $highContrast=[Windows.Forms.SystemInformation]::HighContrast
 $transparent=$script:glassSelected -and (& $getTransparency) -and -not $highContrast
 if ((Resolve-JobsPanelTheme $requestedTheme) -cne $script:theme -or (Resolve-JobsPanelLanguage $preferences.Language) -cne $script:language -or
     $highContrast -ne $script:highContrast -or $transparent -ne $script:transparent) { & $applyStyle }
 $now=if ($script:runEnd) { $script:runEnd } else { Get-JobsSetupClockTime $clock ([DateTimeOffset]::Now) }
 $lang=$script:language
 $script:motionAllowed=[JobsEmbeddedConsole]::ClientAnimationsEnabled()
 $animate=($script:motionAllowed -and -not $script:done -and $script:runningStation -ge 0)
 if ($animate -and -not $rippleTimer.Enabled) {
    $rippleClock.Restart()
    $rippleTimer.Start()
 } elseif (-not $animate -and $rippleTimer.Enabled) {
    $rippleTimer.Stop()
    $rippleClock.Reset()
    foreach ($station in $stations) { $station.Invalidate() }
 }
 for ($g=0; $g -lt $groups.Count; $g++) {
    $caption=$stationCaptions[$g]
    $caption.Text=Get-JobsSetupText $stationStates[$g] $lang
    $caption.Tag.Text=Get-JobsSetupStationCaption $groups[$g] $stationStates[$g] $startedAt $finishedAt $now $lang -ClockOnly
    $caption.Tag.Visible=($caption.Tag.Text.Length -gt 0)
    $caption.Tag.ForeColor=$caption.ForeColor
    $button=$stationHelpButtons[$g]
    $button.Tag=''
    if ($stationStates[$g] -in @('waiting','attention','failed')) {
        for ($i=1; $i -lt $groups[$g].Count; $i+=2) {
            $child=$groups[$g][$i]
            if ($states[$child] -eq $stationStates[$g]) { $button.Tag=$child; break }
        }
    }
    $visible=-not [string]::IsNullOrEmpty($button.Tag)
    $button.AccessibleName=(Get-JobsSetupText help $lang)+' · '+$heads[$g].Text
    $button.Visible=$visible
    Set-JobsSetupHelpLayout $caption $button
 }
 foreach ($key in $labels.Keys) {
    $state=if ($states.ContainsKey($key)) { $states[$key] } else { 'pending' }
    $label=$labels[$key]
    $button=$helpButtons[$key]
    $showHelp=$state -in @('waiting','attention','failed')
    $button.Visible=$showHelp
    $caption=Get-JobsSetupChildCaption $key $state $lang
    $inline=Get-JobsSetupInlineVersion $key $nodeVersions[$key]
    if ($inline) {
        $candidate=$caption+' · '+$inline
        $measured=[Windows.Forms.TextRenderer]::MeasureText($candidate,$label.Font)
        $gutter=if ($showHelp) { $button.Width } else { 0 }
        if ($measured.Width -le $label.Parent.ClientSize.Width-$gutter) { $caption=$candidate }
    }
    $label.Text=$caption
    Set-JobsSetupHelpLayout $label $button
    $detail=@((Get-JobsSetupText $key $lang),(Get-JobsSetupText $state $lang),$nodeVersions[$key],$eventDetails[$key]) -ne $null
    $hint=($detail -ne '') -join [Environment]::NewLine
    if ($label.AccessibleDescription -cne $hint) {
        $label.AccessibleDescription=$hint
        $toolTips.SetToolTip($label,$hint)
    }
    $label.ForeColor=$colors[$state]
 }
 foreach ($check in $targetChecks.Values) {
    $key='targets.'+$check.Tag.ToLowerInvariant()
    if (-not $targetStates.ContainsKey($key)) { continue }
    $state=$targetStates[$key]
    if ($state -ceq 'succeeded') { $state='done' }
    if ($state -ceq 'running' -and $null -ne $clock.PausedAt) { $state='waiting' }
    $end=if ($finishedAt.ContainsKey($key)) { $finishedAt[$key] } else { $now }
    $name=if ($check.Tag -ceq 'Ohos') { 'HarmonyOS' } else { $check.Tag }
    if ($script:done -and $state -in @('running','waiting')) { $state='attention' }
    $duration=if ($startedAt.ContainsKey($key)) { Format-JobsSetupDuration $startedAt[$key] $end } else { '' }
    $symbol=@{done='✓';failed='✕';running='◉';waiting='…';attention='!';skipped='−'}[$state]
    $check.Text=$symbol+' '+$name
    if ($check.Tag -ieq $script:currentTarget) {
        $platformTitle.Text=$name
        $platformDot.ForeColor=$platformTime.ForeColor=$colors[$state]
        $platformDot.AccessibleName=Get-JobsSetupText $state $lang
        $platformTime.Text=$duration
        $platformTime.AccessibleDescription=if ($script:done) { Get-JobsSetupText clockStopped $lang } else { '' }
    } else { $check.Text+='  '+$duration }
    $toolTips.SetToolTip($check,($name+' · '+(Get-JobsSetupText $state $lang)))
 }

})
$form.Add_Shown({
 & $applyStyle
 & $placeControls
 & $resizeTop
 & $fitMilestones
 $clockTimer.Start()
})
# 与关闭窗口时的“停止”共用同一 PID 边界，不影响其它终端。
$stopWorker={
 if (-not $script:worker -or $script:worker.HasExited) { return $true }
 & (Join-Path ([Environment]::GetFolderPath('System')) 'taskkill.exe') /PID $script:worker.Id /T /F | Out-Null
 if ($LASTEXITCODE -eq 0 -or $script:worker.HasExited) { return $true }
 [void][Windows.Forms.MessageBox]::Show('停止本次子进程树失败，仪表盘保留。请在原始终端检查 UAC / 安装器状态后重试。','停止失败')
 return $false
}
$startButton.Add_Click({
 if ($script:done) { return }
 if ($script:runStarted) {
    if (-not $Preview -and (-not $script:worker -or $script:worker.HasExited)) { return }
    if (-not (& $stopWorker)) { return }
    $timer.Stop()
    $script:done=$true
    $script:runEnd=Get-JobsSetupClockTime $clock ([DateTimeOffset]::Now)
    $status.Text=Get-JobsSetupText cancelled $script:language
    & $stopActivity $script:runEnd
    & $updatePower
    return
 }
 $chosen=@($targetChecks.Values | Where-Object Checked | ForEach-Object { $_.Tag })
 if (-not $chosen.Count) { return }
 $script:runStarted=$true
 $script:currentTarget=$chosen[0]
 $platformTitle.Text=if ($chosen[0] -ieq 'Ohos') { 'HarmonyOS' } else { $chosen[0] }
 $platformDot.ForeColor=$colors.pending
 $platformDot.AccessibleName=Get-JobsSetupText pending $script:language
 $platformTime.Text=''
 $platformBar.Height=62
 $top.Visible=$true
 & $updatePower
 & $fitMilestones
 $status.Text=Get-JobsSetupText terminal $script:language
 foreach ($check in $targetChecks.Values) { $check.Enabled=$false }
 [void]$logButton.Focus()
 if ($Preview) {
    $key='targets.'+$chosen[0].ToLowerInvariant()
    $stamp=[DateTimeOffset]::Now
    $startedAt[$key]=$startedAt['sdk.flutter']=$stamp
    $targetStates[$key]=$states['sdk.flutter']='running'
    & $refreshGroupHeads
    return
 }
 try{
  $start=New-Object Diagnostics.ProcessStartInfo
  $conhost=Join-Path ([Environment]::GetFolderPath('System')) 'conhost.exe'
  $cmd=Join-Path ([Environment]::GetFolderPath('System')) 'cmd.exe'
  $command='/d /v:off /s /c ""%JOBS_SETUP_POWERSHELL%" -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File "%JOBS_SETUP_WORKER%""'
  $start.FileName=$conhost;$start.Arguments='"'+$cmd+'" '+$command
  $start.UseShellExecute=$false;$start.CreateNoWindow=$false;$start.WorkingDirectory=$Target
  $start.EnvironmentVariables['JOBS_SETUP_POWERSHELL']=Join-Path $PSHOME 'powershell.exe'
  $start.EnvironmentVariables['JOBS_SETUP_WORKER']=Resolve-JobsScriptLayoutPath (Join-Path ${script:JobsLayoutProjectSetupDashboardRoot} 'ProjectSetupWorker.ps1')
  $start.EnvironmentVariables['JOBS_SETUP_TARGETS']=$chosen -join ','
  $start.EnvironmentVariables['JOBS_SETUP_TARGET']=$Target;$start.EnvironmentVariables['JOBS_SETUP_SESSION']=$session
  try{$script:worker=[Diagnostics.Process]::Start($start)}catch{$start.FileName=$cmd;$start.Arguments=$command;$script:worker=[Diagnostics.Process]::Start($start);$status.Text=Get-JobsSetupText external $script:language}
  $timer.Start()
 } catch {
    $status.Text=$_.Exception.Message
    $script:done=$true
    $script:runEnd=Get-JobsSetupClockTime $clock ([DateTimeOffset]::Now)
    & $stopActivity $script:runEnd
    & $updatePower
 }
})
$form.Add_FormClosing({
 param($sender,$event)
 if($script:worker-and-not$script:worker.HasExited){
  $choice=if($script:done){[Windows.Forms.DialogResult]::Yes}else{[Windows.Forms.MessageBox]::Show((Get-JobsSetupText close $script:language),$title.Text,[Windows.Forms.MessageBoxButtons]::YesNoCancel)}
  if($choice-eq[Windows.Forms.DialogResult]::Cancel){$event.Cancel=$true;return}
  if($choice-eq[Windows.Forms.DialogResult]::No){if($script:embedded){[void][JobsEmbeddedConsole]::SetParent($script:consoleHandle,$script:consoleParent);[void][JobsEmbeddedConsole]::SetStyle($script:consoleHandle,-16,$script:consoleStyle);[void][JobsEmbeddedConsole]::ShowWindow($script:consoleHandle,5)}}
  elseif (-not (& $stopWorker)) { $event.Cancel=$true; return }
 }
 $timer.Stop();$rippleTimer.Stop();$clockTimer.Stop()
})
try{[void]$form.ShowDialog()}finally{$timer.Dispose();$rippleTimer.Dispose();$clockTimer.Dispose();$toolTips.Dispose();$helpPopup.Dispose();$form.Dispose()}

# END JOBS_TERMINAL_STYLE_ORIGINAL_BODY
} finally {
    Stop-JobsTerminalStyle $__jobsTerminalStyleState
}
