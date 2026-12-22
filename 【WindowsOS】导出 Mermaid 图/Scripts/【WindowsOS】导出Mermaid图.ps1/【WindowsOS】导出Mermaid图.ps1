#requires -Version 5.1
# 【WindowsOS】导出Mermaid图。读取 Markdown，在本机调用随包渲染器，不修改源文档。
# 双击同名 .cmd 启动，Ctrl+C 停止。-Check 只读，-Yes 适用于指定源的批量任务。
# 缺少的命令仅缓存在用户目录，来源及检查结果记录在系统临时目录。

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

function Show-ExporterIntro {
    $green = if ($red) { [char]27 + '[0;32m' } else { '' }
    Write-Host "${green}【WindowsOS】导出 Mermaid 图${reset}"
    Write-Host "${green}1、从 Markdown 完整导出 SVG、PNG 或 PDF，在本机渲染，源文件保持不变。${reset}"
    Write-Host "${green}2、选中文档直接使用，也可输入或拖入文件或目录。来源留空或路径无效会重问。输出目录回车默认桌面。${reset}"
    Write-Host "${green}3、单个文件直接保存，多个文件放入新建的「Mermaid 导出」文件夹，重名自动编号。${reset}"
    Write-Host "${green}4、首次缺少 Node.js、fzf 或渲染依赖时联网下载到个人缓存。启动日志在系统临时目录。${reset}"
}

function Get-ExporterOptions([string[]]$Values) {
    $mode = 'interactive'
    $sources = 0
    $forward = [Collections.Generic.List[string]]::new()
    for ($i = 0; $i -lt $Values.Count; $i++) {
        $item = $Values[$i]
        if ($item -eq '--') {
            $sources += $Values.Count - $i - 1
            for (; $i -lt $Values.Count; $i++) { $forward.Add($Values[$i]) }
            break
        }
        switch -Regex ($item) {
            '^--?(help|h)$' { return @{ Mode = 'help' } }
            '^--?check$' { return @{ Mode = 'check' } }
            '^--?yes$' { $mode = 'yes' }
            '^--?interactive$' { $mode = 'interactive' }
            '^--?(format|theme|scale|output)$' {
                $forward.Add('--' + $Matches[1].ToLowerInvariant())
                $i++
                if ($i -ge $Values.Count -or !$Values[$i]) { throw "缺少选项值 $item" }
                $forward.Add($Values[$i])
            }
            default {
                if ($item.StartsWith('-')) { throw "未知选项 $item，请查看 -Help" }
                $forward.Add($item)
                $sources++
            }
        }
    }
    if ($mode -eq 'yes' -and !$sources) { throw '-Yes 需要指定文件或目录' }
    return @{ Mode = $mode; Arguments = $forward.ToArray() }
}

function Write-ExporterStatus([string]$Text, [string]$Url) {
    $shown = $Text
    if ($red) {
        $shown = [regex]::Replace($Text, '(退出码\s*)([+-]?[0-9]+)', {
            param($match)
            $code = $match.Groups[2].Value
            $style = if ($code -match '^[+-]?0+$') { [string][char]27 + '[1;32m' } else { $red }
            return $match.Groups[1].Value + $style + $code + $reset
        })
    }
    if ($Url) { $shown += " $link$Url$reset" }
    Write-Host $shown
    if ($logFile) {
        [IO.File]::AppendAllText($logFile, "$Text $Url" + [Environment]::NewLine, [Text.Encoding]::UTF8)
    }
}

