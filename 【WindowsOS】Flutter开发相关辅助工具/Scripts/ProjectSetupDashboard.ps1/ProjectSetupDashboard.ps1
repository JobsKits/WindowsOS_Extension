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
    # 由右键启动的无窗口仪表盘将终端检测留给实际控制台中的 Worker。
    if ($MyInvocation.InvocationName -ne '.' -and [string]::IsNullOrEmpty($env:JOBS_SETUP_TARGET)) {
        $__jobsTerminalStyleState = New-JobsTerminalStyleState
        Start-JobsTerminalStyle $__jobsTerminalStyleState
    }
# BEGIN JOBS_TERMINAL_STYLE_ORIGINAL_BODY
function Get-JobsSetupPlatformLabel {
 param([string]$Id)
 switch ($Id) {
    Windows { return 'WindowsOS' }
    macOS { return 'MacOS' }
    Ohos { return 'HarmonyOS' }
    default { return $Id }
 }
}

# 公共 SDK 只占一行。各平台的环境列只收本平台专属事件，鸿蒙保留自己的适配 SDK。
function Get-JobsSetupRowGroups {
 param([string]$Id)
 if ($Id -eq 'Common') { return ,(,@('Dart/Flutter SDK','sdk.flutter','Dart/Flutter SDK')) }
 $name=Get-JobsSetupPlatformLabel $Id
 if ($Id -eq 'Windows') {
    return ,@(
        @($name,'platform.windowsProject','windows/CMakeLists.txt'),
        @('Visual Studio C++','platform.tools','MSVC / Windows SDK / CMake'),
        @('Flutter / Pub','platform.windowsCache','flutter precache --windows','deps.pub','Pub 依赖'),
        @('配置检查','run.doctor','工具与依赖检查')
    )
 }
 $environment=@($name,'platform.select','选择平台')
 if ($Id -eq 'Ohos') { $environment+=@('sdk.flutter','Dart/Flutter SDK') }
 if ($Id -in @('Android','Ohos')) { $environment+=@('sdk.java','Java SDK') }
 return ,@(
    $environment,
    @('平台工具链','platform.tools','工具与平台资源','platform.licenses','许可 / 私库'),
    @('依赖','deps.gradle','Gradle 分发','deps.pub','Pub 依赖','deps.plugins','构建插件','deps.harmonyPlugins','鸿蒙业务插件'),
    @('配置检查','run.doctor','工具与依赖检查')
 )
}

function Get-JobsSetupVisibleTargets {
 param([Collections.IDictionary]$Checks,[hashtable]$Started,[switch]$PreviewOnly)
 $selected=@(foreach ($check in $Checks.Values) {
    if ($check.Checked -or $Started.ContainsKey('targets.'+$check.Tag)) { $check.Tag }
 })
 if ($PreviewOnly -and -not $selected.Count) { return }
 if ($Started.ContainsKey('targets.common') -or $selected.Count -ne 1 -or $selected[0] -ne 'Ohos') { 'Common' }
 $selected
}

# 公共 SDK 是前置步骤，只有零平台任务才按它结算。
function Get-JobsSetupResultKey {
 param([Collections.IDictionary]$Checks,[hashtable]$States,[string]$Overall,[string]$Detail)
 if ($Overall -in @('cancelled','canceled') -or ($Overall -eq 'failed' -and $Detail -match '^已取消|用户取消|用户已取消')) {
    return 'runCancelled'
 }
 $targets=@(Get-JobsSetupVisibleTargets $Checks $States | Where-Object { $_ -ne 'Common' })
 if (-not $targets.Count) { $targets=@('Common') }
 $completed=@($targets | Where-Object { $States['targets.'+$_] -in @('succeeded','done') }).Count
 if ($completed -eq $targets.Count -and $Overall -eq 'done') { return 'runAll' }
 if ($completed -and $completed -lt $targets.Count) { return 'runPartial' }
 return 'runIncomplete'
}

function Get-JobsSetupChildCaption {
 param([string]$Key,[string]$State,[string]$Language,[string]$Version)
 $name=Get-JobsSetupText $Key $Language
 $inline=Get-JobsSetupInlineVersion $Key $Version
 if ($inline) {
    if ($inline -match '^(.+) (v?\d\S*)$') { $name+=' · '+$Matches[1]+'@'+$Matches[2] }
    else { $name+='@'+$inline }
 }
 $mark=switch ($State) {
    'running' { '◉' }
    'done' { '✓' }
    'waiting' { return $name }
    'attention' { return $name }
    'failed' { '✕' }
    'skipped' { '−' }
    default { '○' }
 }
 return $mark+' '+$name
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
    if ($Key -in @('sdk.flutter','sdk.java') -or ($Key -eq 'deps.gradle' -and $Matches['tool'] -eq 'Gradle')) { return $Matches['version'] }
    return $text
 }
}

# GDI+ 的正角度为顺时针，轨迹从按钮正上方开始。
function Get-JobsSetupComet {
 param([double]$Seconds,[bool]$Started,[bool]$Paused,[bool]$Done,[bool]$Motion)
 if (-not $Started -or $Paused -or $Done -or -not $Motion) { return }
 return [single](360.0*(($Seconds/1.6)%1.0)-90.0)
}

