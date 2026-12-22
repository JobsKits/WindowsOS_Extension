#requires -Version 5.1
<#
Clean.ps1 | JobsDiskSpaceInfo 独立 Windows 清理
Created by Jobs on 2026年11月15日，星期日.
用途：终端内选择当前用户缓存、历史、失效开发登记、明确工程的构建 App 输出，或 Android 模拟器缓存与鸿蒙模拟器日志；用户缓存默认聚焦首行全选，次行可跳过。
交互：先显示自述，回车后选择扫描范围。多个兼容 DevEco Emulator 支持全选、跳过或逐项勾选。全选行按回车或空格直接提交全部。单项按回车仅勾选或取消，空格提交已勾选项。未勾选时空格取当前行，无匹配且未勾选时等待。←回到上一页，最终范围仍需确认，常规清理仅按空格执行。
影响：点击菜单仅打开本脚本；预览、取消不清理，执行前列范围并等待确认。
恢复：历史、开发快捷方式、AVD 登记和构建 App 先保存可核对备份；缓存直接删除。
失败：开发阶段失败仍进入常规清理；用户缓存确认后已变化或无法复核的项目计入未完成，常规回车只重试仍可处理的失败项，非空或输入结束停止。
保护：按通用工程／依赖／SDK标记、只读内容和扫描预算保留候选，不依赖用户名或环境目录名称。
依赖：保留 .dart_tool、Pub 包与哈希，保护配置在缓存或构建目录内的本机 PUB_CACHE。
暂存：开发 Caches 组可重新选择 npm 下载缓存中符合索引或内容哈希布局的 .JobsClean- 残留。权限不足时保留并报告，不更改访问控制。
范围：无提权、无全盘扫描、无安装软件或 SDK、无外部仓库/原 clean 运行依赖。
#>
[CmdletBinding()]
param([ValidateSet('Interactive', 'Plan')][string]$Mode = 'Interactive',
      [ValidateSet('cache', 'history', 'build-apps', 'avd', 'android-cache', 'harmony-logs', 'shortcuts')][string]$Category = 'cache',
      [string]$ProjectRoot = '',
      [string]$ContextMenuTitle)
