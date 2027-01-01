# FlutterProjectToolchains.Tests.ps1 | 平台工具链缺失、修复、复检与取消的隔离回归。
# Created by Jobs on 2026年11月4日，星期三.

# JOBS_SOURCE_LAYOUT_ROOT_V1：只解析本文件逻辑目录，发布 flat 副本保持原资源基准。
$script:JobsLayoutFlutterProjectToolchainsTestsRoot = $(if ([IO.Path]::GetFileName($PSScriptRoot) -ceq 'FlutterProjectToolchains.Tests.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot })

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
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent ${script:JobsLayoutFlutterProjectToolchainsTestsRoot}
$tempBase = if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {[IO.Path]::GetTempPath()} else {'/private/tmp'}
$temp = Join-Path $tempBase ('JobsToolchainTest-'+[guid]::NewGuid().ToString('N'))
$count = 0
function Assert($Value,[string]$Message) { $script:count++; if (-not $Value) { throw $Message } }
function Assert-Throws([scriptblock]$Body,[string]$Message) { $threw=$false;try{& $Body|Out-Null}catch{$threw=$true};Assert $threw $Message }
function Fixture-File([string]$Path) { [void][IO.Directory]::CreateDirectory((Split-Path -Parent $Path));[IO.File]::WriteAllText($Path,'fixture') }
[void][IO.Directory]::CreateDirectory($temp)
$module = Import-Module (Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/ProjectSetup.psm1') -PassThru -DisableNameChecking
& $module { function script:Invoke-JobsWindowsGitHealth { } }
$saved = & $module { Get-JobsSetupEnvironmentSnapshot @('PATH','JAVA_HOME','GRADLE_OPTS','DEVECO_STUDIO_HOME','TOOL_HOME','DEVECO_SDK_HOME','LOCALAPPDATA','ProgramFiles(x86)') }
try {
    $project = Join-Path $temp '项目 空格'
    Fixture-File (Join-Path $project 'lib/main.dart')
    [IO.File]::WriteAllText((Join-Path $project 'pubspec.yaml'),"name: fixture`ndependencies:`n  flutter:`n    sdk: flutter`n")
    $flutter = [pscustomobject]@{Mode='system';Flutter='fixture-flutter'}
    & $module {param($p,$f)Save-JobsSetupProfile $p $f $null} $project $flutter
    $profile = & $module {param($p)Get-JobsSetupProfile $p} $project
    Assert ($profile.JavaMode -ceq 'none' -and $profile.JavaHome -ceq '') '无 Java 的平台配置可正常保存和重读'
    $java = [pscustomobject]@{Mode='system';Home='old-android-java'}
    & $module {param($p,$f,$j)Save-JobsSetupProfile $p $f $j;Save-JobsSetupProfile $p $f $null} $project $flutter $java
    $profile = & $module {param($p)Get-JobsSetupProfile $p} $project
    Assert ($profile.JavaHome -ceq 'old-android-java') 'Web 保存不会抹掉已选 Android JDK'

    $webSteps=& $module {
        param($p)
        $flutter=[pscustomobject]@{Mode='system';FrameworkVersion='3.50.3';Flutter='fixture'}
        function Invoke-JobsDependencyPrecache { param($p,$sdk,$platform) 'precache-'+$platform }
        function Select-JobsSetupChoice { throw 'Web 配置不能选择浏览器或安装器' }
        function Set-JobsSetupProgress {}
        $runner=Import-Module (Join-Path $script:JobsLayoutProjectSetupRunRoot 'Actions/run/Scripts/Action.psm1') -PassThru -DisableNameChecking
        try {
            & $runner {
                function script:Assert-JobsRunnerProjectPackages { param($p,$Flutter) 'packages-'+$Flutter }
                function script:Invoke-JobsRunnerReadOnlyTool { throw 'Web 配置不调用浏览器诊断' }
                function script:Assert-JobsRunnerDoctorSection { throw 'Web 配置不以 Chrome 为门禁' }
            }
            function Import-Module { param($Path,[switch]$PassThru,[switch]$DisableNameChecking) $runner }
            Initialize-JobsSetupPlatform $p $flutter $null 'fzf' 'Web'
            Invoke-JobsSetupScopedDoctor $p $flutter 'Web'
        } finally { Remove-Module $runner }
    } $project
    Assert (($webSteps -join ',') -ceq 'precache-Web,packages-fixture') 'Web 配置检查实际走资源准备和工程依赖校验，不检测浏览器'

    # 只替换 Flutter / VS 进程，实测空目录模板隔离、同卷移入和第二次配置的保护边界。
    $desktop=Join-Path $temp 'Windows 桌面'
    Fixture-File (Join-Path $desktop 'lib/main.dart')
    [IO.File]::WriteAllText((Join-Path $desktop 'pubspec.yaml'),"name: 'fixture' # Windows")
    $trace=New-Object 'System.Collections.Generic.List[string]'
    $desktopSetup={
        param($p,$calls,$mode)
        $flutter=[pscustomobject]@{Mode='system';FrameworkVersion='3.50.3';Flutter='fixture'}
        function Select-JobsSetupChoice {
            param($Fzf,$Title,$Choices,[switch]$RequireConfirmation)
            if (-not $RequireConfirmation -or $Choices -cnotcontains 'WindowsOS') { throw '未确认 WindowsOS 选项' }
            return 'WindowsOS'
        }
        function Invoke-JobsSetupProcess {
            param($File,$Arguments,$Directory,$TimeoutSeconds)
            $calls.Add(($Arguments -join ' '))
            if ($Arguments[0] -ceq 'create') {
                if ($Directory -eq $p) { throw '禁止在原工程创建模板' }
                foreach ($rel in @('windows/CMakeLists.txt','windows/runner/main.cpp','windows/runner/CMakeLists.txt','windows/flutter/CMakeLists.txt','pubspec.yaml','lib/main.dart','android/other.txt')) {
                    if ($mode -eq 'partial' -and $rel -eq 'windows/runner/main.cpp') { continue }
                    $item=Join-Path $Directory $rel
                    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $item))
                    [IO.File]::WriteAllText($item,'generated')
                }
                if ($mode -eq 'conflict') { [void][IO.Directory]::CreateDirectory((Join-Path $p 'windows')) }
            }
            [pscustomobject]@{ExitCode=0;StdOut='--[no-]windows';StdErr=''}
        }
        function Get-JobsSetupWindowsDesktopTools { $calls.Add('tools');[pscustomobject]@{Ready=$true;VersionText='VS fixture'} }
        function Set-JobsSetupProgress {}
        function Write-JobsSetupMessage {}
        $selected=Select-JobsSetupPlatform $p 'fixture'
        Initialize-JobsSetupPlatform $p $flutter $null 'fixture' $selected
        Invoke-JobsSetupDependencies $p $flutter '' ''
    }
    $meta=Join-Path $desktop '.metadata'
    [IO.File]::WriteAllText($meta,'project_type: plugin')
    Assert-Throws { & $module $desktopSetup $desktop $trace } '非应用项目不创建 WindowsOS 桌面模板'
    Assert ($trace.Count -eq 0) '非应用项目不调用 Flutter create 或 VS'
    [IO.File]::WriteAllText($meta,'project_type: app')
    Assert-Throws { & $module $desktopSetup $desktop $trace 'partial' } 'Windows 模板不完整时停止'
    Assert (-not (Test-Path -LiteralPath (Join-Path $desktop 'windows'))) 'Windows 模板检查失败不留下目标目录'
    $trace.Clear()
    & $module $desktopSetup $desktop $trace
    Assert (($trace -join ',') -ceq 'create --platforms=windows --no-pub --project-name fixture .,tools,precache --help,precache --windows,pub get') 'WindowsOS 仅配置指定平台、工具链、引擎与 Pub，不构建或启动'
    Assert ([IO.File]::ReadAllText((Join-Path $desktop 'pubspec.yaml')) -ceq "name: 'fixture' # Windows" -and [IO.File]::ReadAllText((Join-Path $desktop 'lib/main.dart')) -ceq 'fixture' -and -not [IO.Directory]::Exists((Join-Path $desktop 'android'))) '只移入 windows/，原应用源码与清单保持不变'
    $cmake=Join-Path $desktop 'windows/CMakeLists.txt'
    [IO.File]::WriteAllText($cmake,'original')
    $trace.Clear()
    & $module $desktopSetup $desktop $trace
    Assert (($trace -join ',') -ceq 'tools,precache --help,precache --windows,pub get' -and [IO.File]::ReadAllText($cmake) -ceq 'original') '复用已有 Windows 工程且不覆盖自定义 CMake'
    [IO.Directory]::Move((Join-Path $desktop 'windows'),(Join-Path $desktop 'backup'))
    Assert-Throws { & $module $desktopSetup $desktop $trace 'conflict' } '保留并发创建的 windows/ 目录'
    $trace.Clear()
    Assert-Throws { & $module $desktopSetup $desktop $trace } '已有残缺的 windows/ 目录不覆盖'
    Assert ($trace.Count -eq 0 -and -not [IO.File]::Exists($cmake) -and [IO.Directory]::GetDirectories($desktop,'.jobs-windows-stage-*').Count -eq 0) '冲突与失败路径不遗留临时目录或写入已有工程'

    # 外部运行边界全用替身，Web / Windows / Ohos 不进入无关 Java 选择器。
    & $module {
        param($base)
        $script:fixture=$base;$script:events=New-Object 'System.Collections.Generic.List[string]'
        function script:Test-JobsSetupInteractive {$true}
        function script:Read-Host {param($Prompt) ''}
        function script:Get-JobsInstallRoot {$script:fixture}
        function script:Get-JobsSetupFzf {param($p) 'fixture-fzf'}
        function script:Select-JobsSetupPlatform {param($p,$f)$script:platform}
        function script:Select-JobsSetupFlutter {param($p,$f,$t)if($t -ceq 'Ohos'){throw 'unexpected native Flutter selection'};[pscustomobject]@{Mode='system';Flutter='fixture';Root='fixture'}}
        function script:Initialize-JobsSetupHarmonyEnvironment {param($p,$f,$z)if($null -ne $f){throw 'unexpected native binding'};$script:events.Add('harmony');[pscustomobject]@{Mode='system';Flutter='fixture-hap';Root='fixture'}}
        function script:Select-JobsSetupJava {throw 'unexpected Java installation'}
        function script:Initialize-JobsSetupPlatform {param($p,$f,$j,$z,$t)if($null-ne$j){throw 'irrelevant Java passed'};$script:events.Add('platform')}
        function script:Invoke-JobsSetupDependencies {param($p,$f,$g)$script:events.Add('pub')}
        function script:Invoke-JobsSetupTargetDependencies {param($p,$f,$j,$z,$t,$g)$script:events.Add('target')}
        function script:Get-JobsSetupReadiness {param($p,$f,$t)if($t -cne $script:platform){throw 'unscoped readiness'};$script:events.Add('check');[pscustomobject]@{Ready=$true}}
        function script:Invoke-JobsSetupRunVerification {throw '配置完成后不能进入运行流程'}
    } $temp
    foreach ($platform in @('Web','Windows','Ohos')) {
        & $module {param($p)$script:platform=$p;$script:events.Clear()} $platform
        & $module {param($p)Invoke-JobsProjectSetupAction $p 'project-setup'} $project
        $expected = if ($platform -ceq 'Ohos') { 'harmony,platform,pub,target,check' } else { 'platform,pub,target,check' }
        Assert ((& $module {$script:events -join ','}) -ceq $expected) ($platform+' 使用选中平台的 SDK，检查后结束')
    }
    $originalTargets = $env:JOBS_SETUP_TARGETS
    try {
        $env:JOBS_SETUP_TARGETS = 'Ohos,Web'
        [void][IO.Directory]::CreateDirectory((Join-Path $project 'web'))
        & $module {
            $script:events.Clear()
            $script:platform = 'Web'
            function script:Initialize-JobsSetupHarmonyEnvironment {
                [pscustomobject]@{SdkOnlyNotice='鸿蒙 SDK 已就绪，工程待适配。'}
            }
            function script:Set-JobsSetupProgress {
                param($Node,$State,$Detail,$Version)
                if ($Node.StartsWith('targets.')) { $script:events.Add("$Node $State") }
            }
        }
        $notices = @{}
        & $module {param($p,$n)Invoke-JobsProjectSetupAction $p 'project-setup' -Notices $n} $project $notices
        Assert ($notices.Ohos -ceq '鸿蒙 SDK 已就绪，工程待适配。') '独立 SDK 结果以非致命提示交给控制台'
        Assert ((& $module {$script:events -join ','}) -ceq 'targets.ohos running,targets.ohos attention,targets.web running,platform,pub,target,check,targets.web succeeded') '鸿蒙仅就绪 SDK 时不执行工程依赖或构建，下一平台继续'
    } finally { $env:JOBS_SETUP_TARGETS = $originalTargets }
    Remove-Module $module
    $module=Import-Module (Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/ProjectSetup.psm1') -PassThru -DisableNameChecking
    & $module {
        param($base)
        $script:fixture=$base;$script:managerVersion='4.5.0';$script:failEngine=$false;$script:failRepair=$false;$script:installs=0;$script:choices=0
        function script:Get-JobsInstallRoot {$script:fixture}
        function script:Find-JobsExecutable {param($Name,$Candidates)Join-Path $script:fixture ('fixture-'+$Name)}
        function script:Invoke-JobsSetupProcess {
            param($File,$Arguments,$Directory,$TimeoutSeconds)
            if($Arguments[0]-ceq'-e'){if($script:failEngine){throw 'Node engine mismatch'};$out='JOBS_NODE_ENGINE_OK'}
            elseif($File-match'node.exe$'){$out='v22.1.0'}else{$out=$script:managerVersion}
            [pscustomobject]@{ExitCode=0;StdOut=$out;StdErr=''}
        }
        function script:Get-JobsSetupFzf {param($p)'fixture-fzf'}
        function script:Select-JobsSetupChoice {param($Fzf,$Title,$Choices)$script:choices++;if($script:cancel){throw 'fixture cancel'};$Choices[1]}
        function script:Install-JobsSetupWebManager {param($p,$m,$v)$script:installs++;if(-not$script:failRepair){$script:managerVersion=$v}}
        function script:Install-JobsSetupWebNode {throw 'unexpected Node installation'}
        $script:cancel=$false
    } $temp
    $manifest='{"packageManager":"yarn@4.5.0","engines":{"node":">=20 <23"}}'|ConvertFrom-Json
    $tools=& $module {param($p,$m)Initialize-JobsSetupWebTools $p $m 'yarn'} $project $manifest
    Assert ($tools.Version -ceq '4.5.0' -and (& $module {$script:choices}) -eq 0) '健康 Node 与锁定管理器直接复用，不安装'
    & $module {$script:managerVersion='1.22.22'}
    $tools=& $module {param($p,$m)Initialize-JobsSetupWebTools $p $m 'yarn'} $project $manifest
    Assert ($tools.Version -ceq '4.5.0' -and (& $module {$script:installs}) -eq 1) '管理器版本不符经选择安装精确版本并复检'
    & $module {$script:managerVersion='1.22.22';$script:failRepair=$true}
    Assert-Throws {& $module {param($p,$m)Initialize-JobsSetupWebTools $p $m 'yarn'} $project $manifest} '安装后版本仍不匹配时停止'
    & $module {$script:failRepair=$false;$script:cancel=$true;$script:installs=0}
    Assert-Throws {& $module {param($p,$m)Initialize-JobsSetupWebTools $p $m 'yarn'} $project $manifest} '工具修复选择取消传播'
    Assert ((& $module {$script:installs}) -eq 0) '取消不执行管理器安装'
    & $module {$script:cancel=$false;$script:managerVersion='4.5.0';$script:failEngine=$true}
    Assert-Throws {& $module {param($p,$m)Initialize-JobsSetupWebTools $p $m 'yarn'} $project $manifest} 'Node engines 不满足时不能靠安装管理器冒充健康'
    [IO.File]::WriteAllText((Join-Path $project '.node-version'),'22.1.0')
    $constraints=@(& $module {param($p,$m)Get-JobsSetupNodeConstraints $p $m} $project $manifest)
    Assert ($constraints.Count -eq 2 -and $constraints -ccontains '22.1.0') '读取 engines 和版本文件共同约束'
    [IO.File]::WriteAllText((Join-Path $project '.node-version'),'lts/*')
    Assert-Throws {& $module {param($p,$m)Get-JobsSetupNodeConstraints $p $m} $project $manifest} '不能确认的 Node 别名停止，不盲装 latest'
    [IO.File]::Delete((Join-Path $project '.node-version'))
    $nodeArch=if($env:PROCESSOR_ARCHITECTURE-ceq'ARM64'-or$env:PROCESSOR_ARCHITEW6432-ceq'ARM64'){'arm64'}else{'x64'}
    $cachedNode=Join-Path $temp ('toolchains/node-22.1.0-'+$nodeArch+'/sdk/node-v22.1.0-win-'+$nodeArch+'/node.exe')
    Fixture-File $cachedNode
    Fixture-File (Join-Path (Split-Path -Parent $cachedNode) 'npm.cmd')
    & $module {
        $script:failEngine=$false
        function script:Find-JobsExecutable {param($Name,$Candidates)if($Name-cne'node.exe'){Join-Path $script:fixture ('fixture-'+$Name)}}
    }
    $cached=& $module {param($p)Get-JobsSetupWebNode $p @('>=20 <23')} $project
    Assert ($cached.Node -ceq $cachedNode) '新进程 PATH 无 Node 时发现并复用上轮匹配架构的工具缓存'
    [IO.Directory]::Delete((Join-Path $temp ('toolchains/node-22.1.0-'+$nodeArch)),$true)


    Remove-Module $module
    $module=Import-Module (Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/ProjectSetup.psm1') -PassThru -DisableNameChecking
    & $module {
        param($base)
        $script:fixture=$base;$script:calls=New-Object 'System.Collections.Generic.List[string]';$script:installedVersion=''
        function script:Get-JobsInstallRoot {$script:fixture}
        function script:Find-JobsExecutable {param($Name,$Candidates)Join-Path $script:fixture ('fixture-'+$Name)}
        function script:Invoke-JobsSetupProcess {
            param($File,$Arguments,$Directory,$TimeoutSeconds)
            $script:calls.Add($File+'|'+($Arguments -join '|'))
            if($Arguments[0]-ceq'install'){
                $prefix=$Arguments[[array]::IndexOf($Arguments,'--prefix')+1];[IO.File]::WriteAllText((Join-Path $prefix 'yarn.cmd'),'fixture')
                $script:installedVersion=($Arguments[-1]-split'@')[-1]
            }
            $out=if($Arguments[0]-ceq'config'){'https://registry.npmjs.org/'}elseif($script:installedVersion){$script:installedVersion}else{'10.8.0'}
            [pscustomobject]@{ExitCode=0;StdOut=$out;StdErr=''}
        }
    } $temp
    & $module {param($p)Install-JobsSetupWebManager $p 'yarn' '4.5.0'} $project
    $calls=& $module {$script:calls -join ';'}
    Assert ($calls -match '@yarnpkg/cli-dist@4.5.0' -and $calls -match '--global\|--prefix\|') '现代 Yarn 用 cli-dist 精确包，安装仅指向独立用户 prefix'
    Assert ($calls -notmatch '@latest') '安装命令没有 latest 标签'
    & $module {
        function script:Invoke-JobsSetupProcess {param($File,$Arguments,$Directory,$TimeoutSeconds)$out=if($File.EndsWith('node.exe')){'v22.1.0'}else{'4.5.0'};[pscustomobject]@{ExitCode=0;StdOut=$out;StdErr=''}}
    }
    $tools=& $module {param($p)Get-JobsSetupWebTools $p 'yarn' '4.5.0' @()} $project
    Assert ($tools.Tool -ceq (Join-Path $temp 'toolchains/js-yarn-4.5.0/yarn.cmd')) '精确 packageManager 自动发现独立用户 prefix，后续进程不强制重装'


    Remove-Module $module
    $module=Import-Module (Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/ProjectSetup.psm1') -PassThru -DisableNameChecking
    & $module {
        param($base)
        $script:fixture=$base;$script:downloadCalls=0;$script:expands=0;$script:badHash=$false;$script:nodeAnswer='22.1.0';$script:nodeVersion='v22.1.0';$script:failNodeConstraint=$false
        function script:Get-JobsInstallRoot {$script:fixture}
        function script:Read-JobsSetupInput {param($p,$n)$script:nodeAnswer}
        function script:Get-JobsSetupWebNode {param($p,$c)if($script:failNodeConstraint){throw 'fixture Node engines mismatch'};[pscustomobject]@{Node='fixture-node';Version='22.1.0'}}
        function script:Invoke-JobsSetupProcess {param($File,$Arguments,$Directory,$TimeoutSeconds)$out=if($File.EndsWith('node.exe')){$script:nodeVersion}else{'10.8.0'};[pscustomobject]@{ExitCode=0;StdOut=$out;StdErr=''}}
        function script:Receive-JobsSetupFile {
            param($Urls,$Destination,$TimeoutSeconds)
            $script:downloadCalls++
            if($Destination.EndsWith('SHASUMS256.txt')){
                $bytes=[Text.Encoding]::UTF8.GetBytes('fixture-node-zip');$hash=[Security.Cryptography.SHA256]::Create().ComputeHash($bytes)
                $checksum=([BitConverter]::ToString($hash)).Replace('-','').ToLowerInvariant();if($script:badHash){$checksum='0'*64}
                $arch=if($env:PROCESSOR_ARCHITECTURE-ceq'ARM64'-or$env:PROCESSOR_ARCHITEW6432-ceq'ARM64'){'arm64'}else{'x64'}
                [IO.File]::WriteAllText($Destination,($checksum+'  node-v22.1.0-win-'+$arch+'.zip'))
            }else{[IO.File]::WriteAllText($Destination,'fixture-node-zip')}
            $Urls[0]
        }
        function script:Expand-JobsSetupZip {
            param($Archive,$Destination)
            $script:expands++;$name=[IO.Path]::GetFileNameWithoutExtension($Archive);$bin=Join-Path $Destination $name
            [void][IO.Directory]::CreateDirectory($bin)
            foreach($file in @('node.exe','npm.cmd')){[IO.File]::WriteAllText((Join-Path $bin $file),'fixture')}
        }
    } $temp
    & $module {param($p)Install-JobsSetupWebNode $p @('>=20 <23')} $project
    Assert ((& $module {$script:downloadCalls}) -eq 2 -and (& $module {$script:expands}) -eq 1) 'Node 官方校验清单与归档分别获取，SHA 通过才解压'
    Assert ($env:PATH -match 'node-22.1.0' -and $env:PATH -match 'sdk[/\\]node-v22.1.0') 'Node 安装后仅刷新进程 PATH 到本轮精确版本'
    & $module {param($p)Install-JobsSetupWebNode $p @()} $project
    Assert ((& $module {$script:downloadCalls}) -eq 2 -and (& $module {$script:expands}) -eq 1) '重复准备精确 Node 版本直接复用健康缓存，不重复下载解压'
    $nodeBin=($env:PATH -split [regex]::Escape([string][IO.Path]::PathSeparator))[0]
    [IO.File]::Delete((Join-Path $nodeBin 'npm.cmd'))
    & $module {$script:badHash=$true;$script:expands=0}
    Assert-Throws {& $module {param($p)Install-JobsSetupWebNode $p @()} $project} 'Node 摘要不符停止'
    Assert ((& $module {$script:expands}) -eq 0) '摘要不符不解压不执行下载载荷'
    & $module {$script:badHash=$false;$script:nodeVersion='v22.2.0'}
    Assert-Throws {& $module {param($p)Install-JobsSetupWebNode $p @()} $project} '解压后 Node 实际版本错误时精确复检阻断'
    & $module {$script:nodeVersion='v22.1.0';$script:failNodeConstraint=$true}
    Assert-Throws {& $module {param($p)Install-JobsSetupWebNode $p @('>=24')} $project} '已安装的精确 Node 不符合项目 engines 也不得通过'
    & $module {$script:nodeAnswer='';$script:downloadCalls=0}
    Assert-Throws {& $module {param($p)Install-JobsSetupWebNode $p @()} $project} 'Node 选版空输入取消'
    Assert ((& $module {$script:downloadCalls}) -eq 0) 'Node 选版取消不联网'

    Remove-Module $module
    $module=Import-Module (Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/ProjectSetup.psm1') -PassThru -DisableNameChecking
    ${env:ProgramFiles(x86)}=Join-Path $temp 'ProgramFiles'
    $vs=Join-Path ${env:ProgramFiles(x86)} 'VS'
    Fixture-File (Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe')
    Fixture-File (Join-Path $vs 'VC/Tools/MSVC/14.40.1/bin/Hostx64/x64/cl.exe')
    Fixture-File (Join-Path $vs 'VC/Tools/MSVC/14.40.1/bin/Hostarm64/arm64/cl.exe')
    & $module {
        param($p)
        $script:vs=$p;$script:product='Community';$script:failCmake=$false;$script:repairCount=0;$script:completed=0
        function script:Invoke-JobsSetupProcess {
            param($File,$Arguments,$Directory,$TimeoutSeconds)
            if($File-match'cmake.exe$'){if($script:failCmake){throw 'broken CMake'};$out='cmake version 3.30.1'}
            elseif ($Arguments -contains '-requires' -and (
                $Arguments -notcontains 'Microsoft.VisualStudio.Component.VC.Tools.x86.x64' -or
                $Arguments -notcontains 'Microsoft.VisualStudio.Component.VC.CMake.Project' -or
                $Arguments -notcontains $(if ($script:product -eq 'BuildTools') { 'Microsoft.VisualStudio.Workload.VCTools' } else { 'Microsoft.VisualStudio.Workload.NativeDesktop' })
            )) { $out='[]' }
            else {
                $instance=@{installationPath=$script:vs;installationVersion='17.11.0';productId=('Microsoft.VisualStudio.Product.'+$script:product)}
                $out=ConvertTo-Json -InputObject @($instance)
            }
            [pscustomobject]@{ExitCode=0;StdOut=$out;StdErr=''}
        }
        function script:Set-JobsSetupProgress {param($Node,$State,$Detail,$Version)if($State-ceq'done'){$script:completed++}}
        function script:Select-JobsSetupChoice {param($Fzf,$Title,$Choices)$Choices[1]}
    } $vs
    $tools=& $module {param($p)Get-JobsSetupWindowsDesktopTools $p} $project
    Assert (-not $tools.Ready -and ($tools.Issues -join ',') -match 'CMake|cmake' -and ($tools.Issues -join ',') -match 'Windows SDK') 'VC 存在但 SDK/CMake 缺失时不健康'
    Assert-Throws {& $module {param($p)Initialize-JobsSetupWindowsDesktop $p 'fixture-fzf'} $project} '手动处理后复检仍缺工具即停止'
    Assert ((& $module {$script:completed}) -eq 0) '工具链未健康不能发出完成状态'
    Fixture-File (Join-Path $vs 'Common7/IDE/CommonExtensions/Microsoft/CMake/CMake/bin/cmake.exe')
    $arch=if($env:PROCESSOR_ARCHITECTURE-ceq'ARM64'-or$env:PROCESSOR_ARCHITEW6432-ceq'ARM64'){'arm64'}else{'x64'}
    $sdk=Join-Path ${env:ProgramFiles(x86)} 'Windows Kits/10'
    foreach($file in @('Include/10.0.26100.0/um/Windows.h','Include/10.0.26100.0/shared/sdkddkver.h','Include/10.0.26100.0/ucrt/stdio.h',('Lib/10.0.26100.0/um/'+$arch+'/kernel32.lib'),('Lib/10.0.26100.0/ucrt/'+$arch+'/ucrt.lib'),('bin/10.0.26100.0/'+$arch+'/rc.exe'))){Fixture-File (Join-Path $sdk $file)}
    $tools=& $module {param($p)Get-JobsSetupWindowsDesktopTools $p} $project
    Assert ($tools.Ready -and $tools.VersionText -ceq 'VS 17.11.0 / MSVC 14.40.1 / Windows SDK 10.0.26100.0 / CMake 3.30.1') '完整 VC、SDK 头库/资源工具及真实 CMake 探针才通过'
    & $module {$script:failCmake=$true}
    $tools=& $module {param($p)Get-JobsSetupWindowsDesktopTools $p} $project
    Assert (-not $tools.Ready) '存在但不能运行的 CMake 不健康'
    [IO.File]::Delete((Join-Path $sdk ('bin/10.0.26100.0/'+$arch+'/rc.exe')))
    & $module {$script:failCmake=$false}
    $tools=& $module {param($p)Get-JobsSetupWindowsDesktopTools $p} $project
    Assert (-not $tools.Ready) 'SDK 仅有头文件和库、缺 rc.exe 也不能通过'
    Fixture-File (Join-Path $sdk ('bin/10.0.26100.0/'+$arch+'/rc.exe'))
    Fixture-File (Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/setup.exe')
    $worker=Import-Module (Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/Actions/sdk-manage/Scripts/Action.psm1') -PassThru -DisableNameChecking
    & $worker {function script:Update-JobsFvmSessionPath {}}
    & $module {
        $script:repairArguments=@()
        function script:Invoke-JobsSdkAcquire {param($Label,$Operation)& $Operation}
        function script:Invoke-JobsSetupProcessOnce {param($File,$Arguments,$Directory,$TimeoutSeconds,[switch]$SdkAcquisitionAttempt,[switch]$AllowInstallerExitCodes)$script:repairArguments=@($File)+$Arguments;[pscustomobject]@{ExitCode=0;StdOut='';StdErr=''}}
    }
    & $module {param($p,$t)Install-JobsSetupWindowsDesktopTools $p $t} $project $tools
    $arguments=@(& $module {$script:repairArguments})
    Assert ($arguments -ccontains 'Microsoft.VisualStudio.Workload.NativeDesktop') '完整 VS 修复选择桌面 C++ 工作负载'
    & $module { $script:product='BuildTools' }
    $buildTools=& $module {param($p)Get-JobsSetupWindowsDesktopTools $p} $project
    Assert ($buildTools.Ready -and $buildTools.Workload -ceq 'Microsoft.VisualStudio.Workload.VCTools') '独立 Build Tools 使用 VCTools 工作负载'
    Assert ($arguments -ccontains 'modify' -and $arguments -ccontains $vs) '已有 VS 实例通过官方 Installer modify 修复，避免 winget 已安装后直接跳过'
    Assert ($arguments -ccontains 'Microsoft.VisualStudio.Component.VC.CMake.Project' -and $arguments -ccontains 'Microsoft.VisualStudio.Component.Windows11SDK.26100') 'VS 修复命令明确补 CMake 与 Windows SDK'

    Remove-Module $module
    $module=Import-Module (Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/ProjectSetup.psm1') -PassThru -DisableNameChecking
    foreach($name in @('oh-package.json5','hvigor/hvigor-config.json5','hvigorw.bat')){Fixture-File (Join-Path $project ('ohos/'+$name))}
    & $module {
        param($base)
        $script:fixture=$base;$script:attempts=0;$script:done=0;$script:failAgain=$false
        function script:Get-JobsSetupOhosTools {param($p)$script:attempts++;if($script:attempts-eq1-or$script:failAgain){throw 'missing DevEco SDK'};[pscustomobject]@{Ohpm='fixture-ohpm';Wrapper='fixture-wrapper';VersionText='fixture versions'}}
        function script:Get-JobsSetupFzf {param($p)'fixture-fzf'}
        function script:Select-JobsSetupChoice {param($Fzf,$Title,$Choices)$Choices[0]}
        function script:Read-JobsSetupInput {param($p,$n)''}
        function script:Set-JobsSetupProgress {param($Node,$State,$Detail,$Version)if($State-ceq'done'){$script:done++}}
    } $temp
    $tools=& $module {param($p)Initialize-JobsSetupOhos $p 'fixture-fzf'} $project
    Assert ($tools.Ohpm-ceq'fixture-ohpm' -and (& $module {$script:attempts}) -eq 2) 'OHOS 缺失经目录引导后完整二次复检'
    & $module {$script:attempts=0;$script:done=0;$script:failAgain=$true}
    Assert-Throws {& $module {param($p)Initialize-JobsSetupOhos $p 'fixture-fzf'} $project} 'OHOS 二次复检失败阻断'
    Assert ((& $module {$script:done}) -eq 0) 'OHOS 缺失不再标记工具链完成'
    & $module {function script:Select-JobsSetupChoice {param($Fzf,$Title,$Choices)$Choices[2]};$script:attempts=0}
    Assert-Throws {& $module {param($p)Initialize-JobsSetupOhos $p 'fixture-fzf'} $project} 'OHOS 用户停止传播，不运行依赖同步'
    Assert ((& $module {$script:attempts}) -eq 1) '取消无下游二次执行'

    # 从真实入口进入选择、发布与复验；下载和 FVM 由夹具替代。
    Remove-Module $module
    $module=Import-Module (Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/ProjectSetup.psm1') -PassThru -DisableNameChecking
    $fixture = Join-Path $temp 'harmony-choice'
    [void][IO.Directory]::CreateDirectory($fixture)
    [IO.File]::WriteAllText((Join-Path $fixture 'pubspec.yaml'),"name: fixture`nenvironment:`n  sdk: '>=3.14.0 <4.0.0'`n  flutter: '>=3.50.0'`n")
    $runner = New-Module {
        $script:core=New-Module {
            $script:HarmonyRepository='fixture'
            $script:olderFramework=$false
            function Invoke-JobsHarmonyGit { return 'fixture' }
            function Get-JobsHarmonyCache {return [IO.Path]::GetTempPath()}
            function Get-JobsHarmonyTagChoices {
                $releases = if ($script:olderFramework) {
                    @('3.50.0+ohos-0.0.1-pre','3.44.9+ohos-1.0.0','3.44.8+ohos-1.0.0')
                } else {
                    @('3.51.0+ohos-1.0.0','3.50.0+ohos-1.0.3-pre','3.50.0+ohos-1.0.3-debug','3.50.0+ohos-1.0.2','3.50.0+ohos-1.0.1','3.50.0+ohos-1.0.0','3.49.0+ohos-1.0.0')
                }
                foreach ($name in $releases) {
                    [pscustomobject]@{Ref=$name;Commit=$name;TagObject=$name;Version=$name;BaseVersion=[version]($name -split '\+')[0];Prerelease=$name.Contains('-pre')}
                }
            }
        }
        $script:JobsPrepareCore = @{Harmony=$script:core}
        function Invoke-JobsRunnerTool {param($f,$options) if ($options[0] -ceq 'build') { return 'hap    build' }; return 'seed'}
        function ConvertFrom-JobsSdkMachineOutput {return @{frameworkVersion='3.49.0';dartSdkVersion='3.12.2';frameworkRevision='seed'}}
        function Test-JobsPrepareCompatibility {
            param($f,$p,$framework,$dart,$mode)
            return [pscustomobject]@{compatible=([version]($framework -split '\+')[0] -ge [version]'3.50.0' -and ($mode -ceq 'flutter' -or [version]$dart -ge [version]'3.14.0'));projectName='fixture';reason='fixture constraints'}
        }
        function Invoke-JobsPrepareCompatibilityBridge {
            param($f,$p,$framework,$dart,$mode)
            if ($mode -cne 'bootstrap') { throw 'missing bootstrap' }
            $tag=Split-Path -Leaf (Split-Path -Parent (Split-Path -Parent $f))
            $version = if ($tag.StartsWith('3.44.9')) {'3.12.2'} elseif ($tag.EndsWith('.2')) {'3.12.0'} elseif ($tag.EndsWith('.1')) {'3.13.0'} else {'3.14.0'}
            return @{frameworkRevision=$tag;frameworkVersion=$tag;dartSdkVersion=$version}
        }
    }
    & $module {
        param($base)
        $script:base=$base;$script:messages=@();$script:queries=0;$script:scenario='normal';$script:events=@();$script:offered=@()
        function script:Write-JobsSetupMessage {param($message)$script:messages+=@($message)}
        function script:Test-JobsSetupInteractive { return $script:scenario -ne 'redirected' }
        function script:Find-JobsExecutable {return 'git'}
        function script:Get-JobsInstallRoot {return $script:base}
        function script:Receive-JobsSetupFile {
            param($sources,$path)
            $script:queries++
            if ($script:scenario -ceq 'no-official') {
                [IO.File]::WriteAllText($path,'{"current_release":{"stable":"fixture"},"releases":[{"channel":"stable","hash":"fixture","version":"3.40.0"}]}')
                return
            }
            [IO.File]::WriteAllText($path,'{"current_release":{"stable":"fixture"},"releases":[{"channel":"stable","hash":"fixture","version":"3.50.0"}]}')
        }
        function script:Get-JobsSetupHarmonyDartVersion {
            param($commit)
            if ($script:scenario -ceq 'metadata') { throw 'metadata offline' }
            if ($script:scenario -ceq 'mismatch') { return '3.12.1' }
            if ($commit.EndsWith('.2') -or $script:scenario -in @('none','retry','empty-escape','redirected')) { return '3.12.0' }
            return '3.14.0'
        }
        function script:Read-JobsSetupInput {
            $script:events+='enter'
            if ($script:scenario -ceq 'cancel') {return 'q'}
            return ''
        }
        function script:Select-JobsSetupChoice {
            param($fzf,$title,$items,[switch]$RequireConfirmation)
            if ($items.Count -eq 1 -and -not $RequireConfirmation) { throw '单项选择必须显式确认' }
            $script:events+='fzf';$script:offered+=($items -join ',')
            if ($script:scenario -in @('retry','no-official') -and $items -ccontains '重新查询') {
                $script:scenario='normal'
                return '重新查询'
            }
            if ($script:scenario -in @('escape','empty-escape')) {throw [OperationCanceledException]::new('已取消选择')}
            return $items[0]
        }
        function script:Install-JobsSetupHarmonyChoice {
            param($h,$g,$tag)
            $script:events+=('install '+$tag.Ref)
            return Join-Path $script:base $tag.Ref
        }
    } $fixture
    foreach ($seed in @('fixture-seed','')) {
        & $module {$script:events=@();$script:offered=@()}
        $accepted=& $module {param($r,$s,$p)Select-JobsSetupHarmonySdk $r $s $p $p 'fixture-fzf'} $runner $seed $fixture
        $offered=& $module {$script:offered -join ';'}
        Assert ($accepted.ProjectName -ceq 'fixture' -and $accepted.Flutter.Contains('3.50.0+ohos-1.0.0')) '候选实际 Dart 不符后排除该提交并重选，安装复检通过后返回所选 SDK'
        Assert ($offered -notmatch 'debug|pre|3\.51|3\.49|1\.0\.2' -and $offered -match 'Dart 3.14.0') 'fzf 仅显示不超官方上界且 Flutter、鸿蒙 Dart 匹配的正式候选'
        Assert ((& $module {$script:events -join ','}) -ceq 'enter,fzf,install 3.50.0+ohos-1.0.1,fzf,install 3.50.0+ohos-1.0.0') '按回车后选定才安装，实测失败版本不会重复出现'
    }
    foreach ($seed in @('fixture-seed','')) {
        & $module { $script:scenario='none'; $script:events=@(); $script:messages=@(); $script:offered=@() }
        $accepted = & $module {param($r,$s,$p)Select-JobsSetupHarmonySdk $r $s $p $p 'fzf'} $runner $seed $fixture
        $messages = & $module { $script:messages -join ';' }
        Assert ($accepted.SdkOnlyNotice -match '鸿蒙 SDK 已就绪，工程待适配' -and -not $accepted.PSObject.Properties['Flutter']) '复检仍受工程约束时只承认独立 SDK 就绪'
        Assert ((& $module {$script:offered -join ';'}) -ceq '推荐安装 · 3.50.0+ohos-1.0.2 · Dart 3.12.0（仅安装 SDK，工程待适配）,重新查询') '默认推荐最高正式版，忽略预览、调试与超上界版本'
        Assert ((& $module {$script:events -join ','}) -ceq 'enter,fzf,install 3.50.0+ohos-1.0.2') '无匹配时只确认一次并按选择安装'
        Assert ($messages.Contains('Flutter >=3.50.0 · Dart >=3.14.0 <4.0.0') -and $messages.Contains('3.50.0+ohos-1.0.2 · Dart 3.12.0')) '终端展示工程两项约束与上游最新正式版的真实配套 Dart'
    }
    & $module { $script:scenario='mismatch' }
    Assert-Throws { & $module {param($r,$p)Select-JobsSetupHarmonySdk $r '' $p $p 'fzf'} $runner $fixture } '实测 Dart 与推荐记录冲突不能标记就绪'
    foreach ($scenario in @('cancel','escape','metadata','empty-escape','redirected')) {
        & $module {param($s)$script:scenario=$s;$script:events=@();$script:messages=@();$script:offered=@()} $scenario
        $reason=''; $state=''
        try { & $module {param($r,$p)Select-JobsSetupHarmonySdk $r 'seed' $p $p 'fzf'} $runner $fixture | Out-Null }
        catch { $reason=$_.Exception.Message; $state=$_.Exception.Data['JobsSetupState'] }
        $expected=@{cancel='取消';escape='取消';metadata='无法核验';'empty-escape'='取消';redirected='没有符合'}
        Assert ($reason -match $expected[$scenario] -and ((& $module {$script:events -join ','}) -notmatch 'install')) ($scenario+' 的不同退出状态和零安装')
        $offered = & $module { $script:offered -join ';' }
        if ($scenario -ceq 'redirected') { Assert ($state -ceq 'attention') '无交互终端时保留待处理状态' }
        if ($scenario -in @('metadata','redirected')) {
            Assert (-not $offered) '目录不完整或无终端时不等待空选单'
        }
    }

    $diagnostic = & $module {
        $script:scenario = 'metadata'
        $tag = [pscustomobject]@{Ref='3.44.9+ohos-1.0.0';BaseVersion=[version]'3.44.9';Commit='old';Prerelease=$false}
        $manifest = @{current_release=@{stable='s'};releases=@(@{channel='stable';version='3.50.3';hash='s'})}
        Get-JobsSetupHarmonyChoices @($tag) $manifest @() { $false }
    }
    Assert ($diagnostic.Choices.Count -eq 0 -and $diagnostic.Latest.Tag.Ref -ceq '3.44.9+ohos-1.0.0' -and -not $diagnostic.Latest.Dart) 'Flutter 已排除候选时显示已验证的最高标签，附加 Dart 元数据不可达时保留未知'
    $tagSource = & $runner { $script:core }
    & $tagSource { $script:olderFramework=$true }
    & $module { $script:events=@(); $script:offered=@(); $script:messages=@() }
    $older = & $module {param($r,$p)Select-JobsSetupHarmonySdk $r '' $p $p 'fzf'} $runner $fixture
    Assert ((& $module {$script:events -join ','}) -ceq 'enter,fzf,install 3.44.9+ohos-1.0.0') '工程要求 Flutter 3.50 时推荐 3.44.9 正式版并跳过 3.50 预览'
    Assert ($older.SdkOnlyNotice -match '已跳过鸿蒙构建' -and $older.SdkOnlyNotice.Contains('pubspec.yaml 的 environment.flutter 与 environment.sdk') -and $older.SdkOnlyNotice.Contains('3.44.9+ohos-1.0.0 / Dart 3.12.2')) '复检提示包含版本来源、实际 SDK 和未执行的构建'
    Assert ($older.SdkOnlyNotice -match 'Flutter >=3.50.0' -and (& $module {$script:messages -join ';'}) -match 'Dart 3.12.2，HAP 命令可用') '预查 Dart 不可用时由实际安装结果补足版本，保留主工程要求'
    & $tagSource { $script:olderFramework=$false }
    & $module { $script:scenario='retry';$script:queries=0;$script:offered=@() }
    $again = & $module {param($r,$p) Select-JobsSetupHarmonySdk $r '' $p $p 'fzf'} $runner $fixture
    Assert ($again.ProjectName -ceq 'fixture' -and (& $module {$script:queries}) -eq 2) '重新查询确实再次读取正式目录，新匹配版本能继续安装'
    & $module { $script:scenario='no-official';$script:queries=0;$script:offered=@() }
    $again = & $module {param($r,$p) Select-JobsSetupHarmonySdk $r '' $p $p 'fzf'} $runner $fixture
    Assert ($again.ProjectName -ceq 'fixture' -and (& $module {$script:offered[0]}) -ceq '重新查询' -and (& $module {$script:queries}) -eq 2) '没有正式标签时只提供明确的重新查询，等待用户确认'

    # 通过真实的临时工程生命周期，确认仅就绪 SDK 时不会为业务工程发布记录或生成 ohos。
    $env:LOCALAPPDATA = $fixture
    $env:TOOL_HOME = $fixture
    $binding = Join-Path $fixture '.fvmrc'
    [IO.File]::WriteAllText($binding,'{"flutter":"stable"}')
    $record = & $module {param($p)Get-JobsSetupHarmonyRecordPath $p} $fixture
    & $module {
        function script:Select-JobsSetupHarmonySdk {
            param($Runner,$Seed,$Project,$Shadow,$Fzf)
            if ($Project -eq $Shadow) { throw 'expected shadow' }
            $script:lastShadow = $Shadow
            [IO.File]::WriteAllText((Join-Path $Shadow '.fvmrc'),'fixture')
            [pscustomobject]@{SdkOnlyNotice='ready'}
        }
    }
    $result = & $module {param($p)Initialize-JobsSetupHarmonyEnvironment $p $null 'fzf'} $fixture
    Assert ($result.SdkOnlyNotice -ceq 'ready' -and -not [IO.Directory]::Exists((& $module {$script:lastShadow}))) 'SDK 复检与临时绑定仅在影子工程内，完成后清理'
    Assert ([IO.File]::ReadAllText($binding) -ceq '{"flutter":"stable"}' -and -not [IO.File]::Exists($record) -and -not [IO.Directory]::Exists((Join-Path $fixture 'ohos'))) '工程保持 stable，未发布适配记录与平台目录'

    # 用同一安装入口验证 FVM 绑定成功、退回全局缓存、显式取消。
    $manager = New-Module {
        function Get-JobsInstallRoot { return $script:root }
        function Find-JobsHealthyFvmTool { if ($script:mode -ne 'absent') { return 'fixture-fvm' } }
        function Invoke-JobsFvmTool {
            param($f,$argsList,$p)
            if ($script:mode -ceq 'cancel') { throw [OperationCanceledException]::new('已取消') }
            if ($script:mode -ceq 'broken') { return @{ExitCode=2} }
            $linkDir = Join-Path $p '.fvm'
            [void][IO.Directory]::CreateDirectory($linkDir)
            $sdk = Join-Path $env:FVM_CACHE_PATH ('versions/'+$argsList[1])
            $linkType = if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) { 'Junction' } else { 'SymbolicLink' }
            [void](New-Item -ItemType $linkType -Path (Join-Path $linkDir 'flutter_sdk') -Target $sdk)
            return @{ExitCode=0}
        }
    }
    $harmony = New-Module {
        function Invoke-JobsHarmonyGit {return 'fixture refs'}
        function Resolve-JobsHarmonyCommit {param($r,$tag,[switch]$RawTag) if($RawTag){return 'object'} return 'commit'}
        function Get-JobsHarmonyCache {return Join-Path $script:root 'FVM'}
        function Set-JobsHarmonyConfig {param($p,$v,$c) [IO.File]::WriteAllText((Join-Path $p '.fvmrc'),$v)}
        function Install-JobsHarmonySdk {
            param($git,$tag,$cache,$p,[switch]$VerifiedRemoteTag)
            if (-not $VerifiedRemoteTag) { throw 'missing verification' }
            $script:installs += Split-Path -Leaf $cache
            $sdk = Join-Path $cache ('versions/'+$tag.Version)
            [void][IO.Directory]::CreateDirectory($sdk)
            return $sdk
        }
    }
    & $manager {param($p)$script:root=$p} $fixture
    & $harmony {param($p,$m)$script:root=$p;$script:HarmonyRepository='fixture';$script:HarmonyManager=$m} $fixture $manager
    $installer=Import-Module (Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/ProjectSetup.psm1') -PassThru -DisableNameChecking -Force
    $tag=@{Ref='3.50.0+ohos-1.0.0';TagObject='object';Commit='commit';Version='custom_fixture'}
    foreach ($mode in @('ready','broken','absent','cancel')) {
        & $manager {param($m)$script:mode=$m} $mode
        & $harmony {$script:installs=@()}
        $shadow=Join-Path $fixture $mode; [void][IO.Directory]::CreateDirectory($shadow)
        $cacheBefore=[Environment]::GetEnvironmentVariable('FVM_CACHE_PATH','Process')
        try {
            $sdk=& $installer {param($h,$t,$p,$cache)Install-JobsSetupHarmonyChoice $h 'git' $t $p $cache} $harmony $tag $shadow (Join-Path $fixture 'global')
            Assert ($mode -ne 'cancel' -and [IO.Directory]::Exists($sdk)) '安装返回可用的持久缓存'
        } catch [OperationCanceledException] { Assert ($mode -ceq 'cancel') '取消向上传递' }
        $expected=@{ready='FVM';broken='FVM,global';absent='global';cancel='FVM'}
        Assert ((& $harmony {$script:installs -join ','}) -ceq $expected[$mode]) ($mode+' 按 FVM、全局的顺序处理同一提交')
        Assert ([string]::Equals($cacheBefore,[Environment]::GetEnvironmentVariable('FVM_CACHE_PATH','Process'),[StringComparison]::Ordinal)) '退出恢复原进程 FVM 缓存设置'
    }
    $module=$installer
    $reader=Import-Module (Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/Actions/sdk-version/Scripts/Action.psm1') -PassThru -DisableNameChecking
    foreach ($case in @(
        @('>=3.50.0','3.50.0-ohos-1.0.0',$false),
        @('>=3.50.0','3.50.0+ohos-1.0.0',$true),
        @('3.50.0','3.50.0+ohos-1.0.0',$false),
        @('<=3.50.0','3.50.0+ohos-1.0.0',$false),
        @('>3.50.0','3.50.0+ohos-1.0.0',$true),
        @('<3.50.0','3.50.0-ohos-1.0.0',$false),
        @('^3.50.0','4.0.0-ohos-1.0.0',$false)
    )) {
        $ok=& $installer {param($r,$c,$v)Test-JobsSetupColdConstraint $r 'flutter' $c $v} $reader $case[0] $case[1]
        Assert ($ok -eq $case[2]) ('冷启动 Pub 约束边界 '+$case[0]+' / '+$case[1])
    }

    Write-Host ('PASS: FlutterProjectToolchains.Tests.ps1 ('+$count+' assertions; mocked tools only, no installs/downloads/builds/registry)')
} finally {
    & $module {param($s)Restore-JobsSetupEnvironment $s} $saved
    Remove-Module $module
    if([IO.Directory]::Exists($temp)){[IO.Directory]::Delete($temp,$true)}
}

# END JOBS_TERMINAL_STYLE_ORIGINAL_BODY
} finally {
    Stop-JobsTerminalStyle $__jobsTerminalStyleState
}
