# RunPermissions.ps1 | shared source embedded independently in both permission packages
# Created by Jobs on 2026年10月24日，星期六.
# Only the current user's ExecuteFile ACE changes; all original DACL bytes are retained as SDDL.

# Reject namespace aliases, directories and reparse ancestors before obtaining the locked file handle.

# JOBS_SOURCE_LAYOUT_ROOT_V1：只解析本文件逻辑目录，发布 flat 副本保持原资源基准。
$script:JobsLayoutRunPermissionsRoot = $(if ([IO.Path]::GetFileName($PSScriptRoot) -ceq 'RunPermissions.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot })

# BEGIN JOBS_TERMINAL_STYLE_V1 - session-only colors; no profile or registry changes.
function New-JobsTerminalStyleState {
    if ($PSVersionTable.PSVersion.Major -lt 5) { return @{ JobsTerminalPlainFallback = $true; Before = @{} } }
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT -or $Host.Name -ne 'ConsoleHost') { return $null }
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected -or [Console]::IsErrorRedirected) { return $null }
    if ((Test-Path Env:NO_COLOR) -or [string]::IsNullOrEmpty($env:TERM) -or $env:TERM -ieq 'dumb' -or $env:PLAIN_OUTPUT -eq '1') { return $null }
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
function Assert-JobsPermissionPath {
    param([string]$Path)
    if (-not [IO.Path]::IsPathRooted($Path) -or $Path.StartsWith('\\') -or $Path -match '[\x00-\x1f]' -or $Path.Substring(2).Contains(':')) { throw '只支持本机无控制字符的普通文件路径，不支持 UNC、设备命名空间或备用数据流。' }
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    if ($item.PSIsContainer) { throw '运行权限只适用于一个普通文件。' }
    $current = $item
    while ($null -ne $current) {
        if (($current.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw '文件及父路径不能经过符号链接、联接或其它重解析点。' }
        if ($current -is [IO.FileInfo]) { $current = $current.Directory } else { $current = $current.Parent }
    }
    $drive = New-Object IO.DriveInfo([IO.Path]::GetPathRoot($item.FullName))
    if ($drive.DriveFormat -cne 'NTFS') { throw '此功能只支持具有 Windows 文件 ACL 的本机 NTFS 卷。' }
    return $item.FullName
}
# Atomically publish one precise per-file permission snapshot.
function Set-JobsPermissionRecord {
    param([string]$Path, [string]$Text)
    $temporary = $Path + '.' + [guid]::NewGuid().ToString('N') + '.tmp'
    try {
        [IO.File]::WriteAllText($temporary, $Text, (New-Object Text.UTF8Encoding($true)))
        if ([IO.File]::Exists($Path)) { [IO.File]::Replace($temporary, $Path, [NullString]::Value) }
        else { [IO.File]::Move($temporary, $Path) }
    } finally { if ([IO.File]::Exists($temporary)) { [IO.File]::Delete($temporary) } }
}
# Keep only our own additive ACE; switching direction restores the exact saved base before adding it.
function Get-JobsPermissionReplacement {
    param([string]$Original, [string]$Sid, [bool]$Allow)
    return [Jobs.RunPermissionFile]::Build($Original, $Sid, $Allow)
}
# Execute one ACL transaction against the held file identity.
function Invoke-JobsPermissionChange {
    param($File, [string]$Sid, [ValidateSet('Grant', 'Revoke')][string]$Mode, [string]$RecordPath)
    $before = $File.Capture()
    $original = $before
    $previousText = $null
    if ([IO.File]::Exists($RecordPath)) {
        $previousText = [IO.File]::ReadAllText($RecordPath)
        $record = $previousText | ConvertFrom-Json -ErrorAction Stop
        foreach ($field in @('Version', 'Identity', 'Hash', 'Path', 'Sid', 'OriginalSddl', 'BeforeSddl', 'ExpectedSddl', 'Mode', 'Stage')) {
            if ($null -eq $record.PSObject.Properties[$field]) { throw ('权限记录缺少字段：' + $field) }
        }
        if ($record.Version -ne 1 -or $record.Identity -cne $File.Identity -or -not [string]::Equals($record.Path, $File.Path, [StringComparison]::OrdinalIgnoreCase) -or $record.Sid -cne $Sid -or $record.Mode -cnotin @('Grant', 'Revoke') -or $record.Stage -cnotin @('Prepared', 'Applied')) { throw '文件身份、路径或权限记录已变化；保留现场，请核对备份后人工处理。' }
        if ($before -cne $record.ExpectedSddl -and -not ($record.Stage -ceq 'Prepared' -and $before -ceq $record.BeforeSddl)) { throw 'DACL 已被外部修改，保留当前规则，不覆盖并发变更。' }
        $original = $record.OriginalSddl
        if ($record.Mode -ceq $Mode -and $before -ceq $record.ExpectedSddl) {
            if ($File.HasExecute() -ne ($Mode -ceq 'Grant')) { throw '记录存在但当前有效执行权限不符；未修改。' }
            Write-Host '当前文件已处于所选权限状态，没有重复写入。'
            return
        }
    }
    if ($File.HasExecute() -eq ($Mode -ceq 'Grant')) {
        Write-Host '当前文件已处于所选权限状态，没有重复写入。'
        return
    }
    $expected = Get-JobsPermissionReplacement $original $Sid ($Mode -ceq 'Grant')
    $next = [ordered]@{ Version = 1; Identity = $File.Identity; Hash = $File.Hash; Sid = $Sid; Path = $File.Path; OriginalSddl = $original; BeforeSddl = $before; ExpectedSddl = $expected; Mode = $Mode; Stage = 'Prepared'; Created = [DateTime]::UtcNow.ToString('o') }
    Set-JobsPermissionRecord $RecordPath ($next | ConvertTo-Json -Depth 5)
    $attempted = $false
    try {
        $attempted = $true
        $File.Apply($before, $expected)
        if ($File.HasExecute() -ne ($Mode -ceq 'Grant')) { throw '有效 ExecuteFile 权限未达到预期；可能存在组或继承的拒绝规则，不会删除其它规则。' }
        $next.Stage = 'Applied'
        Set-JobsPermissionRecord $RecordPath ($next | ConvertTo-Json -Depth 5)
    } catch {
        $errorRecord = $_
        if ($attempted) {
            $current = $File.Capture()
            if ($current -ceq $expected) { $File.Apply($expected, $before) }
            elseif ($current -cne $before) { throw ('权限操作失败且当前 DACL 已变化，停止回滚并保留精确备份：' + $RecordPath + '；' + $errorRecord.Exception.Message) }
        }
        if ($null -ne $previousText) { Set-JobsPermissionRecord $RecordPath $previousText }
        elseif ([IO.File]::Exists($RecordPath)) { [IO.File]::Delete($RecordPath) }
        throw $errorRecord
    }
    Write-JobsActionLine ('已验证当前用户的 ExecuteFile：' + $Mode + '；精确恢复记录：' + $RecordPath) Green
}
function Write-JobsActionLine {
    param([string]$Text, [ValidateSet('Red', 'Green')][string]$Color, [switch]$NoNewline)
    $environment = [Environment]::GetEnvironmentVariables('Process')
    $sourceTree = $env:IS_SOURCETREE_RUNTIME -eq '1' -or @($environment.Keys -match '^(?i:SOURCE_?TREE)').Count -gt 0
    $plain = $Host.Name -ne 'ConsoleHost' -or [Console]::IsInputRedirected -or [Console]::IsOutputRedirected -or [Console]::IsErrorRedirected -or $environment.Contains('NO_COLOR') -or $env:TERM -ieq 'dumb' -or $env:PLAIN_OUTPUT -eq '1' -or $sourceTree
    if ($plain) {
        Write-Host $Text -NoNewline:$NoNewline
        return
    }
    $virtualTerminal = $Host.UI.PSObject.Properties['SupportsVirtualTerminal']
    if ($null -ne $virtualTerminal -and $virtualTerminal.Value) {
        $code = if ($Color -eq 'Red') { '1;31' } else { '1;32' }
        $escape = [string][char]27
        [Console]::Write($escape + '[' + $code + 'm' + $Text + $escape + '[0m')
        if (-not $NoNewline) { [Console]::WriteLine() }
        return
    }
    Write-Host $Text -NoNewline:$NoNewline -ForegroundColor $Color
}

# 输入结束或重定向都不代表用户确认，空格也算输入。
function Read-JobsActionLine {
    if ([Console]::IsInputRedirected) { return $null }
    return [Console]::ReadLine()
}

# 首屏只确认继续阅读，实际修改仍要求精确输入 YES。
function Confirm-JobsRunPermission {
    param([string]$Target, [ValidateSet('Grant', 'Revoke')][string]$Mode)
    $title = if ($Mode -ceq 'Grant') { '➕ 添加执行权限' } else { '➖ 移除执行权限' }
    Write-JobsActionLine ($title + ' · ' + $Target) Green
    Write-JobsActionLine '只改当前用户对该文件的 ExecuteFile 权限，不运行文件。解释器仍可读取脚本。' Green
    Write-JobsActionLine '权限快照保存在 %LOCALAPPDATA%/Jobs/WindowsExtension/run-permissions。' Green
    do {
        Write-JobsActionLine '按回车继续，Ctrl+C 取消：' Red -NoNewline
        $answer = Read-JobsActionLine
        if ($null -eq $answer) { return $false }
    } while ($answer.Length -gt 0)
    Write-JobsActionLine ('确认' + $title + '请输入全大写 YES，其它输入取消：') Red -NoNewline
    $answer = Read-JobsActionLine
    return [string]::Equals($answer, 'YES', [StringComparison]::Ordinal)
}

# Both independently installed packages use the same per-user file identity records, not each other's code.
function Invoke-JobsRunPermissionAction {
    param([string]$Target, [ValidateSet('Grant', 'Revoke')][string]$Mode)
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { throw '运行权限菜单只支持 Windows。' }
    if (-not (Confirm-JobsRunPermission $Target $Mode)) { throw '已取消，没有修改文件权限。' }
    if (-not ('Jobs.RunPermissionFile' -as [type])) { Add-Type -Path (Join-Path ${script:JobsLayoutRunPermissionsRoot} 'RunPermissionFile.cs') }
    $path = Assert-JobsPermissionPath $Target
    $file = $null
    $lock = $null
    try {
        $file = New-Object Jobs.RunPermissionFile($path)
        $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        $root = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Jobs/WindowsExtension/run-permissions'
        [void][IO.Directory]::CreateDirectory($root)
        $lock = [IO.File]::Open((Join-Path $root 'permissions.lock'), [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
        $recordPath = Join-Path $root ($file.Identity + '-' + $sid + '.json')
        Invoke-JobsPermissionChange $file $sid $Mode $recordPath
    } finally {
        if ($null -ne $lock) { $lock.Dispose() }
        if ($null -ne $file) { $file.Dispose() }
    }
}

# END JOBS_TERMINAL_STYLE_ORIGINAL_BODY
} finally {
    Stop-JobsTerminalStyle $__jobsTerminalStyleState
}