# BEGIN JOBS_TERMINAL_STYLE_V1 - session-only colors; no profile or registry changes.
function New-JobsTerminalStyleState {
    if ($PSVersionTable.PSVersion.Major -lt 5) { return @{ JobsTerminalPlainFallback = $true; Before = @{} } }
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT -or $Host.Name -ne 'ConsoleHost') { return $null }
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected -or [Console]::IsErrorRedirected) { return $null }
    if ((Test-Path Env:NO_COLOR) -or $env:TERM -ieq 'dumb' -or $env:PLAIN_OUTPUT -eq '1') { return $null }
    foreach ($key in [Environment]::GetEnvironmentVariables().Keys) {
        if ([string]$key -match '^(?i:SOURCE_?TREE)') { return $null }
    }
    if (-not ('Jobs.ContextMenu.TerminalStyleV1.Native' -as [type])) {
        try {
        Add-Type -ErrorAction Stop -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
namespace Jobs.ContextMenu.TerminalStyleV1 {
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
        public static void Enter(State state, bool textOnly) {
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
                if ((state.OutputMode & 4) == 0) {
                    if (!SetConsoleMode(state.Output,state.OutputMode | 4)) { Plain(state); return; }
                    state.ModeChanged = true;
                }
                if (textOnly) { return; }
                state.Foreground = Console.ForegroundColor; state.Background = Console.BackgroundColor;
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
    return New-Object Jobs.ContextMenu.TerminalStyleV1.Native+State
}
# Guard setup is optional; failure keeps business behavior and the user's original terminal settings.
function Start-JobsTerminalStyle {
    param($State, [switch]$TextOnly)
    if ($State -is [Collections.IDictionary] -and $State.Contains('JobsTerminalPlainFallback')) {
        foreach ($key in @('NO_COLOR', 'PLAIN_OUTPUT', 'FORCE_COLOR', 'CLICOLOR', 'ANSI_COLORS_DISABLED')) {
            $State.Before[$key] = [Environment]::GetEnvironmentVariable($key)
            [Environment]::SetEnvironmentVariable($key, $(if (@('FORCE_COLOR', 'CLICOLOR') -contains $key) { '0' } else { '1' }))
        }
        return
    }
    if ($null -ne $State) { [Jobs.ContextMenu.TerminalStyleV1.Native]::Enter($State, [bool]$TextOnly) }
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
    if ($null -ne $State) { [Jobs.ContextMenu.TerminalStyleV1.Native]::Restore($State) }
}
# END JOBS_TERMINAL_STYLE_V1
$script:CleanLog = $null
# 本轮日志与终端同时输出；不将终端颜色写入日志。
function Write-CleanMessage {
    param([string]$Text, [ConsoleColor]$Color = [ConsoleColor]::Gray)
    if (Test-CleanPromptAnsi) { Write-Host $Text -ForegroundColor $Color }
    else { Write-Host $Text }
    if ($script:CleanLog) { [IO.File]::AppendAllText($script:CleanLog, $Text + [Environment]::NewLine, (New-Object Text.UTF8Encoding($false))) }
}
# 仅在真实交互且宿主明确支持VT时使用ANSI，NO_COLOR只检查是否存在。
function Test-CleanPromptAnsi {
    param([Collections.IDictionary]$Capabilities = $null)
    if ($null -eq $Capabilities) {
        try {
            $environment = [Environment]::GetEnvironmentVariables('Process')
            $Capabilities = @{ HostName = $Host.Name; InputRedirected = [Console]::IsInputRedirected; OutputRedirected = [Console]::IsOutputRedirected;
                               ErrorRedirected = [Console]::IsErrorRedirected; NoColorPresent = $environment.Contains('NO_COLOR');
                               PlainOutput = $env:PLAIN_OUTPUT; Term = $env:TERM; VirtualTerminal = $false; SourceTree = ($env:IS_SOURCETREE_RUNTIME -eq '1') }
            if ($null -ne $Host.UI.PSObject.Properties['SupportsVirtualTerminal']) { $Capabilities.VirtualTerminal = $Host.UI.SupportsVirtualTerminal }
            foreach ($key in $environment.Keys) { if ([string]$key -match '^(?i:SOURCE_?TREE)') { $Capabilities.SourceTree = $true; break } }
        } catch { return $false }
    }
    return ($Capabilities.HostName -eq 'ConsoleHost' -and -not $Capabilities.InputRedirected -and -not $Capabilities.OutputRedirected -and
            -not $Capabilities.ErrorRedirected -and -not $Capabilities.NoColorPresent -and $Capabilities.PlainOutput -ne '1' -and
            $Capabilities.Term -ine 'dumb' -and -not $Capabilities.SourceTree -and $Capabilities.VirtualTerminal)
}
# 选项和分隔符属于同一段询问，读取前恢复终端默认样式。
function Format-CleanPrompt {
    param([string]$Question, [string]$EnterOption = '', [string]$TextOption = '', [bool]$Ansi = $false)
    $prompt = $Question
    if ($EnterOption -ne '' -or $TextOption -ne '') {
        $prompt += '[' + $EnterOption + ' / ' + $TextOption + ']：'
    }
    if (-not $Ansi) { return $prompt }
    $escape = [string][char]27
    return $escape + '[1;31m' + $prompt + $escape + '[0m'
}
# 终端按能力展示询问，日志只追加同一提示的纯文本副本，不负责读取输入。
function Write-CleanPrompt {
    param([string]$Question, [string]$EnterOption = '', [string]$TextOption = '', [switch]$NoNewline)
    $plain = Format-CleanPrompt $Question $EnterOption $TextOption
    if ($script:CleanLog) { [IO.File]::AppendAllText($script:CleanLog, $plain + [Environment]::NewLine, (New-Object Text.UTF8Encoding($false))) }
    $display = Format-CleanPrompt $Question $EnterOption $TextOption -Ansi (Test-CleanPromptAnsi)
    Write-Host $display -NoNewline:$NoNewline
}
# 规范化本机路径，拒绝网络路径、卷根和空路径。
function Get-CleanLocalPath {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path) -or $Path.StartsWith('\\')) { throw '清理范围必须是明确的本机路径。' }
    $full = [IO.Path]::GetFullPath($Path).TrimEnd([IO.Path]::DirectorySeparatorChar)
    if ([string]::IsNullOrWhiteSpace($full) -or $full -eq [IO.Path]::GetPathRoot($full).TrimEnd([IO.Path]::DirectorySeparatorChar)) { throw '不能清理磁盘根目录。' }
    return $full
}
# 不跟随父链或目标的 junction/symlink；不存在仅接受真实的路径缺失。
function Assert-CleanPath {
    param([string]$Path, [string]$Root, [switch]$AllowRoot)
    $full = Get-CleanLocalPath $Path
    $base = Get-CleanLocalPath $Root
    $prefix = $base + [IO.Path]::DirectorySeparatorChar
    if (-not $full.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -and -not ($AllowRoot -and $full.Equals($base, [StringComparison]::OrdinalIgnoreCase))) { throw ('清理路径越界：' + $full) }
    $current = $full
    while ($current) {
        try {
            $attributes = [IO.File]::GetAttributes($current)
            if (($attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw ('拒绝重解析点：' + $current) }
        } catch [IO.FileNotFoundException] { } catch [IO.DirectoryNotFoundException] { }
        $parent = [IO.Path]::GetDirectoryName($current)
        if ($parent -eq $current) { break }
        $current = $parent
    }
    return $full
}
# 只从当前用户标准位置发现缓存和历史，不接受任意 HISTFILE 或工具自定义路径。
function Get-CleanContext {
    $profile = Get-CleanLocalPath ([Environment]::GetFolderPath('UserProfile'))
    $local = Get-CleanLocalPath ([Environment]::GetFolderPath('LocalApplicationData'))
    $roaming = Get-CleanLocalPath ([Environment]::GetFolderPath('ApplicationData'))
    [void](Assert-CleanPath $local $profile)
    [void](Assert-CleanPath $roaming $profile)
    return [pscustomobject]@{ Profile = $profile; Local = $local; Roaming = $roaming; Now = [DateTime]::UtcNow }
}
# 为每个候选建立独立扫描预算；超限保留整项，不输出不完整计划。
function New-CleanScanBudget {
    return @{ Nodes = 0; MaximumNodes = 10000; MaximumDepth = 64; Timer = [Diagnostics.Stopwatch]::StartNew(); MaximumMilliseconds = 5000 }
}
# 只按标准工程、依赖和SDK标记识别，不依赖用户或环境目录的名称。
function Test-CleanDevelopmentMarker {
    param([IO.FileSystemInfo]$Item)
    # 既检查整棵候选内的目录，也保护直接选到依赖树内部的构建输出。
    if ($Item.FullName -match '[\\/](?:\.dart_tool|\.pub-cache|Pub[\\/]Cache|hosted-hashes|hosted[\\/](?:pub\.dev|pub\.dartlang\.org))(?:[\\/]|$)') { return $true }
    if ($Item.PSIsContainer) {
        return ($Item.Name -in @('.git', '.hg', '.svn', 'node_modules', 'Pods', 'PodsManual', '.gradle', 'build', 'DerivedData', '.venv', 'venv', 'site-packages', 'conda-meta') -or
                $Item.Extension -in @('.xcodeproj', '.xcworkspace', '.avd'))
    }
    if ($Item.Name -in @('hardware-qemu.ini', 'userdata-qemu.img', 'userdata-qemu.img.qcow2')) { return $true }
    if ($Item.Name -ieq 'config.ini' -and (
        [IO.Directory]::Exists((Join-Path $Item.DirectoryName 'log')) -or [IO.Directory]::Exists((Join-Path $Item.DirectoryName 'logs'))
    )) { return $true }
    return ($Item.Name -in @('go.mod', 'go.work', 'package.json', 'package-lock.json', 'pnpm-lock.yaml', 'yarn.lock', 'bun.lock', 'bun.lockb',
                            'Cargo.toml', 'Cargo.lock', 'pyproject.toml', 'requirements.txt', 'Pipfile', 'poetry.lock', 'pyvenv.cfg',
                            'pubspec.yaml', 'pubspec.lock', 'Podfile', 'Gemfile', 'CMakeLists.txt', 'Makefile', '.gitmodules', 'package.xml', 'SDKSettings.plist') -or
            $Item.Extension -in @('.csproj', '.fsproj', '.vbproj', '.sln'))
}
# 流式遍历候选且不跟随重解析点；只读、开发标记或预算超限均保留整项。
function Get-CleanTreeRows {
    param([string]$Path, [string]$Base = '', [switch]$Content, [Collections.IDictionary]$Scan = $null, [int]$Depth = 0)
    if (-not $Base) { $Base = $Path }
    if ($null -eq $Scan) { $Scan = New-CleanScanBudget }
    if ($Scan.Nodes -ge $Scan.MaximumNodes -or $Depth -gt $Scan.MaximumDepth -or $Scan.Timer.ElapsedMilliseconds -gt $Scan.MaximumMilliseconds) { throw ('候选安全扫描超出预算，整体保留：' + $Base) }
    $Scan.Nodes++
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw ('候选包含重解析点，保留：' + $Path) }
    if (($item.Attributes -band [IO.FileAttributes]::ReadOnly) -ne 0) { throw ('候选包含只读内容，整体保留：' + $Path) }
    if (Test-CleanDevelopmentMarker $item) { throw ('候选包含工程、依赖或SDK标记，整体保留：' + $Path) }
    $relative = $item.FullName.Substring($Base.Length)
    $attributes = [int]$item.Attributes
    # 暂存根使用点前缀；部分文件系统由文件名推导 Hidden，不代表实体内容变化。
    if ($relative -eq '') { $attributes = $attributes -band (-bnot ([int][IO.FileAttributes]::Hidden -bor [int][IO.FileAttributes]::Normal)) }
    $digest = ''
    if ($Content -and -not $item.PSIsContainer) { $digest = (Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256 -ErrorAction Stop).Hash }
    if ($Scan.Timer.ElapsedMilliseconds -gt $Scan.MaximumMilliseconds) { throw ('候选安全扫描超出时间预算，整体保留：' + $Base) }
    [pscustomobject]@{ Path = $relative; Directory = $item.PSIsContainer; Length = $(if ($item.PSIsContainer) { 0 } else { $item.Length }); Modified = $item.LastWriteTimeUtc.Ticks; Created = $item.CreationTimeUtc.Ticks; Attributes = $attributes; Hash = $digest }
    if ($item.PSIsContainer) {
        foreach ($childPath in [IO.Directory]::EnumerateFileSystemEntries($Path)) {
            Get-CleanTreeRows $childPath $Base -Content:$Content -Scan $Scan -Depth ($Depth + 1)
        }
    }
}
# 暂存时原来的 content-v2 或 index-v5 名称已丢失，要求整棵树符合其中一种布局。
function Test-CleanNpmStage {
    param([object[]]$Rows)
    $layout = ''
    $hasFile = $false
    foreach ($row in $Rows) {
        $relative = $row.Path.Replace([IO.Path]::DirectorySeparatorChar, [char]'/')
        if ($relative -eq '') {
            if (-not $row.Directory) { return $false }
            continue
        }
        if ($relative -cmatch '^/sha512(?:/|\z)') {
            if ($layout -eq 'index') { return $false }
            $layout = 'content'
            if ($row.Directory) {
                if ($relative -cnotmatch '^/sha512(?:/[0-9a-f]{2}){0,2}\z') { return $false }
            } elseif ($relative -cnotmatch '^/sha512(?:/[0-9a-f]{2}){2}/[0-9a-f]{124}\z') { return $false }
        } else {
            if ($layout -eq 'content') { return $false }
            $layout = 'index'
            if ($row.Directory) {
                if ($relative -cnotmatch '^(?:/[0-9a-f]{2}){1,2}\z') { return $false }
            } elseif ($relative -cnotmatch '^(?:/[0-9a-f]{2}){2}/[0-9a-f]{60}\z') { return $false }
        }
        if (-not $row.Directory) { $hasFile = $true }
    }
    return $hasFile
}
# 用相对内容与元数据快照复检候选，根目录更名不会使内容比较失效。
function Get-CleanStamp {
    param([string]$Path, [switch]$Content, [switch]$NpmStage)
    # 自定义缓存名可能没有任何开发标记，候选与缓存同名、互为父子时均保留。
    if ($env:PUB_CACHE -and (Test-CleanSimulatorAbsolutePath $env:PUB_CACHE)) {
        $cache = (Get-CleanLocalPath $env:PUB_CACHE) + [IO.Path]::DirectorySeparatorChar
        $candidate = (Get-CleanLocalPath $Path) + [IO.Path]::DirectorySeparatorChar
        if ($candidate.StartsWith($cache, [StringComparison]::OrdinalIgnoreCase) -or
            $cache.StartsWith($candidate, [StringComparison]::OrdinalIgnoreCase)) {
            throw ('候选与 PUB_CACHE 重叠，整体保留：' + $Path)
        }
    }
    $rows = @(Get-CleanTreeRows $Path -Content:$Content | Sort-Object Path)
    if ($NpmStage -and -not (Test-CleanNpmStage $rows)) { throw ('无法确认 npm 缓存暂存目录，保留：' + $Path) }
    if ($Content) { return (ConvertTo-Json -InputObject @($rows | Select-Object Path, Directory, Length, Hash) -Depth 4 -Compress) }
    return (ConvertTo-Json -InputObject $rows -Depth 4 -Compress)
}
# 只收录存在且全树安全的候选；缺失、被占用或链接都不会变成删除目标。
function Add-CleanCandidate {
    param($Entries, $Notes, [string]$Path, [string]$Root, [bool]$Backup, [string]$MissingTarget = '', $Simulator = $null, [switch]$NpmStage)
    try {
        $full = Assert-CleanPath $Path $Root
        if (-not [IO.File]::Exists($full) -and -not [IO.Directory]::Exists($full)) { return }
        $stamp = Get-CleanStamp $full -NpmStage:$NpmStage
        $Entries.Add([pscustomobject]@{ Path = $full; Root = (Get-CleanLocalPath $Root); Backup = $Backup; Stamp = $stamp; MissingTarget = $MissingTarget; Simulator = $Simulator })
    } catch { $Notes.Add($_.Exception.Message) }
}
# 只检查用户明确选择的 Flutter 工程的标准 Windows runner 输出。
function Get-CleanBuildApps {
    param([string]$Root)
    $full = Get-CleanLocalPath $Root
    [void](Assert-CleanPath $full $full -AllowRoot)
    $pubspec = Join-Path $full 'pubspec.yaml'
    [void](Assert-CleanPath $pubspec $full)
    if (-not [IO.File]::Exists($pubspec) -or -not [IO.Directory]::Exists((Join-Path $full 'lib')) -or
        [IO.File]::ReadAllText($pubspec) -notmatch '(?m)^\s+sdk:\s*flutter\s*(?:#.*)?$') { throw '仅支持明确选择的 Flutter 根工程；没有匹配时保留全部文件。' }
    foreach ($architecture in @('x64', 'arm64', 'x86')) {
        foreach ($configuration in @('Debug', 'Profile', 'Release')) {
            $path = Join-Path $full ('build/windows/' + $architecture + '/runner/' + $configuration)
            [void](Assert-CleanPath $path $full)
            if ([IO.Directory]::Exists($path) -and @(Get-ChildItem -LiteralPath $path -File -Filter '*.exe' -ErrorAction Stop).Count -gt 0) { $path }
        }
    }
}
# Android 仅清除默认 AVD 集中、实体目录确实缺失的精确 .ini 登记。
function Get-CleanOrphanAvd {
    param($Context)
    $root = Join-Path $Context.Profile '.android/avd'
    [void](Assert-CleanPath $root $Context.Profile)
    if (-not [IO.Directory]::Exists($root)) { return }
    foreach ($file in @(Get-ChildItem -LiteralPath $root -File -Filter '*.ini' -ErrorAction Stop)) {
        if ($file.BaseName -notmatch '^[A-Za-z0-9][A-Za-z0-9_.-]*$') { continue }
        [void](Assert-CleanPath $file.FullName $root)
        $lines = @([IO.File]::ReadAllLines($file.FullName) | Where-Object { $_ -cmatch '^path=' })
        $expected = Join-Path $root ($file.BaseName + '.avd')
        if ($lines.Count -ne 1) { continue }
        $actual = Get-CleanLocalPath $lines[0].Substring(5)
        if (-not $actual.Equals((Get-CleanLocalPath $expected), [StringComparison]::OrdinalIgnoreCase)) { continue }
        [void](Assert-CleanPath $expected $root)
        if (-not [IO.Directory]::Exists($expected) -and -not [IO.File]::Exists($expected)) { $file.FullName }
    }
}
# Android 仅用默认用户设备集，遇到其它 AVD 位置配置时保留本组。
function Get-CleanAndroidCacheRoot {
    param($Context)
    $android = Join-Path $Context.Profile '.android'
    $root = Join-Path $android 'avd'
    foreach ($setting in @{
        ANDROID_AVD_HOME = $root; ANDROID_USER_HOME = $android
        ANDROID_EMULATOR_HOME = $android; ANDROID_SDK_HOME = $Context.Profile
    }.GetEnumerator()) {
        $value = [Environment]::GetEnvironmentVariable($setting.Key)
        if ($value -and (-not (Test-CleanSimulatorAbsolutePath $value) -or (Get-CleanLocalPath $value) -ine $setting.Value)) {
            throw ('检测到自定义 ' + $setting.Key + '，保留 Android 模拟器缓存。')
        }
    }
    return Assert-CleanPath $root $Context.Profile
}

function Assert-CleanAndroidStopped {
    if (@(Get-Process -ErrorAction Stop | Where-Object { $_.ProcessName -match '^(?:emulator(?:-.*)?|qemu(?:-.*)?)$' }).Count) {
        throw '检测到正在运行的 Emulator / QEMU；请退出模拟器后重新选择，缓存保留。'
    }
}

# Windows 的 C:relative 和 \relative 也是 IsPathRooted，清理范围只接受完整路径。
function Test-CleanSimulatorAbsolutePath {
    param([string]$Path)
    if ($Path -match '[\x00-\x1f]') { return $false }
    if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
        return $Path -match '^[A-Za-z]:[\\/][^:]*$'
    }
    return $Path.StartsWith('/')
}

