# NativeRuntimeDeployment.Tests.ps1 | Jobs Windows 原生运行产物部署边界
# Created by Jobs on 2026年11月2日，星期一.
# 只运行临时假构建；不调用 MSVC、不登记系统菜单、不启动后台宿主。
[CmdletBinding()]
param()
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
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$tempBase = [IO.Path]::GetTempPath()
if ($tempBase.StartsWith('/var/') -and (Test-Path ('/private' + $tempBase))) { $tempBase = '/private' + $tempBase }
$temp = Join-Path $tempBase ('JobsNativeRuntime 中文 ' + [guid]::NewGuid().ToString('N'))
$oldLocal = $env:LOCALAPPDATA
$script:assertions = 0
$modules = @()
function Assert-Runtime { param([bool]$Value, [string]$Message) if (-not $Value) { throw ('FAIL: ' + $Message) }; $script:assertions++ }
function Write-Fixture { param([string]$Path, [string]$Text) [void][IO.Directory]::CreateDirectory((Split-Path -Parent $Path)); [IO.File]::WriteAllText($Path, $Text, (New-Object Text.UTF8Encoding($true))) }
try {
    $env:LOCALAPPDATA = Join-Path $temp 'LocalData'
    foreach ($name in @('JobsFlutterRunner', 'JobsFlutterTools')) {
        $folder = @{JobsFlutterRunner='【WindowsOS】从终端运行 Flutter 项目'; JobsFlutterTools='【WindowsOS】Flutter开发相关辅助工具'}[$name]
        $package = Join-Path $temp ('Sources/' + $name)
        $manifest = Get-Content -LiteralPath (Join-Path $root ($folder + '/Extension.json')) -Raw -Encoding UTF8 | ConvertFrom-Json
        Write-Fixture (Join-Path $package 'Extension.json') ($manifest | ConvertTo-Json -Depth 8)
        Write-Fixture (Join-Path $package 'Scripts/PackageInstaller.psm1') (Get-Content -LiteralPath (Join-Path $root ($folder + '/Scripts/PackageInstaller.psm1')) -Raw -Encoding UTF8)
        if ($name -eq 'JobsFlutterTools') {
            Write-Fixture (Join-Path $package 'Scripts/FeatureActions.psm1') (Get-Content -LiteralPath (Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/FeatureActions.psm1') -Raw -Encoding UTF8)
        }
        $module = Import-Module (Join-Path $package 'Scripts/PackageInstaller.psm1') -PassThru -Force -DisableNameChecking
        $modules += $module
        foreach ($route in @('installed', 'build')) {
            $release = Join-Path $temp ('Runtime/' + $name + '/' + $route)
            Write-Fixture (Join-Path $release 'Extension.json') ($manifest | ConvertTo-Json -Depth 8)
            foreach ($file in @('Invoke.ps1', 'Common.psm1', 'Action.psm1')) { Write-Fixture (Join-Path $release ('Scripts/' + $file)) '# fixture runtime' }
            $dll = 'JobsFlutterContextMenu.dll'
            if ($name -eq 'JobsFlutterTools') { $dll = 'JobsFlutterToolsContextMenu.dll' }
            $fakeBuild = @'
param($SourceRoot, $OutputRoot)
[void][IO.Directory]::CreateDirectory($OutputRoot)
[IO.File]::WriteAllText((Join-Path $OutputRoot '__DLL__'), 'runtime-dll')
[IO.File]::WriteAllText((Join-Path $OutputRoot 'JobsFlutterRunnerHost.exe'), 'runtime-host')
[IO.File]::WriteAllText((Join-Path $OutputRoot 'native.obj'), 'intermediate')
[IO.File]::WriteAllText((Join-Path $OutputRoot 'native.rsp'), 'compiler-response')
'@
            Write-Fixture (Resolve-JobsScriptLayoutPath (Join-Path $release 'Scripts/Build.ps1')) ($fakeBuild.Replace('__DLL__', $dll))
            & $module { param($Path, $Release, $Route) Build-JobsPackageNativeRelease -PackagePath $Path -ReleasePath $Release -DeploymentMode $Route } $package $release $route
            $buildPath = & $module { $script:LastBuildPath }
            $runtimePaths = @(('bin/' + $dll), 'bin/JobsFlutterRunnerHost.exe')
            if ($name -eq 'JobsFlutterTools') { $runtimePaths += 'Scripts/Actions/run/bin/JobsFlutterRunnerHost.exe' }
            foreach ($relative in $runtimePaths) {
                Assert-Runtime (Test-Path -LiteralPath (Join-Path $release $relative) -PathType Leaf) ($name + '/' + $route + ' 运行产物就位：' + $relative)
            }
            if ($route -eq 'installed') {
                Assert-Runtime (-not (Test-Path -LiteralPath (Join-Path $release 'bin/native.obj'))) ($name + ' installed 不携带编译中间文件')
                $stateRoot = Join-Path $env:LOCALAPPDATA ('Jobs/WindowsExtension/extensions/' + $manifest.Id)
                Write-Fixture (Join-Path $stateRoot 'settings.json') (ConvertTo-Json -InputObject @{ Version = 2; Id = $manifest.Id; Enabled = $true; ReleasePath = $release })
                $hashes = @{}
                foreach ($relative in $runtimePaths) { $hashes[$relative] = (Get-FileHash -LiteralPath (Join-Path $release $relative)).Hash }
                & $module { param($Path, $Build) Clear-JobsPackageBuildArtifacts -PackagePath $Path -BuildPath $Build } $package $buildPath
                Assert-Runtime (-not (Test-Path -LiteralPath $buildPath)) ($name + ' 自动清除本轮 GUID 工作区')
                foreach ($relative in $runtimePaths) {
                    Assert-Runtime ((Get-FileHash -LiteralPath (Join-Path $release $relative)).Hash -eq $hashes[$relative]) ($name + ' 自动清理保留运行产物：' + $relative)
                }
                & $module { param($Path, $Release) Build-JobsPackageNativeRelease -PackagePath $Path -ReleasePath $Release -DeploymentMode installed } $package $release
                & $module { param($Path) Clear-JobsPackageBuildArtifacts -PackagePath $Path } $package
                foreach ($relative in $runtimePaths) {
                    Assert-Runtime ((Get-FileHash -LiteralPath (Join-Path $release $relative)).Hash -eq $hashes[$relative]) ($name + ' 独立清理保留运行产物：' + $relative)
                }
                # 有 DLL 而缺 EXE 时不能假绿；正在使用的旧宿主保持原样。
                Write-Fixture (Resolve-JobsScriptLayoutPath (Join-Path $release 'Scripts/Build.ps1')) (($fakeBuild.Replace('__DLL__', $dll)) -replace "(?m)^.*JobsFlutterRunnerHost.exe.*(?:\r?\n|$)", '')
                $rejected = $false
                try { & $module { param($Path, $Release) Build-JobsPackageNativeRelease -PackagePath $Path -ReleasePath $Release -DeploymentMode installed } $package $release } catch { $rejected = $true }
                Assert-Runtime $rejected ($name + ' 缺失后台宿主时阻断部署')
                Assert-Runtime ((Get-FileHash -LiteralPath (Join-Path $release 'bin/JobsFlutterRunnerHost.exe')).Hash -eq $hashes['bin/JobsFlutterRunnerHost.exe']) ($name + ' 构建失败不覆盖旧运行宿主')
            }
        }
    }
    # 执行联合包真实 C# 构建尾段，仅把 csc 换成临时假编译器；检查 OutputRoot 写入边界。
    $buildText = Get-Content -LiteralPath (Resolve-JobsScriptLayoutPath (Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/Build.ps1')) -Raw -Encoding UTF8
    $bodyStart = $buildText.IndexOf('# BEGIN JOBS_TERMINAL_STYLE_ORIGINAL_BODY')
    $bodyEnd = $buildText.LastIndexOf('# END JOBS_TERMINAL_STYLE_ORIGINAL_BODY')
    Assert-Runtime ($bodyStart -ge 0 -and $bodyEnd -gt $bodyStart) '联合包构建正文具有可隔离的明确边界'
    $buildText = $buildText.Substring($bodyStart, $bodyEnd - $bodyStart)
    $tailStart = $buildText.IndexOf("`n", $buildText.IndexOf('$csc = '))
    Assert-Runtime ($buildText.IndexOf('$csc = ') -ge 0 -and $tailStart -ge 0) '联合包构建正文保留真实 C# 编译尾段'
    $tail = $buildText.Substring($tailStart + 1)
    $compiler = Join-Path $temp 'FakeCsc.ps1'
    Write-Fixture $compiler @'
foreach ($argument in $args) {
    if ([string]$argument -like '/out:*') { [IO.File]::WriteAllText(([string]$argument).Substring(5), 'compiled-host') }
}
$global:LASTEXITCODE = 0
'@
    $isolatedBuildRoot = Join-Path $temp 'CompilerWorkspace'
    $output = Join-Path $isolatedBuildRoot ([guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($output)
    & { param($Compiler, $OutputPath, $Body) $csc = $Compiler; $output = $OutputPath; $scripts = 'unused-source'; & ([scriptblock]::Create($Body)) } $compiler $output $tail
    Assert-Runtime (Test-Path -LiteralPath (Join-Path $output 'JobsFlutterRunnerHost.exe')) '联合包真实构建尾段将 EXE 写在指定 OutputRoot'
    Assert-Runtime (@(Get-ChildItem -LiteralPath $isolatedBuildRoot -Force).Count -eq 1) '联合包构建不向 GUID 工作区以外写 Scripts 或运行副本'
} finally {
    foreach ($module in $modules) { Remove-Module $module -ErrorAction SilentlyContinue }
    $env:LOCALAPPDATA = $oldLocal
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Recurse -Force }
}
Write-Host ('PASS: NativeRuntimeDeployment.Tests.ps1 (' + $script:assertions + ' assertions)')

# END JOBS_TERMINAL_STYLE_ORIGINAL_BODY
} finally {
    Stop-JobsTerminalStyle $__jobsTerminalStyleState
}
