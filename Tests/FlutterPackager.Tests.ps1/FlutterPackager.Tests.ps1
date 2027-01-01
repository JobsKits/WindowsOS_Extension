# FlutterPackager.Tests.ps1 | WindowsOS@Extension
# Created by Jobs on 2026年10月22日，星期四.
# 临时工程与假工具；不联网、不注册菜单、不构建真实 Flutter 工程。
[CmdletBinding()]
param([switch]$Native)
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
$script:JobsLayoutFlutterPackagerTestsRoot = $(if ([IO.Path]::GetFileName($PSScriptRoot) -ceq 'FlutterPackager.Tests.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot })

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
$root = Split-Path -Parent ${script:JobsLayoutFlutterPackagerTestsRoot}
$package = Join-Path $root '【WindowsOS】Flutter打包'
$action = Import-Module (Join-Path $package 'Scripts/Action.psm1') -PassThru -DisableNameChecking
& $action { function script:Invoke-JobsWindowsGitHealth { } }
$installer = Import-Module (Join-Path $package 'Scripts/PackageInstaller.psm1') -PassThru -DisableNameChecking
$script:assertions = 0
function Assert-Packager { param([bool]$Condition, [string]$Message); if (-not $Condition) { throw ('FAIL: ' + $Message) }; $script:assertions++ }
function Assert-PackagerThrows {
    param([scriptblock]$Body, [string]$Message, [string]$ExpectedError)
    $failure = $null
    try { & $Body | Out-Null } catch { $failure = $_ }
    Assert-Packager ($null -ne $failure -and (-not $ExpectedError -or $failure.Exception.Message.Contains($ExpectedError))) $Message
}
$temporaryBase = [IO.Path]::GetTempPath()
if ([IO.Directory]::Exists('/private/tmp')) { $temporaryBase = '/private/tmp' }
$temporary = Join-Path $temporaryBase ('JobsFlutterPackage-' + [guid]::NewGuid().ToString('N'))
$savedLocal = $env:LOCALAPPDATA
try {
    [void][IO.Directory]::CreateDirectory($temporary)
    $env:LOCALAPPDATA = Join-Path $temporary 'Local'
    $fixtures = Get-Content -LiteralPath (Join-Path ${script:JobsLayoutFlutterPackagerTestsRoot} 'Fixtures/FlutterRunnerPubspec.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($fixture in $fixtures) {
        $result = & $action { param($Text) Test-JobsFlutterPubspec $Text } $fixture.Text
        Assert-Packager ($result -eq $fixture.Expected) ('精确识别：' + $fixture.Name)
    }
    $project = Join-Path $temporary 'Project 中文 & 100%'
    [void][IO.Directory]::CreateDirectory((Join-Path $project 'android'))
    [void][IO.Directory]::CreateDirectory((Join-Path $project 'lib'))
    [IO.File]::WriteAllText((Join-Path $project 'pubspec.yaml'), "dependencies:`n  flutter:`n    sdk: flutter`n")
    [IO.File]::WriteAllText((Join-Path $project 'android/gradlew.bat'), '@echo fixture')
    & $action { param($Path) Assert-JobsFlutterProject $Path } $project
    Assert-PackagerThrows { & $action { param($Path) Assert-JobsFlutterProject $Path } $temporary } '不向下扫描子工程'
    Assert-PackagerThrows { & $action { param($Path) Assert-JobsFlutterProject $Path } (Join-Path $project 'android') } '不沿用父工程'
    [IO.File]::WriteAllText((Join-Path $project '.fvmrc'), '{"flutter":"3.0.0"}')
    Assert-PackagerThrows { & $action { param($Path) Get-JobsPackagerFlutter $Path } $project } 'FVM 绑定缺 SDK 不回退全局'
    $sdk = Join-Path $project '.fvm/flutter_sdk/bin'
    [void][IO.Directory]::CreateDirectory($sdk)
    [IO.File]::WriteAllText((Join-Path $sdk 'flutter.bat'), '@echo fixture')
    Assert-Packager ((& $action { param($Path) Get-JobsPackagerFlutter $Path } $project) -eq (Join-Path $sdk 'flutter.bat')) '优先项目绑定 SDK'
    Assert-PackagerThrows { & $action { Assert-JobsPackagerWindowsPlatform 'iOS' } } 'Windows iOS 明确停止'
    & $action { Assert-JobsPackagerWindowsPlatform 'Android' }
    Assert-PackagerThrows { & $action { Get-JobsPackagerOptions -Mode 'unsafe' } } '拒绝未知 mode'
    Assert-PackagerThrows { & $action { Get-JobsPackagerOptions -Flavor 'dev & whoami' } } '拒绝 CMD 元字符 flavor'
    $options = & $action { Get-JobsPackagerOptions -Mode '' -Flavor 'staging_2' }
    Assert-Packager ($options.Mode -ceq 'release' -and $options.Flavor -ceq 'staging_2') '默认 release 保留合法 flavor'

    $manifest = Get-Content -LiteralPath (Join-Path $package 'Extension.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    $release = Join-Path $temporary 'release'
    & $installer { param($Path, $Destination) New-JobsPackageRelease -PackagePath $Path -Destination $Destination } $package $release | Out-Null
    $plan = @(& $installer { param($Manifest, $Release) Get-JobsPackageRegistryPlan -Manifest $Manifest -ReleasePath $Release -PowerShellPath 'powershell.exe' } $manifest $release)
    $expectedHandlers = @('Directory', 'Directory\Background', 'Drive', 'lnkfile') | ForEach-Object {
        'Software\Classes\' + $_ + '\shellex\ContextMenuHandlers\Jobs.WindowsExtension.flutter-package'
    }
    $server = @($plan | Where-Object { $_.Key -ceq 'Software\Classes\CLSID\{64A7C5BE-E031-4E89-A2D7-75C3F62B1AC9}' })
    Assert-Packager ($plan.Count -eq 5 -and $server.Count -eq 1 -and @($expectedHandlers | Where-Object { $_ -cnotin $plan.Key }).Count -eq 0) '四个动态上下文与独立 CLSID'
    Assert-Packager ($server[0].InProcServer -eq (Join-Path $release 'bin/JobsFlutterPackagerContextMenu.dll')) '独立 DLL 不覆盖运行包'
    foreach ($name in @('ContextMenu.cpp', 'FlutterProject.h', 'ContextMenu.def', 'Build.ps1', 'OpenCmd.ps1')) {
        Assert-Packager (Test-Path -LiteralPath (Join-Path $release ('Scripts/' + $name)) -PathType Leaf) ('独立 release 完整：' + $name)
    }
    $disabled = @(& $installer { param($Manifest, $Release) Get-JobsPackageRegistryPlan -Manifest $Manifest -ReleasePath $Release -PowerShellPath 'powershell.exe' -Enabled $false } $manifest $release)
    Assert-Packager (@($disabled | Where-Object Enabled).Count -eq 0) '卸载本包处理器及 CLSID'

    # 真正启动一个失败的原生脚本，验证 stderr 不吞掉失败退出码。
    $fake = Join-Path $temporary 'fake-build'
    $body = "#!/bin/sh`necho fixture-output`necho fixture-error >&2`nexit 7`n"
    if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
        $fake += '.cmd'
        $body = "@echo off`r`necho fixture-output`r`necho fixture-error 1>&2`r`nexit /b 7`r`n"
    }
    [IO.File]::WriteAllText($fake, $body, (New-Object Text.UTF8Encoding($false)))
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { & /bin/chmod 700 $fake; if ($LASTEXITCODE -ne 0) { throw '临时假命令权限设置失败。' } }
    Assert-PackagerThrows { & $action { param($File, $Path) Invoke-JobsPackagerTool -File $File -Arguments @('build', 'apk') -Project $Path } $fake $project } '原生 stderr 和非零退出立即停止'

    # 注入单一命令边界，保留真实流程 / 产物查找，检查 APK→AAB 顺序及失败传播。
    & $action {
        $script:Calls = @()
        $script:Failure = ''
        $script:Emit = $true
        function script:Assert-JobsPackagerJava17 { param($Project) }
        function script:Invoke-JobsPackagerTool {
            param($File, $Arguments, $Project)
            $script:Calls += ($Arguments -join ' ')
            if (($Arguments -join ' ') -ceq $script:Failure) { throw 'fake failure' }
            if ($Arguments[0] -ne 'build' -or -not $script:Emit) { return }
            $type = $Arguments[1]
            $mode = $Arguments[2].Substring(2)
            $flavor = ''
            if ($Arguments.Count -gt 3) { $flavor = $Arguments[4] + '-' }
            $directory = Join-Path $Project 'build/app/outputs/flutter-apk'
            $extension = 'apk'
            if ($type -eq 'appbundle') { $directory = Join-Path $Project ('build/app/outputs/bundle/' + $flavor.TrimEnd('-') + $mode); $extension = 'aab' }
            [void][IO.Directory]::CreateDirectory($directory)
            [IO.File]::WriteAllText((Join-Path $directory ('app-' + $flavor + $mode + '.' + $extension)), 'fixture artifact')
        }
    }
    & $action { param($Path) Invoke-JobsPackagerBuild -Project $Path -Type 'all' -Mode 'profile' -Flavor 'demo' } $project
    $calls = @(& $action { $script:Calls })
    Assert-Packager (($calls -join '|') -ceq '--version|precache --android|pub get|build apk --profile --flavor demo|build appbundle --profile --flavor demo') '依赖一次，APK 然后 AAB，mode/flavor 精确传递'
    & $action { $script:Calls = @(); $script:Failure = 'pub get' }
    Assert-PackagerThrows { & $action { param($Path) Invoke-JobsPackagerBuild -Project $Path -Type 'all' -Mode 'release' } $project } 'pub get 失败停止'
    Assert-Packager (@(& $action { $script:Calls }).Count -eq 3) 'pub get 失败不 build'
    & $action { $script:Calls = @(); $script:Failure = 'build apk --release' }
    Assert-PackagerThrows { & $action { param($Path) Invoke-JobsPackagerBuild -Project $Path -Type 'all' -Mode 'release' } $project } 'APK 失败停止'
    Assert-Packager (@(& $action { $script:Calls }).Count -eq 4) 'APK 失败不运行 AAB'
    & $action { $script:Calls = @(); $script:Failure = ''; $script:Emit = $false }
    Assert-PackagerThrows { & $action { param($Path) Invoke-JobsPackagerBuild -Project $Path -Type 'apk' -Mode 'debug' } $project } '退出 0 但缺产物不能成功'
    $apk = Join-Path $project 'build/app/outputs/flutter-apk/app-demo-profile.apk'
    $file = Get-Item -LiteralPath $apk
    $file.LastWriteTimeUtc = [DateTime]::UtcNow.AddDays(-2)
    Assert-Packager (@(& $action { param($Path) Get-JobsPackagerArtifacts -Project $Path -Type 'apk' -Mode 'profile' -Flavor 'demo' -StartedUtc ([DateTime]::UtcNow) } $project).Count -eq 1) '构建成功后允许 Gradle 复用对应的非空产物'
    Assert-PackagerThrows { & $action { param($Path) Get-JobsPackagerArtifacts -Project $Path -Type 'apk' -Mode 'profile' -Flavor '' -StartedUtc ([DateTime]::UtcNow) } $project } '无 flavor 不能误用有 flavor 产物'
    Assert-PackagerThrows { & $action { param($Path) Get-JobsPackagerArtifacts -Project $Path -Type 'appbundle' -Mode 'profile' -Flavor 'other' -StartedUtc ([DateTime]::UtcNow) } $project } 'AAB 不能误用其它 flavor 子目录'
    $legacy = Join-Path $project 'build/app/outputs/bundle/demoRelease/app.aab'
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $legacy))
    [IO.File]::WriteAllText($legacy, 'legacy cached bundle')
    Assert-Packager (@(& $action { param($Path) Get-JobsPackagerArtifacts -Project $Path -Type 'appbundle' -Mode 'release' -Flavor 'demo' } $project).Count -eq 1) '兼容精确 flavor+mode 子目录中的旧 AGP app.aab'
    Assert-PackagerThrows { & $action { param($Path) Get-JobsPackagerArtifacts -Project $Path -Type 'appbundle' -Mode 'release' -Flavor '' } $project } '无 flavor AAB 不误用其它 flavor 目录'
    [IO.File]::WriteAllText($apk, '')
    Assert-PackagerThrows { & $action { param($Path) Get-JobsPackagerArtifacts -Project $Path -Type 'apk' -Mode 'profile' -Flavor 'demo' -StartedUtc ([DateTime]::UtcNow) } $project } '空产物不能成功'
    & $action {
        $script:Calls = @()
        $script:IntroInput = [IO.StringReader]::new("x`n `n$([char]27)`n")
        function script:Read-JobsPackagerIntroLine { $script:IntroInput.ReadLine() }
        $script:PlatformSelection = @{ Action = 'selected'; Items = @('iOS') }
        function script:Select-JobsFzfItems {
            param($Title, $Items, $State)
            if ($Title -cne '选择打包平台' -or $Items -cnotcontains 'iOS') { throw '平台夹具未获得预期的 iOS 入口。' }
            return $script:PlatformSelection
        }
    }
    & $action { param($Path) Invoke-JobsFlutterPackageAction $Path } $project
    Assert-Packager ((& $action { $script:IntroInput.Peek() }) -eq -1) '文字、空格和 Esc 重等，输入结束时不进入平台选择'
    & $action { $script:IntroInput = [IO.StringReader]::new("x`n `n`n`n`n") }
    Assert-PackagerThrows { & $action { param($Path) Invoke-JobsFlutterPackageAction $Path } $project } '实际平台流程的 iOS 选择停止' 'Windows 无法构建 iOS'
    Assert-Packager (@(& $action { $script:Calls }).Count -eq 0) 'iOS 不触发 pub get 或 build'
    & $action { $script:PlatformSelection = @{ Action = 'selected'; Items = @('injected') } }
    Assert-PackagerThrows { & $action { param($Path) Invoke-JobsFlutterPackageAction $Path } $project } '未知平台不得进入构建' '无效打包平台'
    & $action { $script:PlatformSelection = @{ Action = 'cancel'; Items = @() } }
    & $action { param($Path) Invoke-JobsFlutterPackageAction $Path } $project
    Assert-Packager (@(& $action { $script:Calls }).Count -eq 0) '取消平台不触发构建'
    # CI 非交互终端检查入口防护；独立探针运行真实的 stdin/stdout 字节链路。
    $selector = Import-Module (Join-Path $package 'Scripts/Action.psm1') -PassThru -DisableNameChecking -Force
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected -or [Console]::IsErrorRedirected) {
        Assert-PackagerThrows { & $selector { Select-JobsFzfItems '平台' @('Android', 'iOS') } } '无交互终端停止且不准备依赖' '键盘菜单需要完整交互终端'
    }
    $fakeFzf = Join-Path $temporary 'fake-fzf'
    $fzfBody = @'