# x86 可能把快照状态写入 cache 镜像；检查 QCOW2 文件头的内部快照计数。
function Assert-CleanAndroidCacheImage {
    param([string]$Path, [switch]$RequireQcow)
    $stream = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    $reader = New-Object IO.BinaryReader($stream)
    try {
        $header = $reader.ReadBytes(72)
        if ($header.Length -ge 4 -and [BitConverter]::ToString($header, 0, 4) -ceq '51-46-49-FB') {
            if ($header.Length -ne 72 -or [BitConverter]::ToString($header, 4, 4) -cnotin @('00-00-00-02', '00-00-00-03') -or
                [BitConverter]::ToString($header, 60, 12) -cne '00-00-00-00-00-00-00-00-00-00-00-00') { throw ('Android 缓存镜像可能含内部快照或格式未知，保留：' + $Path) }
        } elseif ($RequireQcow) {
            throw ('Android QCOW2 缓存镜像格式未知，保留：' + $Path)
        }
    } finally { $reader.Dispose() }
}

function Get-CleanAndroidCacheIdentity {
    param([string]$Root, [string]$Registration)
    [void](Assert-CleanPath $Registration $Root)
    $name = [IO.Path]::GetFileNameWithoutExtension($Registration)
    if ($name -notmatch '^[A-Za-z0-9][A-Za-z0-9_.-]*$') { return }
    $device = Assert-CleanPath (Join-Path $Root ($name + '.avd')) $Root
    $config = Assert-CleanPath (Join-Path $device 'config.ini') $device
    if (-not [IO.File]::Exists($config)) { return }
    $target = @([IO.File]::ReadAllLines($Registration) | Where-Object { $_ -cmatch '^path=' })
    if ($target.Count -ne 1 -or -not (Test-CleanSimulatorAbsolutePath $target[0].Substring(5)) -or
        (Get-CleanLocalPath $target[0].Substring(5)) -ine $device) { return }
    $snapshots = Assert-CleanPath (Join-Path $device 'snapshots') $device
    $locksOrSnapshots = @(Get-ChildItem -LiteralPath $device -Force -ErrorAction Stop | Where-Object {
        $_.Name -match '(?:\.lock(?:[.-].*)?$|^snapshots?\.img(?:\.qcow2)?$|^snapshot\.pb$)' -and
        -not ($_.Name -ieq 'multiinstance.lock' -and -not $_.PSIsContainer -and $_.Length -eq 0 -and
              ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0)
    })
    if ($locksOrSnapshots.Count -or
        [IO.File]::Exists($snapshots) -or ([IO.Directory]::Exists($snapshots) -and @(Get-ChildItem -LiteralPath $snapshots -Force -ErrorAction Stop | Select-Object -First 1).Count)) {
        throw ('Android AVD 有锁或已保存快照，保留缓存：' + $device)
    }
    $identity = @((Get-FileHash -LiteralPath $Registration -Algorithm SHA256).Hash)
    foreach ($filename in @('config.ini', 'hardware-qemu.ini')) {
        $file = Assert-CleanPath (Join-Path $device $filename) $device
        if (-not [IO.File]::Exists($file)) { continue }
        foreach ($line in [IO.File]::ReadAllLines($file)) {
            if ($line -notmatch '^\s*([^#;][^=]*)=(.*)$') { continue }
            $key = $Matches[1].Trim()
            $value = $Matches[2].Trim()
            if ($key -ieq 'AvdId' -and $value -ine $name) { return }
            if ($key -ieq 'disk.cachePartition.path' -and $value) {
                if (Test-CleanSimulatorAbsolutePath $value) { $value = Get-CleanLocalPath $value }
                if ($value -notin @('cache.img', 'cache.img.qcow2', (Join-Path $device 'cache.img'), (Join-Path $device 'cache.img.qcow2'))) {
                    throw ('Android AVD 配置了自定义缓存位置，保留：' + $device)
                }
            } elseif ($value -match '(?:^|[\\/])cache\.img(?:\.qcow2)?$') {
                throw ('Android AVD 配置将缓存名用于其它用途，保留：' + $device)
            }
        }
        $identity += (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
    }
    $candidate = ''
    foreach ($filename in @('cache.img', 'cache.img.qcow2')) {
        $file = Assert-CleanPath (Join-Path $device $filename) $device
        if ([IO.Directory]::Exists($file)) { throw ('Android 缓存路径不是普通文件，保留：' + $file) }
        if ([IO.File]::Exists($file)) {
            Assert-CleanAndroidCacheImage $file -RequireQcow:($filename -ceq 'cache.img.qcow2')
            $candidate = $file
        }
    }
    # 先处理 QCOW2 覆盖层，避免删除仍被覆盖层引用的底层 cache.img。
    return [pscustomobject]@{ Device = $device; Candidate = $candidate; Identity = $identity -join '|' }
}

# Harmony 仅执行帮助和只读实例清单；关闭 stdin 防止工具自行进入交互。
function Invoke-CleanHarmonyQuery {
    param([string]$Emulator, [ValidateSet('-help', '-list -details')][string]$Arguments)
    $start = New-Object Diagnostics.ProcessStartInfo
    $start.FileName = $Emulator
    $start.WorkingDirectory = [IO.Path]::GetDirectoryName($Emulator)
    $start.Arguments = $Arguments
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardOutputEncoding = New-Object Text.UTF8Encoding($false)
    $process = [Diagnostics.Process]::Start($start)
    try {
        $process.StandardInput.Close()
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        if (-not $process.WaitForExit(15000)) { throw 'DevEco Emulator 查询超时，日志保留。' }
        if (-not $stdout.Wait(2000) -or -not $stderr.Wait(2000) -or $process.ExitCode -ne 0) {
            throw ('DevEco Emulator 查询失败，退出码：' + $process.ExitCode + '；日志保留。')
        }
        $output = ($stdout.Result -replace '\x1b\[[0-?]*[ -/]*[@-~]', '').TrimStart([char]0xfeff).Trim()
        if ($Arguments -ceq '-list -details' -and -not [string]::IsNullOrWhiteSpace($stderr.Result)) { throw 'DevEco Emulator 实例查询返回异常，日志保留。' }
        return $output
    } finally {
        if (-not $process.HasExited) { $process.Kill() }
        $process.Dispose()
    }
}

# 仅补充本用户安装的 Jobs 模拟器工具，缺失或路径不安全时保留通用来源。
function Get-CleanPrivateEmulator {
    param($Context)
    try {
        $tools = Join-Path $Context.Local 'Jobs/HarmonySimulator/tools'
        if (-not [IO.Directory]::Exists($tools)) { return }
        [void](Assert-CleanPath $tools $Context.Profile)
        foreach ($folder in Get-ChildItem -LiteralPath $tools -Directory -Filter 'clt-*' -ErrorAction Stop) {
            $file = Join-Path $folder.FullName 'emulator/Emulator.exe'
            if ([IO.File]::Exists($file)) { Assert-CleanPath $file $Context.Profile }
        }
    } catch [Management.Automation.PipelineStoppedException] { throw }
    catch { return }
}

function Get-CleanHarmonyEmulator {
    param($Context, [switch]$ListCompatible)
    $candidates = @()
    $required = $env:HARMONY_EMULATOR_BIN
    if ($required) {
        $candidates = @($required)
    } else {
        $toolHome = $env:DEVECO_STUDIO_HOME
        if (-not $toolHome) { $toolHome = $env:TOOL_HOME }
        if ($toolHome) {
            $required = $toolHome
            $candidates = @(Join-Path $toolHome 'tools/emulator/Emulator.exe'; Join-Path $toolHome 'emulator/Emulator.exe')
        } else {
            foreach ($base in @($env:ProgramFiles, [Environment]::GetEnvironmentVariable('ProgramFiles(x86)')) | Where-Object { $_ }) {
                $candidates += Join-Path $base 'Huawei/DevEco Studio/tools/emulator/Emulator.exe'
                $candidates += Join-Path $base 'Huawei/DevEcoStudio/tools/emulator/Emulator.exe'
            }
            $candidates += @(Get-CleanPrivateEmulator $Context) # 移植时可注释此行。
            $candidates += @(Get-Command Emulator.exe -CommandType Application -All -ErrorAction SilentlyContinue | ForEach-Object { $_.Source })
        }
    }
    if ($required -and -not (Test-CleanSimulatorAbsolutePath $required)) { throw '显式 DevEco Emulator 配置必须是本机绝对路径。' }
    $compatible = @(foreach ($candidate in $candidates | Select-Object -Unique) {
        if (-not (Test-CleanSimulatorAbsolutePath $candidate) -or [IO.Path]::GetFileName($candidate) -ine 'Emulator.exe' -or -not [IO.File]::Exists($candidate)) { continue }
        try {
            $full = Assert-CleanPath $candidate ([IO.Path]::GetDirectoryName($candidate))
            $help = Invoke-CleanHarmonyQuery $full '-help'
            if ($help -cmatch '(?<![A-Za-z0-9_-])-list(?![A-Za-z0-9_-])' -and $help -cmatch '(?<![A-Za-z0-9_-])-details(?![A-Za-z0-9_-])' -and $help -cmatch '(?<![A-Za-z0-9_-])-imageList(?![A-Za-z0-9_-])') { $full }
        } catch [Management.Automation.PipelineStoppedException] { throw }
        catch { continue }
    })
    if ($compatible.Count -eq 0) { throw '未找到具备实例详情能力的 DevEco Emulator，请检查现有 DevEco 或 HARMONY_EMULATOR_BIN。' }
    if ($compatible.Count -gt 1 -and -not $ListCompatible) {
        throw '发现多个兼容 DevEco Emulator，请进入交互选择或用 HARMONY_EMULATOR_BIN 指定一个。'
    }
    return $compatible
}

# 只接受 DevEco 实例自身的 log / logs 目录，保留共享目录、镜像和实例目录。
function Get-CleanHarmonyLogTargets {
    param([string]$Emulator, $Notes)
    $Emulator = Assert-CleanPath $Emulator ([IO.Path]::GetDirectoryName($Emulator))
    if (-not [IO.File]::Exists($Emulator)) { throw ('DevEco Emulator 已不可用，日志保留：' + $Emulator) }
    $text = Invoke-CleanHarmonyQuery $Emulator '-list -details'
    if ($text -ceq '[Empty]') { return }
    if (-not ($text.StartsWith('[') -or $text.StartsWith('{'))) { throw 'DevEco Emulator 实例详情格式未知，日志保留。' }
    $records = @($text | ConvertFrom-Json -ErrorAction Stop)
    $targets = @(foreach ($record in $records) {
        foreach ($field in @('name', 'uuid', 'instancePath', 'logPath', 'isRunning')) {
            if ($null -eq $record -or $null -eq $record.PSObject.Properties[$field]) { throw ('DevEco 实例详情缺少 ' + $field + '，日志保留。') }
        }
        foreach ($field in @('name', 'uuid', 'instancePath')) {
            if ($record.$field -isnot [string] -or [string]::IsNullOrWhiteSpace($record.$field) -or $record.$field -match '[\x00-\x1f]') { throw ('DevEco 实例详情字段不可靠：' + $field) }
        }
        if (-not (Test-CleanSimulatorAbsolutePath $record.instancePath) -or ($record.logPath -and
            ($record.logPath -isnot [string] -or -not (Test-CleanSimulatorAbsolutePath $record.logPath)))) { throw 'DevEco 实例或日志路径不可靠，日志保留。' }
        if ($record.isRunning -isnot [bool] -and ($record.isRunning -isnot [string] -or $record.isRunning -cnotin @('true', 'false'))) { throw 'DevEco 实例缺少可靠的运行状态，日志保留。' }
        $logs = ''
        if ($record.logPath) { $logs = Get-CleanLocalPath $record.logPath }
        foreach ($field in @('configPath', 'sdkPath', 'imageRoot')) {
            $value = $record.PSObject.Properties[$field]
            if (-not $logs -or $null -eq $value -or -not $value.Value) { continue }
            if ($value.Value -isnot [string] -or -not (Test-CleanSimulatorAbsolutePath $value.Value)) { throw ('DevEco 实例详情字段不可靠：' + $field) }
            $other = Get-CleanLocalPath $value.Value
            $separator = [IO.Path]::DirectorySeparatorChar
            if ($other -ieq $logs -or $other.StartsWith($logs + $separator, [StringComparison]::OrdinalIgnoreCase) -or
                ($field -ne 'configPath' -and $logs.StartsWith($other + $separator, [StringComparison]::OrdinalIgnoreCase))) {
                throw ('DevEco 日志范围与配置、SDK 或镜像目录重叠，保留：' + $logs)
            }
        }
        [pscustomobject]@{
            Name = $record.name; Uuid = $record.uuid
            Device = Get-CleanLocalPath $record.instancePath; Logs = $logs
            Running = ($record.isRunning -is [bool] -and $record.isRunning) -or ($record.isRunning -is [string] -and $record.isRunning -ceq 'true')
        }
    })
    foreach ($target in $targets) {
        if ($target.Running) { $Notes.Add('鸿蒙模拟器运行中，日志保留：' + $target.Name); continue }
        if (-not $target.Logs) { $Notes.Add('DevEco 未报告日志位置，保留：' + $target.Name); continue }
        if (@($targets | Where-Object { $_.Logs -ieq $target.Logs -or $_.Device -ieq $target.Device -or $_.Uuid -ieq $target.Uuid -or $_.Name -ieq $target.Name }).Count -ne 1 -or
            [IO.Path]::GetDirectoryName($target.Logs) -ine $target.Device -or [IO.Path]::GetFileName($target.Logs) -inotmatch '^logs?$' -or
            [IO.Path]::GetFileName($target.Device) -cne $target.Name) {
            $Notes.Add('无法确认独立鸿蒙实例日志目录，保留：' + $target.Logs)
            continue
        }
        try {
            [void](Assert-CleanPath $target.Logs $target.Device)
            $config = Assert-CleanPath (Join-Path $target.Device 'config.ini') $target.Device
            if ([IO.Directory]::Exists($target.Logs) -and [IO.File]::Exists($config)) {
                $configText = [IO.File]::ReadAllText($config)
                $names = @([regex]::Matches($configText, '(?m)^name=([^\r\n]*)\r?$'))
                if ($names.Count -ne 1 -or $names[0].Groups[1].Value -cne $target.Name) {
                    $Notes.Add('鸿蒙实例配置名称不一致，日志保留：' + $config)
                    continue
                }
                $target | Add-Member -NotePropertyName Identity -NotePropertyValue (Get-FileHash -LiteralPath $config -Algorithm SHA256).Hash
                $target
            }
        } catch { $Notes.Add($_.Exception.Message) }
    }
}

# 只匹配开发输出中的目标；正常应用路径、未知路径和启动参数均不参与。
function Test-CleanDevelopmentTarget {
    param([string]$Path, [string]$Profile)
    try { $full = Assert-CleanPath $Path $Profile } catch { return $false }
    return $full -match '(?i)[\\/]build[\\/]windows[\\/](x64|arm64|x86)[\\/]runner[\\/](Debug|Profile|Release)[\\/][^\\/]+\.exe$'
}
# Windows 没有 LaunchServices；仅备份并移除目标已缺失的用户开发快捷方式。
function Get-CleanStaleShortcuts {
    param($Context)
    $root = Join-Path $Context.Roaming 'Microsoft/Windows/Start Menu/Programs'
    [void](Assert-CleanPath $root $Context.Profile)
    if (-not [IO.Directory]::Exists($root)) { return }
    $shell = New-Object -ComObject WScript.Shell
    try {
        # 先校验树再递归枚举；不扫描公用 Start Menu 或桌面其它文件。
        [void](Get-CleanStamp $root)
        foreach ($file in @(Get-ChildItem -LiteralPath $root -Recurse -File -Filter '*.lnk' -ErrorAction Stop)) {
            $shortcut = $shell.CreateShortcut($file.FullName)
            try { $target = [string]$shortcut.TargetPath } finally { if ([Runtime.InteropServices.Marshal]::IsComObject($shortcut)) { [void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($shortcut) } }
            if ((Test-CleanDevelopmentTarget $target $Context.Profile) -and -not [IO.File]::Exists($target) -and -not [IO.Directory]::Exists($target)) { [pscustomobject]@{ Path = $file.FullName; Target = $target } }
        }
    } finally { if ([Runtime.InteropServices.Marshal]::IsComObject($shell)) { [void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($shell) } }
}
# 各类别只生成准确清单，读取不创建日志、备份或修改文件。
function Get-CleanPlan {
    param($Context, [string]$Kind, [string]$Project = '',
          [string[]]$HarmonyEmulators)
    $entries = New-Object 'Collections.Generic.List[object]'
    $notes = New-Object 'Collections.Generic.List[string]'
    switch ($Kind) {
        'cache' {
            $temp = Join-Path $Context.Local 'Temp'
            $roots = @($temp)
            foreach ($root in $roots) {
                try {
                    [void](Assert-CleanPath $root $Context.Profile)
                    if (-not [IO.Directory]::Exists($root)) { continue }
                    foreach ($child in @(Get-ChildItem -LiteralPath $root -Force -ErrorAction Stop)) {
                        if ($child.Name -like '.JobsClean-*') { continue }
                        if ($root -eq $temp -and $child.LastWriteTimeUtc -ge $Context.Now.AddDays(-7)) { continue }
                        Add-CleanCandidate $entries $notes $child.FullName $root $false
                    }
                } catch { $notes.Add($_.Exception.Message) }
            }
        }
        'dev-caches' {
            $npmRoot = Join-Path $Context.Local 'npm-cache/_cacache'
            foreach ($root in @((Join-Path $Context.Local 'D3DSCache'), (Join-Path $Context.Local 'pip/Cache'),
                               $npmRoot, (Join-Path $Context.Local 'NuGet/v3-cache'))) {
                try {
                    [void](Assert-CleanPath $root $Context.Profile)
                    if (-not [IO.Directory]::Exists($root)) { continue }
                    foreach ($child in @(Get-ChildItem -LiteralPath $root -Force -ErrorAction Stop)) {
                        if ($child.Name -like '.JobsClean-*') {
                            if ($root -ceq $npmRoot -and $child.PSIsContainer -and $child.Name -cmatch '^\.JobsClean-[0-9a-f]{32}\z') {
                                Add-CleanCandidate $entries $notes $child.FullName $root $false -NpmStage
                            }
                            continue
                        }
                        Add-CleanCandidate $entries $notes $child.FullName $root $false
                    }
                } catch { $notes.Add($_.Exception.Message) }
            }
        }
        'history' {
            foreach ($relative in @('Microsoft/Windows/PowerShell/PSReadLine/ConsoleHost_history.txt', 'Microsoft/PowerShell/PSReadLine/ConsoleHost_history.txt')) {
                Add-CleanCandidate $entries $notes (Join-Path $Context.Roaming $relative) $Context.Roaming $true
            }
        }
        'build-apps' { foreach ($path in @(Get-CleanBuildApps $Project)) { Add-CleanCandidate $entries $notes $path $Project $true } }
        'archives' {
            # 发行包不是普通缓存；只列明确工程标准输出中的实际 APK/AAB，逐项备份。
            [void]@(Get-CleanBuildApps $Project)
            foreach ($relative in @('build/app/outputs/apk', 'build/app/outputs/bundle')) {
                $root = Join-Path $Project $relative
                [void](Assert-CleanPath $root $Project)
                if (-not [IO.Directory]::Exists($root)) { continue }
                [void](Get-CleanStamp $root)
                foreach ($file in @(Get-ChildItem -LiteralPath $root -File -Recurse -ErrorAction Stop | Where-Object { $_.Extension -in @('.apk', '.aab') })) {
                    Add-CleanCandidate $entries $notes $file.FullName $Project $true
                }
            }
        }
        'avd' {
            foreach ($path in @(Get-CleanOrphanAvd $Context)) {
                $target = Join-Path ([IO.Path]::GetDirectoryName($path)) ([IO.Path]::GetFileNameWithoutExtension($path) + '.avd')
                Add-CleanCandidate $entries $notes $path (Join-Path $Context.Profile '.android/avd') $true $target
            }
        }
        'android-cache' {
            try {
                $root = Get-CleanAndroidCacheRoot $Context
                if ([IO.Directory]::Exists($root)) {
                    Assert-CleanAndroidStopped
                    foreach ($file in Get-ChildItem -LiteralPath $root -File -Filter '*.ini' -ErrorAction Stop) {
                        try {
                            $device = Get-CleanAndroidCacheIdentity $root $file.FullName
                            if ($null -eq $device -or -not $device.Candidate) { continue }
                            $guard = [pscustomobject]@{
                                Platform = 'Android'; Profile = $Context.Profile; Root = $root
                                Registration = $file.FullName; Identity = $device.Identity
                            }
                            Add-CleanCandidate $entries $notes $device.Candidate $device.Device $false -Simulator $guard
                        } catch [Management.Automation.PipelineStoppedException] { throw }
                        catch { $notes.Add($_.Exception.Message) }
                    }
                }
            } catch [Management.Automation.PipelineStoppedException] { throw }
            catch { $notes.Add($_.Exception.Message) }
        }
        'harmony-logs' {
            try {
                if (-not $HarmonyEmulators) { $HarmonyEmulators = @(Get-CleanHarmonyEmulator $Context) }
                $paths = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
                foreach ($emulator in $HarmonyEmulators) {
                    try {
                        foreach ($device in @(Get-CleanHarmonyLogTargets $emulator $notes)) {
                            $guard = [pscustomobject]@{ Platform = 'HarmonyOS'; Emulator = $emulator; Device = $device }
                            foreach ($file in Get-ChildItem -LiteralPath $device.Logs -Force -File -ErrorAction Stop) {
                                if ($file.Name -notmatch '\.log(?:\.[0-9]+)?$' -or $paths.Contains($file.FullName)) { continue }
                                $currentCount = $entries.Count
                                Add-CleanCandidate $entries $notes $file.FullName $device.Logs $false -Simulator $guard
                                if ($entries.Count -gt $currentCount) { [void]$paths.Add($file.FullName) }
                            }
                        }
                    } catch [Management.Automation.PipelineStoppedException] { throw }
                    catch [OperationCanceledException] { throw }
                    catch { $notes.Add($emulator + '：' + $_.Exception.Message) }
                }
            } catch [Management.Automation.PipelineStoppedException] { throw }
            catch [OperationCanceledException] { throw }
            catch { $notes.Add($_.Exception.Message) }
        }
        'shortcuts' { foreach ($link in @(Get-CleanStaleShortcuts $Context)) { Add-CleanCandidate $entries $notes $link.Path $Context.Profile $true $link.Target } }
        default { throw '未知清理类别。' }
    }
    return [pscustomobject]@{ Kind = $Kind; Project = $Project; Entries = @($entries.ToArray() | Sort-Object Path); Notes = @($notes.ToArray()) }
}
# 复制可恢复项目且不跟随链接；备份完整性由调用方内容摘要核验。
function Copy-CleanTree {
    param([string]$Source, [string]$Destination)
    $item = Get-Item -LiteralPath $Source -Force -ErrorAction Stop
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw '备份时出现重解析点，保留源文件。' }
    if ($item.PSIsContainer) {
        [void][IO.Directory]::CreateDirectory($Destination)
        foreach ($child in @(Get-ChildItem -LiteralPath $Source -Force -ErrorAction Stop)) { Copy-CleanTree $child.FullName (Join-Path $Destination $child.Name) }
    } else { [IO.File]::Copy($Source, $Destination, $false) }
}
# 删除已暂存且复检过的精确候选，任何新增重解析点都会使本项失败并保留。
function Remove-CleanTree {
    param([string]$Path)
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw ('删除前发现重解析点，保留：' + $Path) }
    if ($item.PSIsContainer) {
        foreach ($child in @(Get-ChildItem -LiteralPath $Path -Force -ErrorAction Stop)) { Remove-CleanTree $child.FullName }
        [IO.Directory]::Delete($Path)
    } else { [IO.File]::Delete($Path) }
}
# 在单项暂存前后复核模拟器的运行状态与登记，不依赖上次扫描结果。
function Assert-CleanSimulatorEntry {
    param($Entry, [string]$StagedPath = '')
    $guard = $Entry.Simulator
    if ($null -eq $guard) { return }
    if ($guard.Platform -ceq 'Android') {
        Assert-CleanAndroidStopped
        if ((Get-CleanAndroidCacheRoot $guard) -ine $guard.Root) { throw 'Android AVD 根目录已变化，缓存保留。' }
        $current = Get-CleanAndroidCacheIdentity $guard.Root $guard.Registration
        if ($null -eq $current -or $current.Device -ine $Entry.Root -or $current.Identity -cne $guard.Identity) { throw 'Android AVD 登记或配置已变化，缓存保留。' }
        if (-not $StagedPath -and $current.Candidate -ine $Entry.Path) { throw 'Android AVD 缓存覆盖层已变化，缓存保留。' }
        if ($StagedPath) {
            if ($current.Candidate -and ($Entry.Path -notmatch '\.qcow2$' -or $current.Candidate -match '\.qcow2$')) {
                throw '暂存后出现另一层 Android 模拟器缓存，保留。'
            }
            Assert-CleanAndroidCacheImage $StagedPath -RequireQcow:($Entry.Path -match '\.qcow2$')
        }
    } else {
        $notes = New-Object 'Collections.Generic.List[string]'
        $current = @(Get-CleanHarmonyLogTargets $guard.Emulator $notes | Where-Object { $_.Uuid -ceq $guard.Device.Uuid })
        if ($current.Count -ne 1 -or (ConvertTo-Json -InputObject $current[0] -Compress) -cne (ConvertTo-Json -InputObject $guard.Device -Compress)) {
            throw '鸿蒙实例身份、日志目录或运行状态已变化，日志保留。'
        }
    }
}

# 单项先复检、按需备份、同父目录更名暂存；范围变化/备份失败不删源。
function Invoke-CleanEntry {
    param($Entry, [string]$BackupRoot)
    [void](Assert-CleanPath $Entry.Path $Entry.Root)
    if ((Get-CleanStamp $Entry.Path) -cne $Entry.Stamp) {
        Write-Error -ErrorId JobsCleanStampChanged -Category InvalidData -ErrorAction Stop -Message ('候选发生变化，保留：' + $Entry.Path)
    }
    Assert-CleanSimulatorEntry $Entry
    if ($Entry.MissingTarget) {
        [void](Assert-CleanPath $Entry.MissingTarget $Entry.Root)
        if ([IO.File]::Exists($Entry.MissingTarget) -or [IO.Directory]::Exists($Entry.MissingTarget)) { throw '登记目标已经恢复，保留登记。' }
    }
    if ($Entry.Backup) {
        [void](Assert-CleanPath $BackupRoot $BackupRoot -AllowRoot)
        $destination = Join-Path $BackupRoot ([guid]::NewGuid().ToString('N'))
        $content = Get-CleanStamp $Entry.Path -Content
        [void][IO.Directory]::CreateDirectory($BackupRoot)
        Copy-CleanTree $Entry.Path $destination
        if ((Get-CleanStamp $destination -Content) -cne $content -or (Get-CleanStamp $Entry.Path) -cne $Entry.Stamp) { throw '备份或源内容复核失败，保留源文件。' }
        [IO.File]::WriteAllText(($destination + '.restore.json'), (ConvertTo-Json @{ OriginalPath = $Entry.Path; BackupPath = $destination; Created = [DateTime]::UtcNow } -Depth 3), (New-Object Text.UTF8Encoding($false)))
        Write-CleanMessage ('可恢复备份：' + $destination)
    }
    if ($Entry.MissingTarget) {
        [void](Assert-CleanPath $Entry.MissingTarget $Entry.Root)
        if ([IO.File]::Exists($Entry.MissingTarget) -or [IO.Directory]::Exists($Entry.MissingTarget)) { throw '备份后登记目标恢复，保留登记。' }
    }
    $stage = Join-Path ([IO.Path]::GetDirectoryName($Entry.Path)) ('.JobsClean-' + [guid]::NewGuid().ToString('N'))
    Move-Item -LiteralPath $Entry.Path -Destination $stage -ErrorAction Stop
    try {
        [void](Assert-CleanPath $stage $Entry.Root)
        if ((Get-CleanStamp $stage) -cne $Entry.Stamp) {
            Write-Error -ErrorId JobsCleanStampChanged -Category InvalidData -ErrorAction Stop -Message '暂存后候选发生变化，停止删除。'
        }
        Assert-CleanSimulatorEntry $Entry $stage
        Remove-CleanTree $stage
    } catch {
        # 原名可能已由运行中的工具重建，同父目录改名遇到冲突时不能把残留移进新目录。
        try {
            [void](Assert-CleanPath $stage $Entry.Root)
            Rename-Item -LiteralPath $stage -NewName ([IO.Path]::GetFileName($Entry.Path)) -ErrorAction Stop
        } catch { Write-CleanMessage ('暂存项目未能移回原位，请核对：' + $stage + '。' + $_.Exception.Message) Yellow }
        throw
    }
}
# 用户缓存及常规重试逐项复检，其余首轮仍须整组匹配。
function Invoke-CleanPlan {
    param(
        $Plan, $Context,
        [Collections.Generic.List[object]]$FailedEntries = $null,
        [Collections.Generic.List[object]]$ProtectedEntries = $null,
        [int]$Round = 1
    )
    $entries = $Plan.Entries
    $selectedOnly = $null -ne $Plan.PSObject.Properties['SelectedOnly'] -and $Plan.SelectedOnly
    if ($Plan.Kind -eq 'harmony-logs' -and $entries.Count -gt 0) {
        $freshEntries = @(foreach ($origin in ($entries | Group-Object { $_.Simulator.Emulator })) {
            $sourcePlan = Get-CleanPlan $Context $Plan.Kind $Plan.Project -HarmonyEmulators @($origin.Name)
            if ($selectedOnly) {
                $sourcePlan.Entries | Where-Object { $_.Path -cin @($origin.Group.Path) }
            } else {
                $sourcePlan.Entries
            }
        })
    } else {
        $freshEntries = (Get-CleanPlan $Context $Plan.Kind $Plan.Project).Entries
        if ($selectedOnly) { $freshEntries = @($freshEntries | Where-Object { $_.Path -cin @($entries.Path) }) }
    }
    if ($null -eq $ProtectedEntries) {
        $previous = ConvertTo-Json -InputObject @($entries | Sort-Object Path) -Depth 5 -Compress
        $freshEntries = @($freshEntries | Sort-Object Path)
        if ((ConvertTo-Json -InputObject $freshEntries -Depth 5 -Compress) -cne $previous) { throw '确认后的清理清单已改变，请重新选择；本组未执行。' }
    } else {
        $freshByPath = [Collections.Generic.Dictionary[string, string]]::new([StringComparer]::Ordinal)
        foreach ($entry in $freshEntries) {
            $freshByPath[$entry.Path] = ConvertTo-Json -InputObject $entry -Depth 5 -Compress
        }
        $entries = @(
            foreach ($entry in $Plan.Entries) {
                $confirmed = ConvertTo-Json -InputObject $entry -Depth 5 -Compress
                if ($freshByPath.ContainsKey($entry.Path) -and $freshByPath[$entry.Path] -ceq $confirmed) {
                    $entry
                } else {
                    $ProtectedEntries.Add($entry)
                    Write-CleanMessage ('保护保留（未完成，需重新选择并确认）：' + $entry.Path + '；候选已变化或无法复核原确认范围。') Yellow
                }
            }
        )
    }
    $backup = Join-Path $Context.Local ('Jobs/WindowsExtension/extensions/disk-space-info/clean-backups/' + [guid]::NewGuid().ToString('N'))
    $success = 0; $failed = 0
    foreach ($entry in $entries) {
        try { Invoke-CleanEntry $entry $backup; $success++; Write-CleanMessage ('完成：' + $entry.Path) Green }
        catch [Management.Automation.PipelineStoppedException] { throw }
        catch [OperationCanceledException] { throw }
        catch {
            # 两次核对之间也可能有写入。已确认快照失效时重试同一快照没有意义。
            if ($Plan.Kind -eq 'cache' -and $null -ne $ProtectedEntries -and $_.FullyQualifiedErrorId -like 'JobsCleanStampChanged,*') {
                $ProtectedEntries.Add($entry)
                Write-CleanMessage ('保护保留（未完成，需重新选择并确认）：' + $entry.Path + '；' + $_.Exception.Message) Yellow
                continue
            }
            $failed++
            if ($null -ne $FailedEntries) { $FailedEntries.Add($entry) }
            Write-CleanMessage ('失败并保留可恢复项：' + $entry.Path + '；' + $_.Exception.Message) Red
        }
    }
    if ($null -eq $ProtectedEntries) {
        Write-CleanMessage ('结果：成功 ' + $success + '；失败 ' + $failed)
    } else {
        $label = if ($Round -gt 1) { '重试结果' } else { '清理结果' }
        Write-CleanMessage ($label + '：成功 ' + $success + '；仍可重试 ' + $failed + '；保护保留 ' + $ProtectedEntries.Count)
    }
    return $failed
}
# 常规重试只接收尚可复检的失败项；保护保留的原确认项计入最终未完成。
function Invoke-CleanRegularPlan {
    param($Plan, $Context, [scriptblock]$ReadAnswer = { [Console]::ReadLine() })
    $labels = @{ cache = '用户临时文件'; history = 'PowerShell 历史'; shortcuts = '失效开发快捷方式' }
    $label = $labels[$Plan.Kind]
    $pending = $Plan
    $round = 1
    $protectedCount = 0
    while ($true) {
        Write-CleanMessage ('常规清理第 ' + $round + ' 轮：' + $label) Cyan
        $remaining = New-Object 'Collections.Generic.List[object]'
        $protected = $null
        if ($round -gt 1 -or $Plan.Kind -eq 'cache') { $protected = New-Object 'Collections.Generic.List[object]' }
        try {
            $failed = Invoke-CleanPlan $pending $Context $remaining $protected $round
            if ($null -ne $protected) { $protectedCount += $protected.Count }
        }
        catch [Management.Automation.PipelineStoppedException] { throw }
        catch [OperationCanceledException] { throw }
        catch {
            foreach ($entry in $pending.Entries) { $remaining.Add($entry) }
            $failed = $remaining.Count
            Write-CleanMessage ('本轮未完成，保留原确认范围：' + $_.Exception.Message) Red
        }
        if (-not $failed) {
            if ($protectedCount) {
                Write-CleanMessage ('清理未全部完成：' + $label + '，保护保留 ' + $protectedCount + ' 项；详情：' + $script:CleanLog) Yellow
            }
            return [pscustomobject]@{ Failed = $protectedCount; Stopped = $false }
        }
        $pending = [pscustomobject]@{ Kind = $Plan.Kind; Project = $Plan.Project; Entries = @($remaining.ToArray()); SelectedOnly = $true }
        Write-CleanMessage ('清理未全部完成：' + $label + '，可重试 ' + $failed + ' 项，保护保留 ' + $protectedCount + ' 项；详情：' + $script:CleanLog) Yellow
        foreach ($entry in $pending.Entries) { Write-CleanMessage ('  待重试：' + $entry.Path) Yellow }
        Write-CleanPrompt '是否继续清理以上失败项？' '回车 = 继续' '输入任意字符后回车 = 停止' -NoNewline
        $answer = & $ReadAnswer
        if ($null -eq $answer -or $answer -cne '') {
            Write-CleanMessage '已停止重试；未完成项目与全部日志保留。' Yellow
            return [pscustomobject]@{ Failed = ($failed + $protectedCount); Stopped = $true }
        }
        $round++
        Write-CleanMessage ('继续重试失败项，第 ' + $round + ' 轮；已完成项目不再执行。') Cyan
    }
}
# 开始执行后才初始化持久日志，取消和预览不会创建日志文件。
function Initialize-CleanLog {
    param($Context)
    if ($script:CleanLog) { return }
    $script:CleanLog = Join-Path $Context.Local ('Jobs/WindowsExtension/extensions/disk-space-info/logs/clean-' + [guid]::NewGuid().ToString('N') + '.log')
    [void](Assert-CleanPath $script:CleanLog $Context.Profile)
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($script:CleanLog))
    Write-CleanMessage ('日志：' + $script:CleanLog)
}
# 只解析本轮不可执行的候选ID；全组选项不混入真实路径或空选默认值。
function ConvertFrom-CleanFzfSelection {
    param($Plan, [string[]]$Rows)
    if (-not $Rows.Count) { return @() }
    $ids = @($Rows | ForEach-Object { ($_ -split "`t", 2)[0] } | Select-Object -Unique)
    foreach ($id in $ids) { if ($id -cnotin @('__ALL__', '__SKIP__', '__EMPTY__') -and ($id -notmatch '^\d+$' -or [long]$id -ge $Plan.Entries.Count)) { throw '选择结果不属于本轮清单，未执行。' } }
    if ($ids -ccontains '__SKIP__' -or $ids -ccontains '__EMPTY__') { return @() }
    if ($ids -ccontains '__ALL__') { return @($Plan.Entries) }
    return @($ids | Sort-Object { [int]$_ } | ForEach-Object { $Plan.Entries[[int]$_] })
}
# 用户明确继续后才调用健康的已有 fzf；不下载、不安装、不退回数字输入。
function Select-CleanGroupEntries {
    param($Plan, [string]$Fzf, [switch]$UserCache, [switch]$HarmonySource, [ref]$Back)
    $allLabel = '清理当前组全部'
    $skipLabel = ''
    if ($UserCache) {
        $allLabel = '全选用户缓存（下一步核对范围）'
        $skipLabel = '跳过用户缓存清理'
    } elseif ($HarmonySource) {
        $allLabel = '全选兼容的 DevEco Emulator'
        $skipLabel = '跳过鸿蒙模拟器日志'
    }
    $rows = @('__ALL__' + "`t" + $allLabel)
    if ($skipLabel) { $rows += '__SKIP__' + "`t" + $skipLabel }
    for ($index = 0; $index -lt $Plan.Entries.Count; $index++) { $rows += [string]$index + "`t" + $Plan.Entries[$index].Path }
    $header = '↑↓/Tab 移动，首行全选'
    if ($skipLabel) { $header += '、次行跳过' }
    $header += '。全选按回车或空格，单项回车勾选，空格提交。'
    # {n} 是原始行号。搜索后排在首位的普通项仍按单项处理，路径和查询不进入命令。
    # 全选时清空包括搜索隐藏项及跳过在内的旧勾选，只提交全选行。
    if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
        $shell = 'cmd.exe /d /s /c'
        $enter = 'if x{n}==x0 (echo clear-multi+accept-non-empty) else (echo toggle)'
        $space = 'if x{n}==x0 (echo clear-multi)'
    } else {
        $shell = '/bin/sh -c'
        $enter = 'test x{n} = x0 && echo clear-multi+accept-non-empty || echo toggle'
        $space = 'test x{n} = x0 && echo clear-multi'
    }
    $bindings = "load:pos(1),up:up,down:down,tab:down,btab:up,enter:transform[$enter],space:transform[$space]+accept-non-empty,esc:abort"
    $options = @('--multi', '--no-sort', '--layout=reverse', '--height=80%', ('--delimiter=' + "`t"), '--with-nth=2..', ('--with-shell=' + $shell))
    if ($null -ne $Back) {
        $Back.Value = $false
        $options += '--expect=left,shift-left,alt-left,ctrl-left,alt-shift-left,ctrl-shift-left,ctrl-alt-left,ctrl-alt-shift-left'
        $header += '←返回上一页，Esc取消。'
    } else {
        $bindings += ',left:abort'
        $header += '←/Esc取消。'
    }
    $options += @(('--header=' + $header), ('--bind=' + $bindings),
                  '--footer=全选行回车或空格提交全部。单项回车勾选/取消，空格提交已选，未勾选取当前行。')
    $start = New-CleanFzfStartInfo $Fzf $options
    $process = New-Object Diagnostics.Process
    $process.StartInfo = $start
    $started = $false
    try {
        $started = $process.Start()
        if (-not $started) { throw 'fzf 未启动，该组保留。' }
        $output = $process.StandardOutput.ReadToEndAsync()
        $bytes = (New-Object Text.UTF8Encoding($false)).GetBytes(($rows -join "`n") + "`n")
        $process.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
        $process.StandardInput.Close()
        $process.WaitForExit()
        $selected = @($output.GetAwaiter().GetResult() -split '\r?\n')
        if ($null -ne $Back -and $process.ExitCode -in @(0, 1) -and $selected[0] -cmatch '^(?:left|shift-left|alt-left|ctrl-left|alt-shift-left|ctrl-shift-left|ctrl-alt-left|ctrl-alt-shift-left)$') {
            if (-not [Console]::IsInputRedirected) { while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) } }
            $Back.Value = $true
            return @()
        }
        if ($process.ExitCode -in @(1, 130)) { return @() }
        if ($process.ExitCode -ne 0) { throw ('fzf 失败，未执行该组：' + $process.ExitCode) }
        return @(ConvertFrom-CleanFzfSelection $Plan @($selected | Where-Object { $_ -cne '' }))
    } finally {
        if ($started -and -not $process.HasExited) { $process.Kill() }
        $process.Dispose()
    }
}
# 仅在 fzf 子进程清除用户自动筛选配置；父进程的未设置/空/非空状态完全保留。
function New-CleanFzfStartInfo {
    param([string]$Fzf, [string[]]$Options)
    $start = New-Object Diagnostics.ProcessStartInfo
    $start.FileName = $Fzf
    $quoted = foreach ($option in $Options) { '"' + ([regex]::Replace($option, '(\\*)"', '$1$1\"') -replace '(\\+)$', '$1$1') + '"' }
    $start.Arguments = $quoted -join ' '
    $start.UseShellExecute = $false
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.StandardOutputEncoding = New-Object Text.UTF8Encoding($false)
    $start.EnvironmentVariables.Remove('FZF_DEFAULT_OPTS')
    $start.EnvironmentVariables.Remove('FZF_DEFAULT_OPTS_FILE')
    $start.EnvironmentVariables.Remove('FZF_DEFAULT_COMMAND')
    return $start
}
# 版本自检复用相同子环境隔离；异常只结束本次自检，不安装或接管其它进程。
function Test-CleanFzf {
    param([string]$Fzf)
    $process = New-Object Diagnostics.Process
    $process.StartInfo = New-CleanFzfStartInfo $Fzf @('--version')
    $started = $false
    try {
        $started = $process.Start()
        if (-not $started) { return $false }
        $process.StandardInput.Close()
        $output = $process.StandardOutput.ReadToEndAsync()
        if (-not $process.WaitForExit(3000)) { return $false }
        return $process.ExitCode -eq 0 -and -not [string]::IsNullOrWhiteSpace($output.GetAwaiter().GetResult())
    } catch { return $false }
    finally {
        if ($started -and -not $process.HasExited) { $process.Kill() }
        $process.Dispose()
    }
}
# 展示开发范围专用确认，复用询问样式与纯文本日志，不读取或改变用户输入。
function Show-CleanDevelopmentConfirmation {
    Write-CleanMessage '← 返回此开发组重新选择。'
    Write-CleanPrompt '确认仅执行以上开发范围：' '回车确认执行' 'Esc 或输入任意字符后回车取消开发阶段' -NoNewline
}
# 支持返回重选，同时保留空回车确认、非空回车取消和输入结束语义。
function Read-CleanDevelopmentConfirmation {
    param([scriptblock]$ReadKey = { [Console]::ReadKey($true) })
    $inputLength = 0
    Show-CleanDevelopmentConfirmation
    try {
        while ($true) {
            $key = & $ReadKey
            if ($null -eq $key -or $key.KeyChar -eq [char]26) { return 'end' }
            switch ($key.Key) {
                'LeftArrow' {
                    while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
                    return 'back'
                }
                'Escape' { return 'cancel' }
                'Enter' {
                    if ($inputLength -eq 0) { return 'confirm' }
                    return 'cancel'
                }
                'Backspace' {
                    if ($inputLength -gt 0) {
                        $inputLength--
                        Write-Host "`b `b" -NoNewline
                    }
                }
                default {
                    if ($key.KeyChar -ne [char]0) {
                        $inputLength++
                        if (-not [char]::IsControl($key.KeyChar)) {
                            Write-Host $key.KeyChar -NoNewline
                        }
                    }
                }
            }
        }
    } finally { Write-Host '' }
}
# 可选开发阶段先问后扫描；Windows只提供有证据的等价组，不触碰Apple目录。
function Invoke-CleanDevelopmentStage {
    param($Context, [scriptblock]$ReadAnswer = { [Console]::ReadLine() },
          [scriptblock]$ReadConfirmation = { Read-CleanDevelopmentConfirmation })
    Write-CleanMessage '可选：开发存储分组清理（位于常规 clean 之前）' Red
    Write-CleanMessage 'Windows没有 Xcode Device Support、SwiftUI Previews、DerivedData或.xcarchive；不扫描或删除这些目录。' Blue
    Write-CleanMessage '适用组：失效 Android AVD 登记、Android 模拟器缓存、鸿蒙模拟器日志、选定 Flutter 工程的 Windows App 输出、APK/AAB、下载与着色器缓存。' Blue
    Write-CleanMessage '这些组仅在此处理，跳过、取消或未选择项目不会被后面的常规 clean 补清。' Yellow
    Write-CleanMessage '最终范围回车确认，← 返回当前组；Esc 或非空输入后回车取消开发阶段，EOF / Ctrl+C 取消整轮。' Yellow
    $groups = @('', 'avd', 'android-cache', 'harmony-logs', 'build-apps', 'archives', 'dev-caches')
    $labels = @('完成分组 / 返回常规 clean', 'Simulators · 失效 Android AVD 登记', 'Android 模拟器缓存', '鸿蒙模拟器日志', 'DerivedData 对应项 · 明确 Flutter 工程的 Windows App 输出', 'Archives 对应项 · 明确工程内逐个 APK / AAB', 'Caches · 下载与着色器缓存')
    :development while ($true) {
        Write-CleanPrompt '是否进入开发分组？' '回车进入开发分组' '输入任意内容后回车跳过' -NoNewline
        $answer = & $ReadAnswer
        if ($null -eq $answer) { Write-CleanMessage '输入已结束，取消整轮 clean；没有收集候选。'; return -1 }
        if ($answer -cne '') { Write-CleanMessage '已跳过开发分组；没有收集候选。'; return 0 }
        $command = Get-Command fzf.exe, fzf -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $command) { Write-CleanMessage '未找到已有 fzf，开发分组未执行；不安装工具，全部开发组保留。' Yellow; return 0 }
        if (-not (Test-CleanFzf $command.Source)) { Write-CleanMessage 'fzf 不健康，开发分组未执行；全部开发组保留。' Yellow; return 0 }
        :group while ($true) {
            $choice = Read-CleanChoice '选择需要收集的开发组；不选择的组不扫描。' $labels -AllowBack
            if ($choice -eq -1) { continue development }
            if ($choice -eq 0) { return 0 }
            try {
                $kind = $groups[$choice]
                $compatible = @(if ($kind -eq 'harmony-logs') { Get-CleanHarmonyEmulator $Context -ListCompatible })
                $needsSource = $compatible.Count -gt 1
                $needsProject = $kind -in @('build-apps', 'archives')
                :scope while ($true) {
                    $project = ''
                    if ($needsProject) {
                        $project = Select-CleanProject
                        if (-not $project) { continue group }
                    }
                    $emulators = $compatible
                    if ($needsSource) {
                        $sourcePlan = [pscustomobject]@{ Entries = @($compatible | ForEach-Object { [pscustomobject]@{ Path = $_ } }) }
                        Write-CleanMessage '选择本轮查询鸿蒙实例的 DevEco Emulator。'
                        $back = $false
                        $sources = @(Select-CleanGroupEntries $sourcePlan $command.Source -HarmonySource -Back ([ref]$back))
                        if (-not $sources.Count) { continue group }
                        $emulators = @($sources.Path)
                    }
                    $plan = Get-CleanPlan $Context $kind $project -HarmonyEmulators $emulators
                    foreach ($note in $plan.Notes) { Write-CleanMessage ('保留 / 跳过：' + $note) Yellow }
                    if (-not $plan.Entries.Count) {
                        Write-CleanMessage '该组没有安全匹配候选。'
                        if ($needsSource) { continue scope }
                        continue group
                    }
                    do {
                        $back = $false
                        $selected = @(Select-CleanGroupEntries $plan $command.Source -Back ([ref]$back))
                        if (-not $selected.Count) { break }
                        if ($plan.Kind -in @('android-cache', 'harmony-logs')) {
                            Write-CleanMessage ('最终范围：' + $selected.Count + ' 个文件，直接删除。保留设备、应用数据与系统镜像。') Yellow
                            if ($plan.Kind -eq 'android-cache') { Write-CleanMessage '同一 AVD 中先清理 QCOW2 覆盖层，再次选择本组可检查剩余底层缓存。' Blue }
                        } else {
                            Write-CleanMessage ('最终范围：' + $selected.Count + ' 项。缓存直接删除；其它项完整备份后移除。') Yellow
                        }
                        foreach ($entry in $selected) { Write-CleanMessage ('  ' + $entry.Path) }
                        $confirmation = & $ReadConfirmation
                    } while ($confirmation -ceq 'back')
                    if (-not $selected.Count) {
                        if ($back -and ($needsSource -or $needsProject)) { continue scope }
                        if (-not $back) { Write-CleanMessage '已取消 / 空选，该组未清理。' }
                        continue group
                    }
                    if ($confirmation -ceq 'end') { Write-CleanMessage '输入已结束，取消整轮 clean。'; return -1 }
                    if ($confirmation -cne 'confirm') { Write-CleanMessage '已取消开发阶段；所选项目未执行，继续常规清理。'; return 0 }
                    $selectedPlan = [pscustomobject]@{ Kind = $plan.Kind; Project = $plan.Project; Entries = $selected; SelectedOnly = $true }
                    Initialize-CleanLog $Context
                    $failed = Invoke-CleanPlan $selectedPlan $Context
                    if ($failed -gt 0) { return $failed }
                    continue group
                }
            } catch [Management.Automation.PipelineStoppedException] { throw }
            catch [OperationCanceledException] { throw }
            catch { Write-CleanMessage $_.Exception.Message Red; return 1 }
        }
    }
}
# 不依赖额外 fzf 的原生键盘菜单；↑↓/Tab 导航、Enter 选择，危险项需空格确认。
function Read-CleanChoice {
    param([string]$Title, [string[]]$Choices, [switch]$Dangerous, [switch]$AllowBack,
          [scriptblock]$ReadKey = { [Console]::ReadKey($true).Key })
    if (-not $Choices.Count) { return 0 }
    $selected = 0
    Write-CleanPrompt $Title
    if ($AllowBack -and -not $Dangerous) {
        Write-CleanPrompt '↑/↓ 或 Tab 选择；回车确认，← 返回上一页，Esc 取消。'
    } elseif ($AllowBack) {
        Write-CleanPrompt '← 返回重新选择，Esc 取消。按空格确认清理，回车不执行。'
    } else {
        Write-CleanPrompt '↑/↓ 或 Tab 选择；Esc / ← 取消。普通项回车确认；清理项必须按空格确认。'
    }
    while ($true) {
        Write-Host ('> ' + $Choices[$selected])
        $key = & $ReadKey
        switch ($key) {
            'UpArrow' { $selected = ($selected + $Choices.Count - 1) % $Choices.Count }
            'DownArrow' { $selected = ($selected + 1) % $Choices.Count }
            'Tab' { $selected = ($selected + 1) % $Choices.Count }
            'Escape' { return 0 }
            'LeftArrow' {
                if (-not [Console]::IsInputRedirected) {
                    while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
                }
                if ($AllowBack) { return -1 }
                return 0
            }
            'Enter' { if (-not $Dangerous) { return $selected } }
            # 危险确认使用独立结果码，单行操作的索引 0 不能与 Esc 混淆。
            'Spacebar' { if ($Dangerous -and $selected -eq ($Choices.Count - 1)) { return 1 } }
        }
    }
}
# 只请求工程路径，不把任意文件夹或当前启动目录当作可清理工程。
function Select-CleanProject {
    Add-Type -AssemblyName System.Windows.Forms
    $dialog = New-Object Windows.Forms.FolderBrowserDialog
    $dialog.Description = '选择 Flutter 根工程；仅检查标准 Windows runner 构建 App 输出'
    $dialog.ShowNewFolderButton = $false
    try { if ($dialog.ShowDialog() -eq [Windows.Forms.DialogResult]::OK) { return $dialog.SelectedPath }; return '' }
    finally { $dialog.Dispose() }
}
# 终端固定自述独立于 README；交互前只显示，不清理或创建日志。
function Show-CleanIntro {
    $title = $ContextMenuTitle
    if ([string]::IsNullOrWhiteSpace($title) -or $title -match '[\p{Cc}\p{Zl}\p{Zp}]') {
        $title = [IO.Path]::GetFileName($PSCommandPath) + '｜Windows 当前用户清理'
    }
    Write-CleanMessage $title Green
    Write-CleanMessage '开发清理  构建 App、APK/AAB、开发缓存及 npm 残留、失效 AVD 登记、停机的 Android 模拟器缓存和鸿蒙模拟器日志。' Green
    Write-CleanMessage '常规清理  用户 Temp 中至少 7 天未改动的项目、PowerShell 历史和失效开发快捷方式。' Green
    Write-CleanMessage '依赖保护  保留 .dart_tool、Pub 包和哈希。全选也会跳过这些内容。' Green
    Write-CleanMessage '选定范围后另行确认。缓存直接删除，历史、快捷方式、AVD 登记及构建 App 先备份。' Green
    Write-CleanMessage '日志  %LOCALAPPDATA%\Jobs\WindowsExtension\extensions\disk-space-info\logs' Green
}
# 独立开发阶段失败仍进入常规清理；取消立即传播，最后汇总两个阶段的未完成项。
function Invoke-CleanInteractiveStages {
    param($Context)
    $failed = 0
    try { $failed = Invoke-CleanDevelopmentStage $Context }
    catch [Management.Automation.PipelineStoppedException] { throw }
    catch [OperationCanceledException] { throw }
    catch { $failed = 1; Write-CleanMessage ('开发阶段未完成：' + $_.Exception.Message + '；继续常规清理。') Red }
    if ($failed -lt 0) { throw (New-Object OperationCanceledException('输入已结束，取消整轮 clean。')) }
    if ($failed -gt 0) { Write-CleanMessage ('开发阶段未完成 ' + $failed + ' 项；继续常规清理，最终仍报告失败。') Yellow }
    $kinds = @('', 'cache', 'history', 'shortcuts')
    $labels = @('取消 / 退出', '清理用户临时文件', '备份后清理 PowerShell 历史', '备份后清理失效开发快捷方式')
    while ($true) {
        $choice = Read-CleanChoice '选择本轮清理类别' $labels
        if ($choice -eq 0) { break }
        $project = ''
        if ($kinds[$choice] -eq 'build-apps') { $project = Select-CleanProject; if (-not $project) { continue } }
        try {
            $plan = Get-CleanPlan $context $kinds[$choice] $project
            foreach ($note in $plan.Notes) { Write-CleanMessage ('保留 / 跳过：' + $note) Yellow }
            if (-not $plan.Entries.Count) { Write-CleanMessage '没有安全匹配的候选，未执行清理。'; continue }
            $isCache = $plan.Kind -eq 'cache'
            if ($isCache) {
                $command = Get-Command fzf.exe, fzf -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
                if (-not $command -or -not (Test-CleanFzf $command.Source)) { throw '用户缓存需要已有健康 fzf；未删除，不自动安装。' }
            }
            $candidatePlan = $plan
            do {
                $confirmation = 0
                if ($isCache) {
                    $selected = @(Select-CleanGroupEntries $candidatePlan $command.Source -UserCache)
                    if (-not $selected.Count) { Write-CleanMessage '用户缓存未勾选或已跳过，未删除。'; break }
                    $plan = [pscustomobject]@{ Kind = $candidatePlan.Kind; Project = $candidatePlan.Project; Entries = $selected; SelectedOnly = $true }
                }
                Write-CleanMessage ('准确范围：' + $plan.Entries.Count + ' 项；缓存直接删除，其它项先备份。') Yellow
                foreach ($entry in $plan.Entries) { Write-CleanMessage ('  ' + $entry.Path) }
                $confirmation = Read-CleanChoice '此操作会移除上述项目，请核对清单。' @('确认清理上述项目') -Dangerous -AllowBack
                if ($confirmation -eq 0) { Write-CleanMessage '已取消，未执行本轮清理。' }
            } while ($confirmation -eq -1 -and $isCache)
            if ($confirmation -ne 1) { continue }
            if (-not $script:CleanLog) {
                $script:CleanLog = Join-Path $context.Local ('Jobs/WindowsExtension/extensions/disk-space-info/logs/clean-' + [guid]::NewGuid().ToString('N') + '.log')
                [void](Assert-CleanPath $script:CleanLog $context.Profile)
                [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($script:CleanLog))
                Write-CleanMessage ('日志：' + $script:CleanLog)
            }
            $outcome = Invoke-CleanRegularPlan $plan $context
            $failed += $outcome.Failed
            if ($outcome.Stopped) { break }
        } catch [Management.Automation.PipelineStoppedException] { throw }
        catch [OperationCanceledException] { throw }
        catch { $failed++; Write-CleanMessage $_.Exception.Message Red }
    }
    if ($script:CleanLog) { Write-CleanMessage ('完整日志：' + $script:CleanLog) }
    if ($failed) { throw ('存在未完成清理：' + $failed + ' 项。已完成结果与备份保留。') }
}
# 独立的启动确认先于目录检查和两个清理阶段。
function Invoke-CleanInteractive {
    param([scriptblock]$ReadAnswer = { [Console]::ReadLine() })
    Show-CleanIntro
    do {
        Write-CleanPrompt '按回车继续，Ctrl+C 取消。 ' -NoNewline
        $answer = & $ReadAnswer
        if ($null -eq $answer) { return }
    } until ($answer.Length -eq 0)
    $context = Get-CleanContext
    Invoke-CleanInteractiveStages $context
}
# 入口校验平台并建立上下文；Plan 始终只读，交互阶段由同一编排处理。
function Main {
    if ($Mode -eq 'Interactive' -and ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT -or [Console]::IsInputRedirected -or $Host.Name -ne 'ConsoleHost')) { throw '请在 Windows 独立交互终端中运行；Plan 仅预览，不执行清理。' }
    Set-StrictMode -Version 2.0
    $script:ErrorActionPreference = 'Stop'
    if ($Mode -eq 'Plan') { return Get-CleanPlan (Get-CleanContext) $Category $ProjectRoot }
    Invoke-CleanInteractive
}
if ($MyInvocation.InvocationName -ne '.') {
    $cleanTerminalState = New-JobsTerminalStyleState
    try { Start-JobsTerminalStyle $cleanTerminalState -TextOnly; Main }
    finally { Stop-JobsTerminalStyle $cleanTerminalState }
}
