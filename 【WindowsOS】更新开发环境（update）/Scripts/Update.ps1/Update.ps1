#requires -Version 5.1
# JOBS_SOURCE_LAYOUT_ROOT_V1
# Update.ps1 | Jobs Windows 开发环境更新
# 先按官方稳定版补装或升级 Git，其他工具只升级已安装且允许升级的项。
# 无参数运行。按 Ctrl+C 取消，日志保存在当前用户的临时目录。
[CmdletBinding()]
param()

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


$script:WingetIds = @(
    'GitHub.GitLFS', 'GitHub.cli', 'Nushell.Nushell', 'OpenJS.NodeJS.LTS', 'OpenJS.NodeJS',
    'GoLang.Go', 'Kitware.CMake', 'Microsoft.VisualStudioCode', '7zip.7zip', 'cURL.cURL', 'jqlang.jq',
    'junegunn.fzf', 'JesseDuffield.lazygit', 'astral-sh.uv', 'yt-dlp.yt-dlp', 'Gyan.FFmpeg', 'Task.Task',
    'Hugo.Hugo.Extended'
)
$script:NpmNames = @('quicktype', '@jackwener/opencli', '@colbymchenry/codegraph', '@openai/codex')
$script:LogFile = ''
$script:Interactive = $false
$script:Color = $false
$script:FrameWidth = 0
$script:Failed = 0
$script:Updated = 0
$script:Warnings = 0

function Clear-UpdateFrame {
    if ($script:FrameWidth -gt 0) {
        [Console]::Write("`r" + (' ' * $script:FrameWidth) + "`r")
        $script:FrameWidth = 0
    }
}

function Write-UpdateMessage([string]$Message, [string]$Level = 'Info') {
    Clear-UpdateFrame
    $text = $Message -replace '\x1B\[[0-?]*[ -/]*[@-~]|[\x00-\x08\x0B-\x1F]', ''
    $text = $text -replace '(?i)(https?://)[^/\s]+@', '$1' -replace '(?i)(https?://[^\s?#]+)[?#]\S+', '$1'
    $text = $text -replace '(?i)((?:_authToken|password|token|authorization)\s*[:=]\s*).*', '$1***'
    if ($Level -eq 'Warn') { $script:Warnings++ }
    if ($script:LogFile) {
        [IO.File]::AppendAllText($script:LogFile, $text + [Environment]::NewLine, [Text.UTF8Encoding]::new($false))
    }
    if ($script:Color) {
        $sgr = @{ Info='0;34'; Title='1;32'; Intro='0;32'; Warn='1;33'; Error='1;31'; Success='1;32' }[$Level]
        $esc = [char]27
        $text = $text -replace '(https?://[^\s]+)', ("$esc[32;4m" + '$1' + "$esc[0m$esc[$($sgr)m")
        $text = [regex]::Replace($text, '(?i)(退出码|exit[ -]?code)([ \t]*[：:=]?[ \t]*)([+-]?[0-9]+)(?![0-9]|\.[0-9]|[a-z_])', {
            param($match)
            $number = $match.Groups[3].Value
            $style = if ($number -match '^[+-]?0+$') { '1;32' } else { '1;31' }
            return $match.Groups[1].Value + $match.Groups[2].Value + "$esc[$($style)m$number$esc[0m$esc[$($sgr)m"
        })
        $text = "$esc[$($sgr)m$text$esc[0m"
    }
    Write-Host $text
}

# 进度区域只用 ASCII，始终给行尾指示符和终端回绕留出空间。
function Format-UpdateFrame([string]$Label, [string]$Progress, [int]$Tick, [int]$Width) {
    if ($Width -lt 4) { return '' }
    $body = ("$Label $Progress").Trim()
    if ($body.Length -gt $Width - 3) {
        if ($Progress) { $body = $Progress }
        $body = $body.Substring(0, [Math]::Min($body.Length, $Width - 3))
    }
    return $body + ' ' + '|/-\'[$Tick % 4]
}