#!/bin/sh
if [ "$1" = '--version' ]; then
    echo fixture-fzf
    exit "${JOBS_FAKE_FZF_HEALTH:-0}"
fi
if [ -n "$FZF_DEFAULT_OPTS" ] || [ -n "$FZF_DEFAULT_OPTS_FILE" ]; then exit 8; fi
IFS= read -r first
if [ "$1" = '--filter' ]; then printf '%s\n' "$first"; exit 0; fi
printf '%s\n' "$first"
exit "${JOBS_FAKE_FZF_EXIT:-0}"
'@
    if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
        $fakeFzf += '.exe'
        $source = Join-Path $temporary 'FzfFixture.cs'
        $code = @'
using System;
class FzfFixture {
    static int Main(string[] args) {
        if (args.Length > 0 && args[0] == "--version") {
            Console.WriteLine("fixture-fzf");
            return Int32.Parse(Environment.GetEnvironmentVariable("JOBS_FAKE_FZF_HEALTH"));
        }
        if (!String.IsNullOrEmpty(Environment.GetEnvironmentVariable("FZF_DEFAULT_OPTS")) ||
            !String.IsNullOrEmpty(Environment.GetEnvironmentVariable("FZF_DEFAULT_OPTS_FILE"))) return 8;
        Console.InputEncoding = new System.Text.UTF8Encoding(false, true);
        Console.OutputEncoding = new System.Text.UTF8Encoding(false, true);
        Console.WriteLine(Console.ReadLine());
        if (args.Length > 0 && args[0] == "--filter") return 0;
        return Int32.Parse(Environment.GetEnvironmentVariable("JOBS_FAKE_FZF_EXIT"));
    }
}
'@
        [IO.File]::WriteAllText($source, $code, (New-Object Text.UTF8Encoding($false)))
        $csc = Join-Path ([Runtime.InteropServices.RuntimeEnvironment]::GetRuntimeDirectory()) 'csc.exe'
        & $csc /nologo /target:exe ('/out:' + $fakeFzf) $source
        if ($LASTEXITCODE -ne 0) { throw '临时 fzf 夹具编译失败。' }
    } else {
        $fzfBody = $fzfBody.Replace("`r`n", "`n")
        [IO.File]::WriteAllText($fakeFzf, $fzfBody, (New-Object Text.UTF8Encoding($false)))
        & /bin/chmod 700 $fakeFzf
    }
    $savedFzfOptions = $env:FZF_DEFAULT_OPTS
    $savedFzfFile = $env:FZF_DEFAULT_OPTS_FILE
    try {
        $env:FZF_DEFAULT_OPTS = '--bind=enter:execute(unsafe)'
        $env:FZF_DEFAULT_OPTS_FILE = 'untrusted-options'
        $env:JOBS_FAKE_FZF_HEALTH = '0'
        $env:JOBS_FAKE_FZF_EXIT = '0'
        $consoleEncoding = [Console]::OutputEncoding.CodePage
        $result = & $selector { param($File) Invoke-JobsFzfProcess $File @() @('OpenHarmony 鸿蒙') -Probe } $fakeFzf
        Assert-Packager ($result.Code -eq 0 -and $result.Lines.Count -eq 1 -and $result.Lines[0] -ceq 'OpenHarmony 鸿蒙') '真实 fzf 传输保留 UTF-8 候选并隔离用户配置'
        Assert-Packager ($env:FZF_DEFAULT_OPTS -ceq '--bind=enter:execute(unsafe)' -and $env:FZF_DEFAULT_OPTS_FILE -ceq 'untrusted-options') '探针不修改父进程 fzf 配置'
        Assert-Packager ([Console]::OutputEncoding.CodePage -eq $consoleEncoding) '探针保留终端输出编码'
        $env:JOBS_FAKE_FZF_EXIT = '130'
        $result = & $selector { param($File) Invoke-JobsFzfProcess $File @() @('Android') -Probe } $fakeFzf
        Assert-Packager ($result.Code -eq 130) '真实进程保留 fzf 取消退出码'
        Assert-Packager ((& $selector { param($File) Test-JobsFzfPath $File } $fakeFzf)) '完整平台选择能力探针通过'
        $env:JOBS_FAKE_FZF_HEALTH = '3'
        Assert-Packager (-not (& $selector { param($File) Test-JobsFzfPath $File } $fakeFzf)) '不健康 fzf 不进入选择'
        Assert-Packager (-not (& $selector { param($File) Test-JobsFzfPath ($File + '.missing') } $fakeFzf)) '缺失 fzf 未通过健康检查'
    } finally {
        $env:FZF_DEFAULT_OPTS = $savedFzfOptions
        $env:FZF_DEFAULT_OPTS_FILE = $savedFzfFile
        foreach ($name in @('JOBS_FAKE_FZF_HEALTH', 'JOBS_FAKE_FZF_EXIT')) { [Environment]::SetEnvironmentVariable($name, $null, 'Process') }
    }

    # OpenHarmony 使用真实假工具进程，保留 SDK 选择、环境配置、能力检查及产物验证。
    $harmony = Import-Module (Join-Path $package 'Scripts/Action.psm1') -PassThru -DisableNameChecking -Force
    & $harmony { function script:Invoke-JobsWindowsGitHealth { } }
    $toolHome = Join-Path $temporary 'DevEco Studio 中文'
    $harmonySdk = Join-Path $temporary 'Harmony SDK 中文 & 100%'
    $trace = Join-Path $temporary 'harmony-tools.log'
    $environmentNames = @('PATH', 'JAVA_HOME', 'NODE_HOME', 'TOOL_HOME', 'DEVECO_STUDIO_HOME', 'DEVECO_SDK_HOME', 'HOS_SDK_HOME', 'OHOS_SDK_HOME', 'FLUTTER_OHOS_SDK', 'OHOS_BUILD_TARGET', 'BUILD_MODE', 'FLAVOR', 'NO_COLOR', 'FORCE_COLOR', 'CLICOLOR', 'ANSI_COLORS_DISABLED', 'npm_config_color', 'JOBS_OHOS_TRACE', 'JOBS_OHOS_FAIL_TOOL', 'JOBS_OHOS_FAIL_COMMAND', 'JOBS_OHOS_HELP_MODE', 'JOBS_OHOS_OUTPUT_MODE')
    $savedEnvironment = @{}
    foreach ($name in $environmentNames) { $savedEnvironment[$name] = [Environment]::GetEnvironmentVariable($name, 'Process') }
    $harmonyTools = @('tools/node/node.exe', 'tools/node/npm.cmd', 'tools/ohpm/bin/ohpm.bat', 'tools/hvigor/bin/hvigorw.bat', 'jbr/bin/java.exe')
    $fixtureBody = @'