function Test-ExporterTool([string]$Name, [string]$File) {
    if (!$File -or ![IO.File]::Exists($File) -or $File -match '\\WindowsApps\\') { return $false }
    try {
        $version = & $File --version 2>$null
        if ($LASTEXITCODE -ne 0) { return $false }
        if ($Name -eq 'node') { return ($version -match '^v([0-9]+)\.' -and [int]$Matches[1] -ge 22) }
        return ($version -match '^[0-9]+\.[0-9]+')
    } catch { return $false }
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

# 仅明确大陆可自动使用大陆镜像。镜像持续低速时按实际传输速率选路。
function Get-JobsPublicOrder([string]$Region, [string]$Official, [string]$Mirror, [long]$DirectRate, [long]$MirrorRate) {
    if ($Region -cne 'CN' -or $MirrorRate -le 0) { return $Official }
    if ($MirrorRate -ge 131072 -or $MirrorRate -gt $DirectRate) { return $Mirror, $Official }
    return $Official, $Mirror
}

# 上轮下载失败后，不能把旧出口选出的大陆地址带到新网络。
function Test-JobsMainlandRetry {
    if (![Environment]::SystemDirectory) { return $false }
    $curl = Join-Path ([Environment]::SystemDirectory) 'curl.exe'
    return [IO.File]::Exists($curl) -and (Get-JobsPublicRegion $curl) -ceq 'CN'
}

# 只认可目标文件开头 64 KiB 的 HTTPS 206 响应。拒绝登录页、HTML 拦截、忽略 Range 的大文件。
function Measure-JobsArchiveRate([string]$Curl, [string]$Url) {
    $file = [IO.Path]::GetTempFileName()
    try {
        $stats = & $Curl -q -sfL --proto '=https' --proto-redir '=https' --connect-timeout 2 --max-time 4 --range 0-65535 --max-filesize 65536 --output $file --write-out '%{http_code} %{speed_download}' $Url 2>$null
        if ($LASTEXITCODE -ne 0 -or $stats -notmatch '^206 ([0-9]+)(?:\.[0-9]+)?$') { return 0 }
        $rate = [long]$Matches[1]
        $body = [IO.File]::ReadAllBytes($file)
        if ($body.Length -ne 65536) { return 0 }
        if ($Url.EndsWith('.exe')) {
            if ($body[0] -ne 77 -or $body[1] -ne 90) { return 0 }
        } elseif ([BitConverter]::ToUInt32($body,0) -ne 0x04034b50) { return 0 }
        return $rate
    } catch [Management.Automation.PipelineStoppedException] { throw }
      catch [OperationCanceledException] { throw }
      catch { return 0 }
    finally { [IO.File]::Delete($file) }
}

# 只重排已锁定版本和摘要的公开归档。私有地址、非标准参数和其他发布站保持原样。
function Get-JobsArchiveRoutes([string]$Url, [string]$Sha256) {
    if ($Sha256 -notmatch '^[A-Fa-f0-9]{64}$') { return $Url }
    if ($Url -cmatch '^https://go\.dev/dl/(go[0-9]+\.[0-9]+\.[0-9]+\.windows-(?:amd64|arm64)\.zip)$') {
        $other = 'https://mirrors.aliyun.com/golang/' + $Matches[1]
    } elseif ($Url -cmatch '^https://nodejs\.org/dist/(v[0-9]+\.[0-9]+\.[0-9]+/(?:win-(?:x64|arm64)/node\.exe|node-v[0-9]+\.[0-9]+\.[0-9]+-win-(?:x64|arm64)\.zip))$') {
        $other = 'https://cdn.npmmirror.com/binaries/node/' + $Matches[1]
    } else { return $Url }
    if (![Environment]::SystemDirectory) { return $Url }
    $curl = Join-Path ([Environment]::SystemDirectory) 'curl.exe'
    if (![IO.File]::Exists($curl)) { return $Url }
    $region = Get-JobsPublicRegion $curl
    $directRate = Measure-JobsArchiveRate $curl $Url
    if ($region -cne 'CN') { return $Url }
    $mirrorRate = Measure-JobsArchiveRate $curl $other
    if (!$mirrorRate) { return $Url }
    return Get-JobsPublicOrder $region $Url $other $directRate $mirrorRate
}

# 网络中断只重试本次依赖下载，摘要不匹配或本地写入失败时停止。
function Receive-ExporterTool([string]$Url, [string]$File, [string]$Hash) {
    $curl = Join-Path ([Environment]::SystemDirectory) 'curl.exe'
    if (![IO.File]::Exists($curl)) { throw '未找到系统 curl.exe，请检查 Windows 系统组件。' }
    $original = $Url
    $routes = @(Get-JobsArchiveRoutes $original $Hash)
    $delay = 2
    $attempt = 0
    while ($true) {
        if ($attempt -gt 0 -and $routes.Count -gt 1 -and !(Test-JobsMainlandRetry)) { $routes = @($original) }
        $Url = $routes[$attempt % $routes.Count]
        $floor = if ($attempt + 1 -lt $routes.Count) { 131072 } else { 1 }
        Write-ExporterStatus "下载到 $File" $Url
        $http = & $curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 15 `
            --speed-limit $floor --speed-time 20 --write-out '%{http_code}' --output $File $Url
        $result = $LASTEXITCODE
        if ($result -eq 0) {
            if ((Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -ne $Hash) {
                throw "下载校验失败，已停止。$Url"
            }
            return
        }
        if ($result -notin 5,6,7,16,18,28,35,52,55,56,92 -and
            !($result -eq 22 -and ($http -match '^(408|429|5[0-9]{2})$' -or ($attempt + 1 -lt $routes.Count -and $http -in @('403','404'))))) {
            throw "下载失败，curl $result，HTTP $http"
        }
        Write-ExporterStatus "网络传输中断，$delay 秒后重试，Ctrl+C 可停止。"
        Start-Sleep -Seconds $delay
        $delay = [Math]::Min(30, $delay * 2)
        $attempt++
    }
}

function Resolve-ExporterTool([string]$Name) {
    $commandName = if ($windowsHost) { "$Name.exe" } else { $Name }
    $systemTool = Get-Command $commandName -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1 -ExpandProperty Source
    if (Test-ExporterTool $Name $systemTool) {
        Write-ExporterStatus "已就绪  $systemTool"
        return $systemTool
    }
    if ($Name -eq 'node') {
        $arch = if ($arm) { 'arm64' } else { 'x64' }
        $url = "https://nodejs.org/dist/v24.14.0/win-$arch/node.exe"
        $hash = if ($arm) { '8c5fd45a4a1fd3cc4a6f07da8803b05194108906cb6fb7d962448a12582a5922' }
                else { '63c259c81e5d472b5f11c8d506070130cb04a1ecf84b80377a34ed6ec9048088' }
        $folder = Join-Path $tools "node-v24.14.0-$arch"
    } else {
        $arch = if ($arm) { 'arm64' } else { 'amd64' }
        $url = "https://github.com/junegunn/fzf/releases/download/v0.67.0/fzf-0.67.0-windows_$arch.zip"
        $hash = if ($arm) { '4a39934cc8f670048a7fb21dde09096adcbda7adc676010dd9cec90780d3b9df' }
                else { 'cad95326ed416d14226a03425513b049f5bc9a41f30a355e5fe204a29e666867' }
        $folder = Join-Path $tools "fzf-0.67.0-$arch"
    }
    $target = Join-Path $folder "$Name.exe"
    if (Test-ExporterTool $Name $target) {
        Write-ExporterStatus "已就绪  $target"
        return $target
    }
    if ($options.Mode -eq 'check') {
        Write-ExporterStatus "缺少可用的 $Name，运行时将准备到 $target"
        return
    }
    if (!$windowsHost -or ![Environment]::Is64BitOperatingSystem) { throw '需要 Windows x64 或 ARM64。' }
    $stage = Join-Path $folder ([Guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($stage)
    try {
        Write-ExporterStatus "正在准备 $target"
        $candidate = Join-Path $stage "$Name.exe"
        if ($Name -eq 'node') {
            Receive-ExporterTool $url $candidate $hash
        } else {
            $archive = Join-Path $stage 'fzf.zip'
            Receive-ExporterTool $url $archive $hash
            Add-Type -AssemblyName System.IO.Compression.FileSystem
            [IO.Compression.ZipFile]::ExtractToDirectory($archive, $stage)
        }
        if (!(Test-ExporterTool $Name $candidate)) { throw "下载的 $Name 无法运行" }
        if ([IO.File]::Exists($target)) { [IO.File]::Replace($candidate, $target, $null) }
        else { [IO.File]::Move($candidate, $target) }
        if (!(Test-ExporterTool $Name $target)) { throw "安装后复检失败 $target" }
        Write-ExporterStatus "已就绪  $target"
        return $target
    } finally {
        Remove-Item -LiteralPath $stage -Recurse -Force
    }
}

function Invoke-Exporter([string[]]$Values) {
    Show-ExporterIntro
    $options = Get-ExporterOptions $Values
    if ($options.Mode -eq 'help') {
        Write-Host '用法：导出Mermaid图.cmd [-Yes] [-Format svg|png|pdf|all] [-Theme light|dark|transparent] [-Scale 1|2|3|4] [-Output 目录] [--] [文件或目录…]'
        Write-Host '也可用 --format 等双横线选项。-Check 只读检查。-Yes 跳过确认和菜单，需要指定源，默认 SVG、浅色、3 倍 PNG、桌面。'
        return 0
    }
    if ($options.Mode -eq 'interactive') {
        if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected -or $Host.Name -ne 'ConsoleHost') {
            throw '请在交互终端中启动，或用 -Yes 指定文件或目录。'
        }
        do {
            Write-Host -NoNewline "${red}按回车继续，Ctrl+C 取消。${reset} "
            $answer = [Console]::ReadLine()
            if ($null -eq $answer) { return 130 }
        } until ($answer.Length -eq 0)
    }
    $entry = Join-Path $PSScriptRoot 'export.cjs'
    if (![IO.File]::Exists($entry)) { throw "缺少随包文件 $entry" }
    $logFile = $null
    if ($options.Mode -ne 'check') {
        $logFile = Join-Path ([IO.Path]::GetTempPath()) ('JobsMermaidExporter-' + [Guid]::NewGuid() + '.log')
        Write-ExporterStatus "启动日志  $logFile"
    }
    $windowsHost = [Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT
    $arm = $env:PROCESSOR_ARCHITECTURE -eq 'ARM64' -or $env:PROCESSOR_ARCHITEW6432 -eq 'ARM64'
    $cache = $env:JOBS_MERMAID_CACHE
    if (!$cache) { $cache = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'JobsMermaidExporter' }
    $tools = Join-Path $cache 'tools'
    $node = Resolve-ExporterTool node
    if ($options.Mode -ne 'yes') { $fzf = Resolve-ExporterTool fzf }
    if ($options.Mode -eq 'check') { return 0 }

    # 避免拼接 PowerShell 或 cmd 文本。5.1 下保留带空格目录末尾的反斜杠。
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $node
    $start.UseShellExecute = $false
    $start.WorkingDirectory = $PWD.ProviderPath
    $start.EnvironmentVariables['JOBS_MERMAID_DESKTOP'] = [Environment]::GetFolderPath('DesktopDirectory')
    if ($fzf) {
        $start.EnvironmentVariables['JOBS_MERMAID_FZF'] = $fzf
        $start.EnvironmentVariables['PATH'] = [IO.Path]::GetDirectoryName($fzf) + [IO.Path]::PathSeparator + $env:PATH
    }
    $parameters = @($entry, ('--' + $options.Mode)) + $options.Arguments
    if ($start.PSObject.Properties['ArgumentList']) {
        foreach ($item in $parameters) { $start.ArgumentList.Add($item) }
    } else {
        $quoted = foreach ($item in $parameters) {
            '"' + ($item -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
        }
        $start.Arguments = $quoted -join ' '
    }
    $process = [Diagnostics.Process]::Start($start)
    try {
        $process.WaitForExit()
        Write-ExporterStatus "导出程序退出码  $($process.ExitCode)"
        return $process.ExitCode
    } finally { $process.Dispose() }
}

$styleState = $null
$red = $blue = $link = $reset = ''
try {
    if ($args.Count -eq 0 -or $args[0] -notmatch '^--?(check|help|yes|h)$') {
        $styleState = New-JobsTerminalStyleState
        Start-JobsTerminalStyle $styleState -TextOnly
        if ($styleState -and $Host.UI.SupportsVirtualTerminal -and !(Test-Path Env:NO_COLOR)) {
            $red = [char]27 + '[1;31m'
            $blue = [char]27 + '[0;34m'
            $link = [char]27 + '[32;4m'
            $reset = [char]27 + '[0m'
        }
    }
    $ErrorActionPreference = 'Stop'
    $result = Invoke-Exporter $args
    exit $result
} catch {
    [Console]::Error.WriteLine('导出失败  ' + $_.Exception.Message)
    exit 1
} finally {
    Stop-JobsTerminalStyle $styleState
}