function Show-UpdateFrame([string]$Label, [string]$Progress, [int]$Tick) {
    if (!$script:Interactive) { return }
    $width = [Math]::Min([Console]::WindowWidth, [Console]::BufferWidth)
    $frame = Format-UpdateFrame $Label $Progress $Tick $width
    if (!$frame) { return }
    $padded = $frame.PadRight([Math]::Min($width - 1, [Math]::Max($script:FrameWidth, $frame.Length)))
    [Console]::Write("`r$padded")
    $script:FrameWidth = $padded.Length
}

# WinGet 的 KB、MB、GB 按 1024 进位。优先保留上游百分比，只有大小可靠时才换算。
function Get-DownloadProgress([string]$Line) {
    $text = $Line -replace '^(?:Downloading|Download|Progress|正在下载|下载中|下载进度|进度|下载)[\s:.：…]+', ''
    $text = ($text -replace '[█░▒▓▉-▏#=><|()\[\]]', ' ').Trim()
    $sizePattern = '(?i)(\d+(?:[.,]\d+)?)\s*([KMGT]?i?B)\s*/\s*(\d+(?:[.,]\d+)?)\s*([KMGT]?i?B)'
    $percentPattern = '(\d+(?:[.,]\d+)?)\s*%'
    $size = [regex]::Match($text, $sizePattern)
    $percent = [regex]::Match($text, $percentPattern)
    if (!$size.Success -and !$percent.Success) { return }
    $extra = $text
    if ($size.Success) { $extra = $text.Replace($size.Value, '') }
    if ($percent.Success) { $extra = $extra.Replace($percent.Value, '') }
    if ($extra.Trim()) { return }
    if ($percent.Success) {
        if ([double]$percent.Groups[1].Value.Replace(',', '.') -gt 100) { return }
        return ($percent.Value + ' ' + $size.Value).Trim()
    }
    $scale = @{ B=1; KB=1KB; MB=1MB; GB=1GB; TB=1TB }
    $received = [double]$size.Groups[1].Value.Replace(',', '.') * $scale[$size.Groups[2].Value -replace 'i','']
    $total = [double]$size.Groups[3].Value.Replace(',', '.') * $scale[$size.Groups[4].Value -replace 'i','']
    if ($total -le 0 -or $received -gt $total) { return $size.Value }
    $ratio = [Math]::Floor(1000 * $received / $total) / 10
    return $ratio.ToString('0.#', [Globalization.CultureInfo]::InvariantCulture) + '% ' + $size.Value
}

# 错误与告警即便含有百分比，也必须原样进入诊断。
function Read-UpdateLine([hashtable]$State, [string]$Line, [bool]$IsError) {
    $line = ($Line -replace '\x1B\[[0-?]*[ -/]*[@-~]|[\x00-\x08\x0B-\x1F]', '').Trim()
    if (!$line -or $line -match '^[-\\/|]+$') { return }
    if ($line -match '^(?:error\s*:|fatal\s*:|npm (?:err!|error)\b|错误[：:])') {
        $State.ErrorLine = $true
        if ($line -match '^npm (?:err!|error)\s+code\s+(?:ECONNRESET|ECONNREFUSED|ETIMEDOUT|EAI_AGAIN|ENOTFOUND|ERR_SOCKET_TIMEOUT|E408|E429|E50[0234])\b') {
            $State.NetworkError = $true
        }
        Write-UpdateMessage $line Error
    } elseif ($line -match '^(?:warn(?:ing)?\b|npm warn\b|警告[：:])') {
        Write-UpdateMessage $line Warn
    } elseif ($line -match '%|[bB]\s*/' -and ($progress = Get-DownloadProgress $line)) {
        $State.Progress = $progress
    } elseif ($IsError -or !$State.Quiet) {
        Write-UpdateMessage $line
    } else {
        [void]$State.Lines.Add($line)
    }
}