#!/bin/sh
name=$(basename "$0")
name=${name%.*}
printf '%s|%s|%s\n' "$name" "$*" "$PWD" >> "$JOBS_OHOS_TRACE"
if [ "$JOBS_OHOS_FAIL_TOOL" = "$name" ]; then exit 41; fi
if [ "$1" = precache ] && [ "$2" = --help ]; then echo "--[no-]ohos"; exit 0; fi
if [ "$1" = build ] && [ "$3" = --help ]; then
    case "$JOBS_OHOS_HELP_MODE" in
        error) exit 42 ;;
        generic) echo 'Usage: flutter build <command>' ;;
        app-unsupported) if [ "$2" = app ]; then echo 'Usage: flutter build <command>'; else echo "Usage: flutter build $2"; fi ;;
        color) printf 'Usage: flutter \033[31mbuild\033[0m %s\n' "$2" ;;
        *) echo "Usage: flutter build $2" ;;
    esac
    exit 0
fi
if [ "$JOBS_OHOS_FAIL_COMMAND" = "$*" ]; then exit 37; fi
if [ "$1" = build ] && [ "$2" = app ] && [ "$JOBS_OHOS_OUTPUT_MODE" = app-removes-hap ]; then
    /bin/rm -f ohos/entry/build/default/outputs/default/entry-default-signed.hap
    printf unvalidated > ohos/entry/build/default/outputs/default/other-unvalidated.hap