# 只压缩圆键时间，保留分钟和秒在非首段时的两位数字。
function Format-JobsSetupButtonDuration {
 param([DateTimeOffset]$Start,[DateTimeOffset]$End)
 return (Format-JobsSetupDuration $Start $End) -replace '^(?:00:)*0?(?=\d)',''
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

# 合并图标、文字和时钟的实测宽度。右侧滚动条占用多少，左侧就留出多少。
function Get-JobsSetupHelpBounds {
 param([int]$Width,[int]$ButtonWidth,[int]$ClockWidth,[int]$TextWidth,[int]$StationWidth)
 $gutter=[Math]::Max(0,$StationWidth-$Width)
 $available=[Math]::Max(0,$Width-$gutter-$ButtonWidth)
 $clock=[Math]::Min($available,$ClockWidth)
 $text=[Math]::Min($available-$clock,$TextWidth)
 $left=$gutter+[int][Math]::Floor(($available-$clock-$text)/2.0)
 $label=$left+$ButtonWidth
 [pscustomobject]@{ButtonLeft=$left;LabelLeft=$label;LabelWidth=$text;ClockLeft=$label+$text;ClockWidth=$clock}
}
function Set-JobsSetupHelpLayout {
 param($Label,$Button)
 $helpWidth=if ($Button.Visible) { $Button.Width } else { 0 }
 $clockWidth=0
 if ($Label.Name -eq 'stageCaption' -and $Label.Tag.Text) {
    $clockWidth=[Windows.Forms.TextRenderer]::MeasureText($Label.Tag.Text,$Label.Tag.Font).Width
 }
 $textWidth=[Windows.Forms.TextRenderer]::MeasureText($Label.Text,$Label.Font).Width
 $stationWidth=$Label.Parent.Parent.Parent.ClientSize.Width
 $bounds=Get-JobsSetupHelpBounds $Label.Parent.ClientSize.Width $helpWidth $clockWidth $textWidth $stationWidth
 $Button.Left=$bounds.ButtonLeft
 $Label.Left=$bounds.LabelLeft
 $Label.Width=$bounds.LabelWidth
 if ($clockWidth) {
    $Label.Tag.Left=$bounds.ClockLeft
    $Label.Tag.Width=$bounds.ClockWidth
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
    '^sdk\.|^platform\.(tools|windowsProject|windowsCache)$' { return 'sdkHelp' }
    '^platform\.licenses$' { return 'licenseHelp' }
    default { return 'terminalHelp' }
 }
}

function Get-JobsSetupStationCaption {
 param($Group,$State,$Starts,$Ends,[DateTimeOffset]$Now,[string]$Language,[switch]$ClockOnly)
 $elapsedOnly=$State -in @('running','done')
 $text=if ($ClockOnly -or $elapsedOnly) { '' } else { Get-JobsSetupText $State $Language }
 $start=$null
 $end=$null
 for ($i=1; $i -lt $Group.Count; $i+=2) {
    $key=$Group[$i]
    if ($Starts.ContainsKey($key) -and ($null -eq $start -or $Starts[$key] -lt $start)) { $start=$Starts[$key] }
    if ($Ends.ContainsKey($key) -and ($null -eq $end -or $Ends[$key] -gt $end)) { $end=$Ends[$key] }
 }
 if ($null -eq $start) { return $text }
 if ($State -in @('running','waiting','paused')) { $end=$Now }
 if ($null -eq $end) { return $text }
 $duration=Format-JobsSetupDuration $start $end
 if ($ClockOnly) { return $duration }
 if ($elapsedOnly) { return (Get-JobsSetupText elapsed $Language)+($duration -replace '^00:', '') }
 return ($text+'  '+$duration)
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
Import-Module (Join-Path ${script:JobsLayoutProjectSetupDashboardRoot} 'SetupConnector.psm1') -DisableNameChecking
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
if (-not ('Jobs.SetupDisplay' -as [type])) {
    Add-Type -Path (Join-Path $script:JobsLayoutProjectSetupDashboardRoot 'ProjectSetupProcess.cs')
}
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.ComponentModel;
using Microsoft.Win32.SafeHandles;
public static class JobsSetupTask {
    [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
    private static extern SafeFileHandle CreateJobObject(IntPtr attributes, string name);
    [DllImport("kernel32.dll", SetLastError=true)]
    private static extern bool SetInformationJobObject(SafeFileHandle job, int type, ref FreezeInfo data, int length);
    [DllImport("kernel32.dll", SetLastError=true)]
    private static extern bool TerminateJobObject(SafeFileHandle job, uint exitCode);
    [StructLayout(LayoutKind.Sequential, Size=16)]
    private struct FreezeInfo {
        public uint Operation;
        public byte Freeze;
    }
    public static SafeFileHandle Create(string name) {
        SafeFileHandle job = CreateJobObject(IntPtr.Zero, name);
        int error = Marshal.GetLastWin32Error();
        if (job.IsInvalid || error == 183) {
            job.Dispose();
            throw new Win32Exception(error);
        }
        return job;
    }
    // JobObjectFreezeInformation 不是公开 SDK 枚举。不支持时由界面保留当前状态并报错。
    public static void SetPaused(SafeFileHandle job, bool paused) {
        const int jobObjectFreezeInformation = 18;
        var data = new FreezeInfo { Operation = 1, Freeze = (byte)(paused ? 1 : 0) };
        if (!SetInformationJobObject(job, jobObjectFreezeInformation, ref data, Marshal.SizeOf(data)))
            throw new Win32Exception(Marshal.GetLastWin32Error());
    }
    public static void Stop(SafeFileHandle job) {
        if (!TerminateJobObject(job, 1)) throw new Win32Exception(Marshal.GetLastWin32Error());
    }
}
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
 [DllImport("user32.dll")] public static extern IntPtr SetFocus(IntPtr window);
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
$heading.Controls.Add($title)
$projectPath=if (-not [string]::IsNullOrWhiteSpace($Target)) { [IO.Path]::GetFullPath($Target) }
$projectName=if ($projectPath) { [IO.DirectoryInfo]::new($projectPath).Name } else { '未指定项目' }
$projectLabel=New-Object Windows.Forms.Button
$projectLabel.FlatStyle='Flat'
$projectLabel.FlatAppearance.BorderSize=0
$projectLabel.Font=New-Object Drawing.Font($form.Font.FontFamily,13,[Drawing.FontStyle]::Bold)
$projectLabel.Text=$projectName
$projectLabel.UseMnemonic=$false
$projectLabel.AutoEllipsis=$true
$projectLabel.TextAlign='MiddleCenter'
$projectLabel.Anchor='Left,Right'
$projectLabel.Height=88
$projectLabel.Enabled=[bool]$projectPath
$projectLabel.Cursor=[Windows.Forms.Cursors]::Hand
$script:showProjectPath=$false
$projectLabel.Add_Click({
    $script:showProjectPath=-not $script:showProjectPath
    & $updateProject
})
$updateProject={
    $projectLabel.Text=if ($script:showProjectPath) { $projectPath } else { $projectName }
    $hint=Get-JobsSetupText $(if ($script:showProjectPath) { 'showName' } else { 'showPath' }) $script:language
    $projectLabel.AccessibleDescription=$hint
    $toolTips.SetToolTip($projectLabel,$hint+[Environment]::NewLine+$projectPath)
}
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
    $title.Width = $space
}
$heading.Add_Resize($placeControls)
$title.AutoEllipsis = $true
$selector = New-Object Windows.Forms.FlowLayoutPanel
$selector.Dock = 'Fill'
$selector.FlowDirection = 'TopDown'
$selector.AutoScroll = $true
$selector.WrapContents = $false
$selector.Padding = New-Object Windows.Forms.Padding(12,8,6,4)
$selectorHead = New-Object Windows.Forms.Button
$selectorHead.Width = 252
$selectorHead.Height = 34
$selectorHead.TextAlign = 'MiddleLeft'
$selectorHead.AutoEllipsis = $true
$selectorHead.Font = New-Object Drawing.Font($form.Font.FontFamily,10,[Drawing.FontStyle]::Bold)
$selectorHead.FlatStyle='Flat'
$selectorHead.FlatAppearance.BorderSize=0
$selectorHead.Padding=New-Object Windows.Forms.Padding(10,0,36,0)
$selectorHead.Cursor=[Windows.Forms.Cursors]::Hand
$selectorHead.Add_Paint({
    param($button,$paint)
    $g=$paint.Graphics
    $g.SmoothingMode='AntiAlias'
    $y=[int]($button.Height/2)
    $badge=[Drawing.Rectangle]::new($button.Width-29,$y-10,20,20)
    $brush=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(30,$button.ForeColor))
    try {
        $g.FillEllipse($brush,$badge)
        [Windows.Forms.TextRenderer]::DrawText($g,[string]$button.Tag,$button.Font,$badge,$button.ForeColor,
            [Windows.Forms.TextFormatFlags]'HorizontalCenter,VerticalCenter,NoPadding,SingleLine')
    } finally { $brush.Dispose() }
})
$layoutSelector = {
    $selectorHead.Text=Get-JobsSetupText platforms $script:language
    $titleWidth=[Windows.Forms.TextRenderer]::MeasureText($selectorHead.Text,$selectorHead.Font).Width
    $allowed=$selector.Width-$selector.Padding.Horizontal-$selectorHead.Margin.Horizontal-[Windows.Forms.SystemInformation]::VerticalScrollBarWidth
    $selectorHead.Width=[Math]::Min([Math]::Max(120,$allowed),$titleWidth+$selectorHead.Padding.Horizontal+8)
    $bounds=[Drawing.Size]::new($selectorHead.Width-$selectorHead.Padding.Horizontal-8,0)
    $wrapped=[Windows.Forms.TextRenderer]::MeasureText($selectorHead.Text,$selectorHead.Font,$bounds,[Windows.Forms.TextFormatFlags]'WordBreak,NoPrefix')
    $selectorHead.Height=[Math]::Max(34,$wrapped.Height+10)
}
# 已锁定的平台仍计入徽标，批量选择只操作可编辑项。
$getSelectorState = {
    $editable=@($targetChecks.Values | Where-Object Enabled)
    @{
        Editable=$editable
        SelectAll=@($editable | Where-Object Checked).Count -lt $editable.Count
        SelectedCount=@($targetChecks.Values | Where-Object Checked).Count
    }
}
$updateSelector = {
    $selection=& $getSelectorState
    $selectorHead.Tag=$selection.SelectedCount
    $selectorHead.Enabled=$selection.Editable.Count -gt 0
    $selectorHead.AccessibleName=$selectorHead.Text+' ('+$selectorHead.Tag+')'
    $selectorHead.AccessibleDescription=if (-not $selectorHead.Enabled) { '' }
        elseif ($selection.SelectAll) { Get-JobsSetupText selectAllPlatforms $script:language }
        else { Get-JobsSetupText deselectAllPlatforms $script:language }
    $toolTips.SetToolTip($selectorHead,$selectorHead.AccessibleDescription)
    $selectorHead.Invalidate()
}
$script:changingTargets=$false
$selectorHead.Add_Click({
    $selection=& $getSelectorState
    if (-not $selection.Editable.Count) { return }
    $script:changingTargets=$true
    try {
        foreach ($check in $selection.Editable) { $check.Checked=$selection.SelectAll }
    } finally {
        $script:changingTargets=$false
        & $updateSelector
        & $showSelectedRows
    }
})
$selector.Controls.Add($selectorHead)
$targetChecks = [ordered]@{}
foreach ($targetId in @('Android','iOS','Web','Windows','macOS','Linux','Ohos')) {
    $check = New-Object Windows.Forms.CheckBox
    $check.AutoSize = $true
    $check.Margin = New-Object Windows.Forms.Padding(3,1,0,1)
    $check.Tag = $targetId
    $check.Text = Get-JobsSetupPlatformLabel $targetId
    $check.Enabled = $targetId -cin @('Ohos','Windows') -or ($targetId -cin @('Android','Web') -and
        ($Preview -or ($Target -and [IO.Directory]::Exists((Join-Path $Target $targetId.ToLowerInvariant())))))
    $check.Checked = $check.Enabled -and $targetId -cin @('Android','Web')
    $selector.Controls.Add($check)
    $targetChecks[$targetId] = $check
}
$startButton = New-Object Windows.Forms.Button
$startButton.Enabled = $true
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
    $ink=if ($script:done) { $button.ForeColor } elseif (-not $button.Enabled) { $colors.pending } elseif ($script:paused) { $colors.done } elseif ($script:runStarted) { $colors.running } else { $button.ForeColor }
    $paper=$button.BackColor
    $accent=[Drawing.Color]::FromArgb(45,$ink)
    $fill=New-Object Drawing.Drawing2D.LinearGradientBrush($button.ClientRectangle,$paper,$accent,[single]90)
    $edge=New-Object Drawing.Pen($accent,[single]1.5)
    $symbol=New-Object Drawing.Pen($ink,[single]($d*0.052))
    try {
        if (-not $script:highContrast) { $graphics.FillEllipse($fill,$button.ClientRectangle) }
        $graphics.DrawEllipse($edge,[single]2,[single]2,($d-4),($d-4))
        if ($script:paused -and -not $script:done) {
            $play=[Drawing.PointF[]]@(
                [Drawing.PointF]::new($d*0.39,$d*0.29)
                [Drawing.PointF]::new($d*0.72,$d*0.50)
                [Drawing.PointF]::new($d*0.39,$d*0.71)
            )
            $brush=[Drawing.SolidBrush]::new($ink)
            try { $graphics.FillPolygon($brush,$play) } finally { $brush.Dispose() }
        } elseif ($script:runStarted) {
            $size=[single][Math]::Min($d*0.29,$d*1.23/$script:buttonTime.Length)
            $font=[Drawing.Font]::new('Consolas',$size,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
            $align=[Windows.Forms.TextFormatFlags]'HorizontalCenter,VerticalCenter,NoPadding,SingleLine'
            $timeBox=$button.ClientRectangle
            if ($script:done) { $timeBox.Height=[int]($d*0.78) }
            try {
                [Windows.Forms.TextRenderer]::DrawText($graphics,$script:buttonTime,$font,$timeBox,$ink,$align)
            } finally { $font.Dispose() }
            if ($script:done) {
                $box=[Drawing.Rectangle]::new($d*0.11,$d*0.54,$d*0.78,$d*0.22)
                $family=$button.Font.FontFamily
                $font=[Drawing.Font]::new($family,$d*0.12,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
                try {
                    $width=[Windows.Forms.TextRenderer]::MeasureText($script:resultText,$font).Width
                    if ($width -gt $box.Width) {
                        $size=$font.Size*$box.Width/$width
                        $font.Dispose()
                        $font=[Drawing.Font]::new($family,$size,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
                    }
                    [Windows.Forms.TextRenderer]::DrawText($graphics,$script:resultText,$font,$box,$ink,$align)
                } finally { $font.Dispose() }
            }
        } else {
            $graphics.DrawArc($symbol,($d*0.33),($d*0.35),($d*0.34),($d*0.34),[single]310,[single]280)
            $graphics.DrawLine($symbol,($d*0.5),($d*0.28),($d*0.5),($d*0.53))
        }
        if ($button.Focused) { $graphics.DrawEllipse($symbol,($d*0.07),($d*0.07),($d*0.86),($d*0.86)) }
    } finally {
        $fill.Dispose()
        $edge.Dispose()
        $symbol.Dispose()
    }
})
$powerHost=New-Object Windows.Forms.Panel
$powerHost.Anchor='None'
$powerHost.Size=New-Object Drawing.Size(196,194)
$startButton.SetBounds(20,6,156,156)
$powerHost.Add_Paint({
    param($panel,$paint)
    if ($script:highContrast) { return }
    $paint.Graphics.SmoothingMode='AntiAlias'
    $shadow=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(9,0,0,0))
    try {
        for ($spread=7;$spread -ge 1;$spread--) {
            $bounds=$startButton.Bounds
            $bounds.Offset(0,3)
            $bounds.Inflate($spread,$spread)
            $paint.Graphics.FillEllipse($shadow,$bounds)
        }
    } finally { $shadow.Dispose() }
    $angle=Get-JobsSetupComet $rippleClock.Elapsed.TotalSeconds $script:runStarted $script:paused $script:done $script:motionAllowed
    if ($null -eq $angle) { return }
    $orbit=$startButton.Bounds
    $orbit.Inflate(3,3)
    $ink=if ($script:theme -eq 'dark') { [Drawing.Color]::FromArgb(65,167,255) } else { [Drawing.Color]::FromArgb(0,112,235) }
    $tail=[Drawing.Pen]::new($ink,[single]2.6)
    $head=[Drawing.SolidBrush]::new($ink)
    try {
        for ($i=20; $i -ge 1; $i--) {
            $intensity=(21-$i)/20.0
            $tail.Color=[Drawing.Color]::FromArgb([int](218*$intensity*$intensity),$ink)
            $paint.Graphics.DrawArc($tail,$orbit,[single]($angle-5*$i),[single]5.5)
        }
        $radians=$angle*[Math]::PI/180.0
        $x=$orbit.Left+$orbit.Width*(1+[Math]::Cos($radians))/2
        $y=$orbit.Top+$orbit.Height*(1+[Math]::Sin($radians))/2
        $paint.Graphics.FillEllipse($head,[single]($x-3),[single]($y-3),[single]6,[single]6)
    } finally { $tail.Dispose(); $head.Dispose() }
})
$powerLabel=New-Object Windows.Forms.Label
$powerLabel.SetBounds(0,172,196,22)
$powerLabel.TextAlign='MiddleCenter'
$powerLabel.AutoEllipsis=$true
$powerHost.Controls.Add($startButton)
$powerHost.Controls.Add($powerLabel)
$updatePower = {
    if ($script:done) {
        $startButton.Enabled=$false
        foreach ($check in $targetChecks.Values) { $check.Enabled=$false }
        $script:buttonTime=Format-JobsSetupButtonDuration $script:runStart $script:runEnd
        $script:resultText=Get-JobsSetupText $script:resultKey $script:language
        $startButton.AccessibleName=$script:resultText+' '+$script:buttonTime
        $powerLabel.Text=''
    } else {
        $action=if ($script:paused) { 'resume' } elseif ($script:runStarted) { 'pause' } else { 'start' }
        $powerLabel.Text=$startButton.AccessibleName=Get-JobsSetupText $action $script:language
    }
    $toolTips.SetToolTip($startButton,$startButton.AccessibleName)
    & $updateInputPrompt
    $startButton.Invalidate()
    $powerHost.Invalidate()
}
foreach ($check in $targetChecks.Values) {
    $check.Add_EnabledChanged({ & $updateSelector })
    $check.Add_CheckedChanged({
        if ($script:changingTargets) { return }
        & $updateSelector
        & $showSelectedRows
    })
}
# 控件和事件字典按行独立，渲染及帮助弹窗读取当前行的同一份数据。
$useProgressRow={
 param($view)
 $currentRow=$view
 $groups=$view.Groups
 $heads=$view.Heads
 $columns=$view.Columns
 $stationCaptions=$view.Captions
 $stationStates=$view.StationStates
 $stationHelpButtons=$view.StationHelpButtons
 $stations=$view.Stations
 $states=$view.States
 $labels=$view.Labels
 $helpButtons=$view.HelpButtons
 $eventDetails=$view.EventDetails
 $nodeVersions=$view.Versions
 $startedAt=$view.Starts
 $finishedAt=$view.Ends
}
$progressRows=[ordered]@{}
$rowsHost=New-Object Windows.Forms.Panel
$rowsHost.Dock='Fill'
$rowsHost.AutoScroll=$true
$helpRows=@{}
$script:motionAllowed=$false
$script:highContrast=[Windows.Forms.SystemInformation]::HighContrast
$rippleClock=[Diagnostics.Stopwatch]::new()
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
     . $useProgressRow $helpRows[$button]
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
# 统一测量行首，切换语言、阶段或平台时不移动其它行的节点。
$rowTitleFont=New-Object Drawing.Font($form.Font.FontFamily,12,[Drawing.FontStyle]::Bold)
$rowTitleWidth=0
foreach ($id in $targetChecks.Keys) {
    $rowTitleWidth=[Math]::Max($rowTitleWidth,[Windows.Forms.TextRenderer]::MeasureText((Get-JobsSetupPlatformLabel $id),$rowTitleFont).Width)
}
foreach ($code in $languageCodes) {
    $sample=(Get-JobsSetupText elapsed $code)+'88:88:88'
    $rowTitleWidth=[Math]::Max($rowTitleWidth,[Windows.Forms.TextRenderer]::MeasureText($sample,$form.Font).Width)
}
$rowTitleWidth+=16
$newProgressRow={
 param([string]$Id)
 $groups=Get-JobsSetupRowGroups $Id
 $top=New-Object Windows.Forms.TableLayoutPanel
 $firstStage=if ($Id -eq 'Common') { 0 } else { 1 }
 $top.Dock='Top';$top.ColumnCount=$groups.Count+$firstStage;$top.RowCount=1;$top.Margin=New-Object Windows.Forms.Padding(0)
 [void]$top.RowStyles.Add([Windows.Forms.RowStyle]::new('Percent',100))
 if ($firstStage) {
    [void]$top.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('Absolute',$rowTitleWidth))
    $identity=New-Object Windows.Forms.Panel
    $identity.Dock='Fill'
    $identity.Margin=New-Object Windows.Forms.Padding(10,6,2,0)
    $rowTitle=New-Object Windows.Forms.Label
    $rowTitle.Text=$groups[0][0]
    $rowTitle.Font=$rowTitleFont
    $rowTitle.Height=[Math]::Max(30,$rowTitleFont.Height+4)
    $rowTime=New-Object Windows.Forms.Label
    $rowTime.Height=[Math]::Max(24,$form.Font.Height+4)
    foreach ($line in @($rowTitle,$rowTime)) {
        $line.Dock='Top'
        $line.TextAlign='MiddleLeft'
        $line.AutoEllipsis=$true
        $identity.Controls.Add($line)
        $line.BringToFront()
    }
    $top.Controls.Add($identity,0,0)
 }
 for ($i=0; $i -lt $groups.Count; $i++) {
    # 首列是较短的环境信息，所有平台共享同一列宽比例。
    $share=if ($groups.Count -eq 1) { 100 } elseif ($i -eq 0) { 18 } else { 82.0/($groups.Count-1) }
    [void]$top.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('Percent',$share))
 }
 $labels=@{};$nodeVersions=@{};$helpButtons=@{};$eventDetails=@{};$heads=@();$columns=@();$stations=@();$stationCaptions=@();$stationStates=@{}
 $top.Visible=$false
 $stationHelpButtons=@()
 $model=@{
    Id=$Id; Table=$top; Groups=$groups; Labels=$labels; HelpButtons=$helpButtons
    EventDetails=$eventDetails; Versions=$nodeVersions; StationStates=$stationStates
    States=@{}; Starts=@{}; Ends=@{}; Running=-1
 }
 if ($firstStage) {
    $model.Title=$rowTitle
    $model.Elapsed=$rowTime
 }
 $top.Tag=$model
 for($g=0;$g-lt$groups.Count;$g++){
  # 每列只有线下明细可滚动，标题和站点固定在同一列的顶部。
  $column=New-Object Windows.Forms.Panel
  $column.Dock='Fill'
  $column.Padding=New-Object Windows.Forms.Padding(0,8,0,0)
  $column.Margin=New-Object Windows.Forms.Padding(0)
  $details=New-Object Windows.Forms.FlowLayoutPanel
  $details.Dock='Fill'
  $details.FlowDirection='TopDown'
  $details.WrapContents=$false
  $details.AutoScroll=$true
  $details.Padding=New-Object Windows.Forms.Padding(0,0,0,8)
  $column.Tag=$details
  $station=New-Object Windows.Forms.Panel
  $station.Dock='Top'
  $station.Height=if ($Id -eq 'Common') { 0 } else { 30 }
  $station.Margin=New-Object Windows.Forms.Padding(0)
  $station.Tag=$g
  $station.Add_Paint({
     param($surface,$paint)
     $owner=$surface.Parent.Parent.Tag
     $stations=$owner.Stations
     $stationStates=$owner.StationStates
     $w=$surface.ClientSize.Width
     $h=$surface.ClientSize.Height
     $x=[single]($w / 2.0)
     $y=[single]($h / 2.0)
     $radius=[single]($h * 0.13)
     $lineWidth=[single][Math]::Max(1.0,$h * 0.05)
     $fill=New-Object Drawing.SolidBrush($surface.ForeColor)
     try {
        $paint.Graphics.SmoothingMode=[Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $widths=@(foreach ($item in $stations) { $item.ClientSize.Width })
        $parts=@(Get-JobsSetupConnectorParts $widths $surface.Tag $stationStates)
        if ($owner.Running -eq 0 -and $surface.Tag -eq 0) {
           # 首站运行时保留原有入场高光，右侧下一站继续显示虚线。
           $parts+=[pscustomobject]@{Left=0;Right=$x;Dashed=$false;Target=0}
        }
        foreach ($part in $parts) {
           $color=if ($part.Target -le $owner.Running) { $colors.running } else { $surface.ForeColor }
           Write-JobsSetupConnector $paint.Graphics $part $y $lineWidth $color $colors.pending
        }
        $motion=$script:motionAllowed -and -not $script:done -and $rippleClock.IsRunning
        if ($motion -and $owner.Running -ge $surface.Tag) {
           $flow=Get-JobsSetupFlowSegment $widths $surface.Tag $owner.Running (($rippleClock.Elapsed.TotalSeconds/1.65)%1.0) $motion
           if ($null -ne $flow) {
              $peakColor=if ($script:theme -eq 'dark') { [Drawing.Color]::PaleGreen } else { [Drawing.Color]::FromArgb(0,158,87) }
              $gradient=[Drawing.Drawing2D.LinearGradientBrush]::new(
                  [Drawing.PointF]::new($flow.Tail,$y),[Drawing.PointF]::new($flow.Peak,$y),
                  [Drawing.Color]::FromArgb(0,$peakColor),$peakColor)
              $wavePen=[Drawing.Pen]::new($gradient,[single]($lineWidth+1.4))
              try {
                  foreach ($part in $parts) {
                     if ($part.Dashed) { continue }
                     $left=[single][Math]::Max([double]$part.Left,[double]$flow.Left)
                     $right=[single][Math]::Min([double]$part.Right,[double]$flow.Right)
                     if ($right -gt $left) { $paint.Graphics.DrawLine($wavePen,$left,$y,$right,$y) }
                  }
              }
              finally { $wavePen.Dispose(); $gradient.Dispose() }
           }
        }
        $phase=($rippleClock.Elapsed.TotalSeconds/1.8)%1.0
        foreach ($ring in (Get-JobsSetupRippleRings $phase $h $stationStates[$surface.Tag] ($motion -and $owner.Running -eq $surface.Tag))) {
           $brushColor=[Drawing.Color]::FromArgb($ring.Opacity,$surface.ForeColor)
           $ripplePen=New-Object Drawing.Pen($brushColor,$ring.Width)
           try {
              $r=$ring.Radius
              $paint.Graphics.DrawEllipse($ripplePen,[single]($x-$r),[single]($y-$r),[single](2*$r),[single](2*$r))
           } finally { $ripplePen.Dispose() }
        }
        $paint.Graphics.FillEllipse($fill,[single]($x-$radius),[single]($y-$radius),[single](2*$radius),[single](2*$radius))
     } finally { $fill.Dispose() }
  })
  $head=New-Object Windows.Forms.Label
  $head.Dock='Top'
  $head.TextAlign='MiddleCenter'
  $head.Text=$groups[$g][0];$head.AutoSize=$false;$head.Width=169;$head.Height=26;$head.AutoEllipsis=$true;$head.Margin=New-Object Windows.Forms.Padding(0);$head.Font=New-Object Drawing.Font($form.Font,[Drawing.FontStyle]::Bold);$head.ForeColor=[Drawing.Color]::Gray
  $toolTips.SetToolTip($head,$head.Text)
  $column.Controls.Add($head);$heads+=$head;$columns+=$column
  $column.Controls.Add($station);$stations+=$station
  $station.BringToFront()
  $column.Controls.Add($details)
  $details.BringToFront()
  $caption=New-Object Windows.Forms.Label
  $caption.TextAlign='MiddleCenter'
  $caption.Height=22
  $caption.AutoEllipsis=$true
  $summary=New-Object Windows.Forms.Panel
  $summary.Visible=$false
  $summary.Height=$caption.Height
  $summary.Margin=New-Object Windows.Forms.Padding(0,0,0,6)
  $summary.Controls.Add($caption)
  $stageTime=New-Object Windows.Forms.Label
  $stageTime.Name='stageTime'
  $stageTime.Visible=$false
  $stageTime.Height=$caption.Height
  $stageTime.TextAlign='MiddleCenter'
  $stageTime.Font=New-Object Drawing.Font('Consolas',9)
  $caption.Name='stageCaption'
  $caption.Tag=$stageTime
  $summary.Controls.Add($stageTime)
  $stationHelp=& $newHelp '' 0 $caption.Height
  $summary.Controls.Add($stationHelp)
  $stationHelp.BringToFront()
  $stationHelpButtons+=$stationHelp
  $helpRows[$stationHelp]=$model
  $details.Controls.Add($summary);$stationCaptions+=$caption
  $stationStates[$g]='pending'
  for($j=1;$j-lt$groups[$g].Count;$j+=2){
   $node=$groups[$g][$j]
   $nodeView=New-Object Windows.Forms.Panel
   $nodeView.Visible=$false
   $nodeView.Height=22
   $nodeView.Margin=New-Object Windows.Forms.Padding(0,0,0,2)
   $label=New-Object Windows.Forms.Label
   $label.TextAlign='MiddleCenter'
   $label.Height=$nodeView.Height
   $label.AutoEllipsis=$true
   $label.Text=$groups[$g][$j+1]
   $nodeView.Controls.Add($label)
   $details.Controls.Add($nodeView)
   $help=& $newHelp $node $label.Top $label.Height
   $nodeView.Controls.Add($help)
   $help.BringToFront()
   $helpRows[$help]=$model
   $helpButtons[$node]=$help
   $labels[$node]=$label
  }
  $top.Controls.Add($column,($g+$firstStage),0)
  $details.Add_ClientSizeChanged({ param($surface,$eventArgs) Set-JobsSetupStationWidth $surface })
 }
 $model.Heads=$heads
 $model.Columns=$columns
 $model.Captions=$stationCaptions
 $model.Stations=$stations
 $model.StationHelpButtons=$stationHelpButtons
 return $model
}
foreach ($id in @('Common','Android','Web','Windows','Ohos')) {
 $row=& $newProgressRow $id
 $progressRows[$id]=$row
 $rowsHost.Controls.Add($row.Table)
 $row.Table.BringToFront()
}
$resizeTop={
 foreach ($row in $progressRows.Values) {
    foreach ($column in $row.Columns) { Set-JobsSetupStationWidth $column.Tag }
 }
}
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
$status.TextAlign='MiddleLeft'
$logButton=New-Object Windows.Forms.Button;$logButton.Text='打开完整日志';$logButton.Dock='Right';$logButton.Width=130
$logButton.Add_Click({if(Test-Path -LiteralPath $session){Start-Process explorer.exe -ArgumentList ('"'+$session+'"')}})
$status.AutoEllipsis=$true
$terminalButton=New-Object Windows.Forms.Button
$terminalButton.Dock='Right'
$terminalButton.AutoSize=$true
$terminalButton.MinimumSize=New-Object Drawing.Size(112,0)
$bottom.Controls.Add($status);$bottom.Controls.Add($terminalButton);$bottom.Controls.Add($logButton);$form.Controls.Add($bottom)
$console=New-Object Windows.Forms.Panel;$console.Dock='Fill';$console.BackColor=[Drawing.Color]::Black
$console.Padding=New-Object Windows.Forms.Padding(0,0,0,8)
$fallback=New-Object Windows.Forms.RichTextBox;$fallback.Dock='Fill';$fallback.ReadOnly=$true;$fallback.BackColor=[Drawing.Color]::Black;$fallback.ForeColor=[Drawing.Color]::Gainsboro;$fallback.Font=New-Object Drawing.Font('Consolas',10)
$fallback.DetectUrls=$false
$linkFont=[Drawing.Font]::new($fallback.Font,[Drawing.FontStyle]::Underline)
# 仅重绘新增文字和跨块的末行，URL 始终优先于整行版本配色。
$styleAppendedLog={
    param([int]$end)
    if ($script:highContrast -or $env:PLAIN_OUTPUT -eq '1' -or [Environment]::GetEnvironmentVariables('Process').Contains('NO_COLOR')) { return }
    $visible=$fallback.Text
    $begin=if ($end) { $visible.LastIndexOf([char]10,$end-1)+1 } else { 0 }
    $added=$visible.Substring($begin)
    foreach ($row in [regex]::Matches($added,'[^\r\n]+')) {
        if ([Jobs.SetupDisplay]::VersionLine($row.Value)) {
            $fallback.Select($begin+$row.Index,$row.Length)
            $fallback.SelectionColor=[Drawing.Color]::LightGreen
        }
    }
    foreach ($link in [Jobs.SetupDisplay]::Links($added)) {
        $fallback.Select($begin+$link.Index,[Jobs.SetupDisplay]::LinkLength($link.Value))
        $fallback.SelectionColor=[Drawing.Color]::DodgerBlue
        $fallback.SelectionFont=$linkFont
    }
}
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
$split.BackColor=[Drawing.Color]::DimGray;$split.Panel1.BackColor=$form.BackColor;$split.Panel1.AutoScroll=$false
# 将三个控件放在滚动区外。左右预留相同宽度，项目始终在窗口中线。
$platformBar=New-Object Windows.Forms.TableLayoutPanel
$platformBar.Height=200
$platformBar.Dock='Top'
$platformBar.ColumnCount=3
$platformBar.RowCount=1
[void]$platformBar.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('Absolute',296))
[void]$platformBar.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('Percent',100))
[void]$platformBar.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('Absolute',296))
[void]$platformBar.RowStyles.Add([Windows.Forms.RowStyle]::new('Percent',100))
$platformBar.Controls.Add($selector,0,0)
$platformBar.Controls.Add($projectLabel,1,0)
$platformBar.Controls.Add($powerHost,2,0)
# 提示固定在滚动区上方，平台列表滚到底时也能回到输入框。
$inputPrompt=New-Object Windows.Forms.Button
$inputPrompt.Dock='Top'
$inputPrompt.Height=38
$inputPrompt.Font=New-Object Drawing.Font($form.Font.FontFamily,12,[Drawing.FontStyle]::Bold)
$inputPrompt.Cursor=[Windows.Forms.Cursors]::Hand
$inputPrompt.FlatStyle='Flat'
$inputPrompt.FlatAppearance.BorderSize=0
$inputPrompt.Visible=$false
$split.Panel1.Controls.Add($rowsHost)
$split.Panel1.Controls.Add($inputPrompt)
$rowsHost.BringToFront()
$split.Panel2.Controls.Add($console)
$form.Controls.Add($split)
$form.Controls.Add($platformBar)
$form.Controls.Add($heading)
$split.BringToFront()
$script:dividerManuallySized=$false
# 每列独立滚动。多平台只增加纵向行数，保留手动拖动后的分隔位置。
$measureRow={
 param($view)
 $height=if ($view.Id -eq 'Common') { 36 } else {
    [Math]::Max(72,$view.Title.Height+$view.Elapsed.Height+$view.Title.Parent.Margin.Vertical)
 }
 for ($i=0; $i -lt $view.Columns.Count; $i++) {
    $column=$view.Columns[$i]
    $details=$column.Tag
    $fixed=$column.Padding.Vertical+$view.Heads[$i].Height+$view.Stations[$i].Height
    $content=$details.Padding.Vertical
    foreach ($line in $details.Controls) {
        if ($line.Visible) { $content+=$line.Height+$line.Margin.Vertical }
    }
    if ($details.AutoScrollMinSize.Height -ne $content) {
        $details.AutoScrollMinSize=[Drawing.Size]::new(0,$content)
    }
    $height=[Math]::Max($height,$fixed+$content)
 }
 return [Math]::Min(206,$height)
}
$fitMilestones={
 $required=0
 foreach ($view in $progressRows.Values) {
    if (-not $view.Table.Visible) { continue }
    $height=& $measureRow $view
    if ($view.Table.Height -ne $height) { $view.Table.Height=$height }
    $required+=$height
 }
 if ($rowsHost.AutoScrollMinSize.Height -ne $required) {
    $rowsHost.AutoScrollMinSize=[Drawing.Size]::new(0,$required)
 }
 if (-not $script:dividerManuallySized -and -not $split.Panel2Collapsed) {
    $distance=Get-JobsSetupMilestoneHeight @($required) $split.ClientSize.Height $split.Panel2MinSize $split.SplitterWidth
    $distance=[Math]::Max($split.Panel1MinSize,$distance)
    if ($split.SplitterDistance -ne $distance) { $split.SplitterDistance=$distance }
 }
}
$split.Add_SplitterMoving({$script:dividerManuallySized=$true})
$split.Add_Resize($fitMilestones)
$script:consoleHandle=[IntPtr]::Zero;$script:consoleStyle=0;$script:embedded=$false;$script:worker=$null;$script:done=$false;$script:processed=0;$script:rawTail=New-JobsSetupLogTailState -Path (Join-Path $session 'raw.log');$script:consoleParent=[IntPtr]::Zero;$script:embedAttempts=0
$colors=@{pending=[Drawing.Color]::Gray;running=[Drawing.Color]::SeaGreen;waiting=[Drawing.Color]::DarkOrange;done=[Drawing.Color]::RoyalBlue;failed=[Drawing.Color]::Firebrick;skipped=[Drawing.Color]::Gray;attention=[Drawing.Color]::DarkOrange}
# 真正进入阶段后再显示状态行，等待用户输入仍是可见的业务状态。
$refreshDetails={
 for ($g=0;$g -lt $stationCaptions.Count;$g++) {
    $stationCaptions[$g].Parent.Visible=if ($currentRow.Id -eq 'Common') {
        $stationStates[$g] -in @('waiting','attention','failed')
    } else { $stationStates[$g] -ne 'pending' }
 }
 foreach ($key in $labels.Keys) {
    $labels[$key].Parent.Visible=$currentRow.Id -ne 'Common' -and $states.ContainsKey($key) -and $states[$key] -notin @('pending','skipped')
 }
}
$refreshGroupHeads={
 $currentRow.Running=-1
 $blocked=$false
 for($g=0;$g-lt$groups.Count;$g++){
  $groupStates=@();for($k=1;$k-lt$groups[$g].Count;$k+=2){$node=$groups[$g][$k];$groupStates+=if($states.ContainsKey($node)){$states[$node]}else{'pending'}}
  $groupState=if('failed'-in$groupStates){'failed'}elseif('attention'-in$groupStates){'attention'}elseif('waiting'-in$groupStates){'waiting'}elseif('running'-in$groupStates){'running'}elseif(@($groupStates|Where-Object{$_-notin@('done','skipped')}).Count-eq0){'done'}elseif('done'-in$groupStates){'running'}else{'pending'}
  $heads[$g].ForeColor=$colors[$groupState]
  $stations[$g].ForeColor=$colors[$groupState]
  if ($stationStates[$g] -ne $groupState) {
     $stations[$g].Invalidate()
     if ($g -gt 0) { $stations[$g-1].Invalidate() }
  }
  $stationStates[$g]=$groupState
  if ($groupState -eq 'running') { $currentRow.Running=$g }
  if ($groupState -in @('waiting','attention','failed')) { $blocked=$true }
  $stationCaptions[$g].ForeColor=$colors[$groupState]
 }
 if ($blocked) { $currentRow.Running=-1 }
 & $refreshDetails
}
# 控制台尺寸跟随下半面板，保留原生 TTY 和 fzf。
$sizeConsole={
 param($handle)
 $bounds=$console.DisplayRectangle
 if ($bounds.Width -gt 0 -and $bounds.Height -gt 0) {
    [void][JobsEmbeddedConsole]::MoveWindow($handle,$bounds.X,$bounds.Y,$bounds.Width,$bounds.Height,$true)
 }
}
$resize={
 if (-not $split.Panel2Collapsed -and $script:embedded -and [JobsEmbeddedConsole]::IsWindow($script:consoleHandle)) { & $sizeConsole $script:consoleHandle }
}
$console.Add_Resize($resize)
$split.Add_SplitterMoved($resize)
$terminalLayout=@{Distance=0}
$updateInputPrompt={
 $inputPrompt.Visible=($split.Panel2Collapsed -and $script:runStarted -and -not $script:done -and
    -not $script:paused -and $clock['InputWait'])
}
$updateTerminalButton={
 $key=if ($split.Panel2Collapsed) { 'showTerminal' } else { 'hideTerminal' }
 $terminalButton.Text=$terminalButton.AccessibleName=Get-JobsSetupText $key $script:language
 & $updateInputPrompt
}
# 只折叠视口，保留子窗口、输入、日志尾读和进程作业。窗口缩小后按可用高度恢复。
$toggleTerminal={
 if ($split.Panel2Collapsed) {
    $split.Panel2Collapsed=$false
    $limit=$split.ClientSize.Height-$split.Panel2MinSize-$split.SplitterWidth
    $split.SplitterDistance=[Math]::Max($split.Panel1MinSize,[Math]::Min($terminalLayout.Distance,$limit))
    & $resize
    if ($script:embedded -and [JobsEmbeddedConsole]::IsWindow($script:consoleHandle)) {
        [void][JobsEmbeddedConsole]::SetFocus($script:consoleHandle)
    } else { [void]$fallback.Focus() }
 } else {
    $terminalLayout.Distance=$split.SplitterDistance
    $split.Panel2Collapsed=$true
 }
 if (-not $script:runStarted) { & $showSelectedRows }
 & $updateTerminalButton
}
$terminalButton.Add_Click($toggleTerminal)
$inputPrompt.Add_Click({ if ($split.Panel2Collapsed) { & $toggleTerminal } })
$targetStarts = @{}
$targetEnds = @{}
$script:activeTarget='Common'
$targetStates = @{}
$stageQueue = @{ Index=0; Common=$false }
$script:runStarted = $false
$script:paused = $false
$script:setupJob = $null
$script:runStart = $null
$script:buttonTime = '0'
$script:resultText = ''
$script:resultKey = 'runIncomplete'
$script:finalized = $false
$script:runEnd = $null
$clock = @{PausedAt=$null;Excluded=[TimeSpan]::Zero}
$script:restyling = $false
$script:language = ''
$script:theme = ''
$showSelectedRows={
 $previewOnly=-not $script:runStarted -and -not $split.Panel2Collapsed
 $visibleIds=@(Get-JobsSetupVisibleTargets $targetChecks $targetStates -PreviewOnly:$previewOnly)
 $rowsHost.SuspendLayout()
 try {
    foreach ($view in $progressRows.Values) { $view.Table.Visible=$view.Id -in $visibleIds }
 } finally { $rowsHost.ResumeLayout($true) }
 & $fitMilestones
}
# 整个平台的起止事件决定用时与完成色，复用扣除等待和手动暂停的时间轴。
$updateRowSummary={
 param($view,[DateTimeOffset]$now)
 $targetKey='targets.'+$view.Id
 $state=$targetStates[$targetKey]
 $duration=''
 if ($targetStarts.ContainsKey($targetKey)) {
    $end=if ($targetEnds.ContainsKey($targetKey)) { $targetEnds[$targetKey] } else { $now }
    $duration=Format-JobsSetupDuration $targetStarts[$targetKey] $end
 }
 if ($view.Id -eq 'Common') {
    $caption=Get-JobsSetupChildCaption 'sdk.flutter' $view.StationStates[0] $script:language $view.Versions['sdk.flutter']
    if ($duration) { $caption+=' · '+$duration }
    if ($view.Heads[0].Text -cne $caption) {
        $view.Heads[0].Text=$caption
        $toolTips.SetToolTip($view.Heads[0],$caption)
    }
    if ($state -eq 'succeeded') { $state='done' }
    if ($state -in @('failed','attention','done')) { $view.Heads[0].ForeColor=$colors[$state] }
    return
 }
 $view.Title.ForeColor=if ($state -in @('succeeded','done')) { $colors.running } else { $form.ForeColor }
 if (-not $duration) { $duration='—' }
 $view.Elapsed.Text=(Get-JobsSetupText elapsed $script:language)+$duration
}
$rippleTimer=New-Object Windows.Forms.Timer
$rippleTimer.Interval=45
$rippleTimer.Add_Tick({
 $powerHost.Invalidate()
 $activeView=$progressRows[$script:activeTarget]
 if ($activeView.Running -ge 0) { foreach ($station in $activeView.Stations) { $station.Invalidate() } }
})
$stopActivity={
 param([DateTimeOffset]$End=[DateTimeOffset]::Now)
 $rippleTimer.Stop()
 $rippleClock.Reset()
 foreach ($view in $progressRows.Values) {
    . $useProgressRow $view
    foreach($node in @($states.Keys)){
        if($states[$node]-in@('running','waiting')){$finishedAt[$node]=$End;$states[$node]='attention';$labels[$node].Text=Get-JobsSetupChildCaption $node attention $script:language;$labels[$node].ForeColor=$colors.attention}
    }
    & $refreshGroupHeads
 }
 & $fitMilestones
}
$receiveProgress={
 param($event,$stamp)
 $key=[string]$event.node
 if ($key.StartsWith('targets.')) {
    $id=$key.Substring('targets.'.Length)
    if (-not $progressRows.Contains($id)) { return }
    $targetStates[$key]=[string]$event.state
    if ($event.state -eq 'running') {
        $script:activeTarget=$id
        $targetStarts[$key]=$stamp
        $helpPopup.Close()
        & $showSelectedRows
        $rowsHost.ScrollControlIntoView($progressRows[$id].Table)
    } elseif ($event.state -in @('done','succeeded','failed','attention','skipped')) {
        $targetEnds[$key]=$stamp
    }
    & $updateRowSummary $progressRows[$id] $stamp
    return
 }
 if ($key -ceq 'overall') {
    if ($script:done) { return }
    $script:done=$event.state -in @('done','failed','attention','cancelled','canceled')
    $status.Text=if ($script:done -or $event.state -eq 'waiting') { $event.detail } else { '' }
    if ($script:done) {
        $script:runEnd=$stamp
        $script:resultKey=Get-JobsSetupResultKey $targetChecks $targetStates $event.state $event.detail
    }
    return
 }
 if ($key -ceq 'sdk.flutter.compatibility') { $key=$event.node='sdk.flutter' }
 . $useProgressRow $progressRows[$script:activeTarget]
 # 非鸿蒙平台只复用公共 SDK，复用事件不能覆盖公共选择时的耗时。
 if (-not $labels.ContainsKey($key)) { return }
 if ($event.state -in @('running','waiting')) {
    if (-not $startedAt.ContainsKey($key)) { $startedAt[$key]=$stamp }
    $finishedAt.Remove($key)
 } else { $finishedAt[$key]=$stamp }
 $states[$key]=$event.state
 $eventDetails[$event.node]=[string]$event.detail
 if ($event.PSObject.Properties['version'] -and -not [string]::IsNullOrWhiteSpace([string]$event.version)) {
    $nodeVersions[$event.node]=[string]$event.version
 }
 $label=$labels[$key]
 $label.Text=Get-JobsSetupChildCaption $key $event.state $script:language $nodeVersions[$key]
 $label.ForeColor=$colors[$event.state]
 & $refreshGroupHeads
 $status.Text=if ($event.state -in @('waiting','attention','failed')) { $event.detail } else { '' }
}
$timer=New-Object Windows.Forms.Timer;$timer.Interval=200
$timer.Add_Tick({
 if($Preview){return}
 try{
  if (-not $script:done -and -not $script:paused) {
      Submit-JobsSetupStage $session $stageQueue $targetChecks
  }
  $hwndPath=Join-Path $session 'console-hwnd.txt'
  if(-not$script:done-and-not$script:embedded-and(Test-Path -LiteralPath $hwndPath)-and$script:embedAttempts-lt30){
   # Worker 加入作业并交回窗口标识后才允许暂停。
   $startButton.Enabled=$true
   $script:embedAttempts++
   $handle=[IntPtr][long]([IO.File]::ReadAllText($hwndPath))
   # 必须在 reparent 前验证可见且 client rect 非零，消息专用 HWND 不进入嵌入。
   if([JobsEmbeddedConsole]::HasDrawableClient($handle)){
    $script:consoleHandle=$handle;$script:consoleStyle=[JobsEmbeddedConsole]::GetStyle($handle,-16)
    $script:consoleParent=[JobsEmbeddedConsole]::GetParent($handle)
    [void][JobsEmbeddedConsole]::SetStyle($handle,-16,[JobsEmbeddedConsole]::ChildStyle($script:consoleStyle))
    [void][JobsEmbeddedConsole]::SetParent($handle,$console.Handle)
    if([JobsEmbeddedConsole]::GetParent($handle)-eq$console.Handle){
     if (-not $split.Panel2Collapsed) { & $sizeConsole $handle }
     [void][JobsEmbeddedConsole]::ShowWindow($handle,5)
     if($split.Panel2Collapsed -or [JobsEmbeddedConsole]::HasDrawableClient($handle)){$script:embedded=$true;$fallback.Visible=$false;$status.Text=Get-JobsSetupText terminal $script:language}
    }
    if(-not $script:embedded){[void][JobsEmbeddedConsole]::SetParent($handle,$script:consoleParent);[void][JobsEmbeddedConsole]::SetStyle($handle,-16,$script:consoleStyle);[void][JobsEmbeddedConsole]::ShowWindow($handle,5);$status.Text=Get-JobsSetupText external $script:language}
   }else{# HWND 不可见或无客户区，系统未允许嵌入时保留独立 CMD。
    $fallback.Visible=$true;$status.Text=Get-JobsSetupText external $script:language}
  }
  if(-not $script:done -and -not $script:embedded -and $script:embedAttempts -ge 30){$status.Text=Get-JobsSetupText external $script:language}
  $rendered=$script:processed
  $events=Join-Path $session 'events.jsonl'
  if(Test-Path -LiteralPath $events){
   $lines=[IO.File]::ReadAllLines($events)
   while($script:processed-lt$lines.Count){
    $event=$lines[$script:processed]|ConvertFrom-Json
    $script:processed++
    $signal=if ($event.PSObject.Properties['userInput'] -and $event.userInput) { [string]$event.state } else { '' }
    $stamp=Get-JobsSetupClockTime $clock ([DateTimeOffset]$event.time) $signal
    & $receiveProgress $event $stamp
   }
  }
  if ($rendered -ne $script:processed) {
    & $updateInputPrompt
    & $fitMilestones
  }
  if ($script:worker -and $script:worker.HasExited -and -not $script:done) {
    $script:runEnd=Get-JobsSetupClockTime $clock ([DateTimeOffset]::Now)
    $status.Text='本次控制台已退出；请检查完整日志确认最后成功阶段。'
    $overall=if ($script:worker.ExitCode -in @(130,1223,-1073741510)) { 'cancelled' } else { 'failed' }
    $script:resultKey=Get-JobsSetupResultKey $targetChecks $targetStates $overall
    $script:done=$true
  }
  if ($script:done -and -not $script:finalized) {
    # 结束事件可能已排队，暂停不能冻结任务结束后的回车提示。
    if ($script:paused) {
        [JobsSetupTask]::SetPaused($script:setupJob,$false)
        $script:paused=$false
    }
    & $stopActivity $script:runEnd
    & $updatePower
    $script:finalized=$true
  }
  if(-not$script:embedded){
   $chunk=Read-JobsSetupLogTail -State $script:rawTail
   if($chunk.Changed){
    $selectedStart=$fallback.SelectionStart
    $selectedLength=$fallback.SelectionLength
    $trim=0
    if($chunk.Reset){$fallback.Clear();$selectedLength=0}
    if ($chunk.Text.Length) {
        $end=$fallback.TextLength
        $fallback.Select($end,0)
        $fallback.SelectionFont=$fallback.Font
        $fallback.SelectionColor=$fallback.ForeColor
        $fallback.AppendText($chunk.Text)
        & $styleAppendedLog $end
    }
    if($fallback.TextLength-gt$script:rawTail.MaxDisplayChars){
     $trim=$fallback.TextLength-$script:rawTail.MaxDisplayChars
     $visible=$fallback.Text
     if($trim-gt0-and$trim-lt$visible.Length-and[char]::IsLowSurrogate($visible[$trim])-and[char]::IsHighSurrogate($visible[$trim-1])){$trim++}
     $fallback.Select(0,$trim);$fallback.SelectedText=''
    }
    if ($selectedLength -and $selectedStart -ge $trim) {
        $fallback.Select(($selectedStart-$trim),$selectedLength)
    } else {
        $fallback.Select($fallback.TextLength,0)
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
    $colors.running = if ($dark) { [Drawing.Color]::LightGreen } else { [Drawing.Color]::FromArgb(19,111,59) }
    $colors.done = if ($dark) { [Drawing.Color]::SkyBlue } else { [Drawing.Color]::FromArgb(19,86,170) }
    $colors.failed = if ($dark) { [Drawing.Color]::Salmon } else { [Drawing.Color]::Firebrick }
    $colors.pending = $colors.skipped = if ($dark) { [Drawing.Color]::Silver } else { [Drawing.Color]::DimGray }
    $colors.waiting = $colors.attention = if ($dark) { [Drawing.Color]::Gold } else { [Drawing.Color]::SaddleBrown }
    if ($script:highContrast) {
        foreach ($key in @($colors.Keys)) { $colors[$key]=[Drawing.SystemColors]::WindowText }
    }
    $projectLabel.ForeColor=if ($script:highContrast) { [Drawing.SystemColors]::HotTrack } else { $colors.done }
    $lang=$script:language
    $inputPrompt.Text=$inputPrompt.AccessibleName=Get-JobsSetupText terminalWait $lang
    $inputPrompt.ForeColor=if ($script:highContrast) { $ink } else { [Drawing.Color]::Gold }
    $inputPrompt.BackColor=if ($script:highContrast) { $paper } else { [Drawing.Color]::FromArgb(58,45,14) }
    $title.Text=Get-JobsSetupText title $lang
    $form.Text=$title.Text
    & $placeControls
    & $layoutSelector
    & $updateSelector
    & $updateProject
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
    & $updateTerminalButton
    $now=if ($script:runEnd) { $script:runEnd } else { Get-JobsSetupClockTime $clock ([DateTimeOffset]::Now) }
    foreach ($view in $progressRows.Values) {
        . $useProgressRow $view
        for ($i=0;$i -lt $heads.Count;$i++) {
            $heads[$i].Text=if ($view.Id -eq 'Common') { $groups[0][0] }
                elseif ($view.Id -eq 'Windows' -and $i -eq 0) { 'Windows · CMake' }
                elseif ($view.Id -eq 'Windows' -and $i -lt 3) { $groups[$i][0] }
                else { Get-JobsSetupText ('group'+$i) $lang }
            $toolTips.SetToolTip($heads[$i],$heads[$i].Text)
        }
        foreach ($key in $labels.Keys) {
            $helpButtons[$key].AccessibleName=(Get-JobsSetupText help $lang)+' · '+(Get-JobsSetupText $key $lang)
            $toolTips.SetToolTip($helpButtons[$key],$helpButtons[$key].AccessibleName)
            $state=if ($states.ContainsKey($key)) { $states[$key] } else { 'pending' }
            $labels[$key].Text=Get-JobsSetupChildCaption $key $state $lang $nodeVersions[$key]
        }
        & $refreshGroupHeads
        & $updateRowSummary $view $now
    }
    foreach ($check in $targetChecks.Values) {
        if (-not $check.Enabled -and -not $script:runStarted) { $toolTips.SetToolTip($check,(Get-JobsSetupText unavailable $lang)) }
    }
    if (-not $script:runStarted) {
        $status.Text=Get-JobsSetupText choose $lang
        $fallback.Text=Get-JobsSetupText terminal $lang
    }
    & $fitMilestones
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
 if ($script:runStarted -and -not $script:done -and -not $script:paused) {
    $elapsed=Format-JobsSetupButtonDuration $script:runStart $now
    if ($elapsed -cne $script:buttonTime) {
        $script:buttonTime=$elapsed
        $startButton.Invalidate()
    }
 }
 $script:motionAllowed=[JobsEmbeddedConsole]::ClientAnimationsEnabled()
 # 等待输入只冻结耗时和阶段波纹，任务仍然活跃。
 $animate=($script:motionAllowed -and $script:runStarted -and -not $script:paused -and -not $script:done -and -not $script:highContrast)
 if ($animate -and -not $rippleTimer.Enabled) {
    $rippleClock.Restart()
    $rippleTimer.Start()
 } elseif (-not $animate -and $rippleTimer.Enabled) {
    $rippleTimer.Stop()
    $rippleClock.Reset()
    $powerHost.Invalidate()
    foreach ($station in $progressRows[$script:activeTarget].Stations) { $station.Invalidate() }
 }
 foreach ($view in $progressRows.Values) {
    if (-not $view.Table.Visible) { continue }
    . $useProgressRow $view
    & $updateRowSummary $view $now
    for ($g=0; $g -lt $groups.Count; $g++) {
       $caption=$stationCaptions[$g]
       $captionState=if ($script:paused -and $stationStates[$g] -ceq 'running') { 'paused' } else { $stationStates[$g] }
       if ($captionState -in @('running','done')) {
           $caption.Text=Get-JobsSetupStationCaption $groups[$g] $captionState $startedAt $finishedAt $now $lang
           $caption.Tag.Text=''
       } else {
           $caption.Text=Get-JobsSetupText $captionState $lang
           $caption.Tag.Text=Get-JobsSetupStationCaption $groups[$g] $captionState $startedAt $finishedAt $now $lang -ClockOnly
       }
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
       $caption=Get-JobsSetupChildCaption $key $state $lang $nodeVersions[$key]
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
 }
 foreach ($check in $targetChecks.Values) {
    $key='targets.'+$check.Tag.ToLowerInvariant()
    if (-not $targetStates.ContainsKey($key)) { continue }
    $state=$targetStates[$key]
    if ($state -ceq 'succeeded') { $state='done' }
    if ($state -ceq 'running' -and $script:paused) { $state='paused' }
    elseif ($state -ceq 'running' -and $null -ne $clock.PausedAt) { $state='waiting' }
    $end=if ($targetEnds.ContainsKey($key)) { $targetEnds[$key] } else { $now }
    $name=Get-JobsSetupPlatformLabel $check.Tag
    if ($script:done -and $state -in @('running','waiting')) { $state='attention' }
    $duration=if ($targetStarts.ContainsKey($key)) { Format-JobsSetupDuration $targetStarts[$key] $end } else { '' }
    $symbol=@{done='✓';failed='✕';running='◉';paused='Ⅱ';waiting='…';attention='!';skipped='−'}[$state]
    $check.Text=$symbol+' '+$name+'  '+$duration
    $check.AccessibleDescription=if ($script:done) { Get-JobsSetupText clockStopped $lang } else { Get-JobsSetupText $state $lang }
    $toolTips.SetToolTip($check,($name+' · '+(Get-JobsSetupText $state $lang)+' '+$duration))
 }

})
$form.Add_Shown({
 & $applyStyle
 & $placeControls
 & $resizeTop
 & $showSelectedRows
 $clockTimer.Start()
})
$setPaused={
 param([bool]$paused)
 if ($script:done -or $script:paused -eq $paused) { return $true }
 if (-not $Preview) {
    if (-not $script:worker -or $script:worker.HasExited) { return $false }
    try { [JobsSetupTask]::SetPaused($script:setupJob,$paused) }
    catch {
        [void][Windows.Forms.MessageBox]::Show($form,$_.Exception.GetBaseException().Message,$powerLabel.Text)
        return $false
    }
 }
 $script:paused=$paused
 $signal=if ($paused) { 'pause' } else { 'resume' }
 [void](Get-JobsSetupClockTime $clock ([DateTimeOffset]::Now) $signal)
 & $updatePower
 return $true
}
# 任务运行中先结束本轮作业，外层只清理本轮控制台，不按进程名匹配。
$stopWorker={
 if ($Preview -or -not $script:worker) { return $true }
 if (-not $script:done -and $script:setupJob) {
    try {
        [JobsSetupTask]::Stop($script:setupJob)
        $script:paused=$false
    }
    catch {
        [void][Windows.Forms.MessageBox]::Show($form,$_.Exception.GetBaseException().Message,$title.Text)
        return $false
    }
 }
 if ($script:worker.HasExited) { return $true }
 & (Join-Path ([Environment]::GetFolderPath('System')) 'taskkill.exe') /PID $script:worker.Id /T /F | Out-Null
 if ($LASTEXITCODE -eq 0 -or $script:worker.HasExited) { return $true }
 [void][Windows.Forms.MessageBox]::Show('停止本次子进程树失败，仪表盘保留。请在原始终端检查 UAC / 安装器状态后重试。','停止失败')
 return $false
}
$startButton.Add_Click({
 if ($script:done) { return }
 if ($script:runStarted) {
    [void](& $setPaused (-not $script:paused))
    return
 }
 $chosen=@($targetChecks.Values | Where-Object Checked | ForEach-Object { $_.Tag })
 $script:runStart=Get-JobsSetupClockTime $clock ([DateTimeOffset]::Now)
 $script:runStarted=$true
 & $showSelectedRows
 & $updatePower
 $status.Text=Get-JobsSetupText terminal $script:language
 [void]$logButton.Focus()
 if ($Preview) {
    $now=[DateTimeOffset]::Now
    $id=if ($chosen.Count -eq 1 -and $chosen[0] -eq 'Ohos') { 'ohos' } else { 'common' }
    & $receiveProgress ([pscustomobject]@{node=('targets.'+$id);state='running';detail=''}) $now
    & $receiveProgress ([pscustomobject]@{node='sdk.flutter';state='running';detail=''}) $now
    & $fitMilestones
    return
 }
 try{
  $startButton.Enabled=$false
  $jobName='Local\JobsFlutterSetup-'+[guid]::NewGuid().ToString('N')
  $script:setupJob=[JobsSetupTask]::Create($jobName)
  $start=New-Object Diagnostics.ProcessStartInfo
  $start.EnvironmentVariables['JOBS_SETUP_JOB']=$jobName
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
$chooseCloseAction={
 $dialog=New-Object Windows.Forms.Form
 try {
    $dialog.Text=$title.Text
    $dialog.StartPosition='CenterParent'
    $dialog.FormBorderStyle='FixedDialog'
    $dialog.ShowInTaskbar=$false
    $dialog.MaximizeBox=$dialog.MinimizeBox=$false
    $dialog.Font=$form.Font
    $dialog.BackColor=$form.BackColor
    $dialog.KeyPreview=$true
    $dialog.Add_KeyDown({
        param($window,$key)
        if ($key.KeyCode -eq 'Escape') { $window.DialogResult='Cancel' }
    })
    $width=300
    $height=[Math]::Max(46,$dialog.Font.Height+22)
    foreach ($key in @('background','stopAndClose')) {
        $action=New-Object Windows.Forms.Button
        $action.Text=$action.AccessibleName=Get-JobsSetupText $key $script:language
        $action.UseMnemonic=$false
        $action.FlatStyle='Flat'
        $action.FlatAppearance.BorderSize=0
        $action.Cursor=[Windows.Forms.Cursors]::Hand
        $action.ForeColor=[Drawing.Color]::White
        $action.TextAlign='MiddleLeft'
        $action.Padding=New-Object Windows.Forms.Padding(48,0,12,0)
        $action.Height=$height
        $width=[Math]::Max($width,[Windows.Forms.TextRenderer]::MeasureText($action.Text,$dialog.Font).Width+80)
        if ($key -eq 'background') {
            $action.DialogResult='OK'
            $action.BackColor=[Drawing.Color]::FromArgb(18,92,192)
            $dialog.AcceptButton=$action
        } else {
            $action.DialogResult='Abort'
            $action.BackColor=[Drawing.Color]::FromArgb(185,38,48)
        }
        $action.Add_Paint({
            param($button,$paint)
            $paint.Graphics.SmoothingMode='AntiAlias'
            $y=[int]($button.Height/2)
            $pen=[Drawing.Pen]::new([Drawing.Color]::White,[single]2)
            try {
                if ($button.DialogResult -eq 'OK') {
                    $paint.Graphics.DrawLine($pen,25,$y-9,25,$y+3)
                    $paint.Graphics.DrawLine($pen,20,$y-2,25,$y+3)
                    $paint.Graphics.DrawLine($pen,25,$y+3,30,$y-2)
                    $paint.Graphics.DrawLine($pen,17,$y+8,33,$y+8)
                } else {
                    $paint.Graphics.DrawLine($pen,19,$y-6,31,$y+6)
                    $paint.Graphics.DrawLine($pen,31,$y-6,19,$y+6)
                }
            } finally { $pen.Dispose() }
        })
        $dialog.Controls.Add($action)
    }
    $dialog.ClientSize=[Drawing.Size]::new($width+32,2*$height+44)
    for ($i=0;$i -lt 2;$i++) { $dialog.Controls[$i].SetBounds(16,16+$i*($height+12),$width,$height) }
    switch ($dialog.ShowDialog($form)) {
        'OK' { return 'background' }
        'Abort' { return 'stop' }
        default { return 'cancel' }
    }
 } finally { $dialog.Dispose() }
}
$form.Add_FormClosing({
 param($sender,$event)
 if ($script:runStarted -and -not $script:done -and ($Preview -or ($script:worker -and -not $script:worker.HasExited))) {
    $event.Cancel=$true
    $choice=& $chooseCloseAction
    if ($choice -eq 'background') {
        if ($script:paused -and -not (& $setPaused $false)) { return }
        $sender.WindowState='Minimized'
        return
    }
    if ($choice -ne 'stop') { return }
 }
 if (-not (& $stopWorker)) { $event.Cancel=$true; return }
 $event.Cancel=$false
 $timer.Stop();$rippleTimer.Stop();$clockTimer.Stop()
})
try {
 [void]$form.ShowDialog()
} finally {
 if ($script:setupJob) {
    # 异常退窗时尝试解除暂停，让任务仍可完成。
    try {
        if ($script:paused) { [JobsSetupTask]::SetPaused($script:setupJob,$false) }
    } finally { $script:setupJob.Dispose() }
 }
 $timer.Dispose();$rippleTimer.Dispose();$clockTimer.Dispose()
 $toolTips.Dispose();$helpPopup.Dispose();$form.Dispose();$linkFont.Dispose();$rowTitleFont.Dispose()
}

# END JOBS_TERMINAL_STYLE_ORIGINAL_BODY
} finally {
    Stop-JobsTerminalStyle $__jobsTerminalStyleState
}