# 两个流同时读取，原生命令即使长时间无输出也能继续刷新旋转指示符。
function Invoke-UpdateProcess([string]$Exe, [string[]]$Arguments, [string]$Label, [switch]$Quiet) {
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $Exe
    $start.WorkingDirectory = [Environment]::GetFolderPath('UserProfile')
    $start.UseShellExecute = $false
    $start.RedirectStandardOutput = $start.RedirectStandardError = $start.RedirectStandardInput = $true
    $start.StandardOutputEncoding = $start.StandardErrorEncoding = [Text.Encoding]::UTF8
    $start.EnvironmentVariables['NO_COLOR'] = '1'
    $quoted = foreach ($item in $Arguments) {
        '"' + ($item -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
    }
    $start.Arguments = $quoted -join ' '
    $state = @{ NetworkError=$false; Quiet=$Quiet; Lines=[Collections.Generic.List[string]]::new(); ErrorLine=$false; Progress='' }
    $process = [Diagnostics.Process]::Start($start)
    try {
        $process.StandardInput.Close()
        $streams = @(
            @{ Reader=$process.StandardOutput; IsError=$false },
            @{ Reader=$process.StandardError; IsError=$true }
        )
        foreach ($stream in $streams) {
            $stream.Buffer = [char[]]::new(4096)
            $stream.Partial = ''
            $stream.Pending = $stream.Reader.ReadAsync($stream.Buffer, 0, $stream.Buffer.Length)
        }
        $clock = [Diagnostics.Stopwatch]::StartNew()
        $tick = -1
        do {
            $pending = $false
            $received = $false
            foreach ($stream in $streams) {
                if (!$stream.Pending) { continue }
                if ($stream.Pending.IsCompleted) {
                    $length = $stream.Pending.GetAwaiter().GetResult()
                    if ($length -eq 0) {
                        Read-UpdateLine $state $stream.Partial $stream.IsError
                        $stream.Pending = $null
                        continue
                    }
                    $received = $true
                    $parts = ($stream.Partial + [string]::new($stream.Buffer, 0, $length)) -split '[\r\n]'
                    $stream.Partial = $parts[-1]
                    for ($i = 0; $i -lt $parts.Count - 1; $i++) {
                        Read-UpdateLine $state $parts[$i] $stream.IsError
                    }
                    $stream.Pending = $stream.Reader.ReadAsync($stream.Buffer, 0, $stream.Buffer.Length)
                }
                $pending = $true
            }
            $next = [int]($clock.ElapsedMilliseconds / 120)
            if ($next -ne $tick) {
                $tick = $next
                Show-UpdateFrame $Label $state.Progress $tick
            }
            if (!$received) { Start-Sleep -Milliseconds 35 }
        } while ($pending -or !$process.HasExited)
        $code = $process.ExitCode
    } finally {
        Clear-UpdateFrame
        if (!$process.HasExited) { $process.Kill() }
        $process.Dispose()
    }
    if (!$Quiet) { Write-UpdateMessage "$Label 退出码 $code" }
    if ($code -in @(130, -1073741510, -2147467260, -1978335113, -1978334964)) { throw [OperationCanceledException]::new() }
    if ($state.Progress) { Write-UpdateMessage "$Label 最后报告的进度 $($state.Progress)" }
    $rawCode = $code
    if ($state.ErrorLine -and $code -eq 0) { $code = 1 }
    return [pscustomobject]@{ Code=$code; RawCode=$rawCode; NetworkError=$state.NetworkError; Lines=$state.Lines.ToArray(); ErrorLine=$state.ErrorLine }
}


function Write-UpdateFailure([string]$Message) {
    $script:Failed++
    Write-UpdateMessage "未完成　$Message" Error
}

function Get-UpdateExecutable([string]$Name) {
    $command = Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($command) { return $command.Source }
    if ($Name -eq 'winget.exe' -and $env:LOCALAPPDATA) {
        $aliasPath = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
        if (Test-Path -LiteralPath $aliasPath -PathType Leaf) { return $aliasPath }
    }
}

# 只读清单有时包含其它软件和私有包名，失败时仅展示原生命令的诊断末行。
function Assert-UpdateResult($Result, [string]$Label) {
    if ($Result.Code -eq 0 -and !$Result.ErrorLine) { return }
    $detail = ''
    if ($Result.Lines.Count -and $Result.Lines[-1] -notmatch '^[\{\}\[\]"]') {
        $detail = '，' + $Result.Lines[-1]
    }
    if ($Result.ErrorLine -and $Result.PSObject.Properties['RawCode'] -and $Result.RawCode -eq 0) {
        throw "$Label 输出了明确错误，请检查上方诊断。"
    }
    throw "$Label 退出码 $($Result.Code)$detail"
}

function Get-WingetUpdates([string[]]$Rows, [string[]]$Pins) {
    $candidates = @{}
    foreach ($line in $Rows) {
        # 只接受完整 ID、当前版本和目标版本，避免把包名或截断 ID 当作升级对象。
        if ($line -cnotmatch '\s+([A-Za-z0-9_.-]+)\s+([0-9][0-9A-Za-z_+.-]*)\s+([0-9][0-9A-Za-z_+.-]*)(?:\s+winget)?$') { continue }
        $id = $Matches[1]
        $current = $Matches[2]
        $target = $Matches[3]
        if ($id -cnotin $script:WingetIds -and $id -cnotmatch '^(Python\.Python\.3\.\d+|Microsoft\.OpenJDK\.\d+)$') { continue }
        if ($Pins -match ('(?:^|\s)' + [regex]::Escape($id) + '(?:\s|$)')) {
            Write-UpdateMessage "已锁定，跳过 $id"
            continue
        }
        if ($candidates.ContainsKey($id)) {
            Write-UpdateMessage "检测到多条安装记录，跳过 $id" Warn
            $candidates[$id] = $null
            continue
        }
        $candidates[$id] = [pscustomobject]@{ Id=$id; Current=$current; Target=$target }
    }
    foreach ($key in ($candidates.Keys | Sort-Object)) {
        if ($candidates[$key]) { $candidates[$key] }
    }
}

function Invoke-WingetUpdates([string]$Exe) {
    Write-UpdateMessage '检查 WinGet 开发工具更新与版本锁定，软件源为 winget。' Title
    $options = @('--source','winget','--disable-interactivity')
    $available = Invoke-UpdateProcess $Exe (@('list','--upgrade-available') + $options) 'winget list' -Quiet
    # WinGet 在无匹配包或没有适用更新时也可能返回非零。
    if ($available.Code -in @(-1978335212,-1978335189) -and !$available.ErrorLine) {
        Write-UpdateMessage 'WinGet 没有匹配的更新。'
        return
    }
    Assert-UpdateResult $available 'WinGet 可用更新检查'
    $pins = Invoke-UpdateProcess $Exe (@('pin','list') + $options) 'winget pin list' -Quiet
    Assert-UpdateResult $pins 'WinGet 锁定检查'
    $targets = @(Get-WingetUpdates $available.Lines $pins.Lines)
    Write-UpdateMessage "WinGet 识别到 $($targets.Count) 个可升级的开发工具。"
    foreach ($item in $targets) {
        $id = $item.Id
        $selector = @('--id',$id,'--exact') + $options
        try {
            Write-UpdateMessage "WinGet  $id  $($item.Current) -> $($item.Target)"
            $upgrade = Invoke-UpdateProcess $Exe (@('upgrade') + $selector + @('--version',$item.Target,'--silent')) $id
            Assert-UpdateResult $upgrade $id
            $after = Invoke-UpdateProcess $Exe (@('list') + $selector) $id -Quiet
            Assert-UpdateResult $after "$id 版本复查"
            $record = '\s+' + [regex]::Escape($id) + '\s+' + [regex]::Escape($item.Target) + '(?:\s|$)'
            if (!($after.Lines -cmatch $record)) { throw "$id 未能确认目标版本 $($item.Target)" }
            Write-UpdateMessage "已更新  $id  $($item.Target)" Success
            $script:Updated++
        } catch [OperationCanceledException] {
            throw
        } catch {
            Write-UpdateFailure $_.Exception.Message
        }
    }
}

# 直接使用同一 Node.js 安装的 npm CLI，不经 cmd.exe 解析命令字符串。
function Get-GlobalNpmTools([string]$Node, [string]$Cli, [switch]$Recheck) {
    $inventory = Invoke-UpdateProcess $Node @($Cli,'list','--global','--depth=0','--json','--offline') 'npm list' -Quiet
    Assert-UpdateResult $inventory 'npm 全局清单'
    $json = ($inventory.Lines -join "`n") | ConvertFrom-Json -ErrorAction Stop
    if (!$json -or $json.PSObject.Properties['error']) { throw '无法核实 npm 全局包清单。' }
    $tools = @{}
    if (!$json.PSObject.Properties['dependencies']) { return $tools }
    foreach ($name in $script:NpmNames) {
        $property = $json.dependencies.PSObject.Properties[$name]
        if (!$property) { continue }
        $entry = @{}
        foreach ($field in $property.Value.PSObject.Properties) { $entry[$field.Name] = $field.Value }
        if ($entry['link'] -or $entry['invalid'] -or $entry['missing'] -or $entry['overridden'] -or
            $entry['resolved'] -match '^(?:file:|git|link:)' -or $entry['version'] -notmatch '^\d+\.\d+\.\d+') {
            if (!$Recheck) { Write-UpdateMessage "npm 跳过链接、被覆盖或无法核实的包 $name" Warn }
            continue
        }
        $tools[$name] = $entry.version
    }
    return $tools
}

# 仅保留出口地区，不输出公网 IP。沿用当前进程已有代理。
function Get-JobsPublicRegion([string]$Curl) {
    if ($env:JOBS_DOWNLOAD_REGION) {
        $requested = $env:JOBS_DOWNLOAD_REGION.ToUpperInvariant()
        if ($requested -in @('CN','OVERSEAS')) { return $requested }
        return 'unknown'
    }
    if (!$Curl) { return 'unknown' }
    try {
        $lines = @(& $Curl -q -sf --proto '=https' --connect-timeout 2 --max-time 3 --max-filesize 4096 'https://www.cloudflare.com/cdn-cgi/trace' 2>$null | Where-Object { $_ -clike 'loc=*' })
        if ($LASTEXITCODE -eq 0 -and $lines.Count -eq 1 -and $lines[0] -cmatch '^loc=([A-Z]{2})$' -and $Matches[1] -cne 'XX') { return $Matches[1] }
    } catch [Management.Automation.PipelineStoppedException] { throw }
      catch [OperationCanceledException] { throw }
      catch {}
    return 'unknown'
}

# 仅大陆有双源可选。镜像足够快时优先使用，慢时比较实测速度。
function Get-JobsPublicOrder([string]$Region, [string]$Official, [string]$Mirror, [long]$DirectRate, [long]$MirrorRate) {
    if ($Region -cne 'CN' -or $MirrorRate -le 0) { return $Official }
    if ($MirrorRate -ge 131072 -or $MirrorRate -gt $DirectRate) { return $Mirror, $Official }
    return $Official, $Mirror
}

# 用户或安装目录有显式设置时完全沿用 npm 行为，避免将私有包、凭据或代理配置带到镜像。
function Test-UpdateNpmDefault([string]$Node, [string]$Cli) {
    if ([Environment]::GetEnvironmentVariables().Keys -match '^(?:npm_config_|npm_token$|node_auth_token$)') { return $false }
    $user = [Environment]::GetFolderPath('UserProfile')
    $prefix = Split-Path -Parent $Node
    $paths = @((Join-Path $user '.npmrc'),(Join-Path $prefix 'etc/npmrc'),(Join-Path $prefix '.npmrc'))
    if ($env:APPDATA) { $paths += Join-Path $env:APPDATA 'npm/etc/npmrc' }
    foreach ($path in $paths) { if (Test-Path -LiteralPath $path) { return $false } }
    $builtin = Join-Path (Split-Path -Parent (Split-Path -Parent $Cli)) 'npmrc'
    if ((Test-Path -LiteralPath $builtin) -and (Select-String -LiteralPath $builtin -Pattern 'registry|proxy|auth|token|userconfig|globalconfig' -Quiet)) { return $false }
    return $true
}

# 探测固定白名单中该包的真实元数据，限时限量，不使用或展示 npm 凭据。
function Read-UpdateNpmSample([string]$Curl, [string]$Source, [string]$Name) {
    if ($script:NpmNames -cnotcontains $Name) { return }
    $url = $Source + '/' + $Name.Replace('/', '%2f') + '/latest'
    $file = [IO.Path]::GetTempFileName()
    try {
        $received = & $Curl -q -sf --proto '=https' --max-time 4 --connect-timeout 2 --max-filesize 524288 -o $file -w '%{http_code} %{speed_download}' $url 2>$null
        if ($LASTEXITCODE -ne 0 -or $received -notmatch '^200 ([0-9]+)(?:\.[0-9]+)?$') { return }
        $rate = [long]$Matches[1]
        $meta = [IO.File]::ReadAllText($file) | ConvertFrom-Json -ErrorAction Stop
        if ($meta.name -cne $Name -or $meta.version -notmatch '^\d+\.\d+\.\d+' -or $meta.dist.integrity -cnotmatch '^sha512-[A-Za-z0-9+/]{86}==$') { return }
        return [pscustomobject]@{ Rate=$rate; Version=$meta.version; Integrity=$meta.dist.integrity }
    } catch [Management.Automation.PipelineStoppedException] { throw }
      catch [OperationCanceledException] { throw }
      catch {}
    finally { [IO.File]::Delete($file) }
}

function Get-UpdateNpmRoutes([string]$Name, [string]$Curl, [string]$Region, [ref]$Slow) {
    $official = 'https://registry.npmjs.org'
    if ($null -ne $Slow) { $Slow.Value = $false }
    # 在发送任何镜像请求之前判断地区。境外和未知地区只测官方源。
    if ($Region -cne 'CN') {
        $direct = Read-UpdateNpmSample $Curl $official $Name
        if ($null -ne $Slow) { $Slow.Value = !$direct -or $direct.Rate -lt 131072 }
        return $official
    }
    $mirror = 'https://registry.npmmirror.com'
    $other = Read-UpdateNpmSample $Curl $mirror $Name
    $direct = Read-UpdateNpmSample $Curl $official $Name
    if (!$other) { return $official }
    if ($direct -and ($direct.Version -cne $other.Version -or $direct.Integrity -cne $other.Integrity)) {
        Write-UpdateMessage "$Name 镜像版本或摘要不一致，保留官方源。" Warn
        return $official
    }
    $rate = if ($direct) { $direct.Rate } else { 0 }
    return Get-JobsPublicOrder $Region $official $mirror $rate $other.Rate
}

function Invoke-UpdateNpmTool([string]$Node, [string]$Cli, [string]$Name, [string]$Version, [string[]]$Routes, [switch]$Slow) {
    # 只有官方源时，用更低的并发与更长的请求超时重试。空路由代表显式配置，原样交给 npm。
    $officialOnly = $Routes.Count -eq 1 -and $Routes[0] -ceq 'https://registry.npmjs.org'
    if ($officialOnly) { $Routes = @($Routes[0], $Routes[0]) }
    for ($i = 0; $i -lt $Routes.Count; $i++) {
        $options = @($Cli,'update','--global','--engine-strict','--no-fund','--no-audit')
        if ($Routes[$i]) {
            Write-UpdateMessage "npm  $Name  $($Routes[$i])"
            $options += '--registry=' + $Routes[$i]
            if ($i + 1 -lt $Routes.Count) {
                $options += @('--fetch-retries=0','--fetch-timeout=30000')
                if ($Slow) {
                    Write-UpdateMessage "$Name 官方源低速或测速未成功，本次降低下载并发。"
                    $options += '--maxsockets=2'
                }
            } elseif ($officialOnly) {
                $options += @('--fetch-retries=0','--fetch-timeout=60000','--maxsockets=1')
            }
        }
        $result = Invoke-UpdateProcess $Node ($options + $Name) $Name
        if ($result.Code -eq 0 -or $i + 1 -ge $Routes.Count -or !$result.NetworkError) { return $result }
        $installed = Get-GlobalNpmTools $Node $Cli -Recheck
        if (!$installed.ContainsKey($Name) -or $installed[$Name] -cne $Version) { return $result }
        if ($officialOnly) {
            Write-UpdateMessage "$Name 下载中断，复查版本未变，使用官方源单连接重试一次。" Warn
        } else {
            Write-UpdateMessage "$Name 下载中断，复查版本未变，换源重试一次。" Warn
        }
    }
}

function Invoke-NpmUpdates([string]$Node, [string]$Cli) {
    Write-UpdateMessage '检查现有 npm 全局工具，保留显式软件源和全局安装目录。' Title
    $tools = Get-GlobalNpmTools $Node $Cli
    Write-UpdateMessage "npm 识别到 $($tools.Count) 个受管全局工具。"
    $curl = $null
    if ($tools.Count -and (Test-UpdateNpmDefault $Node $Cli)) {
        $curl = Join-Path ([Environment]::SystemDirectory) 'curl.exe'
        if (![IO.File]::Exists($curl)) { $curl = $null }
        if ($curl) { $region = Get-JobsPublicRegion $curl }
    }
    foreach ($name in $script:NpmNames) {
        if (!$tools.ContainsKey($name)) { continue }
        try {
            Write-UpdateMessage "npm  $name  $($tools[$name])"
            $routes = @('')
            $slow = $false
            if ($curl) { $routes = @(Get-UpdateNpmRoutes $name $curl $region ([ref]$slow)) }
            $result = Invoke-UpdateNpmTool $Node $Cli $name $tools[$name] $routes -Slow:$slow
            Assert-UpdateResult $result $name
            $after = Get-GlobalNpmTools $Node $Cli -Recheck
            if (!$after.ContainsKey($name)) { throw "npm 无法复查 $name 的实际版本。" }
            if ($tools[$name] -eq $after[$name]) {
                Write-UpdateMessage "版本未变  $name  $($after[$name])"
            } else {
                Write-UpdateMessage "已更新  $name  $($tools[$name]) -> $($after[$name])" Success
                $script:Updated++
            }
        } catch [OperationCanceledException] {
            throw
        } catch {
            Write-UpdateFailure $_.Exception.Message
        }
    }
}

function Confirm-EnvironmentUpdate([string]$Path) {
    Write-UpdateMessage '更新开发环境（update）' Title
    Write-UpdateMessage '先按官方稳定版补装或升级 Git for Windows。其他 WinGet 与 npm 工具仅更新已安装的清单项，保留锁定版本。' Intro
    Write-UpdateMessage '安装器可能请求授权。Ctrl+C 停止后续更新，已完成的升级不会回滚。' Intro
    Write-UpdateMessage "日志  $Path" Intro
    if ($Host.Name -ne 'ConsoleHost' -or [Console]::IsInputRedirected) {
        throw [OperationCanceledException]::new()
    }
    do {
        $prompt = '按回车继续，Ctrl+C 取消：'
        if ($script:Color) { $prompt = [string][char]27 + '[1;31m' + $prompt + [char]27 + '[0m' }
        [Console]::Write($prompt)
        $answer = [Console]::ReadLine()
        if ($null -eq $answer) { throw [OperationCanceledException]::new() }
    } while ($answer.Length -gt 0)
}

function Invoke-EnvironmentUpdate {
    $script:Failed = $script:Updated = $script:Warnings = 0
    try {
        Write-UpdateMessage '检查 Git for Windows。'
        Invoke-JobsWindowsGitHealth
        Write-UpdateMessage 'Git 可用。以下更新计数仅包含 WinGet 和 npm。' Success
    } catch [OperationCanceledException] { throw }
    catch { Write-UpdateFailure $_.Exception.Message }
    $winget = Get-UpdateExecutable 'winget.exe'
    if ($winget) {
        try { Invoke-WingetUpdates $winget }
        catch [OperationCanceledException] { throw }
        catch { Write-UpdateFailure $_.Exception.Message }
    } else {
        Write-UpdateMessage '未找到 WinGet，跳过 WinGet 更新。' Warn
    }
    $cli = $null
    $node = Get-UpdateExecutable 'node.exe'
    if ($node) {
        $cli = Join-Path ([IO.Path]::GetDirectoryName($node)) 'node_modules/npm/bin/npm-cli.js'
        if (Test-Path -LiteralPath $cli -PathType Leaf) {
            try { Invoke-NpmUpdates $node $cli }
            catch [OperationCanceledException] { throw }
            catch { Write-UpdateFailure $_.Exception.Message }
        } else {
            $cli = $null
            Write-UpdateMessage '当前 Node.js 未附带 npm，跳过全局工具更新。' Warn
        }
    } else {
        Write-UpdateMessage '未找到 Node.js，跳过 npm 全局工具更新。'
    }
    if (!$winget -and !$cli) { Write-UpdateFailure '没有可用的 WinGet 或 npm 入口。' }
    Write-UpdateMessage "已更新 $script:Updated 项，警告 $script:Warnings 条，未完成 $script:Failed 项。"
    Write-UpdateMessage "日志  $script:LogFile"
    return [int]($script:Failed -gt 0)
}

# 测试只加载函数，直接启动时才接管当前会话。
if ($MyInvocation.InvocationName -eq '.') { return }
$ErrorActionPreference = 'Stop'
$styleState = $null
$resultCode = 130
try {
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { throw '请在 Windows 上运行此入口。' }
    $styleState = New-JobsTerminalStyleState
    Start-JobsTerminalStyle $styleState -TextOnly
    $script:Interactive = $Host.Name -eq 'ConsoleHost' -and ![Console]::IsOutputRedirected -and
        !(Test-Path Env:NO_COLOR) -and $env:TERM -ne 'dumb' -and $env:PLAIN_OUTPUT -ne '1'
    $script:Color = $script:Interactive -and $styleState -and $Host.UI.PSObject.Properties['SupportsVirtualTerminal'] -and $Host.UI.SupportsVirtualTerminal
    $plannedLog = Join-Path ([IO.Path]::GetTempPath()) ('Jobs-Update-' + [Guid]::NewGuid().ToString('N') + '.log')
    Confirm-EnvironmentUpdate $plannedLog
    $script:LogFile = $plannedLog
    [IO.File]::WriteAllText($script:LogFile, '', [Text.UTF8Encoding]::new($true))
    $scripts = if ((Split-Path $PSScriptRoot -Leaf) -eq 'Update.ps1') { Split-Path $PSScriptRoot -Parent } else { $PSScriptRoot }
    Import-Module (Join-Path $scripts 'GitHealth.psm1') -DisableNameChecking -ErrorAction Stop
    $resultCode = Invoke-EnvironmentUpdate
} catch [OperationCanceledException] {
    $resultCode = 130
} catch {
    [Console]::Error.WriteLine('更新失败　' + $_.Exception.Message)
    $resultCode = 1
} finally {
    Clear-UpdateFrame
    try { if ($script:LogFile) { Write-UpdateMessage "更新开发环境 退出码 $resultCode" } }
    finally { Stop-JobsTerminalStyle $styleState }
    if ($resultCode -eq 130) {
        [Console]::Error.WriteLine('更新已取消。')
        if ($script:LogFile) { [IO.File]::AppendAllText($script:LogFile, "更新已取消。`r`n") }
        exit 130
    }
}
exit $resultCode