fi
if [ "$1" = build ] && [ "$JOBS_OHOS_OUTPUT_MODE" != missing ] && { [ "$2" != app ] || [ "$JOBS_OHOS_OUTPUT_MODE" != missing-app ]; }; then
    dir=ohos/entry/build/default/outputs/default
    file=entry-default-signed.hap
    if [ "$2" = app ]; then dir=ohos/build/outputs/default; file=ohos-default-signed.app; fi
    mkdir -p "$dir"
    if [ "$JOBS_OHOS_OUTPUT_MODE" = empty ]; then : > "$dir/$file"; else printf fixture > "$dir/$file"; fi
fi
printf '\033[32mfixture %s\033[0m \\033[31mliteral\\033[0m\n' "$name"
'@
    try {
        if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
            $fixtureExecutable = Join-Path $temporary 'HarmonyTool.exe'
            $fixtureSource = Join-Path $temporary 'HarmonyTool.cs'
            $fixtureCode = @'
using System;
using System.IO;
using System.Linq;
class HarmonyTool {
    static int Main(string[] args) {
        string name = Path.GetFileNameWithoutExtension(Environment.GetCommandLineArgs()[0]).ToLowerInvariant();
        if (name == "harmonytool") { name = args[0]; args = args.Skip(1).ToArray(); }
        string command = String.Join(" ", args);
        File.AppendAllText(Environment.GetEnvironmentVariable("JOBS_OHOS_TRACE"), name + "|" + command + "|" + Environment.CurrentDirectory + Environment.NewLine);
        if (Environment.GetEnvironmentVariable("JOBS_OHOS_FAIL_TOOL") == name) return 41;
        if (args.Length > 1 && args[0] == "precache" && args[1] == "--help") { Console.WriteLine("--[no-]ohos"); return 0; }
        if (args.Length > 2 && args[0] == "build" && args[2] == "--help") {
            string mode = Environment.GetEnvironmentVariable("JOBS_OHOS_HELP_MODE");
            if (mode == "error") return 42;
            Console.WriteLine((mode == "generic" || (mode == "app-unsupported" && args[1] == "app")) ? "Usage: flutter build <command>" : "Usage: flutter " + (mode == "color" ? "\x1b[31mbuild\x1b[0m " : "build ") + args[1]);
            return 0;
        }
        if (Environment.GetEnvironmentVariable("JOBS_OHOS_FAIL_COMMAND") == command) return 37;
        if (args.Length > 1 && args[0] == "build" && args[1] == "app" && Environment.GetEnvironmentVariable("JOBS_OHOS_OUTPUT_MODE") == "app-removes-hap") {
            File.Delete(Path.Combine(Environment.CurrentDirectory, "ohos/entry/build/default/outputs/default/entry-default-signed.hap".Replace('/', Path.DirectorySeparatorChar)));
            File.WriteAllText(Path.Combine(Environment.CurrentDirectory, "ohos/entry/build/default/outputs/default/other-unvalidated.hap".Replace('/', Path.DirectorySeparatorChar)), "unvalidated");
        }
        if (args.Length > 1 && args[0] == "build" && Environment.GetEnvironmentVariable("JOBS_OHOS_OUTPUT_MODE") != "missing" && (args[1] != "app" || Environment.GetEnvironmentVariable("JOBS_OHOS_OUTPUT_MODE") != "missing-app")) {
            string relative = args[1] == "app" ? "ohos/build/outputs/default/ohos-default-signed.app" : "ohos/entry/build/default/outputs/default/entry-default-signed.hap";
            string file = Path.Combine(Environment.CurrentDirectory, relative.Replace('/', Path.DirectorySeparatorChar));
            Directory.CreateDirectory(Path.GetDirectoryName(file));
            File.WriteAllText(file, Environment.GetEnvironmentVariable("JOBS_OHOS_OUTPUT_MODE") == "empty" ? "" : "fixture");
        }
        Console.WriteLine("\x1b[32mfixture " + name + "\x1b[0m \\033[31mliteral\\033[0m");
        return 0;
    }
}
'@
            [IO.File]::WriteAllText($fixtureSource, $fixtureCode, (New-Object Text.UTF8Encoding($false)))
            $csc = Join-Path ([Runtime.InteropServices.RuntimeEnvironment]::GetRuntimeDirectory()) 'csc.exe'
            & $csc /nologo /target:exe ('/out:' + $fixtureExecutable) $fixtureSource
            if ($LASTEXITCODE -ne 0) { throw '临时 OpenHarmony 工具夹具编译失败。' }
        }
        foreach ($relative in $harmonyTools + @('bin/flutter.bat')) {
            $file = Join-Path $toolHome $relative
            if ($relative -ceq 'bin/flutter.bat') { $file = Join-Path $harmonySdk $relative }
            [void][IO.Directory]::CreateDirectory((Split-Path -Parent $file))
            if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
                if ([IO.Path]::GetExtension($file) -ieq '.exe') { [IO.File]::Copy($fixtureExecutable, $file, $true) }
                else {
                    $name = [IO.Path]::GetFileNameWithoutExtension($file)
                    [IO.File]::WriteAllText($file, ('@echo off' + "`r`n" + '@"' + $fixtureExecutable + '" ' + $name + ' %*' + "`r`n" + 'exit /b %errorlevel%' + "`r`n"), (New-Object Text.UTF8Encoding($false)))
                }
            } else {
                [IO.File]::WriteAllText($file, $fixtureBody.Replace("`r`n", "`n"), (New-Object Text.UTF8Encoding($false)))
                & /bin/chmod 700 $file
                if ($LASTEXITCODE -ne 0) { throw '临时 OpenHarmony 工具权限设置失败。' }
            }
        }
        [void][IO.Directory]::CreateDirectory((Join-Path $toolHome 'sdk'))
        $env:DEVECO_STUDIO_HOME = $toolHome
        $env:FLUTTER_OHOS_SDK = $harmonySdk
        $env:JOBS_OHOS_TRACE = $trace
        foreach ($name in @('JAVA_HOME', 'NODE_HOME', 'TOOL_HOME', 'DEVECO_SDK_HOME', 'HOS_SDK_HOME', 'OHOS_SDK_HOME', 'OHOS_BUILD_TARGET', 'BUILD_MODE', 'FLAVOR', 'JOBS_OHOS_FAIL_TOOL', 'JOBS_OHOS_FAIL_COMMAND', 'JOBS_OHOS_HELP_MODE', 'JOBS_OHOS_OUTPUT_MODE')) { [Environment]::SetEnvironmentVariable($name, $null, 'Process') }
        $baseEnvironment = @{}
        foreach ($name in @('PATH', 'JAVA_HOME', 'NODE_HOME', 'TOOL_HOME', 'DEVECO_SDK_HOME', 'NO_COLOR', 'FORCE_COLOR', 'CLICOLOR', 'ANSI_COLORS_DISABLED', 'npm_config_color')) { $baseEnvironment[$name] = [Environment]::GetEnvironmentVariable($name, 'Process') }
        & $harmony { Assert-JobsPackagerWindowsPlatform 'OpenHarmony' }
        Assert-PackagerThrows { & $harmony { param($Path) Invoke-JobsPackagerHarmonyBuild -Project $Path } $project } '没有 ohos 平台时给出明确诊断'
        Assert-Packager (-not [IO.File]::Exists($trace)) '缺平台不调用任何工具'
        [void][IO.Directory]::CreateDirectory((Join-Path $project 'ohos'))
        foreach ($name in @('build-profile.json5', 'oh-package.json5')) { [IO.File]::WriteAllText((Join-Path $project ('ohos/' + $name)), '{}') }
        Assert-Packager ((& $harmony { param($Path, $Sdk) Get-JobsPackagerFlutter -Project $Path -SdkRoot $Sdk } $project $harmonySdk) -ceq (Join-Path $harmonySdk 'bin/flutter.bat')) '显式 OpenHarmony SDK 优先于 FVM，使用 Windows flutter.bat'
        Assert-PackagerThrows { & $harmony { param($Path) Get-JobsPackagerFlutter -Project $Path -SdkRoot 'not-absolute' } $project } '显式 SDK 无效不静默回退 FVM'
        Assert-PackagerThrows { & $harmony { Get-JobsPackagerHarmonyOptions -Type 'apk' } } 'OpenHarmony 拒绝 Android 产物类型'
        Assert-PackagerThrows { & $harmony { Get-JobsPackagerHarmonyOptions -Flavor 'demo' } } 'OpenHarmony 明确拒绝 flavor 静默退回 default 风险'
        $harmonyOptions = & $harmony { Get-JobsPackagerHarmonyOptions }
        Assert-Packager ($harmonyOptions.Type -ceq 'hap' -and $harmonyOptions.Mode -ceq 'release') 'OpenHarmony 默认 release HAP'
        & $harmony { param($Path) Invoke-JobsPackagerHarmonyBuild -Project $Path } $project
        $records = @(Get-Content -LiteralPath $trace)
        Assert-Packager (($records | Where-Object { $_ -match '^flutter\|' }) -join '~' -cmatch 'flutter\|--version\|.*~flutter\|build hap --help\|.*~flutter\|precache --help\|.*~flutter\|precache --ohos\|.*~flutter\|pub get\|.*~flutter\|build hap --release\|') '真实假 SDK 健康及能力通过后才依赖和 release HAP'
        foreach ($name in $baseEnvironment.Keys) { Assert-Packager ([Environment]::GetEnvironmentVariable($name, 'Process') -ceq $baseEnvironment[$name]) ('OpenHarmony 成功后恢复环境：' + $name) }
        $env:JOBS_OHOS_HELP_MODE = 'color'
        [IO.File]::WriteAllText($trace, '')
        & $harmony { param($Path) Invoke-JobsPackagerHarmonyBuild -Project $Path -Type 'all' -Mode 'profile' } $project
        $records = @(Get-Content -LiteralPath $trace)
        Assert-Packager (@($records | Where-Object { $_ -match '^flutter\|pub get\|' }).Count -eq 1) 'OpenHarmony all 只获取依赖一次'
        Assert-Packager (($records | Where-Object { $_ -match '^flutter\|build (hap|app) --profile\|' }) -join '~' -cmatch '^flutter\|build hap --profile\|.*~flutter\|build app --profile\|') 'OpenHarmony HAP→APP 顺序，profile 和彩色能力 help 可用'
        [IO.File]::WriteAllText($trace, '')
        $env:BUILD_MODE = 'debug'
        $env:OHOS_BUILD_TARGET = 'app'
        & $harmony { param($Path) Invoke-JobsPackagerHarmonyBuild -Project $Path } $project
        Assert-Packager (@(Get-Content -LiteralPath $trace | Where-Object { $_ -match '^flutter\|build app --debug\|' }).Count -eq 1) 'OpenHarmony 读取 OHOS_BUILD_TARGET 与 BUILD_MODE'
        $env:BUILD_MODE = $null
        $env:OHOS_BUILD_TARGET = $null
        foreach ($mode in @('generic', 'error')) {
            $env:JOBS_OHOS_HELP_MODE = $mode
            [IO.File]::WriteAllText($trace, '')
            Assert-PackagerThrows { & $harmony { param($Path) Invoke-JobsPackagerHarmonyBuild -Project $Path } $project } ('普通 SDK / 失败 help 拒绝：' + $mode)
            Assert-Packager (@(Get-Content -LiteralPath $trace | Where-Object { $_ -match '^flutter\|pub get\|' }).Count -eq 0) '能力检查失败不拉依赖'
            foreach ($name in $baseEnvironment.Keys) { Assert-Packager ([Environment]::GetEnvironmentVariable($name, 'Process') -ceq $baseEnvironment[$name]) ('能力失败后恢复环境：' + $name) }
        }
        $env:JOBS_OHOS_HELP_MODE = $null
        foreach ($tool in @('node', 'npm', 'ohpm', 'hvigorw', 'java')) {
            $env:JOBS_OHOS_FAIL_TOOL = $tool
            [IO.File]::WriteAllText($trace, '')
            Assert-PackagerThrows { & $harmony { param($Path) Invoke-JobsPackagerHarmonyBuild -Project $Path } $project } ('健康失败停止：' + $tool)
            $records = @(Get-Content -LiteralPath $trace)
            Assert-Packager ($records[-1] -match ('^' + $tool + '\|')) ('健康链在故障工具停止：' + $tool)
            Assert-Packager (@($records | Where-Object { $_ -match '^flutter\|pub get\|' }).Count -eq 0) '健康失败不拉依赖'
        }
        $env:JOBS_OHOS_FAIL_TOOL = $null
        foreach ($command in @('pub get', 'build hap --release')) {
            $env:JOBS_OHOS_FAIL_COMMAND = $command
            [IO.File]::WriteAllText($trace, '')
            $message = ''
            try { & $harmony { param($Path) Invoke-JobsPackagerHarmonyBuild -Project $Path -Type 'all' } $project } catch { $message = $_.Exception.Message }
            Assert-Packager ($message -match '退出码 37') ('真实子进程失败码写入诊断：' + $command)
            Assert-Packager (@(Get-Content -LiteralPath $trace | Where-Object { $_ -match '^flutter\|build app --release\|' }).Count -eq 0) '首阶段失败不构建 APP'
            foreach ($name in $baseEnvironment.Keys) { Assert-Packager ([Environment]::GetEnvironmentVariable($name, 'Process') -ceq $baseEnvironment[$name]) ('构建失败后恢复环境：' + $name) }
        }
        $env:JOBS_OHOS_FAIL_COMMAND = 'build app --release'
        [IO.File]::WriteAllText($trace, '')
        $appFailure = ''
        try { & $harmony { param($Path) Invoke-JobsPackagerHarmonyBuild -Project $Path -Type 'all' } $project } catch { $appFailure = $_.Exception.Message }
        Assert-Packager ($appFailure -match '退出码 37') 'HAP 完成后 APP 构建失败仍判整体失败'
        $records = @(Get-Content -LiteralPath $trace | Where-Object { $_ -match '^flutter\|build (hap|app) --release\|' })
        Assert-Packager ($records.Count -eq 2 -and $records[0] -match 'build hap' -and $records[1] -match 'build app') '双产物 release 按 HAP→APP 执行，不漏任一步'
        $env:JOBS_OHOS_FAIL_COMMAND = $null
        $env:JOBS_OHOS_HELP_MODE = 'app-unsupported'
        [IO.File]::WriteAllText($trace, '')
        Assert-PackagerThrows { & $harmony { param($Path) Invoke-JobsPackagerHarmonyBuild -Project $Path -Type 'all' } $project } 'SDK 只支持 HAP 不支持 APP 时拒绝双产物任务'
        Assert-Packager (@(Get-Content -LiteralPath $trace | Where-Object { $_ -match '^flutter\|pub get\|' }).Count -eq 0) '缺 APP 能力在获取依赖前停止'
        $env:JOBS_OHOS_HELP_MODE = $null
        Remove-Item -LiteralPath (Join-Path $project 'ohos/build') -Force -Recurse -ErrorAction SilentlyContinue
        $env:JOBS_OHOS_OUTPUT_MODE = 'missing-app'
        Assert-PackagerThrows { & $harmony { param($Path) Invoke-JobsPackagerHarmonyBuild -Project $Path -Type 'all' } $project } '两条构建均返回成功但没有 APP 时不能仅凭 HAP 报成功'
        $env:JOBS_OHOS_OUTPUT_MODE = 'app-removes-hap'
        Assert-PackagerThrows { & $harmony { param($Path) Invoke-JobsPackagerHarmonyBuild -Project $Path -Type 'all' } $project } 'APP 构建成功但移除先前 HAP 时整体失败，最终必须同时有两类包'
        Assert-Packager ([IO.File]::Exists((Join-Path $project 'ohos/build/outputs/default/ohos-default-signed.app'))) '最终存续回归确实完成 APP 构建'
        Assert-Packager ([IO.File]::Exists((Join-Path $project 'ohos/entry/build/default/outputs/default/other-unvalidated.hap'))) '最终检查不重新扫描并挑选未验证的其它 HAP 冒充原产物'
        $env:JOBS_OHOS_OUTPUT_MODE = $null
        foreach ($mode in @('missing', 'empty')) {
            foreach ($directory in @('ohos/entry/build', 'ohos/build')) { Remove-Item -LiteralPath (Join-Path $project $directory) -Force -Recurse -ErrorAction SilentlyContinue }
            $env:JOBS_OHOS_OUTPUT_MODE = $mode
            Assert-PackagerThrows { & $harmony { param($Path) Invoke-JobsPackagerHarmonyBuild -Project $Path } $project } ('成功命令但缺失或空 OpenHarmony 产物拒绝：' + $mode)
        }
        $env:JOBS_OHOS_OUTPUT_MODE = $null
        foreach ($relative in @('build/ohos/node_modules/pkg/outputs/fake.hap', 'ohos/entry/build/intermediates/outputs/fake.hap')) {
            $file = Join-Path $project $relative
            [void][IO.Directory]::CreateDirectory((Split-Path -Parent $file))
            [IO.File]::WriteAllText($file, 'not a final artifact')
        }
        Assert-PackagerThrows { & $harmony { param($Path) Get-JobsPackagerHarmonyArtifacts -Project $Path -Type 'hap' } $project } '依赖和 intermediates 中的 HAP 不冒充最终产物'
        $oldArtifact = Join-Path $project 'ohos/entry/build/default/outputs/default/custom-unsigned.hap'
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $oldArtifact))
        [IO.File]::WriteAllText($oldArtifact, 'cached custom artifact')
        (Get-Item -LiteralPath $oldArtifact).LastWriteTimeUtc = [DateTime]::UtcNow.AddDays(-2)
        $env:JOBS_OHOS_OUTPUT_MODE = 'missing'
        & $harmony { param($Path) Invoke-JobsPackagerHarmonyBuild -Project $Path } $project
        Assert-Packager (@(& $harmony { param($Path) Get-JobsPackagerHarmonyArtifacts -Project $Path -Type 'hap' } $project).Count -eq 1) '自定义命名和非空 Hvigor 缓存产物保留'
        $env:JOBS_OHOS_OUTPUT_MODE = $null
        $env:JOBS_OHOS_HELP_MODE = 'color'
        $probe = & $harmony { param($File, $Path) Invoke-JobsPackagerProbe -File $File -Arguments @('build', 'hap', '--help') -Project $Path } (Join-Path $harmonySdk 'bin/flutter.bat') $project
        Assert-Packager ($probe.ExitCode -eq 0 -and $probe.Output.IndexOf([char]27) -lt 0 -and -not $probe.Output.Contains('\033[')) 'Probe 去除 ANSI 后用于能力判断'
        $env:JOBS_OHOS_HELP_MODE = $null
        Assert-PackagerThrows { & $harmony { param($Path) Invoke-JobsPackagerProbe -File (Join-Path $Path 'missing-tool.exe') -Arguments @('--version') -Project $Path } $project } '无法启动工具不会沿用旧成功退出码'
        $env:FLUTTER_OHOS_SDK = $null
        $env:HOS_SDK_HOME = Join-Path $toolHome 'sdk'
        & $harmony { param($Path) Initialize-JobsPackagerHarmonyEnvironment } $project
        Assert-Packager ($env:DEVECO_SDK_HOME -ceq $env:HOS_SDK_HOME) '兼容 HOS_SDK_HOME，配置只作用当前进程'
        # 用真实平台分支检查第三选项、HAP 默认及取消；不触发真实工具。
        & $harmony {
            function script:Read-JobsPackagerIntroLine { return '' }
            $script:MenuCalls = @()
            $script:MenuBuild = ''
            $script:CancelProduct = $false
            function script:Select-JobsFzfItems {
                param($Title, $Items, [switch]$Child, [switch]$ConfirmWithSpace, $State)
                $script:MenuCalls += ($Items -join '|')
                if ($Title -ceq '选择打包平台') { return @{ Action = 'selected'; Items = @('OpenHarmony') } }
                if ($Title -ceq '选择构建产物' -and $Child) {
                    if ($script:CancelProduct) { return @{ Action = 'cancel'; Items = @() } }
                    return @{ Action = 'selected'; Items = @('HAP + APP') }
                }
                if ($Child -and $ConfirmWithSpace -and $Items.Count -eq 1 -and $Title.Contains('HAP + APP')) {
                    return @{ Action = 'selected'; Items = @($Items[0]) }
                }
                throw ('未识别的打包选择步骤：' + $Title)
            }
            function script:Invoke-JobsPackagerHarmonyBuild { param($Project, $Type) $script:MenuBuild = $Type }
        }
        & $harmony { param($Path) Invoke-JobsFlutterPackageAction -Target $Path } $project
        $menuCalls = @(& $harmony { $script:MenuCalls })
        Assert-Packager ($menuCalls[0] -ceq 'Android|iOS|OpenHarmony') '单一菜单的 fzf 平台列表追加 OpenHarmony'
        Assert-Packager ($menuCalls[1] -ceq 'HAP|APP|HAP + APP') 'OpenHarmony HAP 默认、APP 与两者'
        Assert-Packager ((& $harmony { $script:MenuBuild }) -ceq 'all') 'OpenHarmony 平台分支映射 all'
        & $harmony { $script:MenuBuild = ''; $script:CancelProduct = $true }
        & $harmony { param($Path) Invoke-JobsFlutterPackageAction -Target $Path } $project
        Assert-Packager ((& $harmony { $script:MenuBuild }) -ceq '') '取消 OpenHarmony 产物不开始构建'
    } finally {
        foreach ($name in $savedEnvironment.Keys) {
            if ($null -eq $savedEnvironment[$name]) { Remove-Item -LiteralPath ('Env:' + $name) -ErrorAction SilentlyContinue }
            else { [Environment]::SetEnvironmentVariable($name, $savedEnvironment[$name], 'Process') }
        }
    }

    if ($Native -and [Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
        & (Resolve-JobsScriptLayoutPath (Join-Path $package 'Scripts/Build.ps1')) -OutputRoot (Join-Path $release 'bin')
        $probe = Get-Content -LiteralPath (Join-Path ${script:JobsLayoutFlutterPackagerTestsRoot} 'FlutterRunnerMenuProbe.cs') -Raw -Encoding UTF8
        $probe = $probe.Replace('JobsFlutterRunnerTests', 'JobsFlutterPackagerTests').Replace('239D7884-83C5-4D66-AB0C-14A2667DCD61', '64A7C5BE-E031-4E89-A2D7-75C3F62B1AC9')
        if (-not ('JobsFlutterPackagerTests.MenuProbe' -as [type])) { Add-Type -TypeDefinition $probe }
        $library = Join-Path $release 'bin/JobsFlutterPackagerContextMenu.dll'
        Assert-Packager ([JobsFlutterPackagerTests.MenuProbe]::Count($library, $project, 0) -eq 1) '原生菜单在项目背景插入一项'
        Assert-Packager ([JobsFlutterPackagerTests.MenuProbe]::Count($library, $project, 1) -eq 1) '原生菜单在所选项目插入一项'
        Assert-Packager ([JobsFlutterPackagerTests.MenuProbe]::Count($library, $temporary, 0) -eq 0) '原生菜单在普通背景不插入'
        Assert-Packager ([JobsFlutterPackagerTests.MenuProbe]::Count($library, $temporary, 1) -eq 0) '原生菜单在普通文件夹不插入'
        Assert-Packager ([JobsFlutterPackagerTests.MenuProbe]::Count($library, (Join-Path $project 'android'), 1) -eq 0) '原生菜单不沿用父工程'
        Assert-Packager ([JobsFlutterPackagerTests.MenuProbe]::Count($library, $project, 2) -eq 0) '原生菜单多选不插入'
    }
    Write-Host ('PASS: FlutterPackager.Tests.ps1 (' + $script:assertions + ' assertions)')
    Write-Host 'SKIP: Windows PowerShell 5.1、MSVC DLL、真实 Explorer / CMD / fzf 与 Android / HarmonyOS 构建需 Windows 实机。'
} finally {
    $env:LOCALAPPDATA = $savedLocal
    Remove-Item -LiteralPath $temporary -Recurse -Force -ErrorAction SilentlyContinue
}

# END JOBS_TERMINAL_STYLE_ORIGINAL_BODY
} finally {
    Stop-JobsTerminalStyle $__jobsTerminalStyleState
}
