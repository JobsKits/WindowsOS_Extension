# Sync-PackageInfrastructure.ps1 | WindowsOS@Extension 基础设施副本检查
# Created by Jobs on 2026年10月18日，星期日.
# 默认只验证；-Write 同步通用脚本、快捷方式解析头文件及 GUI 转交入口，保留各包业务。
[CmdletBinding()]
param([switch]$Write)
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
$script:JobsLayoutSyncPackageInfrastructureRoot = $(if ([IO.Path]::GetFileName($PSScriptRoot) -ceq 'Sync-PackageInfrastructure.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot })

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
$root = Split-Path -Parent ${script:JobsLayoutSyncPackageInfrastructureRoot}
$parsed = Get-Content -LiteralPath (Join-Path $root 'Extensions.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$packages = @($parsed)
$registeredPackageFolders = @{}
$different = @()
# 总面板的 Installer.psm1 支持多叶包状态；单功能基础模板保持独立。
$panelSource = Join-Path $root 'Infrastructure/SelectionPanel.psm1'
$gitSource = Join-Path $root 'Infrastructure/GitHealth.psm1'
$gitHash = (Get-FileHash -LiteralPath $gitSource).Hash
$shortcutSource = Join-Path $root 'Infrastructure/ShortcutTarget.h'
$shortcutHash = (Get-FileHash -LiteralPath $shortcutSource).Hash
foreach ($relative in @('管理面板/Scripts/SelectionPanel.psm1')) {
    $destination = Join-Path $root $relative
    if ($Write) { Copy-Item -LiteralPath $panelSource -Destination $destination -Force }
    if (-not (Test-Path -LiteralPath $destination -PathType Leaf) -or
        (Get-FileHash -LiteralPath $panelSource).Hash -ne (Get-FileHash -LiteralPath $destination).Hash) {
        $different += $relative
    }
}
foreach ($package in $packages) {
    if ($package.Name -notmatch '^Jobs[A-Za-z0-9]+$') { throw '包名不合法。' }
    $folderName = $package.Folder
    if ($folderName -isnot [string] -or $folderName -cnotmatch '^【WindowsOS】[\p{L}\p{N} （）／.…+-]+(?<![ .])\z' -or $registeredPackageFolders.ContainsKey($folderName)) { throw '源码目录不合法或重复。' }
    $registeredPackageFolders[$folderName] = $true
    $packageRoot = Join-Path $root $folderName
    $manifest = Get-Content -LiteralPath (Join-Path $packageRoot 'Extension.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($manifest.Id -cne $package.Id -or $manifest.Name -cne $package.Name) { throw ('基础设施覆盖白名单与包身份不符：' + $folderName) }
    $overrides = @()
    if ($null -ne $manifest.PSObject.Properties['InfrastructureOverrides']) {
        $overrides = @($manifest.InfrastructureOverrides)
        if ($package.Id -ceq 'flutter-tools' -and $package.Name -ceq 'JobsFlutterTools') {
            if (($overrides -join ',') -cne 'PackageInstaller.psm1,Invoke.ps1,Manage.ps1') { throw '统一 Flutter 菜单的基础设施覆盖必须与固定白名单一致。' }
        } elseif ($package.Id -ceq 'hidden-files-toggle' -and $package.Name -ceq 'JobsHiddenFilesToggler') {
            if (($overrides -join ',') -cne 'PackageInstaller.psm1,Invoke.ps1') { throw '隐藏文件菜单只允许独立安装器及显式 Show/Hide 传输入口。' }
        } elseif ($package.Id -ceq 'file-visibility' -and $package.Name -ceq 'JobsFileVisibility') {
            if (($overrides -join ',') -cne 'PackageInstaller.psm1,Invoke.ps1') { throw '所选项目隐藏属性包只覆盖独立安装器及显式 Hide/Show 入口。' }
        } elseif ($package.Id -ceq 'permanent-delete' -and $package.Name -ceq 'JobsPermanentDeleter') {
            if (($overrides -join ',') -cne 'PackageInstaller.psm1,Invoke.ps1') { throw '永久删除包只覆盖原生安装器及确认入口。' }
        } elseif (($package.Id -ceq 'frontend-tools' -and $package.Name -ceq 'JobsFrontendTools') -or
                  ($package.Id -ceq 'language-tools' -and $package.Name -ceq 'JobsLanguageTools')) {
            if (($overrides -join ',') -cne 'PackageInstaller.psm1,Invoke.ps1,Manage.ps1,SelectionPanel.psm1,ManagementWorker.ps1') { throw '分项管理覆盖必须与固定白名单一致。' }
        } elseif ($package.Id -ceq 'environment-update' -and $package.Name -ceq 'JobsEnvironmentUpdater') {
            if (($overrides -join ',') -cne 'PackageInstaller.psm1,Invoke.ps1') { throw '开发环境更新只覆盖桌面安装器和运行入口。' }
        } elseif (($package.Id -ceq 'git-init' -and $package.Name -ceq 'JobsGitInitializer') -or
                  ($package.Id -ceq 'github-init-push' -and $package.Name -ceq 'JobsGitHubInitializer') -or
                  ($package.Id -ceq 'git-add' -and $package.Name -ceq 'JobsGitAdder') -or
                  ($package.Id -ceq 'git-add-commit' -and $package.Name -ceq 'JobsGitAddCommitter') -or
                  ($package.Id -ceq 'git-add-commit-push' -and $package.Name -ceq 'JobsGitAddCommitPusher') -or
                  ($package.Id -ceq 'git-empty-commit-push' -and $package.Name -ceq 'JobsGitEmptyCommitPusher') -or
                  ($package.Id -ceq 'git-add-to-parent' -and $package.Name -ceq 'JobsGitParent') -or
                  ($package.Id -ceq 'git-push' -and $package.Name -ceq 'JobsGitPusher')) {
            if (($overrides -join ',') -cne 'PackageInstaller.psm1,Invoke.ps1,SelectionPanel.psm1') { throw '这些 Git 操作包只覆盖原生安装器、终端确认入口和面板词库。' }
        } elseif ($package.Id -ceq 'git-filter' -and $package.Name -ceq 'JobsGitFilter') {
            if (($overrides -join ',') -cne 'PackageInstaller.psm1,SelectionPanel.psm1') { throw '「配置 Git 过滤器」只覆盖原生菜单安装器和面板词库。' }
        } elseif ($package.Id -ceq 'github-create' -and $package.Name -ceq 'JobsGitHubCreator') {
            if (($overrides -join ',') -cne 'PackageInstaller.psm1,SelectionPanel.psm1') { throw '「仅创建GitHub远程仓库」只覆盖原生菜单安装器和面板词库。' }
        } elseif ($package.Id -ceq 'open-readme' -and $package.Name -ceq 'JobsReadmeOpener') {
            if (($overrides -join ',') -cne 'PackageInstaller.psm1,SelectionPanel.psm1') { throw '打开 README.md 只覆盖原生菜单安装器和面板词库。' }
        } elseif ($package.Id -ceq 'project-website' -and $package.Name -ceq 'JobsProjectWebsite') {
            if (($overrides -join ',') -cne 'PackageInstaller.psm1,Invoke.ps1,SelectionPanel.psm1') { throw '打开项目官网只覆盖原生菜单安装器、选择入口和面板词库。' }
        } elseif ($package.Id -ceq 'mermaid-export' -and $package.Name -ceq 'JobsMermaidExporter') {
            if (($overrides -join ',') -cne 'PackageInstaller.psm1,Invoke.ps1,SelectionPanel.psm1') { throw 'Mermaid 只覆盖菜单安装、桌面与文档入口和面板词库。' }
        } elseif ($package.Id -ceq 'file-volumes' -and $package.Name -ceq 'JobsFileVolumes') {
            if (($overrides -join ',') -cne 'PackageInstaller.psm1,Invoke.ps1') { throw '分卷包只覆盖原生安装器及精确选择清单入口。' }
        } elseif (($package.Id -ceq 'open-git-remote' -and $package.Name -ceq 'JobsGitRemoteOpener') -or
                  ($package.Id -ceq 'copy-git-remote' -and $package.Name -ceq 'JobsGitRemoteCopier')) {
            if ($manifest.Id -cne $package.Id -or $manifest.Name -cne $package.Name -or $overrides.Count -ne 1 -or $overrides[0] -cne 'Invoke.ps1') { throw 'Git 远程地址包只允许本包交互式 Invoke.ps1 入口。' }
        } elseif ($overrides.Count -ne 1 -or $overrides[0] -cne 'PackageInstaller.psm1') { throw '基础设施覆盖白名单只允许 PackageInstaller.psm1。' }
    }
    foreach ($name in @('Common.psm1', 'Invoke.ps1', 'Manage.ps1', 'PackageInstaller.psm1', 'SelectionPanel.psm1', 'ManagementWorker.ps1')) {
        # 原生 COM 包有独立生命周期；明确白名单防止同步时覆盖其注册 / 构建事务。
        if ($name -cin $overrides) { continue }
        $source = Resolve-JobsScriptLayoutPath (Join-Path $root ('Infrastructure/' + $name))
        $destination = Resolve-JobsScriptLayoutPath (Join-Path $packageRoot ('Scripts/' + $name))
        if ($Write) { Copy-Item -LiteralPath $source -Destination $destination -Force }
        if (-not (Test-Path -LiteralPath $destination -PathType Leaf) -or
            (Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $destination).Hash) {
            $different += ($folderName + '/Scripts/' + $name)
        }
    }
}
# 管理脚本通过 WScript 唤起面板；旧 Flutter 目录也携带相同隐藏启动模板。
$managementFolders = @(Get-ChildItem -LiteralPath $root -Directory | Where-Object {
    $_.Name -like '【WindowsOS】*' -and (Test-Path -LiteralPath (Resolve-JobsScriptLayoutPath (Join-Path $_.FullName 'Scripts/Manage.ps1')) -PathType Leaf)
})
foreach ($folder in $managementFolders) {
    $scripts = Join-Path $folder.FullName 'Scripts'
    # 包内 Action 可单独发布，旧版 Flutter、聚合内核及运行器嵌套副本同样要检查。
    foreach ($actionSource in Get-ChildItem -LiteralPath $scripts -Recurse -File -Filter 'Action.psm1') {
        $indirect = $actionSource.DirectoryName -eq $scripts -and $folder.Name -in @(
            '【WindowsOS】更新开发环境（update）','【WindowsOS】前端开发相关辅助工具','【WindowsOS】配置 Git 动态代理'
        )
        if (-not $indirect -and -not (Select-String -LiteralPath $actionSource.FullName -SimpleMatch 'GitHealth.psm1' -Quiet)) { continue }
        $destination = Join-Path $actionSource.DirectoryName 'GitHealth.psm1'
        if ($Write) { Copy-Item -LiteralPath $gitSource -Destination $destination -Force }
        if (-not (Test-Path -LiteralPath $destination -PathType Leaf) -or
            (Get-FileHash -LiteralPath $destination).Hash -ne $gitHash) {
            $different += $destination.Substring($root.Length + 1)
        }
    }
    foreach ($menuSource in Get-ChildItem -LiteralPath $scripts -Recurse -File -Filter 'ContextMenu.cpp') {
        if (-not (Select-String -LiteralPath $menuSource.FullName -SimpleMatch '#include "ShortcutTarget.h"' -Quiet)) {
            continue
        }
        $destination = Join-Path $menuSource.DirectoryName 'ShortcutTarget.h'
        if ($Write) { Copy-Item -LiteralPath $shortcutSource -Destination $destination -Force }
        if (-not (Test-Path -LiteralPath $destination -PathType Leaf) -or
            (Get-FileHash -LiteralPath $destination).Hash -ne $shortcutHash) {
            $different += $destination.Substring($root.Length + 1)
        }
    }
    # 旧 Flutter 管理目录也会独立使用面板，不让基础设施包清单漏掉它们。
    if (-not $registeredPackageFolders.ContainsKey($folder.Name)) {
        $panelDestination = Join-Path $folder.FullName 'Scripts/SelectionPanel.psm1'
        if ($Write) { Copy-Item -LiteralPath $panelSource -Destination $panelDestination -Force }
        if (-not (Test-Path -LiteralPath $panelDestination -PathType Leaf) -or
            (Get-FileHash -LiteralPath $panelSource).Hash -ne (Get-FileHash -LiteralPath $panelDestination).Hash) {
            $different += ($folder.Name + '/SelectionPanel.psm1')
        }
    }
    foreach ($entry in @('Manage.cmd', 'Manage.vbs')) {
        $source = Resolve-JobsScriptLayoutPath (Join-Path $root ('Infrastructure/' + $entry))
        $destination = Resolve-JobsScriptLayoutPath (Join-Path $folder.FullName $entry)
        if ($Write) { Copy-Item -LiteralPath $source -Destination $destination -Force }
        if (-not (Test-Path -LiteralPath $destination -PathType Leaf) -or
            (Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $destination).Hash) {
            $different += ($folder.Name + '/' + $entry)
        }
    }
}
if ($different.Count -gt 0) { throw ('基础设施副本不一致：' + ($different -join ', ')) }
Write-Host ('{0} 个独立包的共享基础设施副本一致；原生 COM 安装器按白名单独立维护，业务文件未修改。' -f $packages.Count)

# END JOBS_TERMINAL_STYLE_ORIGINAL_BODY
} finally {
    Stop-JobsTerminalStyle $__jobsTerminalStyleState
}
