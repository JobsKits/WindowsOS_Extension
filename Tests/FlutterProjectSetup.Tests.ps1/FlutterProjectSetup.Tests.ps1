# FlutterProjectSetup.Tests.ps1 | 隔离准备、校验、取消和下载门禁
# Created by Jobs on 2026年10月28日，星期三.

# JOBS_SOURCE_LAYOUT_ROOT_V1：只解析本文件逻辑目录，发布 flat 副本保持原资源基准。
$script:JobsLayoutFlutterProjectSetupTestsRoot = $(if ([IO.Path]::GetFileName($PSScriptRoot) -ceq 'FlutterProjectSetup.Tests.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot })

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
$root = Split-Path -Parent ${script:JobsLayoutFlutterProjectSetupTestsRoot}
$count = 0
function Assert($Value, [string]$Message) { $script:count++; if (-not $Value) { throw $Message } }
function Assert-Throws([scriptblock]$Body, [string]$Message) { $failed=$false; try { & $Body | Out-Null } catch { $failed=$true }; Assert $failed $Message }
$tempBase = if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) { [IO.Path]::GetTempPath() } else { '/private/tmp' }
$temp = Join-Path $tempBase ('jobs-flutter-setup-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($temp)
$module = Import-Module (Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/ProjectSetup.psm1') -PassThru -DisableNameChecking
& $module { function script:Invoke-JobsWindowsGitHealth { } }
try {
    $caseName = 'Jobs_Setup_Env_' + [guid]::NewGuid().ToString('N')
    [Environment]::SetEnvironmentVariable($caseName, 'original', 'Process')
    try {
        $upperName = $caseName.ToUpperInvariant()
        $caseSnapshot = & $module { param($n) Get-JobsSetupEnvironmentSnapshot @($n) } $upperName
        Assert ($caseSnapshot[$upperName].Exists -eq ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT)) '环境键存在性按宿主大小写语义识别'
        $exactSnapshot = & $module { param($n) Get-JobsSetupEnvironmentSnapshot @($n) } $caseName
        [Environment]::SetEnvironmentVariable($caseName, 'changed', 'Process')
        & $module { param($s) Restore-JobsSetupEnvironment $s } $exactSnapshot
        Assert ([Environment]::GetEnvironmentVariable($caseName, 'Process') -ceq 'original') '快照恢复原值而不删除已存在变量'
        $absentName = $caseName + '_Absent'
        $absentSnapshot = & $module { param($n) Get-JobsSetupEnvironmentSnapshot @($n) } $absentName
        [Environment]::SetEnvironmentVariable($absentName, 'temporary', 'Process')
        & $module { param($s) Restore-JobsSetupEnvironment $s } $absentSnapshot
        Assert ($null -eq [Environment]::GetEnvironmentVariable($absentName, 'Process')) '原本未设置的变量恢复为未设置'
    } finally { [Environment]::SetEnvironmentVariable($caseName, $null, 'Process') }
    $project = Join-Path $temp '工程 with spaces'
    [void][IO.Directory]::CreateDirectory((Join-Path $project 'android/gradle/wrapper'))
    [void][IO.Directory]::CreateDirectory((Join-Path $project 'lib'))
    $props = Join-Path $project 'android/gradle/wrapper/gradle-wrapper.properties'
    [IO.File]::WriteAllText($props,"distributionUrl=https\://services.gradle.org/distributions/gradle-8.14-all.zip`n")
    [IO.File]::WriteAllText((Join-Path $project 'android/settings.gradle.kts'),'plugins { id("com.android.application") version "8.12.1" apply false }')
    $spec = & $module { param($p) Get-JobsSetupGradleSpec $p } $project
    Assert ($spec.Name -ceq 'gradle-8.14-all.zip' -and $spec.Version -eq [version]'8.14' -and $spec.Agp -ceq '8.12.1') 'Wrapper 与 Kotlin AGP 精确解析'
    foreach ($row in @(@('7.3',17),@('8.5',21),@('8.14',24),@('9.1',25))) {
        & $module { param($g,$j) Assert-JobsSetupCompatibility ([version]$g) $j $null } $row[0] $row[1]
        Assert $true ('Java 兼容边界通过：' + $row[0])
    }
    foreach ($row in @(@('7.2',17),@('8.4',21),@('9.0',11),@('8.13',24),@('9.0',25),@('9.1',28))) {
        Assert-Throws { & $module { param($g,$j) Assert-JobsSetupCompatibility ([version]$g) $j $null } $row[0] $row[1] } '不兼容/未验证 Java 阻断'
    }
    Assert-Throws { & $module { Assert-JobsSetupCompatibility ([version]'7.5') 11 '8.0' } } 'AGP8 要求 Java17'
    foreach ($url in @('http://services.gradle.org/distributions/gradle-8.14-all.zip','https://user:secret@example.com/gradle-8.14-bin.zip','https://example.com/gradle-latest-bin.zip','https://example.com/gradle-8.14-bin.zip?token=x')) {
        [IO.File]::WriteAllText($props,('distributionUrl=' + $url))
        Assert-Throws { & $module { param($p) Get-JobsSetupGradleSpec $p } $project } '拒绝不固定/明文/凭据 URL'
    }
    [IO.File]::WriteAllText($props,"distributionUrl=https://example.com/gradle-8.14-bin.zip`ndistributionSha256Sum=bad`n")
    Assert-Throws { & $module { param($p) Get-JobsSetupGradleSpec $p } $project } '拒绝坏摘要'
    [IO.File]::WriteAllText($props,"distributionUrl=https://example.com/gradle-8.14-bin.zip`ndistributionUrl=https://example.com/gradle-8.5-bin.zip`n")
    Assert-Throws { & $module { param($p) Get-JobsSetupGradleSpec $p } $project } '重复 Wrapper URL 拒绝'
    $publicGet = "Could not GET 'https://repo.maven.apache.org/maven2/org/jetbrains/kotlin/compiler/2.3.20/compiler-2.3.20.pom'."
    foreach ($reason in @('Connection reset','javax.net.ssl.SSLHandshakeException: Remote host terminated the handshake','Read timed out','Received status code 503 from server')) {
        Assert (& $module { param($text) Test-JobsSetupNetworkFailure $text } "$publicGet`n$reason") "公共 Maven 临时断连可重试 $reason"
    }
    foreach ($reason in @('401 Unauthorized','403 Forbidden','PKIX certificate','Authentication failed','Compilation failed','Received status code 404 from server','Could not find version 1.2','No space left on device','Build cancelled','permission denied','Unsupported class file major version')) {
        Assert (-not (& $module { param($text) Test-JobsSetupNetworkFailure $text } "$publicGet`nConnection reset`n$reason")) "确定阻断优先停止 $reason"
    }
    foreach ($failure in @($publicGet,'Remote host terminated the handshake','Could not GET https://private.invalid/maven2/arch.jar Connection reset','Could not GET https://repo.maven.apache.org.invalid/maven2/fake Connection reset','Could not GET https://example@repo.maven.apache.org/maven2/file.jar Connection reset')) {
        Assert (-not (& $module { param($text) Test-JobsSetupNetworkFailure $text } $failure)) '缺公网瞬时失败证据或来源为私库，不启动重试'
    }
    $start = & $module { New-JobsSetupBatchStart 'cmd.exe' 'C:\SDK 百分%\flutter.bat' @('pub','get') 'C:\工程 空格' }
    Assert ($start.Arguments -ceq '/d /v:off /s /c ""%JOBS_SETUP_TOOL%" "%JOBS_SETUP_ARGUMENT_0%" "%JOBS_SETUP_ARGUMENT_1%""') 'BAT 原生双层引号保持，无 Win32 反斜杠污染'
    Assert ($start.EnvironmentVariables['JOBS_SETUP_TOOL'] -ceq 'C:\SDK 百分%\flutter.bat' -and $start.WorkingDirectory -ceq 'C:\工程 空格' -and $start.EnvironmentVariables['JOBS_SETUP_ARGUMENT_0'] -ceq 'pub') '特殊工具/工程路径不拼接进命令'
    $flutter = [pscustomobject]@{ Mode='system'; Flutter='C:\Flutter\bin\flutter.bat'; Root='C:\Flutter' }
    $java = [pscustomobject]@{ Mode='system'; Home='C:\Java17'; Major=17 }
    & $module { param($p,$f,$j) Save-JobsSetupProfile $p $f $j } $project $flutter $java
    $profile = & $module { param($p) Get-JobsSetupProfile $p } $project
    Assert ($profile.FlutterMode -ceq 'system' -and $profile.JavaMode -ceq 'system' -and $profile.Platform -ceq 'Windows') '两种系统模式可持久复用'
    & $module { param($p,$f,$j) Save-JobsSetupProfile $p $f $j } $project $flutter $java
    Assert (@(Get-ChildItem -LiteralPath (Join-Path $project '.jobs') -Filter '*.bak').Count -eq 1) '已有环境选择先备份'
    [IO.File]::WriteAllText((Join-Path $project '.jobs/flutter-environment.json'),'{"Platform":"MacOS"}')
    Assert ($null -eq (& $module { param($p) Get-JobsSetupProfile $p } $project)) '跨系统路径不复用'
    [IO.File]::WriteAllText((Join-Path $project '.jobs/flutter-environment.json'),'{"Platform":"Windows"}')
    Assert-Throws { & $module { param($p) Get-JobsSetupProfile $p } $project } '损坏选择拒绝'
    $criteria = Join-Path $project 'android/gradle/gradle-daemon-jvm.properties'
    [IO.File]::WriteAllText($criteria,'toolchainVersion=21')
    Assert-Throws { & $module { param($p,$j) Set-JobsSetupJavaProcess $p $j } $project $java } 'daemon JVM criteria 明确阻断'
    [IO.File]::Delete($criteria)
    Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
    $badZip = Join-Path $temp 'bad.zip'
    $archive = [IO.Compression.ZipFile]::Open($badZip,[IO.Compression.ZipArchiveMode]::Create)
    [void]$archive.CreateEntry('../escape.txt'); $archive.Dispose()
    Assert-Throws { & $module { param($z,$d) Expand-JobsSetupZip $z $d } $badZip (Join-Path $temp 'expanded') } 'ZIP 路径穿越拒绝'
    Assert (-not [IO.File]::Exists((Join-Path $temp 'escape.txt'))) '拒绝后无越界产物'
    # 官方 API 的顶层数组含同版本其它系统；只允许匹配的 Windows 归档进入校验和复检。
    & $module {
        param($Root)
        $requests=[Collections.Generic.List[string]]::new()
        $archive=Join-Path $Root 'manifest-fixture.zip'
        [IO.File]::WriteAllBytes($archive,[byte[]]@(1,2,3))
        $expectedHash=(Get-FileHash -LiteralPath $archive).Hash
        function Get-JobsInstallRoot { $Root }
        function Select-JobsSetupChoice { param($Fzf,$Title,$Options) $Options[0] }
        function Receive-JobsSetupFile {
            param($Urls,$Destination,$TimeoutSeconds,$Sha256)
            $requests.Add(($Urls -join '|'))
            if ($Destination.EndsWith('.json')) {
                $manifest=@{releases=@(@{channel='stable';version='3.50.0';archive='stable/windows/flutter_windows_3.50.0-stable.zip';sha256=$expectedHash})}
                [IO.File]::WriteAllText($Destination,($manifest|ConvertTo-Json -Depth 5))
            } else {
                if ($Sha256 -cne $expectedHash) { throw 'SDK archive is missing the selected release hash' }
                [IO.File]::Copy($archive,$Destination)
            }
        }
        function Expand-JobsSetupZip {}
        function Get-JobsSetupFlutter { 'ok' }
        if ((Install-JobsSetupFlutter $Root 'fixture') -cne 'ok') {throw 'stable installer did not complete'}
        $requests.ToArray()
    } $temp | Set-Variable -Name windowsArchiveRequests
    Assert ($windowsArchiveRequests[0] -ceq 'https://storage.googleapis.com/flutter_infra_release/releases/releases_windows.json') '系统 SDK 清单只传入统一选路器的官方起点'
    Assert ($windowsArchiveRequests[1] -ceq 'https://storage.googleapis.com/flutter_infra_release/releases/stable/windows/flutter_windows_3.50.0-stable.zip') '系统 SDK 归档由同一选路器处理，保留精确版本和 SHA-256'
    $archiveRoutes = & $module {
        function Import-JobsSdkDownloadRoute {}
        function Get-JobsSdkRouteEnvironment { return @{} }
        function Get-JobsSdkRoutePolicy { return @{ Proxies=@(@{ Mode='direct'; Url='' }) } }
        function Get-JobsSdkRegion { return $fixtureRegion }
        function Invoke-JobsSdkRouteProbeBatch {
            param($Requests)
            foreach ($request in $Requests) {
                $mirror = $request.Uri -match 'npmmirror|tencent'
                if ($mirror -and $fixtureRegion -cne 'CN') { throw "越区探测 $fixtureRegion $($request.Uri)" }
                if ($fixtureRate -eq 0) { continue }
                $speed = if ($mirror) { 500000 } else { $fixtureRate }
                [pscustomobject]@{ Request=$request; Valid=$true; Metrics=@(0,0,0,0,0,0,$speed); Score=(1000000/$speed) }
            }
        }
        function ConvertFrom-JobsSdkRouteProbe { param($Probe) $Probe }
        $gradle = @('https://services.gradle.org/distributions/gradle-8.14-all.zip')
        $node = @('https://nodejs.org/dist/v22.1.0/node-v22.1.0-win-x64.zip')
        $fixtureRegion='CN'; $fixtureRate=200000
        @(Get-JobsSetupArchiveSources $gradle ('a'*64) -AutoGradle)[0]
        @(Get-JobsSetupArchiveSources $gradle ('a'*64))[0]
        $fixtureRegion='JP'
        @(Get-JobsSetupArchiveSources $node ('a'*64))[0]
        $fixtureRate=1000
        @(Get-JobsSetupArchiveSources $node ('a'*64))[0]
        @(Get-JobsSetupArchiveSources @('https://private.invalid/custom.zip') ('a'*64) -AutoGradle)[0]
        $fixtureRegion = 'unknown'; $fixtureRate = 0
        @(Get-JobsSetupArchiveSources $gradle ('a'*64) -AutoGradle) -join ','
        @(Get-JobsSetupArchiveSources $node ('a'*64)) -join ','
    }
    Assert ($archiveRoutes[0] -like '*tencent*' -and $archiveRoutes[1] -like '*services.gradle.org*') 'Gradle 大陆自动线路及显式官方选择'
    Assert ($archiveRoutes[2] -like '*nodejs.org*' -and $archiveRoutes[3] -like '*nodejs.org*') 'Node 海外直连与低速回退均限官方源'
    Assert ($archiveRoutes[5] -ceq 'https://services.gradle.org/distributions/gradle-8.14-all.zip' -and $archiveRoutes[6] -ceq 'https://nodejs.org/dist/v22.1.0/node-v22.1.0-win-x64.zip') '未知地区断网不加入腾讯或 npmmirror'
    Assert ($archiveRoutes[4] -ceq 'https://private.invalid/custom.zip') '保留自定义 Wrapper 来源'
    $jdkFixtureRoot = Join-Path $temp 'temurin-selection'
    [void][IO.Directory]::CreateDirectory($jdkFixtureRoot)
    $jdkFixtureZip = Join-Path $jdkFixtureRoot 'fixture.zip'
    $jdkFixtureBytes = [byte[]]@(10, 20, 30, 40, 50)
    [IO.File]::WriteAllBytes($jdkFixtureZip, $jdkFixtureBytes)
    $jdkFixtureHash = (Get-FileHash -LiteralPath $jdkFixtureZip -Algorithm SHA256).Hash
    $jdkArchitecture = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64' -or $env:PROCESSOR_ARCHITEW6432 -eq 'ARM64') { 'aarch64' } else { 'x64' }
    $jdkWindowsUrl = 'https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17-fixture/windows-jdk.zip'
    $jdkLinuxUrl = 'https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17-fixture/linux-jdk.zip'
    $jdkMetadata = ConvertTo-Json -Depth 8 -InputObject @(
        @{ version = @{ major = 17 }; binary = @{ os = 'linux'; architecture = $jdkArchitecture; image_type = 'jdk'; package = @{ link = $jdkLinuxUrl; checksum = $jdkFixtureHash } } },
        @{ version = @{ major = 17 }; binary = @{ os = 'windows'; architecture = $jdkArchitecture; image_type = 'jdk'; package = @{ link = $jdkWindowsUrl; checksum = $jdkFixtureHash } } }
    )
    $jdkOriginalFunctions = & $module {
        @{
            'Get-JobsInstallRoot' = ${function:Get-JobsInstallRoot}
            'Select-JobsSetupChoice' = ${function:Select-JobsSetupChoice}
            'Receive-JobsSetupFile' = ${function:Receive-JobsSetupFile}
            'Expand-JobsSetupZip' = ${function:Expand-JobsSetupZip}
            'Get-JobsSetupJava' = ${function:Get-JobsSetupJava}
        }
    }
    try {
        & $module {
            param($Root, $Metadata, $Archive, $WindowsUrl)
            $script:jdkFixtureRoot = $Root; $script:jdkFixtureMetadata = $Metadata
            $script:jdkFixtureArchive = $Archive; $script:jdkFixtureWindowsUrl = $WindowsUrl
            $script:jdkFixtureRequests = New-Object 'System.Collections.Generic.List[string]'
            $script:jdkFixtureExpansions = 0; $script:jdkFixtureProbes = 0
            function script:Get-JobsInstallRoot { $script:jdkFixtureRoot }
            function script:Select-JobsSetupChoice { param($Fzf, $Title, $Choices, [switch]$Back) '17' }
            function script:Receive-JobsSetupFile {
                param([string[]]$Urls, [string]$Destination, [int]$TimeoutSeconds)
                if ($Urls.Count -ne 1) { throw 'JDK 夹具不接受混合下载地址。' }
                $script:jdkFixtureRequests.Add($Urls[0])
                if ([IO.Path]::GetFileName($Destination) -ceq 'temurin.json') {
                    [IO.File]::WriteAllText($Destination, $script:jdkFixtureMetadata, (New-Object Text.UTF8Encoding($false)))
                } elseif ($Urls[0] -ceq $script:jdkFixtureWindowsUrl) {
                    [IO.File]::Copy($script:jdkFixtureArchive, $Destination)
                } else { throw ('不应下载其它系统的 JDK：' + $Urls[0]) }
                return $Urls[0]
            }
            function script:Expand-JobsSetupZip {
                param($Zip, $Destination)
                $script:jdkFixtureExpansions++
                [void][IO.Directory]::CreateDirectory((Join-Path $Destination 'jdk-17-fixture/bin'))
                [IO.File]::WriteAllText((Join-Path $Destination 'jdk-17-fixture/bin/java.exe'), 'fixture, never executed')
                [IO.File]::WriteAllText((Join-Path $Destination 'jdk-17-fixture/bin/javac.exe'), 'fixture, never executed')
            }
            function script:Get-JobsSetupJava {
                param($JavaHome, $Project)
                $script:jdkFixtureProbes++
                if (-not [IO.File]::Exists((Join-Path $JavaHome 'bin/java.exe')) -or -not [IO.File]::Exists((Join-Path $JavaHome 'bin/javac.exe'))) { throw 'JDK 夹具缺少完整工具。' }
                [pscustomobject]@{ Home = $JavaHome; Major = 17 }
            }
        } $jdkFixtureRoot $jdkMetadata $jdkFixtureZip $jdkWindowsUrl
        $jdkHome = & $module { param($p) Install-JobsSetupJava $p 'fixture-fzf' } $project
        $jdkRequests = @(& $module { $script:jdkFixtureRequests.ToArray() })
        Assert ($jdkRequests.Count -eq 2 -and $jdkRequests[0] -ceq ('https://api.adoptium.net/v3/assets/latest/17/hotspot?architecture=' + $jdkArchitecture + '&image_type=jdk&os=windows&vendor=eclipse')) 'JDK 元数据请求保留本人所选主版、Windows 和宿主架构'
        Assert ($jdkRequests[1] -ceq $jdkWindowsUrl -and $jdkRequests -cnotcontains $jdkLinuxUrl) '同版本 Linux 项不混入 Windows 下载地址'
        Assert ((& $module { $script:jdkFixtureExpansions -eq 1 -and $script:jdkFixtureProbes -eq 1 }) -and [IO.File]::Exists((Join-Path $jdkHome 'bin/javac.exe'))) '真实归档字节通过 SHA256 后才解压，并复检完整 JDK'
        Assert ((Get-FileHash -LiteralPath (Join-Path (Split-Path -Parent (Split-Path -Parent $jdkHome)) 'jdk.zip') -Algorithm SHA256).Hash -ceq $jdkFixtureHash) '所选 Windows 归档落盘字节与官方摘要匹配'
    } finally {
        & $module {
            param($OriginalFunctions)
            foreach ($name in $OriginalFunctions.Keys) { Set-Item -LiteralPath ('Function:script:' + $name) -Value $OriginalFunctions[$name] }
            Remove-Variable -Scope Script -Name jdkFixtureRoot,jdkFixtureMetadata,jdkFixtureArchive,jdkFixtureWindowsUrl,jdkFixtureRequests,jdkFixtureExpansions,jdkFixtureProbes -ErrorAction SilentlyContinue
        } $jdkOriginalFunctions
    }
    $init = & $module { param($d) New-JobsSetupMirrorInit $d } $temp
    $mirrorText = [IO.File]::ReadAllText($init)
    Assert ($mirrorText.Contains('beforeSettings') -and $mirrorText.Contains('pluginManagement.repositories') -and $mirrorText.Contains('buildscript.repositories') -and $mirrorText.Contains('https://maven.aliyun.com/')) '插件镜像在 settings 和 buildscript 解析前加入'
    Assert ($mirrorText.Contains('whenObjectAdded') -and $mirrorText.Contains('flutter_tools') -and $mirrorText.Contains('dependencyResolutionManagement.repositories') -and $mirrorText.Contains('includeGroup') -and $mirrorText -notmatch 'credentials|\.clear\(|\bp\.repositories') 'Flutter included build 只在设置中增加匿名公共工具链源，保留原有私库'
    # 运行真实预热、退出码分类和后续 Maven 派发，仅替换外部进程、地区探测及退避等待。
    $probeCase = {
        param($root,$mode,$regions,$failures,$stop='',[switch]$Standalone,[switch]$WrapFailure)
        $script:SetupMavenMode=$mode
        $trace=@{Steps=@();Delays=@();Queries=0;Help=0;Files=@();Stopped=$false}
        function Import-JobsSdkDownloadRoute {}
        function Get-JobsSdkRouteEnvironment { @{HTTPS_PROXY=''} }
        function Get-JobsSdkRegion {
            param($environment,$proxy)
            if ($script:SetupMavenMode -cne 'auto' -or $proxy.Mode -cne 'explicit') { throw '手选不应查出口，自动不改显式代理' }
            $trace.Queries++
            return $regions[[Math]::Min($trace.Queries-1,$regions.Count-1)]
        }
        function Start-Sleep {
            param($Seconds)
            $trace.Delays+=$Seconds
            if ($stop -ceq 'sleep') { throw [OperationCanceledException]::new('cancel') }
        }
        function Set-JobsSetupJavaProcess {}
        function Install-JobsSetupGradle { $script:SetupMavenMirror=$false; 'gradle' }
        function Set-JobsSetupProgress {}
        function Write-JobsSetupMessage {}
        function Invoke-JobsSetupProcess {
            param($file,$arguments,$directory)
            $step=$arguments[0]
            $mirror=@($arguments | Where-Object { $_ -like '*jobs-gradle-mirrors-*' }).Count -gt 0
            $trace.Steps+=if ($mirror) { "$step+mirror" } else { $step }
            foreach ($path in @($arguments | Where-Object { $_ -like '*.gradle' })) {
                if (-not [IO.File]::Exists($path)) { throw 'init script 不存在' }
                $trace.Files+=$path
            }
            $fixture=[pscustomobject]@{ExitCode=0;StdOut='JOBS_ARTIFACTS_RESOLVED|1';StdErr=''}
            if ($step -ceq 'help') {
                $trace.Help++
                if ($trace.Help -gt 9) { throw '没有停止错误重试' }
                if ($trace.Help -le $failures) {
                    $fixture.ExitCode=if ($stop -ceq 'exit') { 130 } else { 1 }
                    $fixture.StdErr="Could not GET 'https://dl.google.com/dl/android/maven2/com/android/tools/build/gradle-settings-api/9.3.1/gradle-settings-api-9.3.1.pom'.`nRemote host terminated the handshake"
                    if ($stop -ceq 'auth') { $fixture.StdErr+="`n401 Unauthorized" }
                }
            }
            function Invoke-JobsProcess { $fixture }
            function Invoke-JobsSetupLiveProcess { $fixture }
            try {
                Invoke-JobsSetupProcessOnce 'fixture.exe' $arguments $directory
            } catch {
                if (-not $WrapFailure) { throw }
                throw [System.Management.Automation.RuntimeException]::new($_.Exception.Message, $_.Exception)
            }
        }
        $sdk=[pscustomobject]@{Flutter='flutter';Root=$root}
        try {
            if ($Standalone) {
                Invoke-JobsDependencyAndroid $root $sdk $null ''
            } else {
                Invoke-JobsSetupDependencies $root $sdk 'gradle' ''
                Invoke-JobsDependencyAndroid $root $sdk $null '' 'gradle'
            }
        } catch {
            if (-not $stop -or ($stop -eq 'auth' -and $_.Exception.Message -notmatch '工具失败') -or
                ($stop -in @('exit','sleep') -and $_.Exception -isnot [OperationCanceledException])) { throw }
            $trace.Stopped=$true
        }
        return $trace
    }
    $run = & $module $probeCase $project auto @('CN') 6
    Assert (($run.Steps -join ',') -ceq 'pub,help+mirror,help,help+mirror,help,help+mirror,help,help+mirror,jobsResolveDependencyArtifacts+mirror') '大陆镜像优先，逐次切换，Pub 和最终解析只执行一次，复用成功路线'
    Assert (($run.Delays -join ',') -ceq '2,4,8,16,30,30' -and $run.Queries -eq 8) '超过旧上限仍重试，等待封顶且逐次核对出口'
    Assert (-not @($run.Files | Where-Object { [IO.File]::Exists($_) }).Count) '成功后清理本轮 init script'
    $run = & $module $probeCase $project official @('CN') 1 -WrapFailure
    Assert (($run.Steps -join ',') -ceq 'pub,help,help,jobsResolveDependencyArtifacts' -and ($run.Delays -join ',') -ceq '2') '宿主包装异常后仍识别原工具的临时网络失败'
    $run = & $module $probeCase $project official @('CN') 1 'auth' -WrapFailure
    Assert ($run.Stopped -and ($run.Steps -join ',') -ceq 'pub,help' -and -not $run.Delays.Count) '宿主包装异常后认证失败仍立即停止'
    foreach ($region in @('JP','HK','unknown')) {
        $run = & $module $probeCase $project auto @($region) 2
        Assert (($run.Steps -join ',') -ceq 'pub,help,help,help,jobsResolveDependencyArtifacts') "非大陆及未知出口全程不加入镜像 $region"
    }
    $run = & $module $probeCase $project auto @('CN','unknown') 0
    Assert (($run.Steps -join ',') -ceq 'pub,help+mirror,jobsResolveDependencyArtifacts') '出口变化后实际解析不沿用大陆路线'
    $run = & $module $probeCase $project official @('CN') 2
    Assert (($run.Steps -join ',') -ceq 'pub,help,help,help,jobsResolveDependencyArtifacts' -and -not $run.Queries) '显式官方只重试工程原有来源'
    $run = & $module $probeCase $project fallback @('unknown') 1
    Assert (($run.Steps -join ',') -ceq 'pub,help,help+mirror,jobsResolveDependencyArtifacts+mirror' -and -not $run.Queries) '手选镜像回退从官方开始'
    foreach ($case in @(@('auto','CN',$true),@('auto','JP',$false),@('auto','unknown',$false),@('official','CN',$false),@('fallback','unknown',$true))) {
        $run = & $module $probeCase $project $case[0] @($case[1]) 0 -Standalone
        $expected = if ($case[2]) { 'jobsResolveDependencyArtifacts+mirror' } else { 'jobsResolveDependencyArtifacts' }
        Assert (($run.Steps -join ',') -ceq $expected -and $run.Queries -eq [int]($case[0] -ceq 'auto')) "独立 Android 依赖仅解析一次，不重复 Pub 或插件预热 $($case[0]) $($case[1])"
    }
    foreach ($stop in @('exit','sleep','auth')) {
        $run = & $module $probeCase $project auto @('CN') 2 $stop
        Assert ($run.Stopped -and ($run.Steps -join ',') -ceq 'pub,help+mirror' -and -not @($run.Files | Where-Object { [IO.File]::Exists($_) }).Count) "中断后停止并回收临时脚本 $stop"
    }
    $hash = & $module { Get-JobsSetupWrapperHash 'https://services.gradle.org/distributions/gradle-8.14-all.zip' }
    Assert ($hash -ceq 'c2qonpi39x1mddn7hk5gh9iqj') 'Gradle PathAssembler MD5 unsigned base36 兼容固定向量'
    $savedUserHome = [Environment]::GetEnvironmentVariable('GRADLE_USER_HOME','Process')
    $env:GRADLE_USER_HOME = Join-Path $temp 'gradle-user-home'
    try {
        [IO.File]::WriteAllText($props,"distributionUrl=https://services.gradle.org/distributions/gradle-8.14-all.zip`n")
        $spec = & $module { param($p) Get-JobsSetupGradleSpec $p } $project
        $zipPath = & $module { param($p,$s) Get-JobsSetupWrapperZip $p $s } $project $spec
        Assert ($zipPath -ceq (Join-Path $env:GRADLE_USER_HOME 'wrapper/dists/gradle-8.14-all/c2qonpi39x1mddn7hk5gh9iqj/gradle-8.14-all.zip')) '标准 Wrapper zipStore 与原 URL hash 缓存定位'
        $archive = Join-Path $temp 'verified-dist.zip'
        [IO.File]::WriteAllText($archive,'fake-gradle-distribution')
        $checksum = (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash
        & $module { param($p,$s,$z,$h) Publish-JobsSetupWrapperZip $p $s $z $h } $project $spec $archive $checksum
        Assert ((Get-FileHash -LiteralPath $zipPath).Hash -ceq $checksum) '已验 ZIP 复制到后续 flutter build 真正使用的 Wrapper 缓存'
        Assert (-not [IO.File]::Exists($zipPath + '.ok')) '不伪造 Wrapper 完成标记'
        $lock = New-Object IO.FileStream (($zipPath + '.lck'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
        try { Assert-Throws { & $module { param($p,$s,$z,$h) Publish-JobsSetupWrapperZip $p $s $z $h } $project $spec $archive $checksum } '并行 Wrapper 锁阻止覆盖缓存' } finally { $lock.Dispose() }
        $spec.Properties += "zipStoreBase=PROJECT`nzipStorePath=custom/zips`ndistributionBase=PROJECT`ndistributionPath=custom/dists`n"
        $path = & $module { param($p,$s) Get-JobsSetupWrapperZip $p $s } $project $spec
        Assert ($path.StartsWith((Join-Path $project 'android/custom/zips/'))) 'PROJECT zipStore 以 android 为根'
        $spec.Properties += "zipStorePath=../escape`n"
        Assert-Throws { & $module { param($p,$s) Get-JobsSetupWrapperZip $p $s } $project $spec } '重复或越界 Wrapper 缓存路径拒绝'
        [IO.File]::WriteAllText($props,"distributionUrl=https://services.gradle.org/distributions/gradle-8.14-all.zip`ndistributionSha256Sum=$checksum`n")
        [IO.File]::WriteAllText((Join-Path $project 'android/gradlew.bat'),'fixture')
        [IO.File]::WriteAllText((Join-Path $project 'android/gradle/wrapper/gradle-wrapper.jar'),'fixture')
        & $module {
            param($base,$archive)
            $script:fakeRoot=$base; $script:fakeArchive=$archive; $script:downloads=0
            function script:Get-JobsInstallRoot { $script:fakeRoot }
            function script:Select-JobsSetupChoice { param($f,$t,$c) $c[0] }
            function script:Receive-JobsSetupFile {
                param([string[]]$Urls,[string]$Destination,[int]$TimeoutSeconds)
                $script:downloadUrls=$Urls; $script:downloads++
                Copy-Item -LiteralPath $script:fakeArchive -Destination $Destination
                $Urls[0]
            }
            function script:Invoke-JobsSetupProcess { param($f,$a,$d,$t) [pscustomobject]@{ExitCode=0;StdOut="Gradle 8.14`n";StdErr=''} }
        } $temp $archive
        $selectedGradle = & $module { param($p) Install-JobsSetupGradle $p ([pscustomobject]@{Major=17}) 'fake-fzf' } $project
        Assert ((& $module { $script:SetupMavenMode }) -ceq 'auto') '自动分发选择传递给插件预热'
        Assert ($selectedGradle -ceq (Join-Path $project 'android/gradlew.bat')) '最终执行工程 Wrapper，不依赖临时私有分发'
        Assert ((& $module { @($script:downloadUrls).Count }) -eq 2) '官方 URL 与官方备用是独立数组项，避免 PowerShell +/逗号优先级拼接'
        Assert ((& $module { $script:downloads }) -eq 1) '首次请求一次下载，SHA通过才发布'
        & $module { param($p) Install-JobsSetupGradle $p ([pscustomobject]@{Major=17}) 'fake-fzf' } $project | Out-Null
        Assert ((& $module { $script:downloads }) -eq 1) '重复准备复用已验归档'
        [IO.File]::WriteAllText((Join-Path $temp 'toolchains/gradle/gradle-8.14-all/gradle-8.14-all.zip'),'bad')
        & $module { function script:Receive-JobsSetupFile { param([string[]]$Urls,[string]$Destination,[int]$TimeoutSeconds) [IO.File]::WriteAllText($Destination,'still-bad'); $Urls[0] } }
        Assert-Throws { & $module { param($p) Install-JobsSetupGradle $p ([pscustomobject]@{Major=17}) 'fake-fzf' } $project } '错误摘要下载不执行 Wrapper'
    } finally {
        if ($null -eq $savedUserHome) { Remove-Item Env:GRADLE_USER_HOME -ErrorAction SilentlyContinue } else { $env:GRADLE_USER_HOME=$savedUserHome }
    }
    # 只替换模块内外部边界，验证全流程顺序、收尾和环境恢复。
    & $module {
        param($base)
        $script:events = New-Object 'System.Collections.Generic.List[string]'
        $script:fakeRoot = $base
        function script:Test-JobsSetupInteractive { $true }
        function script:Read-Host { param($Prompt) '' }
        function script:Get-JobsInstallRoot { $script:fakeRoot }
        function script:Select-JobsSetupPlatform { param($p,$f) 'Android' }
        function script:Initialize-JobsSetupPlatform { param($p,$f,$j,$z,$t) }
        function script:Invoke-JobsSetupRunVerification { throw '一键配置不得选择设备或启动应用' }
        function script:Get-JobsSetupFzf { param($p) 'fake-fzf' }
        function script:Select-JobsSetupFlutter { param($p,$f) $script:events.Add('flutter'); [pscustomobject]@{Mode='fvm';Flutter='fixture';Root='fixture'} }
        function script:Select-JobsSetupJava { param($p,$f) $script:events.Add('java'); [pscustomobject]@{Mode='jenv';Home='fixture';Major=17} }
        function script:Set-JobsSetupJavaProcess { param($p,$j) $script:events.Add('bind-java'); $env:JAVA_HOME='changed-for-test';$env:GRADLE_OPTS='changed-for-test' }
        function script:Install-JobsSetupGradle { param($p,$j,$f) $script:events.Add('gradle'); 'fake-gradle' }
        function script:Save-JobsSetupProfile { param($p,$f,$j) $script:events.Add('profile') }
        function script:Invoke-JobsSetupDependencies { param($p,$f,$g) $script:events.Add('pub-and-plugins'); if ($script:failDependencies) { throw 'fixture-pub-failed' } }
        function script:Invoke-JobsSetupTargetDependencies { param($p,$f,$j,$z,$t,$g) $script:events.Add('target-dependencies') }
        function script:Get-JobsSetupReadiness { param($p,$f) $script:events.Add('readiness'); [pscustomobject]@{Ready=$true} }
        $script:failDependencies=$false
    } $temp
    [IO.File]::WriteAllText((Join-Path $project 'pubspec.yaml'),"name: fixture`ndependencies:`n  flutter:`n    sdk: flutter`n")
    $savedJava=[Environment]::GetEnvironmentVariable('JAVA_HOME','Process'); $savedOpts=[Environment]::GetEnvironmentVariable('GRADLE_OPTS','Process')
    & $module { param($p) Invoke-JobsProjectSetupAction -Target $p -Action project-setup } $project
    $events = & $module { $script:events -join ',' }
    Assert ($events -ceq 'flutter,java,bind-java,gradle,profile,pub-and-plugins,target-dependencies,readiness') '完整流程先选择 SDK 与 JVM，再固定分发、pub/插件、只读配置检查'
    Assert ([Environment]::GetEnvironmentVariable('JAVA_HOME','Process') -ceq $savedJava -and [Environment]::GetEnvironmentVariable('GRADLE_OPTS','Process') -ceq $savedOpts) '成功后进程环境精确恢复'
    & $module { $script:events.Clear(); $script:failDependencies=$true }
    Assert-Throws { & $module { param($p) Invoke-JobsProjectSetupAction -Target $p -Action project-setup } $project } '依赖失败传播'
    Assert ((& $module { $script:events -join ',' }) -notmatch 'readiness') '依赖失败不继续运行检查/报成功'
    Assert ([Environment]::GetEnvironmentVariable('JAVA_HOME','Process') -ceq $savedJava -and [Environment]::GetEnvironmentVariable('GRADLE_OPTS','Process') -ceq $savedOpts) '失败后环境精确恢复'
    & $module { function script:Read-Host { param($Prompt) $null }; $script:events.Clear() }
    Assert-Throws { & $module { param($p) Invoke-JobsProjectSetupAction -Target $p -Action project-setup } $project } '初始输入结束时阻断下载'
    Assert ((& $module { $script:events.Count }) -eq 0) '取消不进入 SDK/下载/写配置'
    $previousTargets = $env:JOBS_SETUP_TARGETS
    try {
        $env:JOBS_SETUP_TARGETS=''
        & $module {
            function script:Read-Host { param($Prompt) '' }
            function script:Request-JobsSetupStage { param([int]$Index) $script:stages[$Index] }
            $script:failDependencies=$false
            $script:stages=@('Common','Done')
            $script:events.Clear()
        }
        & $module { param($p) Invoke-JobsProjectSetupAction $p 'project-setup' -LiveSelection } $project
        Assert ((& $module { $script:events -join ',' }) -ceq 'flutter,profile') '空选只配置公共 SDK 和环境记录，不执行 Pub'
        [void][IO.Directory]::CreateDirectory((Join-Path $project 'web'))
        $env:JOBS_SETUP_TARGETS='Android'
        & $module { $script:events.Clear(); $script:stages=@('Common','Web','Windows','Done') }
        & $module { param($p) Invoke-JobsProjectSetupAction $p 'project-setup' -LiveSelection } $project
        Assert ((& $module { $script:events -join ',' }) -ceq 'flutter,profile,pub-and-plugins,target-dependencies,readiness,pub-and-plugins,target-dependencies,readiness') '运行时取消 Android，Web 与 Windows 复用公共 SDK，无 Java 和 Gradle'
        $env:JOBS_SETUP_TARGETS='Web'
        & $module { $script:events.Clear(); $script:stages=@('Common','Android','Done') }
        $intro=& $module { param($p) Invoke-JobsProjectSetupAction $p 'project-setup' -LiveSelection } $project 6>&1 | Out-String
        Assert (($intro -split '工程：')[0] -notmatch 'Gradle|jEnv|Java') '单选 Web 时确认前不预告 Android 工具'
        Assert ((& $module { $script:events -join ',' }) -ceq 'flutter,profile,java,bind-java,gradle,profile,pub-and-plugins,target-dependencies,readiness') '运行时追加 Android 后只补充 Java 和 Gradle'
        & $module { $script:events.Clear(); $script:stages=@('Common','Web','Web','Done') }
        Assert-Throws { & $module { param($p) Invoke-JobsProjectSetupAction $p 'project-setup' -LiveSelection } $project } '同一平台不可重复领取'
        $env:JOBS_SETUP_TARGETS='android,ohos,android'
        & $module {
            function script:Read-Host { param($Prompt) return "" }
            $script:visited = @()
            $script:cancelFirst = $false
            function script:Invoke-JobsSetupTargetAction {
                param($project,$action,$platform)
                $script:visited += $platform
                if ($script:cancelFirst) { throw [OperationCanceledException]::new('fixture-cancel') }
                if ($platform -ceq 'Android') { throw 'fixture-toolchain-failure' }
            }
        }
        Assert-Throws { & $module { param($p) Invoke-JobsProjectSetupAction $p 'project-setup' } $project } '单平台失败以整体失败收尾'
        Assert ((& $module { $script:visited -join ',' }) -ceq 'Android,Ohos') '继续其余所选目标；无 ohos 目录也可选；选择去重'
        & $module { $script:visited=@(); $script:cancelFirst=$true }
        Assert-Throws { & $module { param($p) Invoke-JobsProjectSetupAction $p 'project-setup' } $project } '主动取消传递到调用方'
        Assert ((& $module { $script:visited -join ',' }) -ceq 'Android') '取消后后续平台不再开始'
        $env:JOBS_SETUP_TARGETS='android,iOS'
        & $module { $script:visited=@() }
        Assert-Throws { & $module { param($p) Invoke-JobsProjectSetupAction $p 'project-setup' } $project } '无效宿主平台在准备开始前拒绝'
        Assert ((& $module { $script:visited.Count }) -eq 0) '拒绝非法清单不会部分执行'
    } finally { $env:JOBS_SETUP_TARGETS=$previousTargets }
    Write-Host ('PASS: FlutterProjectSetup.Tests.ps1 (' + $count + ' assertions; no SDK installation, network, registry, or real project writes)')
} finally {
    Remove-Module $module
    Remove-Item -LiteralPath $temp -Recurse -Force
}

# END JOBS_TERMINAL_STYLE_ORIGINAL_BODY
} finally {
    Stop-JobsTerminalStyle $__jobsTerminalStyleState
}
