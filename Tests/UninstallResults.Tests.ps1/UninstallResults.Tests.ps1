# UninstallResults.Tests.ps1 | WindowsOS@Extension
# Created by Jobs on 2026年11月6日，星期五.
# 只使用临时假安装器与内存状态；不注册、安装、卸载真实功能或运行用户工程。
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
$temp = Join-Path ([IO.Path]::GetTempPath()) ('JobsUninstallResults 中文 ' + [guid]::NewGuid().ToString('N'))
$script:checks = 0
# 核对结果及其副作用边界。
function Assert-Result {
    param([bool]$Value, [string]$Message)
    if (-not $Value) { throw ('FAIL: ' + $Message) }
    $script:checks++
}
# 只向本轮临时目录写夹具。
function Write-Fixture {
    param([string]$Path, [string]$Text)
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $Path))
    [IO.File]::WriteAllText($Path, $Text, (New-Object Text.UTF8Encoding($true)))
}
# 原始 worker 在独立进程执行，唯一业务模块来自临时目录。
function Invoke-WorkerFixture {
    param([object[]]$Plan)
    $request = Join-Path $temp ([guid]::NewGuid().ToString('N') + '.json')
    Write-Fixture $request (ConvertTo-Json -InputObject @{ Plan = $Plan; DeploymentMode = 'installed' } -Depth 8)
    $previous = $ErrorActionPreference
    $previousEncoding = [Console]::OutputEncoding
    try {
        # Windows PowerShell 5.1 按父进程控制台编码读取原生命令，需与 worker 的 UTF-8 输出一致。
        [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
        # worker 的故障夹具会写 stderr；PS5.1 必须先捕获，再检查退出码及后续包事件。
        $ErrorActionPreference = 'Continue'
        $lines = @(& (Get-Process -Id $PID).Path -NoLogo -NoProfile -NonInteractive -File (Resolve-JobsScriptLayoutPath (Join-Path $root '管理面板/Scripts/ManagementWorker.ps1')) -RequestPath $request 2>&1)
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $previous
        [Console]::OutputEncoding = $previousEncoding
    }
    $events = @($lines | ForEach-Object { [string]$_ } | Where-Object { $_.StartsWith('@@JOBS-MANAGER@@') } | ForEach-Object { $_.Substring(16) | ConvertFrom-Json })
    return [pscustomobject]@{ ExitCode = $code; Events = $events; Text = ($lines -join "`n") }
}
try {
    $moduleText = @'
function Invoke-JobsPackageChange {
    param($PackagePath, $Mode, $DeploymentMode)
    $id = Split-Path -Leaf $PackagePath
    if ($id -ceq 'failure') { throw 'fixture-registry-failure' }
    if ($id -ceq 'ordinary') { return [pscustomobject]@{ Backup = 'fixture-backup' } }
    $resultId = $id
    if ($id -ceq 'wrong-id') { $resultId = 'another-feature' }
    return [pscustomobject]@{ Id = $resultId; Mode = 'Uninstall'; Outcome = 'NotInstalled'; Backup = $null }
}
Export-ModuleMember -Function Invoke-JobsPackageChange
'@
    $operations = @()
    foreach ($id in @('not-installed', 'ordinary', 'failure', 'wrong-id', 'install-noop', 'last-noop')) {
        $package = Join-Path $temp $id
        Write-Fixture (Join-Path $package 'Extension.json') ('{"Id":"' + $id + '"}')
        Write-Fixture (Join-Path $package 'Scripts/PackageInstaller.psm1') $moduleText
        $mode = 'Uninstall'
        if ($id -ceq 'install-noop') { $mode = 'Install' }
        $operations += [pscustomobject]@{ Id = $id; Label = $id; PackagePath = $package; Mode = $mode; DisplayMode = $mode; FeatureIds = @($id) }
    }
    $single = Invoke-WorkerFixture @($operations[0])
    Assert-Result ($single.ExitCode -eq 0) '未安装无需卸载是正常处理结果，不是错误'
    Assert-Result (($single.Events.State -join ',') -ceq 'Running,NotInstalled,Finished') '无需卸载发独立终态，不冒充成功'
    Assert-Result ($single.Text.Contains('未安装，无需卸载：not-installed') -and -not $single.Text.Contains('备份：')) '无需卸载显示准确原因，不打印空备份'
    $combined = Invoke-WorkerFixture $operations
    Assert-Result ($combined.ExitCode -ne 0) '真实失败及无效结果仍使总退出码非零'
    Assert-Result (($combined.Events.State -join ',') -ceq 'Running,NotInstalled,Running,Succeeded,Running,Failed,Running,Failed,Running,Failed,Running,NotInstalled,Finished') '逐项区分成功、无需卸载和失败，失败后继续其它项'
    Assert-Result ($combined.Text.Contains('fixture-registry-failure')) '实际错误原文保留'
    Assert-Result (@($combined.Events | Where-Object { $_.State -ceq 'Failed' -and $_.FeatureIds[0] -ceq 'wrong-id' }).Count -eq 1) '其它包伪装无需卸载被拒绝'
    Assert-Result (@($combined.Events | Where-Object { $_.State -ceq 'Failed' -and $_.FeatureIds[0] -ceq 'install-noop' }).Count -eq 1) '安装操作不能用无需卸载伪装完成'
    Assert-Result (@($combined.Events | Where-Object { $_.State -ceq 'Succeeded' -and $_.FeatureIds[0] -ceq 'ordinary' }).Count -eq 1) '普通安装器返回保持原成功语义，不凭空推断为无需卸载'

    $panel = Import-Module (Join-Path $root '管理面板/Scripts/Installer.psm1') -PassThru -Force -DisableNameChecking
    $progress = & $panel { Get-JobsManagementProgress ([pscustomobject]@{ FeatureStates = @{ ok = 'Succeeded'; absent = 'NotInstalled'; bad = 'Failed'; stopped = 'Skipped'; waiting = 'Pending' } }) }
    Assert-Result ($progress.Finished -eq 3 -and $progress.Total -eq 5 -and $progress.Percent -ceq '60.0') '无需卸载计入已处理，未执行与等待中不计进度'
    Assert-Result ($progress.Succeeded -eq 1 -and $progress.NotInstalled -eq 1 -and $progress.Failed -eq 1 -and $progress.Skipped -eq 1) '成功、无需卸载、失败和未执行分别统计'
    $only = & $panel { Get-JobsManagementProgress ([pscustomobject]@{ FeatureStates = @{ absent = 'NotInstalled' } }) }
    Assert-Result ($only.Percent -ceq '100.0' -and $only.Succeeded -eq 0 -and $only.NotInstalled -eq 1) '全为无需卸载时处理100%，成功数仍为0'
    $outcomeSnapshot = & $panel {
        function Add-JobsManagementLog { param($State, $Text) $State.LastLog = $Text }
        $timer = [pscustomobject]@{}
        $timer | Add-Member ScriptMethod Stop { }
        $state = [pscustomobject]@{
            Operation = 'Uninstall'; FeatureStates = @{ absent = 'NotInstalled' }
            RunClocks = @{ Uninstall = (New-Object Diagnostics.Stopwatch) }; Timer = $timer
            Running = $true; Progress = [pscustomobject]@{ Style = ''; Maximum = 1; Value = 0 }
            StatusLabel = [pscustomobject]@{ Text = '' }; Pump = $null; RequestPath = $null
            CancelButton = [pscustomobject]@{ Enabled = $false; Text = '' }; Form = [pscustomobject]@{ CancelButton = $null }
            LogPath = 'fixture.log'; LastLog = ''
        }
        Complete-JobsManagementRun $state $true '全部处理完成；可选择复制日志，或关闭面板。'
        $rejected = $false
        $invalid = [pscustomobject]@{ Operation = 'Uninstall'; FeatureStates = @{ other = 'Running' }; FeatureOperations = @{ other = 'Install' } }
        try { Set-JobsManagementFeatureState $invalid @('other') NotInstalled 'spoof' } catch { $rejected = $true }
        [pscustomobject]@{ Text = $state.StatusLabel.Text; Rejected = $rejected; Kept = $invalid.FeatureStates.other }
    }
    Assert-Result ($outcomeSnapshot.Text.Contains('成功 0；无需卸载 1；失败 0；未执行 0') -and $outcomeSnapshot.Text.Contains('100.0%')) '最终面板汇总准确显示无需卸载而非卸载成功'
    Assert-Result ($outcomeSnapshot.Rejected -and $outcomeSnapshot.Kept -ceq 'Running') 'GUI按计划叶动作拒绝把安装结果变成无需卸载'
    Assert-Result ((& $panel { Get-JobsPanelText '未安装，无需卸载' en }) -ceq 'Not installed; nothing to uninstall') '英文逐项状态可完整翻译'
    Assert-Result ((& $panel { Get-JobsPanelText '未安装，无需卸载' zh-Hant }) -ceq '未安裝，無需解除安裝') '繁体逐项状态可完整翻译'
    $translated = & $panel { param($Text) Get-JobsPanelText $Text en } $outcomeSnapshot.Text
    Assert-Result ($translated.Contains('Results: succeeded 0; nothing to uninstall 1; failed 0; not run 0') -and $translated.Contains('100.0%')) '最终分类统计保留数字并跟随原有语言选择'
    $transactionModule = Import-Module (Join-Path $root 'Infrastructure/PackageInstaller.psm1') -PassThru -Force -DisableNameChecking
    $transactionCheck = & $transactionModule {
        $script:RegistryRestored = $false
        $script:StateRestored = $false
        function script:Set-JobsPackageRegistry { throw 'fixture-real-transaction-error' }
        function script:Restore-JobsPackageRegistrySnapshot { $script:RegistryRestored = $true }
        $message = ''
        try { Invoke-JobsPackageTransaction -Plan @() -RegistryRoot $null -Snapshot @{} -Commit { throw 'should-not-commit' } -Rollback { $script:StateRestored = $true } } catch { $message = $_.Exception.Message }
        [pscustomobject]@{ Message = $message; Registry = $script:RegistryRestored; Settings = $script:StateRestored }
    }
    Assert-Result ($transactionCheck.Message.Contains('fixture-real-transaction-error') -and $transactionCheck.Registry -and $transactionCheck.Settings) '原事务登记失败仍回滚登记和状态并保留非零错误，不降为无需卸载'
    Remove-Module $transactionModule
    # 普通包使用基础模板。总入口及两个分项管理包只允许增加各自的 SelectionMode 转发。
    $baseWorker = Resolve-JobsScriptLayoutPath (Join-Path $root 'Infrastructure/ManagementWorker.ps1')
    $template = [IO.File]::ReadAllText($baseWorker)
    $marker = '                $result = @(& $module { param($Parameters) Invoke-JobsPackageChange @Parameters } $parameters)'
    $newline = if ($template.Contains("`r`n")) { "`r`n" } else { "`n" }
    Assert-Result ($template.IndexOf($marker) -ge 0 -and $template.IndexOf($marker) -eq $template.LastIndexOf($marker)) '基础 worker 只有一个事务入口'
    $packageIds = @{}
    foreach ($entry in (Get-Content -LiteralPath (Join-Path $root 'Extensions.json') -Raw -Encoding UTF8 | ConvertFrom-Json)) {
        $packageIds[$entry.Folder] = $entry.Id
    }
    $fullPanels = @('frontend-tools','language-tools','git-init','github-create','github-init-push','git-filter','git-push','git-add-to-parent','git-add','git-add-commit','git-add-commit-push','git-empty-commit-push','open-readme','project-website','mermaid-export')
    $folders = @((Get-Item -LiteralPath $root)) + @(Get-ChildItem -LiteralPath $root -Directory -Filter '【WindowsOS】*')
    foreach ($folder in $folders) {
        $packageId = $packageIds[$folder.Name]
        $condition = ''
        if ($folder.FullName -ceq $root) {
            $condition = "-cin @('frontend-tools','language-tools')"
        } elseif ($packageId -cin @('frontend-tools','language-tools')) {
            $condition = "-ceq '$packageId'"
        }
        $base = if ($folder.FullName -ceq $root) { Join-Path $root '管理面板' } else { $folder.FullName }
        $worker = Resolve-JobsScriptLayoutPath (Join-Path $base 'Scripts/ManagementWorker.ps1')
        if ($condition) {
            $extra = '                if ($manifest.Id ' + $condition + ' -and $null -ne $operation.PSObject.Properties[''SelectionMode'']) { $parameters.SelectionMode = [string]$operation.SelectionMode }'
            $expected = $template.Replace($marker, $extra + $newline + $marker)
            $expectedBytes = [Text.Encoding]::UTF8.GetBytes([string][char]0xfeff + $expected)
            Assert-Result ([Linq.Enumerable]::SequenceEqual([IO.File]::ReadAllBytes($worker), $expectedBytes)) ('分项 worker 只转发本包选择模式：' + $worker)
        } else {
            Assert-Result ((Get-FileHash -LiteralPath $worker).Hash -ceq (Get-FileHash -LiteralPath $baseWorker).Hash) ('基础 worker 一致：' + $worker)
        }
        $panel = Join-Path $base 'Scripts/SelectionPanel.psm1'
        $source = if ($packageId -cin $fullPanels) { '管理面板/Scripts/Installer.psm1' } else { 'Infrastructure/SelectionPanel.psm1' }
        Assert-Result ((Get-FileHash -LiteralPath $panel).Hash -ceq (Get-FileHash -LiteralPath (Join-Path $root $source)).Hash) ('状态面板副本一致：' + $panel)
    }
    Write-Host ('PASS: UninstallResults.Tests.ps1 (' + $script:checks + ' assertions)')
} finally {
    if ($null -ne (Get-Variable panel -ValueOnly -ErrorAction SilentlyContinue)) { Remove-Module $panel -ErrorAction SilentlyContinue }
    Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}

# END JOBS_TERMINAL_STYLE_ORIGINAL_BODY
} finally {
    Stop-JobsTerminalStyle $__jobsTerminalStyleState
}
