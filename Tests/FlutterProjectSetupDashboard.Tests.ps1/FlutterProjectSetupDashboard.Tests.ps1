# FlutterProjectSetupDashboard.Tests.ps1 | 阶段、原始输出与机器协议门禁。
# Created by Jobs on 2026年10月28日，星期三.

# JOBS_SOURCE_LAYOUT_ROOT_V1：只解析本文件逻辑目录，发布 flat 副本保持原资源基准。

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
$script:JobsLayoutFlutterProjectSetupDashboardTestsRoot = $(if ([IO.Path]::GetFileName($PSScriptRoot) -ceq 'FlutterProjectSetupDashboard.Tests.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot })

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
$ErrorActionPreference='Stop'
$root=Split-Path -Parent ${script:JobsLayoutFlutterProjectSetupDashboardTestsRoot}
$count=0
function Assert($Value,[string]$Message){$script:count++;if(-not$Value){throw $Message}}
$tempBase=if([Environment]::OSVersion.Platform-eq[PlatformID]::Win32NT){[IO.Path]::GetTempPath()}else{'/private/tmp'}
$temp=Join-Path $tempBase ('jobs-setup-dashboard-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($temp)
$oldSession=$env:JOBS_SETUP_SESSION;$env:JOBS_SETUP_SESSION=$temp
$module=Import-Module (Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/ProjectSetup.psm1') -PassThru -DisableNameChecking
$progress=Import-Module (Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/ProjectSetupProgress.psm1') -PassThru -DisableNameChecking
try{
 if([Environment]::OSVersion.Platform-eq[PlatformID]::Win32NT){
  # Windows CI 直接走系统 Framework csc，防止只经 pwsh Roslyn 验证产生假兼容。
  $csc=Join-Path ([Runtime.InteropServices.RuntimeEnvironment]::GetRuntimeDirectory()) 'csc.exe'
  if(-not[IO.File]::Exists($csc)){$csc=Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319/csc.exe'}
  Assert ([IO.File]::Exists($csc)) 'Windows Framework csc 编译器必须可用'
  $compiled=Join-Path $temp 'FrameworkSetupProcess.dll'
  &$csc /nologo /noconfig /target:library /langversion:5 /reference:System.dll /reference:System.Core.dll ('/out:'+$compiled) (Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/ProjectSetupProcess.cs')
  Assert ($LASTEXITCODE-eq0-and[IO.File]::Exists($compiled)) '日志采集器必须通过系统 Framework C#5 编译'
 }
 Set-JobsSetupProgress sdk.flutter running '正在执行'
 Set-JobsSetupProgress sdk.flutter waiting '等待选择'
 Set-JobsSetupProgress sdk.flutter done '真实完成'
 $events=@([IO.File]::ReadAllLines((Join-Path $temp 'events.jsonl'))|ForEach-Object{$_|ConvertFrom-Json})
 Assert ($events.Count-eq3-and($events.state-join',')-ceq'running,waiting,done') '事件记录真实运行/等待/完成，无虚构百分比'
 Assert ($events[0].PSObject.Properties.Name-notcontains'percent') '事件不提供假百分比'
 Assert ((Get-JobsSetupActiveNode)-ceq'sdk.flutter') '子节点关联可供失败定位'
 $chosen=Invoke-JobsSetupDecision 'fzf' { [pscustomobject]@{Action='selected';Items=@('SDK')} } sdk.flutter
 Assert ($chosen.Action -ceq 'selected' -and $chosen.Items[0] -ceq 'SDK') '等待和恢复事件不混入选择结果'
 $aborted=$false
 try { Invoke-JobsSetupDecision 'back' { throw [OperationCanceledException]::new('取消') } sdk.flutter }
 catch [OperationCanceledException] { $aborted=$true }
 $events=@([IO.File]::ReadAllLines((Join-Path $temp 'events.jsonl'))|ForEach-Object{$_|ConvertFrom-Json})
 Assert ($aborted -and ($events[3..6].state -join ',') -ceq 'waiting,running,waiting,running') '确认与取消均关闭实际输入区间，取消向上传递'
 Assert (-not $events[1].PSObject.Properties['userInput'] -and @($events[3..6]|Where-Object userInput).Count -eq 4) '普通诊断等待不视作人工输入'
 $query=& $progress {
    function Write-JobsEnterChoiceText { param($Object,[switch]$NoNewline,$ForegroundColor) $script:queryColor=$ForegroundColor }
    function Read-Host { return 'fixture' }
    $answer=Read-JobsSetupInput '确认' sdk.flutter -HarmonyQuery
    return @($script:queryColor,$answer)
 }
 Assert (($query -join ',') -ceq 'Green,fixture') '鸿蒙查询绿色，保留输入值'
 $cancelled=& $module {
    function Test-JobsSetupInteractive { $true }
    function Read-JobsEnterChoiceHost { param($Prompt) return $null }
    try { Invoke-JobsProjectSetupAction $env:JOBS_SETUP_SESSION 'project-setup' -LiveSelection 6>$null }
    catch { return $_.Exception.Message }
 }
 $firstPrompt=@([IO.File]::ReadAllLines((Join-Path $temp 'events.jsonl')) | Select-Object -Last 2 | ForEach-Object { $_|ConvertFrom-Json })
 Assert ($cancelled -ceq '输入已结束，未执行。' -and ($firstPrompt.state -join ',') -ceq 'waiting,running' -and
    @($firstPrompt | Where-Object { $_.node -ceq 'overall' -and $_.userInput }).Count -eq 2) '自述的回车确认同样发出等待和恢复事件，取消后不进入任务'
 $menuTest=&$module {
    $keys=[Collections.Queue]::new()
    foreach ($key in @('LeftArrow','LeftArrow','Enter','Escape')) { $keys.Enqueue($key) }
    $next={ [pscustomobject]@{Key=$keys.Dequeue();KeyChar=[char]0} }
    Wait-JobsSetupMenu $next
    $remaining=$keys.Count
    $cancel=$false
    try { Wait-JobsSetupMenu $next } catch [OperationCanceledException] { $cancel=$true }
    $ctrlC=$false
    try { Wait-JobsSetupMenu { [pscustomobject]@{Key='C';KeyChar=[char]3} } } catch [OperationCanceledException] { $ctrlC=$true }
    [pscustomobject]@{Remaining=$remaining;Cancelled=$cancel;Interrupted=$ctrlC}
 }
 Assert ($menuTest.Remaining -eq 1 -and $menuTest.Cancelled -and $menuTest.Interrupted) '根层连续左键只等回车重进，Esc 和 Ctrl+C 仍取消'
 $menuEvents=@([IO.File]::ReadAllLines((Join-Path $temp 'events.jsonl')) | Select-Object -Last 6 | ForEach-Object { $_|ConvertFrom-Json })
 Assert (($menuEvents.state -join ',') -ceq 'waiting,running,waiting,running,waiting,running') '重进和取消恢复阶段等待状态'
 $menuCore=&$module{(Get-Command Select-JobsFzfItems).ScriptBlock.ToString()}
 Assert ($menuCore.Contains('if ($Child -and $env:JOBS_SETUP_SESSION) { 2 }') -and $menuCore -match '(?s)Wait-JobsSetupMenu\s+\$query=.*?continue') '有返回行时焦点落在第二项，根层只重开选择器'
 $menuLoop=&$module {
    $trace=[Collections.Generic.List[string]]::new()
    function Find-JobsExecutable { return $null }
    function Select-JobsSetupChoice {
        param($fzf,$title,$items,[switch]$Back)
        $trace.Add($title)
        switch ($trace.Count) {
            1 { return $items[1] }
            2 { return $items[1] }
            3 { return $null }
            default { throw [OperationCanceledException]::new('Esc') }
        }
    }
    function Install-JobsSetupFlutter { return $null }
    try { Select-JobsSetupFlutter $temp 'fixture' 'Android' } catch [OperationCanceledException] {}
    return $trace -join ','
 }
 Assert ($menuLoop -ceq 'Flutter 管理方式,系统 Flutter,系统 Flutter,Flutter 管理方式') '归档返回原系统菜单，再退回管理方式，无递归重跑'
 # 仅校验选定平台，不要求设备或调用运行器。
 foreach ($name in @('Select-JobsSetupDevice','New-JobsSetupAvd','Invoke-JobsSetupRunVerification','Get-JobsSetupRunArguments')) {
    Assert (-not (&$module { param($n) [bool](Get-Command $n -ErrorAction SilentlyContinue) } $name)) ('配置模块不提供设备、启动或验收函数 '+$name)
 }
 foreach ($platform in @('Android','Windows','Web','Ohos')) {
    $ready=&$module {
        param($p,$selected)
        function Invoke-JobsSetupProcess { throw '不得在配置检查中扫描实际设备' }
        function Invoke-JobsSetupScopedDoctor { param($p,$sdk,$key) if ($key -cne $selected) { throw '检查了未选平台' } }
        Get-JobsSetupReadiness $p ([pscustomobject]@{Flutter='fixture'}) $selected
    } $temp $platform
    Assert ($ready.Ready -and $ready.Platforms.Count -eq 1 -and $ready.Platforms[0] -ceq $platform) ($platform+' 仅检查选定平台')
 }
 $executable=[Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
 $start=&$module{
  param($file,$directory)
  $info=New-Object Diagnostics.ProcessStartInfo;$info.FileName=$file;$info.WorkingDirectory=$directory
  $body='[Console]::OutputEncoding=New-Object Text.UTF8Encoding($false);[Console]::Out.WriteLine("原始 stdout <&> 字符 https://downloads.example/gradle.zip");[Console]::Error.WriteLine("原始 stderr [!] 字符 socks5h://localhost:1080");exit 0'
  $info.Arguments=(@(@('-NoLogo','-NoProfile','-NonInteractive','-Command',$body)|ForEach-Object{Quote-JobsArgument $_})-join' ')
  $info
 }$executable $temp
 $runner=&$module{param($s)New-JobsSetupLiveProcess $s}$start
 $stdout=[Console]::Out
 $stderr=[Console]::Error
 $outText=[IO.StringWriter]::new()
 $errText=[IO.StringWriter]::new()
 $esc=[string][char]27
 try{
  [Console]::SetOut([Jobs.SetupDisplay]::new($outText))
  [Console]::SetError([Jobs.SetupDisplay]::new($errText))
  $runner.Start();$clock=[Diagnostics.Stopwatch]::StartNew()
  while(-not$runner.HasExited-and$clock.Elapsed.TotalSeconds-lt15){Start-Sleep -Milliseconds 20}
  Assert $runner.HasExited '真实子进程按时结束'
  Assert ($runner.Drain(5000)-and$runner.ExitCode-eq0) 'stdout/stderr 异步并行读取无死锁'
  Assert ($runner.StdOut.Contains('原始 stdout <&> 字符')-and$runner.StdErr.Contains('原始 stderr [!] 字符')) '保持 stdout/stderr 原始文本'
  $raw=[IO.File]::ReadAllText((Join-Path $temp 'raw.log'))
  Assert ($raw.Contains('原始 stdout <&> 字符')-and$raw.Contains('原始 stderr [!] 字符')) '完整原始输出独立落盘，不被阶段摘要替代'
  Assert ([IO.File]::Exists((Join-Path $temp 'raw.log.stdout.bin'))-and[IO.File]::Exists((Join-Path $temp 'raw.log.stderr.bin'))) '原始字节双流独立保留，避免外部工具编码导致证据丢失'
  $queued=@($runner.TakeLines())
  Assert ($queued.Count-eq2) '机器协议队列不漏掉两条原始输出'
  Assert ($outText.ToString().Contains($esc+'[94;4mhttps://downloads.example/gradle.zip') -and $errText.ToString().Contains($esc+'[94;4msocks5h://localhost:1080')) '子进程两路输出均在显示层标蓝并加下划线'
  Assert (-not (($raw+$runner.StdOut+$runner.StdErr+($queued -join '')).Contains($esc))) '控制码不能进入 raw.log、解析结果或机器协议队列'
 }finally{
  [Console]::SetOut($stdout)
  [Console]::SetError($stderr)
  $outText.Dispose()
  $errText.Dispose()
  $runner.Dispose()
 }
 foreach ($property in @('Build time','Revision','Kotlin','Groovy','Ant','Launcher JVM','Daemon JVM','JVM','OS')) {
    $item='  '+$property+':  fixture'
    Assert ([Jobs.SetupDisplay]::Render($item) -ceq ($esc+'[92m'+$item+$esc+'[0m')) ('Gradle 实际版本行使用绿色 '+$property)
 }
 $source='{"frameworkVersion":"3.50.3","repositoryUrl":"https://example.test/repo.git","dartSdkVersion":"3.11"}'
 $styled=[Jobs.SetupDisplay]::Render($source)
 Assert ($styled.StartsWith($esc+'[92m') -and $styled.Contains($esc+'[94;4mhttps://example.test/repo.git'+$esc+'[24;39m'+$esc+'[92m') -and ($styled -replace '\x1b\[[0-9;]+m','') -ceq $source) 'Flutter JSON 内 URL 优先蓝色，之后恢复绿色，去样式等于原文'
 $line='镜像 http://localhost:8080/a(b)；目标普通文字'
 Assert ([Jobs.SetupDisplay]::Render($line).Contains($esc+'[94;4mhttp://localhost:8080/a(b)'+$esc+'[24;39m；')) 'HTTP 边界保留配对括号并排除后面的标点'
 Assert ([Jobs.SetupDisplay]::Render($esc+'[32;4mhttps://example.test'+$esc+'[0m') -ceq ($esc+'[94;4mhttps://example.test'+$esc+'[0m')) '继承原 PowerShell 链接范围，青绿色改蓝色'
 Assert ([Jobs.SetupDisplay]::Render('{"event":"app.started"}') -ceq '{"event":"app.started"}') '不误标普通机器事件'
 try {
    [Jobs.SetupDisplay]::FlutterVersion=$true
    foreach ($line in @('{','  "channel": "stable",','  "newField": "other"','}')) {
        Assert ([Jobs.SetupDisplay]::VersionLine($line)) 'Flutter 版本探针的括号及新增字段同为绿色'
    }
 } finally { [Jobs.SetupDisplay]::FlutterVersion=$false }
 # 参数只作为 argv/env 值，不解释为 Shell。
 $start=&$module{New-JobsSetupBatchStart 'cmd.exe' 'C:\SDK % & 中文\flutter.bat' @('precache','--android') 'C:\工程 空格'}
 Assert ($start.Arguments-notmatch'precache|--android') '用户参数不拼接进 CMD 源码'
 Assert ($start.EnvironmentVariables['JOBS_SETUP_ARGUMENT_0']-ceq'precache') '真实 argv 通过独立环境载体传入'
 $dashboard=[IO.File]::ReadAllText((Resolve-JobsScriptLayoutPath (Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/ProjectSetupDashboard.ps1')))
 Import-Module (Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/ProjectSetupPresentation.psm1') -DisableNameChecking
 # 直接执行仪表盘的状态/布局函数和活动回调，临时对象不创建窗口或启动业务。
 $parseErrors=$null
 $dashboardAst=[Management.Automation.Language.Parser]::ParseInput($dashboard,[ref]$null,[ref]$parseErrors)
 Assert ($parseErrors.Count-eq0) '仪表盘源码可解析'
 Assert ($dashboard.Contains('$top.ColumnCount=$groups.Count') -and $dashboard.Contains('run.doctor') -and $dashboard -notmatch 'run\.(device|arguments|started|launch)') '自动按配置阶段分列，移除运行与启动参数，保留配置检查'
 foreach($name in @('Get-JobsSetupPlatformLabel','Get-JobsSetupRowGroups','Get-JobsSetupVisibleTargets','Get-JobsSetupResultKey','Get-JobsSetupChildCaption','Get-JobsSetupInlineVersion','Get-JobsSetupHelpBounds','Format-JobsSetupButtonDuration','Get-JobsSetupComet','Get-JobsSetupFlowSegment','Get-JobsSetupMilestoneHeight','Set-JobsSetupStationWidth','Get-JobsSetupRippleRings','Get-JobsSetupStationCaption','Get-JobsSetupHelpKey')){
  $function=$dashboardAst.Find({param($node)$node-is[Management.Automation.Language.FunctionDefinitionAst]-and$node.Name-ceq$name},$true)
  Assert ($null-ne$function) ('可执行的仪表盘函数存在：'+$name)
  Set-Item ('Function:'+ $name) $function.Body.GetScriptBlock()
 }
 foreach ($state in @('running','done','failed','waiting','attention','skipped','pending')) {
    $line=Get-JobsSetupChildCaption 'platform.tools' $state 'en'
    Assert ($line -notmatch '[\r\n]' -and $line.EndsWith((Get-JobsSetupText 'platform.tools' en))) "单行子步骤使用本地化名称 $state"
 }
 foreach ($pixels in @(71,129,158,201,323)) {
    $fields=@(1..3 | ForEach-Object { [pscustomobject]@{Width=0} })
    $rows=@([pscustomobject]@{Width=0;Controls=@()},[pscustomobject]@{Width=0;Controls=@()},[pscustomobject]@{Width=0;Controls=$fields})
    $column=[pscustomobject]@{ClientSize=[pscustomobject]@{Width=$pixels};Padding=[pscustomobject]@{Horizontal=0};Controls=$rows}
    Set-JobsSetupStationWidth $column
    Assert (@(($rows+$fields)|Where-Object Width -ne $pixels).Count -eq 0) "每列站点、标题、子节点与计时占相同实际宽度 $pixels"
 }
 Assert ($dashboard.Contains('$top.Controls.Add($column,($g+$firstStage),0)') -and $dashboard.Contains('$details.Add_ClientSizeChanged(')) '平台列后从首站连续排布，明细按滚动条出现后的宽度重排'
 Assert ($dashboard.Contains("ColumnStyle]::new('Absolute',"+'$rowTitleWidth)') -and $dashboard.Contains("ColumnStyle]::new('Percent',"+'$share)') -and $dashboard.Contains('$top.Controls.Add($identity,0,0)')) '共用行首宽度、等宽阶段列，不按平台名或耗时改变节点位置'
 Assert ($dashboard.Contains('$rowTitleFont=New-Object Drawing.Font($form.Font.FontFamily,12,[Drawing.FontStyle]::Bold)') -and $dashboard.Contains('@($rowTitle,$rowTime)') -and $dashboard.Contains('$line.TextAlign=''MiddleLeft''')) '平台标题使用更大粗体，总耗时在其下左对齐'
 Assert ($dashboard.Contains('$split.Panel1.AutoScroll=$false') -and $dashboard.Contains('$details.AutoScroll=$true') -and $dashboard.Contains('$details.Controls.Add($nodeView)')) '平台分行布局，阶段耗时和子项进入本列滚动区'
 Assert ($dashboard.Contains(('$head.Dock='+"'Top'")) -and $dashboard.Contains(('$station.Dock='+"'Top'")) -and $dashboard.Contains(('$details.Dock='+"'Fill'"))) '标题和进度线固定在明细滚动区外'
 Assert ($dashboard.Contains(('$head'+".TextAlign='MiddleCenter'"))) '阶段名保持居中'
 $shareAst=$dashboardAst.Find({param($n)$n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -ceq '$share'},$true)
 $columnShare=[scriptblock]::Create($shareAst.Right.Extent.Text)
 foreach ($id in @('Android','Web','Windows','Ohos')) {
    $groups=Get-JobsSetupRowGroups $id
    $shares=@(for ($i=0;$i -lt $groups.Count;$i++) { & $columnShare })
    Assert ($shares[0] -eq 18 -and [Math]::Abs(($shares | Measure-Object -Sum).Sum-100) -lt 0.001) "第一站向标题靠近，各平台使用相同横向比例 $id"
 }
 $winGroups=Get-JobsSetupRowGroups 'Windows'
 Assert ((Get-JobsSetupPlatformLabel 'Windows') -ceq 'WindowsOS' -and $winGroups[0][0] -ceq 'WindowsOS') '菜单和平台行同名，传给 Flutter 的键仍是 Windows'
 Assert ($winGroups.Count -eq 4 -and $winGroups[0][1] -ceq 'platform.windowsProject' -and $winGroups[1][1] -ceq 'platform.tools' -and $winGroups[2][1] -ceq 'platform.windowsCache' -and $winGroups[2][3] -ceq 'deps.pub' -and $winGroups[3][1] -ceq 'run.doctor') 'WindowsOS 预览与执行对应工程、C++ 工具链、Windows 引擎及 Pub、配置检查'
 Assert ((Get-JobsSetupText 'platform.windowsProject' zh-Hans) -ceq 'windows/CMakeLists.txt' -and (Get-JobsSetupText 'platform.windowsCache' en) -ceq 'flutter precache --windows') 'WindowsOS 平台步骤在不同语言下显示真实文件和工具命令'
 $enabledAst=$dashboardAst.Find({param($n)$n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -ceq '$check.Enabled' -and $n.Right.Extent.Text.Contains('$targetId')},$true)
 $canSelect=[scriptblock]::Create($enabledAst.Right.Extent.Text)
 & {
    $Preview=$false
    $Target=$null
    foreach ($targetId in @('Windows','Web','iOS','Android','Ohos')) {
       Assert ((& $canSelect) -eq ($targetId -in @('Windows','Ohos'))) "无平台目录时只有支持安全初始化的平台可勾选 $targetId"
    }
 }
 foreach ($field in @('label','caption','stageTime')) {
    Assert ($dashboard.Contains(('$'+$field+".TextAlign='MiddleCenter'"))) "阶段状态和子步骤居中 $field"
 }
 Assert ((Get-JobsSetupMilestoneHeight @(100,196,148) 500)-eq196) '流程高度取实际内容最大值'
 Assert ((Get-JobsSetupMilestoneHeight @(100,196,148) 900)-eq196) '扩大窗口不按比例撑高流程区'
 Assert ((Get-JobsSetupMilestoneHeight @(100,196,148) 300)-eq112) '内容超高时保留终端最小高度供流程滚动'
 Assert ((Get-JobsSetupMilestoneHeight @() 500)-eq64) '空内容仍保留可拖动的最小流程高度'
 $readBlock={
    param($name)
    $statement=$dashboardAst.Find({param($n)$n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -ceq $name},$true)
    $statement.Right.Find({param($n)$n -is [Management.Automation.Language.ScriptBlockExpressionAst]},$true).ScriptBlock.GetScriptBlock()
 }
 $useProgressRow=& $readBlock '$useProgressRow'
 $measureRow=& $readBlock '$measureRow'
 $fitAst=$dashboardAst.Find({param($n)$n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -ceq '$fitMilestones'},$true)
 $fit=$fitAst.Right.Find({param($n)$n -is [Management.Automation.Language.ScriptBlockExpressionAst]},$true).ScriptBlock.GetScriptBlock()
 $script:dividerManuallySized=$true
 & {
    $split=[pscustomobject]@{SplitterDistance=112}
    $rowsHost=[pscustomobject]@{AutoScrollMinSize=[Drawing.Size]::Empty}
    $top=[pscustomobject]@{Visible=$true}
    $heads=@();$stations=@();$columns=@()
    foreach ($length in @(4,8,6,5)) {
        $rows=@(1..$length | ForEach-Object { [pscustomobject]@{Height=22;Margin=@{Vertical=2};Visible=$true} })
        $details=[pscustomobject]@{Padding=@{Vertical=8};Controls=$rows;AutoScrollMinSize=[Drawing.Size]::Empty;AutoScrollPosition=-12}
        $columns+=[pscustomobject]@{Padding=@{Vertical=8};Tag=$details}
        $heads+=[pscustomobject]@{Height=26}
        $stations+=[pscustomobject]@{Height=36}
    }
    $progressRows=@{Android=@{
        Id='Android';Table=@{Visible=$true;Height=0};Heads=$heads;Stations=$stations;Columns=$columns
        Title=@{Height=30;Parent=@{Margin=@{Vertical=6}}};Elapsed=@{Height=24}
    }}
    & $fit
    Assert (($columns.Tag.AutoScrollMinSize.Height -join ',') -ceq '104,200,152,128') '各阶段以自己的行高与下沿空隙计算滚动范围'
    $columns[1].Tag.AutoScrollPosition=-73
    $columns[1].Tag.Controls[0].Visible=$false
    & $fit
    Assert (($columns.Tag.AutoScrollMinSize.Height -join ',') -ceq '104,176,152,128' -and ($columns.Tag.AutoScrollPosition -join ',') -ceq '-12,-73,-12,-12') '单列更新后不重置其它列的滚动范围和位置'
    Assert ($split.SplitterDistance -eq 112) '明细内容变化不移动用户已拖动的终端分隔条'
    $progressRows.Web=@{
        Id='Web';Table=@{Visible=$true;Height=0};Heads=$heads;Stations=$stations;Columns=$columns
        Title=@{Height=48;Parent=@{Margin=@{Vertical=6}}};Elapsed=@{Height=38}
    }
    foreach ($column in $columns) { foreach ($line in $column.Tag.Controls) { $line.Visible=$false } }
    & $fit
    Assert ($progressRows.Web.Table.Height -eq 92 -and $rowsHost.AutoScrollMinSize.Width -eq 0 -and $rowsHost.AutoScrollMinSize.Height -eq ($progressRows.Web.Table.Height+$progressRows.Android.Table.Height)) '大字号时为平台名和耗时保留高度，纵向叠加且不改变列宽'
 }
 $script:dividerManuallySized=$false
 $states=@{'sdk.flutter'='running';'sdk.java'='done';'platform.tools'='waiting'}
 $labels=@{'sdk.flutter'=[pscustomobject]@{Text='◉ 进行中';ForeColor='blue'};'sdk.java'=[pscustomobject]@{Text='✓ 已完成';ForeColor='green'};'platform.tools'=[pscustomobject]@{Text='! 等待用户';ForeColor='orange'}}
 $stopAst=$dashboardAst.Find({param($node)$node-is[Management.Automation.Language.AssignmentStatementAst]-and$node.Left.Extent.Text-ceq'$stopActivity'},$true)
 $stop=$stopAst.Right.Find({param($node)$node-is[Management.Automation.Language.ScriptBlockExpressionAst]},$true).ScriptBlock.GetScriptBlock()
 $rippleTimer=[pscustomobject]@{Stopped=$false};$rippleTimer|Add-Member ScriptMethod Stop {$this.Stopped=$true}
 $script:language='en';$rippleClock=[Diagnostics.Stopwatch]::new();$finishedAt=@{}
 $stationStates=@{};$stationCaptions=@([pscustomobject]@{ForeColor=''})
 $colors=@{attention='orange';pending='gray';'sdk.java'='green';'platform.tools'='orange';running='blue';failed='red'}
 $groups=@(,@('fixture','sdk.flutter','活动节点','sdk.java','完成节点'));$heads=@([pscustomobject]@{ForeColor='blue'});$stations=@([pscustomobject]@{ForeColor='blue'})
 $stations[0] | Add-Member ScriptMethod Invalidate {}
 $refreshDetailsAst=$dashboardAst.Find({param($node)$node-is[Management.Automation.Language.AssignmentStatementAst]-and$node.Left.Extent.Text-ceq'$refreshDetails'},$true)
 $refreshDetails=$refreshDetailsAst.Right.Find({param($node)$node-is[Management.Automation.Language.ScriptBlockExpressionAst]},$true).ScriptBlock.GetScriptBlock()
 $fitMilestones={}
 foreach ($label in @($labels.Values)+$stationCaptions) { $label | Add-Member NoteProperty Parent ([pscustomobject]@{Visible=$false}) }
 $currentRow=@{
    Id='Android';Labels=$labels;Heads=$heads;Stations=$stations;Running=-1;Groups=$groups;States=$states;Versions=@{}
    Captions=$stationCaptions;StationStates=$stationStates;StationHelpButtons=@();HelpButtons=@{};Columns=@()
    Starts=@{};Ends=$finishedAt;EventDetails=@{}
 }
 $progressRows=@{Android=$currentRow}
 $stationStates[0]='pending'
 & $refreshDetails
 Assert (-not $stationCaptions[0].Parent.Visible -and $labels['platform.tools'].Parent.Visible) '不展示未开始阶段，保留真实等待用户输入的步骤'
 $states['sdk.java']='skipped'
 & $refreshDetails
 Assert (-not $labels['sdk.java'].Parent.Visible) '不展示跳过的 Android 专属步骤'
 $states['sdk.java']='done'
 $stationStates[0]='waiting'
 & $refreshDetails
 Assert $stationCaptions[0].Parent.Visible '等待输入仍有独立状态行'
 Assert ($dashboard.Contains('$colors.running = if ($dark) { [Drawing.Color]::LightGreen }') -and $dashboard.Contains('$colors.done = if ($dark) { [Drawing.Color]::SkyBlue }') -and $dashboard.Contains('$projectLabel.ForeColor=if ($script:highContrast)')) '进行中绿色，已完成和项目入口蓝色，尊重系统高对比主题'
 Assert (-not $dashboard.Contains('$triangle') -and $dashboard.Contains('$g.FillEllipse($brush,$badge)') -and $dashboard.Contains('[string]$button.Tag,$button.Font,$badge') -and $dashboard.Contains('$powerHost.Add_Paint(')) '平台按钮只绘制已选数量徽标，保留圆键阴影'
 $refreshAst=$dashboardAst.Find({param($node)$node-is[Management.Automation.Language.AssignmentStatementAst]-and$node.Left.Extent.Text-ceq'$refreshGroupHeads'},$true)
 $refreshGroupHeads=$refreshAst.Right.Find({param($node)$node-is[Management.Automation.Language.ScriptBlockExpressionAst]},$true).ScriptBlock.GetScriptBlock()
 & $stop
 Assert ($rippleTimer.Stopped -and $states['sdk.flutter'] -ceq 'attention' -and $labels['sdk.flutter'].Text -ceq 'Dart/Flutter SDK' -and $heads[0].ForeColor -ceq 'orange' -and $currentRow.Running -eq -1) '结束后清点遗留执行状态并停止绘制动画'
 Assert ($dashboard.Contains('SetParent')-and$dashboard.Contains('conhost.exe')-and$dashboard.Contains('MoveWindow')) '真实控制台嵌入实现，不以纯日志假装终端'
 Assert ($dashboard.Contains('系统未允许嵌入')-and$dashboard.Contains('独立 CMD')) '原生限制有明确回退'
 Assert ($dashboard.Contains('TerminateJobObject') -and $dashboard.Contains('/PID $script:worker.Id /T /F') -and -not $dashboard.Contains('YesNoCancel')) '只终止本轮作业与控制台进程树'
 Assert ($dashboard.Contains('$bounds=$console.DisplayRectangle') -and $dashboard.Contains('$console.Padding=New-Object Windows.Forms.Padding(0,0,0,8)')) '嵌入与调整尺寸都为原生终端和回退日志预留末行空间'
 foreach ($lang in @('zh-Hans','zh-Hant','bo','en','ja','fr','es','de','ru','ko')) {
    foreach ($key in @('title','platforms','selectAllPlatforms','deselectAllPlatforms','start','pause','resume','paused','hideTerminal','showTerminal','terminalWait','runAll','runPartial','runIncomplete','runCancelled','showName','showPath','background','stopAndClose','waiting','elapsed','running','failed','group3','platform.select','run.doctor','external','glass','reason','nextStep','clockStopped')) {
        Assert (-not [string]::IsNullOrWhiteSpace((Get-JobsSetupText $key $lang))) ($lang + '：' + $key)
    }
 }
 & {
    $script:runStarted=$false
    $script:language='zh-Hans'
    $script:activeTarget='Common'
    $form=@{ForeColor='ink'}
    $split=@{Panel2Collapsed=$false}
    $toolTips=[pscustomobject]@{}
    $toolTips|Add-Member ScriptMethod SetToolTip {}
    $targetStates=@{}
    $targetStarts=@{}
    $targetEnds=@{}
    $checkedAst=$dashboardAst.Find({param($n)$n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -ceq '$check.Checked' -and $n.Right.Extent.Text.Contains('$targetId')},$true)
    $isDefault=[scriptblock]::Create($checkedAst.Right.Extent.Text)
    $Preview=$false
    foreach ($expected in @('','Web','Android','Android,Web')) {
        $Target=Join-Path $temp ('默认平台-'+$expected)
        [void][IO.Directory]::CreateDirectory($Target)
        foreach ($id in $expected.Split(',') | Where-Object { $_ }) {
            [void][IO.Directory]::CreateDirectory((Join-Path $Target $id.ToLowerInvariant()))
        }
        $targetChecks=[ordered]@{}
        foreach ($targetId in @('Android','iOS','Web','Windows','macOS','Linux','Ohos')) {
            $check=[pscustomobject]@{Checked=$false;Enabled=(& $canSelect);Tag=$targetId}
            $check.Checked=& $isDefault
            $targetChecks[$targetId]=$check
        }
        $selected=@($targetChecks.Values | Where-Object Checked | ForEach-Object Tag)
        Assert (($selected -join ',') -ceq $expected) "只预选当前工程已有的 Android 和 Web 目录 [$expected]"
    }
    $progressRows=[ordered]@{}
    foreach ($id in @('Common','Android','Web','Windows','Ohos')) {
        $groups=Get-JobsSetupRowGroups $id
        $record=@{
            Id=$id;Groups=$groups;Table=@{Visible=$false};Heads=@();Stations=@();Captions=@()
            Title=@{ForeColor=''};Elapsed=@{Text=''}
            States=@{};Labels=@{};EventDetails=@{};StationStates=@{};Starts=@{};Ends=@{};Versions=@{}
            HelpButtons=@{};StationHelpButtons=@();Columns=@();Running=-1
        }
        foreach ($group in $groups) {
            $record.Heads+=@{ForeColor='';Text=''}
            $station=[pscustomobject]@{ForeColor=''}
            $station | Add-Member ScriptMethod Invalidate {}
            $record.Stations+=$station
            $record.Captions+=@{ForeColor='';Parent=@{Visible=$false}}
            for ($i=1;$i -lt $group.Count;$i+=2) {
                $record.Labels[$group[$i]]=@{Text='';ForeColor='';Parent=@{Visible=$false}}
            }
        }
        $progressRows[$id]=$record
    }
    Assert ($progressRows.Common.Groups.Count -eq 1 -and $progressRows.Android.Groups.Count -eq 4 -and $progressRows.Web.Groups.Count -eq 4) '公共 SDK 紧凑单行，平台始终四列'
    Assert ($progressRows.Common.Labels.ContainsKey('sdk.flutter') -and -not $progressRows.Web.Labels.ContainsKey('sdk.flutter') -and -not $progressRows.Android.Labels.ContainsKey('sdk.flutter') -and $progressRows.Ohos.Labels.ContainsKey('sdk.flutter')) '公共 SDK 不重复，鸿蒙独立显示适配 SDK'
    $rowsHost=[pscustomobject]@{Active=$null}
    $rowsHost|Add-Member ScriptMethod SuspendLayout {}
    $rowsHost|Add-Member ScriptMethod ResumeLayout {}
    $rowsHost|Add-Member ScriptMethod ScrollControlIntoView {param($child)$this.Active=$child}
    $helpPopup=[pscustomobject]@{}
    $helpPopup|Add-Member ScriptMethod Close {}
    $colors=@{running='green';pending='gray';done='blue';failed='red';waiting='orange';attention='orange'}
    $status=@{Text=''}
    $showSelectedRows=& $readBlock '$showSelectedRows'
    $updateRowSummary=& $readBlock '$updateRowSummary'
    $receiveProgress=& $readBlock '$receiveProgress'
    $changedAst=$dashboardAst.Find({param($n)$n -is [Management.Automation.Language.InvokeMemberExpressionAst] -and $n.Expression.Extent.Text -ceq '$check' -and $n.Member.Value -ceq 'Add_CheckedChanged'},$true)
    $selectionChanged=$changedAst.Arguments[0].ScriptBlock.GetScriptBlock()
    $selectorClickAst=$dashboardAst.Find({param($n)$n -is [Management.Automation.Language.InvokeMemberExpressionAst] -and $n.Expression.Extent.Text -ceq '$selectorHead' -and $n.Member.Value -ceq 'Add_Click'},$true)
    $toggleAll=$selectorClickAst.Arguments[0].ScriptBlock.GetScriptBlock()
    $enabledAst=$dashboardAst.Find({param($n)$n -is [Management.Automation.Language.InvokeMemberExpressionAst] -and $n.Expression.Extent.Text -ceq '$check' -and $n.Member.Value -ceq 'Add_EnabledChanged'},$true)
    $enabledChanged=$enabledAst.Arguments[0].ScriptBlock.GetScriptBlock()
    $getSelectorState=& $readBlock '$getSelectorState'
    $updateSelector=& $readBlock '$updateSelector'
    $script:changingTargets=$false
    $selectorHead=[pscustomobject]@{Text=(Get-JobsSetupText platforms zh-Hans);Tag=-1;Enabled=$false;AccessibleName='';AccessibleDescription=''}
    $selectorHead | Add-Member ScriptMethod Invalidate {}
    $shownAst=$dashboardAst.Find({param($n)$n -is [Management.Automation.Language.InvokeMemberExpressionAst] -and $n.Expression.Extent.Text -ceq '$form' -and $n.Member.Value -ceq 'Add_Shown'},$true)
    $applyStyle=$updateSelector
    $placeControls=$resizeTop={}
    $clockTimer=[pscustomobject]@{}
    $clockTimer | Add-Member ScriptMethod Start {}
    & $shownAst.Arguments[0].ScriptBlock.GetScriptBlock()
    Assert ($selectorHead.Tag -eq 2 -and $progressRows.Common.Table.Visible -and $progressRows.Android.Table.Visible -and $progressRows.Web.Table.Visible -and -not $script:runStarted) '打开窗口即显示两项计数和预览，任务尚未启动'
    $targetChecks.Android.Checked=$false
    & $selectionChanged
    Assert ($selectorHead.Tag -eq 1 -and $selectorHead.AccessibleName -ceq '选择需要配置的平台（多选） (1)' -and $selectorHead.AccessibleDescription -ceq '全选可选平台') '单项勾选同步数量和下一步操作'
    Assert ($progressRows.Common.Table.Visible -and $progressRows.Web.Table.Visible -and -not $progressRows.Android.Table.Visible) '启动前勾选即预览公共行和已选 Web 行'
    & $updateRowSummary $progressRows.Web ([DateTimeOffset]::Now)
    Assert ($progressRows.Web.Title.ForeColor -eq 'ink' -and $progressRows.Web.Elapsed.Text -ceq '耗时：—') '预览时平台名保留主题颜色，不提前计时'
    $targetChecks.Android.Checked=$true
    & $selectionChanged
    Assert ($progressRows.Web.Table.Visible -and $progressRows.Android.Table.Visible -and -not $script:runStarted -and -not $targetStarts.Count -and -not $targetStates.Count) '启动前可追加平台，不启动工作进程或计时'
    & $toggleAll
    Assert ($selectorHead.Tag -eq 4 -and -not $targetChecks.iOS.Checked -and $progressRows.Windows.Table.Visible -and $progressRows.Ohos.Table.Visible -and $selectorHead.AccessibleDescription -ceq '取消所有可选平台的勾选') '部分已选时补齐可用项，跳过不可用平台并预览新增行'
    & $toggleAll
    Assert ($selectorHead.Tag -eq 0 -and $selectorHead.Enabled -and -not $progressRows.Windows.Table.Visible -and -not $progressRows.Ohos.Table.Visible) '再次点击后数量归零，撤下新增行'
    Assert (-not $progressRows.Web.Table.Visible -and -not $progressRows.Android.Table.Visible -and -not $progressRows.Common.Table.Visible) '启动前取消全部勾选撤下预览'
    $script:language='en'
    & $toggleAll
    Assert ($selectorHead.Tag -eq 4 -and $selectorHead.AccessibleDescription -ceq 'Deselect all available platforms' -and -not $script:runStarted) '空选时点标题选中全部可用平台，不启动任务'
    & $toggleAll
    Assert ($selectorHead.Tag -eq 0 -and $selectorHead.AccessibleDescription -ceq 'Select all available platforms') '重置后英文提示随选择更新'
    $script:language='zh-Hans'
    $split.Panel2Collapsed=$true
    & $showSelectedRows
    Assert ($progressRows.Common.Table.Visible) '收起终端后空选可预览公共 SDK'
    $split.Panel2Collapsed=$false
    $targetChecks.Web.Checked=$true
    $script:runStarted=$true
    & $showSelectedRows
    $startAt=[DateTimeOffset]::Now
    $sendEvent={
        param($name,$state,$offset,$version='')
        & $receiveProgress ([pscustomobject]@{node=$name;state=$state;detail=$name;version=$version}) ($startAt.AddSeconds($offset))
    }
    & $sendEvent targets.common running 0
    & $sendEvent sdk.flutter running 0
    & $sendEvent sdk.flutter done 2 'Flutter 3.50.3'
    & $sendEvent targets.common succeeded 2
    & $sendEvent targets.web running 3
    $targetChecks.Web.Enabled=$false
    & $sendEvent platform.tools running 4
    & $toggleAll
    & $toggleAll
    Assert ($selectorHead.Tag -eq 1 -and $targetChecks.Web.Checked -and -not $targetChecks.Android.Checked -and $progressRows.Web.Table.Visible -and $progressRows.Web.Running -eq 1) '执行中全选再取消，只保留已锁定的 Web，运行状态和计数不丢失'
    $targetChecks.Android.Checked=$true
    & $selectionChanged
    Assert ($progressRows.Android.Table.Visible -and $progressRows.Web.Table.Visible -and $progressRows.Web.Running -eq 1) '运行时追加 Android 立即新增一行，Web 继续执行'
    $targetChecks.Android.Checked=$false
    & $selectionChanged
    Assert (-not $progressRows.Android.Table.Visible -and $progressRows.Web.Starts['platform.tools'] -eq $startAt.AddSeconds(4)) '撤销未启动目标保留当前行计时'
    $targetChecks.Android.Checked=$true
    & $selectionChanged
    & $sendEvent platform.licenses skipped 5
    & $sendEvent platform.tools done 11
    $rowClock=@{PausedAt=$null;Excluded=[TimeSpan]::Zero}
    $null=Get-JobsSetupClockTime $rowClock ($startAt.AddSeconds(10)) waiting
    $null=Get-JobsSetupClockTime $rowClock ($startAt.AddSeconds(11)) pause
    $null=Get-JobsSetupClockTime $rowClock ($startAt.AddSeconds(18)) running
    & $updateRowSummary $progressRows.Web (Get-JobsSetupClockTime $rowClock ($startAt.AddSeconds(20)))
    Assert ($progressRows.Web.Title.ForeColor -eq 'ink' -and $progressRows.Web.Elapsed.Text -ceq '耗时：00:00:07') '仅子步骤完成不能给平台标绿，输入等待与暂停重叠时停表'
    $null=Get-JobsSetupClockTime $rowClock ($startAt.AddSeconds(20)) resume
    & $receiveProgress ([pscustomobject]@{node='targets.web';state='succeeded'}) (Get-JobsSetupClockTime $rowClock ($startAt.AddSeconds(21)))
    Assert ($progressRows.Web.Title.ForeColor -eq 'green' -and $progressRows.Web.Elapsed.Text -ceq '耗时：00:00:08') '平台整体成功后标题变绿，合并扣除等待和暂停'
    & $sendEvent targets.android running 12
    & $sendEvent sdk.flutter done 13 'Flutter 9.9.9'
    & $sendEvent platform.tools running 13
    & $sendEvent platform.tools failed 15
    & $sendEvent targets.android failed 15
    Assert ($progressRows.Android.Title.ForeColor -eq 'ink' -and $progressRows.Android.Elapsed.Text -ceq '耗时：00:00:03') '失败平台保留默认色，同时显示真实总耗时'
    $script:language='en'
    $colors.running='dayGreen'
    & $updateRowSummary $progressRows.Web ($startAt.AddHours(2))
    Assert ($progressRows.Web.Title.ForeColor -eq 'dayGreen' -and $progressRows.Web.Elapsed.Text -ceq 'Elapsed: 00:00:08') '换主题和语言后成功色匹配主题，终态耗时保持不动'
    Assert ($progressRows.Web.StationStates[1] -eq 'done' -and $progressRows.Android.StationStates[1] -eq 'failed' -and $progressRows.Web.Heads[1].ForeColor -eq 'blue' -and $progressRows.Android.Heads[1].ForeColor -eq 'red') '同名步骤的颜色和终态按平台独立保留'
    Assert (($targetEnds['targets.web']-$targetStarts['targets.web']).TotalSeconds -eq 8 -and ($targetEnds['targets.android']-$targetStarts['targets.android']).TotalSeconds -eq 3) '各行累计耗时互不覆盖'
    Assert ($progressRows.Common.Versions['sdk.flutter'] -eq 'Flutter 3.50.3' -and $progressRows.Common.Ends['sdk.flutter'] -eq $startAt.AddSeconds(2)) '平台复用 SDK 不能改写公共 SDK 原始版本和耗时'
    $script:done=$false
    $script:runStart=$startAt
    & $sendEvent overall failed 65
    & $sendEvent overall done 85
    Assert ($script:done -and $script:resultKey -eq 'runPartial' -and $script:runEnd -eq $startAt.AddSeconds(65)) '成功和失败并存按部分完成结算，重复结束事件不改写计时'
    $startButton=[pscustomobject]@{Enabled=$true;AccessibleName=''}
    $startButton | Add-Member ScriptMethod Invalidate {}
    $powerHost=[pscustomobject]@{Visible=$true}
    $powerHost | Add-Member ScriptMethod Invalidate {}
    $powerLabel=@{Text='暂停'}
    $updateInputPrompt={}
    $updatePower=& $readBlock '$updatePower'
    $script:language='zh-Hans'
    & $updatePower
    & $enabledChanged
    & $toggleAll
    Assert (-not $selectorHead.Enabled -and $selectorHead.Tag -eq 2 -and $selectorHead.AccessibleDescription -ceq '') '全部锁定后按钮不可操作，已选数量保持不变'
    Assert ($powerHost.Visible -and -not $startButton.Enabled -and $startButton.AccessibleName -ceq '部分完成 1:05' -and $powerLabel.Text -ceq '') '圆键结算后保留冻结时长和状态，不能再暂停'
    $script:language='en'
    & $updatePower
    Assert ($script:buttonTime -ceq '1:05' -and $script:resultText -ceq 'Partly complete') '切换语言不重启计时'
    $script:done=$false
    $targetChecks.Web.Checked=$targetChecks.Android.Checked=$false
    $targetChecks.Ohos.Checked=$true
    Assert ((@(Get-JobsSetupVisibleTargets $targetChecks @{}) -join ',') -eq 'Ohos') '仅鸿蒙不生成无关公共 SDK 行'
    Assert ((@(Get-JobsSetupVisibleTargets $targetChecks $targetStates) -join ',') -eq 'Common,Android,Web,Ohos') '已执行的平台持续保留，后续鸿蒙独立追加'
 }
 & {
    $script:paused=$false
    $script:runStarted=$true
    $clock=@{PausedAt=$null;Excluded=[TimeSpan]::Zero}
    $inputPrompt=@{Visible=$false}
    $updateInputPrompt=& $readBlock '$updateInputPrompt'
    $promptAst=$dashboardAst.Find({param($n)$n -is [Management.Automation.Language.InvokeMemberExpressionAst] -and $n.Expression.Extent.Text -ceq '$inputPrompt' -and $n.Member.Value -ceq 'Add_Click'},$true)
    $activatePrompt=$promptAst.Arguments[0].ScriptBlock.GetScriptBlock()
    $toggleTerminal=& $readBlock '$toggleTerminal'
    $updateTerminalButton=& $readBlock '$updateTerminalButton'
    $script:language='zh-Hans'
    $script:embedded=$false
    $split=@{Panel2Collapsed=$false;SplitterDistance=197;Panel1MinSize=64;Panel2MinSize=180;SplitterWidth=8;ClientSize=@{Height=520}}
    $terminalLayout=@{Distance=0}
    $terminalButton=@{Text='';AccessibleName=''}
    $fallback=[pscustomobject]@{Focused=$false}
    $fallback|Add-Member ScriptMethod Focus { $this.Focused=$true }
    $resize={}
    & $updateTerminalButton
    Assert ($terminalButton.Text -eq '隐藏终端' -and -not $split.Panel2Collapsed) '默认展示终端'
    & $toggleTerminal
    Assert ($split.Panel2Collapsed -and $terminalButton.Text -eq '显示终端' -and $terminalLayout.Distance -eq 197) '关闭视口保留之前的分隔高度'
    Assert (-not $inputPrompt.Visible) '隐藏终端但尚在排队时没有输入提示'
    $now=[DateTimeOffset]::Now
    [void](Get-JobsSetupClockTime $clock $now waiting)
    & $updateInputPrompt
    Assert ($inputPrompt.Visible -and $split.Panel2Collapsed) '真实输入事件只展示提示，不自动展开终端'
    $script:paused=$true
    & $updateInputPrompt
    Assert (-not $inputPrompt.Visible) '手动暂停期间不展示终端提示'
    $script:paused=$false
    & $updateInputPrompt
    Assert ($inputPrompt.Visible) '继续后仍在等输入则重新显示'
    $split.SplitterDistance=0
    & $activatePrompt
    Assert (-not $inputPrompt.Visible) '点击后隐藏输入提示'
    Assert (-not $split.Panel2Collapsed -and $terminalButton.Text -eq '隐藏终端' -and $split.SplitterDistance -eq 197 -and $fallback.Focused) '恢复终端重新获得焦点，分隔高度不变'
    & $toggleTerminal
    Assert ($inputPrompt.Visible) '等待中再次收起仍有提示'
    $script:done=$true
    & $updateInputPrompt
    Assert (-not $inputPrompt.Visible) '结束后不提示回车关闭终端'
    $script:done=$false
    [void](Get-JobsSetupClockTime $clock ($now.AddSeconds(5)) running)
    & $updateInputPrompt
    Assert (-not $inputPrompt.Visible) '终端读完输入后清除提示'
    $split.ClientSize.Height=320
    & $toggleTerminal
    Assert ($split.SplitterDistance -eq 132) '缩小窗口后恢复终端时限制最低高度'
    Assert ($dashboard.Contains('🇨🇳 繁體中文') -and $dashboard.Contains("'zh-Hans','zh-Hant'")) '繁体中文保留 zh-Hant 和中国国旗'
    $script:language='en'
 }
 $queue=@{Index=0;Common=$false}
 $checks=[ordered]@{
    Android=[pscustomobject]@{Checked=$false;Enabled=$true;Tag='Android'}
    Web=[pscustomobject]@{Checked=$false;Enabled=$true;Tag='Web'}
    Ohos=[pscustomobject]@{Checked=$false;Enabled=$true;Tag='Ohos'}
 }
 Assert ((Get-JobsSetupText platforms zh-Hans) -ceq '选择需要配置的平台（多选）' -and (Get-JobsSetupText terminalWait zh-Hans) -ceq '等待终端输入') '菜单与提示文案'
 Assert ($dashboard.Contains('$inputPrompt.Dock=') -and $dashboard.Contains('[Drawing.Color]::Gold') -and $dashboard.Contains('$selectorHead.Height=[Math]::Max(34,$wrapped.Height+10)')) '醒目输入提示固定在进度区，多选标题可按语言换行'
 $probe=@{'targets.common'='succeeded'}
 Assert ((Get-JobsSetupResultKey $checks $probe done) -ceq 'runAll') '零平台按公共 SDK 成功结算'
 Assert ((Get-JobsSetupResultKey $checks @{} failed '已取消，未配置环境。') -ceq 'runCancelled') '确认时取消'
 Assert ((Get-JobsSetupResultKey $checks @{'targets.common'='attention'} attention) -ceq 'runIncomplete') '公共 SDK 待处理不算成功'
 $checks.Android.Checked=$true
 Assert ((Get-JobsSetupResultKey $checks $probe done) -ceq 'runIncomplete') '已选平台未执行时不能用公共 SDK 冒充成功'
 $probe['targets.android']='failed'
 Assert ((Get-JobsSetupResultKey $checks $probe failed) -ceq 'runIncomplete') '唯一平台失败时公共 SDK 不算部分成功'
 $probe['targets.android']='succeeded'
 $checks.Web.Checked=$true
 $probe['targets.web']='attention'
 Assert ((Get-JobsSetupResultKey $checks $probe attention) -ceq 'runPartial') '成功和待处理并存'
 Assert ((Get-JobsSetupResultKey $checks $probe failed '已取消选择，后续步骤未执行。') -ceq 'runCancelled') '取消优先于部分成功'
 $probe['targets.web']='succeeded'
 Assert ((Get-JobsSetupResultKey $checks $probe done) -ceq 'runAll') '全部已选平台成功'
 $checks.Android.Checked=$checks.Web.Checked=$false
 $pullStage={
    $index=$queue.Index
    [IO.File]::WriteAllText((Join-Path $env:JOBS_SETUP_SESSION ('stage-'+$index)), '')
    Submit-JobsSetupStage $env:JOBS_SETUP_SESSION $queue $checks
    Request-JobsSetupStage $index
 }
 Submit-JobsSetupStage $temp $queue $checks
 Assert ($queue.Index -eq 0) '无后台请求时不抢先领取目标'
 Assert ((& $pullStage) -ceq 'Common' -and $checks.Android.Enabled) '零平台可领取公共 SDK，平台仍可增删'
 $checks.Android.Checked=$true
 $checks.Web.Checked=$true
 $checks.Android.Checked=$false
 Assert ((& $pullStage) -ceq 'Web' -and -not $checks.Web.Enabled -and $checks.Android.Enabled) '领取时才锁住 Web，已取消的 Android 不执行'
 $checks.Android.Checked=$true
 Assert ((& $pullStage) -ceq 'Android' -and -not $checks.Android.Enabled) '追加 Android 后无需重启或重新选择公共 SDK'
 Assert ((& $pullStage) -ceq 'Done' -and -not $checks.Ohos.Enabled) '队列清空时结束并冻结勾选'
 $env:JOBS_SETUP_SESSION=Join-Path $temp 'ohos-first'
 [void][IO.Directory]::CreateDirectory($env:JOBS_SETUP_SESSION)
 try {
    $queue=@{Index=0;Common=$false}
    foreach ($check in $checks.Values) { $check.Enabled=$true; $check.Checked=($check.Tag -eq 'Ohos') }
    Assert ((& $pullStage) -ceq 'Ohos' -and -not $checks.Ohos.Enabled) '单选鸿蒙不先配置通用 SDK'
    $checks.Web.Checked=$true
    Assert ((& $pullStage) -ceq 'Common' -and $checks.Web.Enabled) '鸿蒙之后追加 Web 先准备公共 SDK，期间仍可取消'
    $checks.Web.Checked=$false
    Assert ((& $pullStage) -ceq 'Done') '仅鸿蒙完成时不追加空平台'
 } finally { $env:JOBS_SETUP_SESSION=$temp }
 $stamp = [DateTimeOffset]::Parse('2026-12-12T12:00:00+08:00')
 Assert ((Format-JobsSetupDuration $stamp ($stamp.AddSeconds(3700))) -ceq '01:01:40') '实时与终态使用相同耗时格式'
 Assert ((Format-JobsSetupDuration $stamp ($stamp.AddHours(25))) -ceq '25:00:00') '跨天保留总小时数'
 Assert ($dashboard.Contains("EnvironmentVariables['JOBS_SETUP_TARGETS']") -and $dashboard.Contains('Submit-JobsSetupStage $session $stageQueue $targetChecks') -and $dashboard.Contains('TopDown')) '初始快照仅用于提示，改由窗口按需提交最新选择'
 Assert ($dashboard.Contains("@('跟随系统','白天','黑夜')") -and $dashboard.Contains("@('system','light','dark','glass')")) '白天黑夜沿用既有主题标识'
 Assert ((Get-JobsSetupText choose 'zh-Hans') -match '不选平台只配置公共 SDK') '窗口启动提示说明零平台与动态选择'
 Assert ($dashboard.Contains('$form.Text=$title.Text') -and $dashboard.Contains('$projectLabel.Text=$projectName') -and $dashboard -notmatch '(?m)^\s*\$form\.Text=.*(?:toolVersion|projectName)') '标题栏只有功能名，项目默认显示名称'
 Assert ($dashboard.Contains('$path.AddEllipse($button.ClientRectangle)') -and $dashboard.Contains('$graphics.DrawArc($symbol,') -and $dashboard.Contains('$powerHost,2,0')) '独立圆形命中区域、手绘电源图标与右侧位置'
 $powerAst=$dashboardAst.Find({param($item)$item -is [Management.Automation.Language.InvokeMemberExpressionAst] -and $item.Expression.Extent.Text -ceq '$startButton' -and $item.Member.Value -ceq 'Add_Click'},$true)
 $power=$powerAst.Arguments[0].ScriptBlock.GetScriptBlock()
 $script:done=$false
 $script:runStarted=$false
 $script:paused=$false
 $script:worker=[pscustomobject]@{HasExited=$false}
 $clock=@{PausedAt=$null;Excluded=[TimeSpan]::Zero}
 $Preview=$true
 $updatePower={}
 & {
    $targetChecks=[ordered]@{Web=[pscustomobject]@{Checked=$false;Enabled=$true;Tag='Web'}}
    $showSelectedRows={}
    $receiveProgress={param($evt,$stamp)$states[$evt.node]=$evt.state}
    $top=@{Visible=$false}
    $split=@{Panel1MinSize=0}
    $columns=@(@{Padding=@{Vertical=8}})
    $heads=@(@{Height=26})
    $stations=@(@{Height=36})
    $stationCaptions=@(@{Height=20})
    $fitMilestones={}
    $status=@{Text=''}
    $logButton=[pscustomobject]@{}
    $logButton|Add-Member ScriptMethod Focus {}
    $startedAt=@{}
    $states=@{}
    $refreshGroupHeads={}
    & $power
    Assert ($script:runStarted -and $targetChecks.Web.Enabled -and $states['sdk.flutter'] -ceq 'running') '圆键允许零平台进入公共步骤，复选框保持可用'
 }
 $pauseAst=$dashboardAst.Find({param($n)$n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -ceq '$setPaused'},$true)
 $setPaused=$pauseAst.Right.Find({param($n)$n -is [Management.Automation.Language.ScriptBlockExpressionAst]},$true).ScriptBlock.GetScriptBlock()
 & $power
 Assert ($script:paused -and $clock.ManualPause -and -not $script:done) '运行中点击暂停，冻结时钟并保留任务'
 & $power
 Assert (-not $script:paused -and -not $clock.ManualPause -and -not $script:done) '再次点击继续执行'
 $workerSource=[IO.File]::ReadAllText((Resolve-JobsScriptLayoutPath (Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/ProjectSetupWorker.ps1')))
 Assert ($workerSource.Contains('-LiveSelection')) '窗口启动的交互控制台使用实时选择'
 Assert ($workerSource.Contains('AssignProcessToJobObject(job, new IntPtr(-1))') -and $workerSource.IndexOf('::JoinJob(') -lt $workerSource.IndexOf('Invoke-JobsProjectSetupAction') -and $dashboard.Contains('[JobsSetupTask]::SetPaused($script:setupJob,$paused)')) '本轮 worker 在启动业务前主动加入可暂停的独立作业'
 foreach ($source in @($dashboard,$workerSource)) {
    $ast=[Management.Automation.Language.Parser]::ParseInput($source,[ref]$null,[ref]$parseErrors)
    Assert (-not $parseErrors.Count) '启动与控制脚本均可解析'
    $native=$ast.Find({param($n)$n -is [Management.Automation.Language.StringConstantExpressionAst] -and $n.Value -match 'public static class Jobs(SetupTask|SetupConsole)'},$true)
    Add-Type -TypeDefinition $native.Value -ErrorAction Stop
    if ($source -ceq $workerSource) { $consoleSource=$native.Value }
 }
 if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
    # 在测试子进程内执行 JoinJob，避免把测试宿主或桌面进程纳入作业。
    $jobName='Local\JobsSetupTest-'+[guid]::NewGuid().ToString('N')
    $job=[JobsSetupTask]::Create($jobName)
    $pulse=Join-Path $temp 'pulse.txt'
    $probe=$null
    try {
        $code='Add-Type -TypeDefinition $env:JOBS_TEST_TYPE -ErrorAction Stop; [JobsSetupConsole]::JoinJob($env:JOBS_TEST_JOB); for($i=0;$i -lt 250;$i++){ [IO.File]::AppendAllText($env:JOBS_TEST_PULSE,"X"); Start-Sleep -Milliseconds 80 }'
        $info=New-Object Diagnostics.ProcessStartInfo
        $info.FileName=$executable
        $info.UseShellExecute=$false
        $info.CreateNoWindow=$true
        $info.EnvironmentVariables['JOBS_TEST_TYPE']=$consoleSource
        $info.EnvironmentVariables['JOBS_TEST_JOB']=$jobName
        $info.EnvironmentVariables['JOBS_TEST_PULSE']=$pulse
        $info.Arguments=&$module{param($c) (@('-NoLogo','-NoProfile','-NonInteractive','-Command',$c)|ForEach-Object{Quote-JobsArgument $_})-join' '}$code
        $probe=[Diagnostics.Process]::Start($info)
        $deadline=[DateTime]::UtcNow.AddSeconds(15)
        while (-not $probe.HasExited -and -not [IO.File]::Exists($pulse) -and [DateTime]::UtcNow -lt $deadline) { Start-Sleep -Milliseconds 100 }
        Assert ([IO.File]::Exists($pulse)) '测试子进程成功加入独立作业'
        [JobsSetupTask]::SetPaused($job,$true)
        Start-Sleep -Milliseconds 150
        $frozen=[IO.FileInfo]::new($pulse).Length
        Start-Sleep -Milliseconds 500
        Assert (-not $probe.HasExited -and [IO.FileInfo]::new($pulse).Length -eq $frozen) '实际暂停后只有测试子进程停止写入'
        [JobsSetupTask]::SetPaused($job,$false)
        $deadline=[DateTime]::UtcNow.AddSeconds(5)
        while ([IO.FileInfo]::new($pulse).Length -eq $frozen -and [DateTime]::UtcNow -lt $deadline) { Start-Sleep -Milliseconds 100 }
        Assert ([IO.FileInfo]::new($pulse).Length -gt $frozen) '原测试进程继续写入'
        [JobsSetupTask]::Stop($job)
        Assert ($probe.WaitForExit(5000)) '停止仅回收本轮测试进程'
    } finally {
        if ($probe) {
            if (-not $probe.HasExited) { $probe.Kill(); [void]$probe.WaitForExit(5000) }
            $probe.Dispose()
        }
        $job.Dispose()
    }
 } else {
    Write-Host 'SKIP: Windows 作业对象的原生暂停、继续和终止。'
 }
 $closeAst=$dashboardAst.Find({param($item)$item -is [Management.Automation.Language.InvokeMemberExpressionAst] -and $item.Expression.Extent.Text -ceq '$form' -and $item.Member.Value -ceq 'Add_FormClosing'},$true)
 $closing=$closeAst.Arguments[0].ScriptBlock.GetScriptBlock()
 $form=[pscustomobject]@{WindowState='Normal'}
 $argsClose=[pscustomobject]@{Cancel=$false}
 $timer=$clockTimer=[pscustomobject]@{Stopped=$false}
 $timer|Add-Member ScriptMethod Stop { $this.Stopped=$true }
 $script:stops=0
 $stopWorker={ $script:stops++; return $true }
 $chooseCloseAction={ 'cancel' }
 & $closing $form $argsClose
 Assert ($argsClose.Cancel -and $form.WindowState -eq 'Normal' -and -not $timer.Stopped -and -not $script:stops) '取消关闭保留原窗口和任务'
 & $power
 $chooseCloseAction={ 'background' }
 $realSetPaused=$setPaused
 $setPaused={ return $false }
 & $closing $form $argsClose
 Assert ($argsClose.Cancel -and $form.WindowState -eq 'Normal' -and $script:paused -and -not $script:stops) '继续失败不能最小化'
 $setPaused=$realSetPaused
 & $closing $form $argsClose
 Assert ($argsClose.Cancel -and $form.WindowState -eq 'Minimized' -and -not $script:paused -and -not $timer.Stopped -and -not $script:stops) '暂停时选后台先恢复，最小化后保留任务和计时器'
 $chooseCloseAction={ 'stop' }
 $stopWorker={ return $false }
 & $closing $form $argsClose
 Assert ($argsClose.Cancel -and -not $timer.Stopped) '停止失败仍保留原窗口'
 $stopWorker={ $script:stops++; return $true }
 & $closing $form $argsClose
 Assert (-not $argsClose.Cancel -and $timer.Stopped -and $script:stops -eq 1) '完全关闭仅停止一次并清理计时器'
 Assert ((Get-JobsSetupText background zh-Hans) -ceq '最小化到任务栏并后台任务' -and (Get-JobsSetupText stopAndClose zh-Hans) -ceq '完全关闭界面并结束任务') '关闭选项文字与操作一致'
 Assert ((Get-JobsSetupText background en) -ceq 'Minimize to taskbar and run in background' -and (Get-JobsSetupText stopAndClose en) -ceq 'Close window and stop task') '英文版关闭选项'
 $projectLabel=[pscustomobject]@{Text='';AccessibleDescription=''}
 $projectName='中文 & test'
 $projectPath=Join-Path $temp $projectName
 $script:showProjectPath=$false
 $toolTips=[pscustomobject]@{}
 $toolTips|Add-Member ScriptMethod SetToolTip {param($control,$tip)}
 $projectAst=$dashboardAst.Find({param($n)$n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -ceq '$updateProject'},$true)
 $updateProject=$projectAst.Right.Find({param($n)$n -is [Management.Automation.Language.ScriptBlockExpressionAst]},$true).ScriptBlock.GetScriptBlock()
 $projectClick=$dashboardAst.Find({param($item)$item -is [Management.Automation.Language.InvokeMemberExpressionAst] -and $item.Expression.Extent.Text -ceq '$projectLabel' -and $item.Member.Value -ceq 'Add_Click'},$true).Arguments[0].ScriptBlock.GetScriptBlock()
 & $projectClick
 & $updateProject
 Assert ($projectLabel.Text -ceq $projectPath -and $projectLabel.AccessibleDescription -ceq (Get-JobsSetupText showName en)) '切换到绝对路径后重绘仍保留原始字符'
 & $projectClick
 Assert ($projectLabel.Text -ceq $projectName -and $projectLabel.AccessibleDescription -ceq (Get-JobsSetupText showPath en)) '再次点击还原项目名'
 Assert ($dashboard.Contains('$platformBar.Controls.Add($projectLabel,1,0)') -and -not $dashboard.Contains('$heading.Controls.Add($projectLabel)') -and $dashboard.Contains('$form.Controls.Add($platformBar)')) '项目名在居中区域，平台及执行控件位于可滚动阶段之外'
 Assert ([regex]::Matches($dashboard,'\$startButton\.SetBounds\(').Count -eq 1 -and [regex]::Matches($dashboard,'\$langChoice\.Width\s*=').Count -eq 1) '主题、状态与菜单收合不改变执行和语言控件尺寸'
 $Preview=$false
 $toolVersion='Node 24.14.1 / npm 11.0.0 / Java 17.0.10 / Hvigor 5.0.0'
 Assert ((Get-JobsSetupInlineVersion platform.tools $toolVersion) -ceq 'Node 24.14.1') '工具链的 Node 短版本从真实组合事件提取'
 Assert ((Get-JobsSetupInlineVersion sdk.flutter '3.32.1') -ceq '3.32.1') '纯数字版本可随名称显示'
 Assert ((Get-JobsSetupInlineVersion sdk.java $toolVersion) -ceq '17.0.10') 'Java 使用同一组探针中自己的版本'
 Assert ((Get-JobsSetupInlineVersion sdk.flutter 'Flutter 3.32.1 / Dart 3.8.1') -ceq '3.32.1') 'Flutter 名称不重复'
 Assert ($null -eq (Get-JobsSetupInlineVersion platform.tools 'a long message explaining Node 24.14.1') -and $null -eq (Get-JobsSetupInlineVersion platform.tools '1.2.3-very-very-long-prerelease-build-identifier')) '长消息或长构建号只进入完整提示'
 Assert ((Get-JobsSetupChildCaption sdk.java done zh-Hans 'Java 21.0.13.1 / javac 21.0.13.1') -ceq '✓ Java SDK@21.0.13.1') 'Java 子项只链接实际版本，不复写工具名'
 Assert ((Get-JobsSetupChildCaption sdk.flutter done zh-Hans 'Flutter 3.32.1 / Dart 3.8.1') -ceq '✓ Dart/Flutter SDK@3.32.1') 'Flutter 子项显示统一名称和实测版本'
 Assert ((Get-JobsSetupChildCaption deps.gradle done zh-Hans 'Gradle 9.5.1') -ceq '✓ Gradle 分发@9.5.1') 'Gradle 版本紧随名称'
 Assert ((Get-JobsSetupChildCaption sdk.java running zh-Hans '尚未检测') -ceq '◉ Java SDK') '没有实测版本时不展示占位符'
 Assert ($dashboard.Contains('$label.AutoEllipsis=$true') -and $dashboard.Contains('Set-JobsSetupHelpLayout $label $button')) '长版本在实际列宽内截断，保留帮助图标与完整提示'
 Assert ((Get-JobsSetupComet 0 $true $false $false $true) -eq -90 -and (Get-JobsSetupComet 0.4 $true $false $false $true) -eq 0 -and (Get-JobsSetupComet 1.6 $true $false $false $true) -eq -90) '彗星从正上方顺时针运行，1.6 秒一圈'
 foreach ($flags in @(@($false,$false,$false,$true),@($true,$true,$false,$true),@($true,$false,$true,$true),@($true,$false,$false,$false))) {
    Assert ($null -eq (Get-JobsSetupComet 1 @flags)) '未开始、暂停、结束与减少动态效果均不绘制彗星'
 }
 Assert ($dashboard.Contains('$animate=($script:motionAllowed -and $script:runStarted') -and $dashboard.Contains('$tail.Color=[Drawing.Color]::FromArgb')) '输入等待期间仍然运转且尾迹渐隐'
 Assert ($dashboard -notmatch '\$setSelectorExpanded|\$script:expanded|\$check\.Visible\s*=') '启动和批量勾选均不折叠平台列表'
 Assert ($dashboard.Contains(('$status.Text=if ($event.state -in @('+"'waiting','attention','failed'))"))) '底部只保留等待输入、需要处理和出错的步骤提示'
 $connector=Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/SetupConnector.psm1'
 Import-Module $connector -DisableNameChecking
 $widths=@(101,149,90,117,98)
 foreach ($state in @('pending','running','done','failed','waiting','attention','paused','skipped')) {
    $nodes=@{0='done';1=$state;2='pending'}
    $left=@(Get-JobsSetupConnectorParts $widths 0 $nodes)
    $right=@(Get-JobsSetupConnectorParts $widths 1 $nodes)
    Assert ($left.Count -eq 1 -and $left[0].Target -eq 1 -and $left[0].Dashed -eq ($state -eq 'pending') -and $right[0].Dashed -eq $left[0].Dashed -and $right[1].Dashed) "两半段跟随目标站 $state，下一站虚线"
    Assert ($right[0].Offset -eq 50.5 -and $right[0].Right -eq $right[1].Left) '奇数列宽延续相位，在圆心切换连线'
 }
 Assert (@(Get-JobsSetupConnectorParts @(126) 0 @{0='pending'}).Count -eq 0) '单站不绘制悬空线段'
 Assert ($dashboard.Contains('Write-JobsSetupConnector') -and $dashboard.Contains('if ($part.Dashed) { continue }')) '流动高光只覆盖已进入的实线'
 $early=Get-JobsSetupFlowSegment $widths 0 2 0.09 $true
 $later=Get-JobsSetupFlowSegment $widths 0 2 0.12 $true
 Assert ($early.Left -ge 50.5 -and $early.Peak -lt $later.Peak -and $early.Tail -lt $early.Peak) '波峰从首站向右运动，身后保留渐隐尾迹'
 $first=Get-JobsSetupFlowSegment $widths 0 0 0.5 $true
 Assert ($first.Right -gt $first.Left -and $first.Right -le 50.5) '第一个执行站也有入站波峰'
 $a=Get-JobsSetupFlowSegment $widths 0 2 0.3 $true
 $b=Get-JobsSetupFlowSegment $widths 1 2 0.3 $true
 Assert ($a.Right -eq $widths[0] -and $b.Left -eq 0 -and [Math]::Abs($a.Peak-$b.Peak-$widths[0]) -lt 0.0001) '宽度不等的相邻列裁剪同一个连续波峰'
 $last=Get-JobsSetupFlowSegment $widths 2 2 0.85 $true
 Assert ($last.Right -le 45 -and $null -eq (Get-JobsSetupFlowSegment $widths 3 2 0.85 $true)) '尾迹在当前站中心收口'
 Assert ($null -eq (Get-JobsSetupFlowSegment $widths 1 2 0.55 $false) -and $null -eq (Get-JobsSetupFlowSegment $widths 1 -1 0.55 $true)) '减少动态效果或没有活跃站时保持静止'
 Assert ($dashboard.Contains('LinearGradientBrush') -and $dashboard.Contains('[Drawing.Color]::FromArgb(0,$peakColor),$peakColor')) '波峰前端明亮，尾部透明'
 $rings=@(Get-JobsSetupRippleRings 0.11 36 running $true | Sort-Object Radius)
 Assert ($rings.Count -eq 3 -and $rings[-1].Radius+$rings[-1].Width/2 -le 18) '波纹在站点行内保留边距'
 Assert ($rings[0].Opacity -gt $rings[1].Opacity -and $rings[1].Opacity -gt $rings[2].Opacity -and $rings[0].Width -gt $rings[1].Width -and $rings[1].Width -gt $rings[2].Width) '外圈逐层变淡变细'
 $nextRings=@(Get-JobsSetupRippleRings 0.18 36 running $true | Sort-Object Radius)
 Assert ($nextRings[0].Radius -gt $rings[0].Radius) '同一圈在后续帧向外扩展'
 foreach ($state in @('pending','done','failed','waiting','attention','skipped')) { Assert (@(Get-JobsSetupRippleRings 0.2 36 $state $true).Count -eq 0) "非执行状态静止 $state" }
 Assert (@(Get-JobsSetupRippleRings 0.2 36 running $false).Count -eq 0) '减少动画时不绘制波纹'
 foreach ($case in @(@(0,'0'),@(9,'9'),@(60,'1:00'),@(65,'1:05'),@(1829,'30:29'),@(3600,'1:00:00'),@(3723,'1:02:03'),@(90005,'25:00:05'))) {
    Assert ((Format-JobsSetupButtonDuration $stamp ($stamp.AddSeconds($case[0]))) -ceq $case[1]) ('圆键耗时去除无效前导零并保留后续两位 '+$case[1])
 }
 Assert ($dashboard.Contains('Format-JobsSetupButtonDuration $script:runStart $now') -and $dashboard.Contains('DrawText($graphics,$script:buttonTime,$font,$timeBox') -and $dashboard.Contains('DrawText($graphics,$script:resultText,$font,$box') -and $dashboard.Contains('$graphics.FillPolygon($brush,$play)')) '圆键运行时绘制本轮时间，暂停时绘制继续图标'
 $group=@('tools','platform.select','select','platform.tools','tools')
 $starts=@{'platform.select'=$stamp;'platform.tools'=$stamp.AddSeconds(5)}
 $ends=@{'platform.select'=$stamp.AddSeconds(2)}
 $clock=@{PausedAt=$null;Excluded=[TimeSpan]::Zero}
 $pause=Get-JobsSetupClockTime $clock ($stamp.AddSeconds(8)) waiting
 $frozen=Get-JobsSetupClockTime $clock ($stamp.AddSeconds(66))
 Assert ($pause -eq $frozen -and (Get-JobsSetupStationCaption $group waiting $starts $ends $frozen zh-Hans) -ceq '等待中  00:00:08') '等待期间冻结阶段和平台公共时钟'
 $resume=Get-JobsSetupClockTime $clock ($stamp.AddSeconds(71)) running
 $second=Get-JobsSetupClockTime $clock ($stamp.AddSeconds(76)) waiting
 Assert ($resume -eq $pause -and (Format-JobsSetupDuration $stamp $second) -ceq '00:00:13') '两次选择间版本查询正常计时'
 $resume=Get-JobsSetupClockTime $clock ($stamp.AddSeconds(192)) running
 $finish=Get-JobsSetupClockTime $clock ($stamp.AddSeconds(200))
 Assert ((Get-JobsSetupStationCaption $group running $starts $ends $finish ja -ClockOnly) -ceq '00:00:21' -and (Format-JobsSetupDuration $stamp $finish) -ceq '00:00:21') '两段人工等待准确扣除，时间列与状态文字分离'
 Assert ((Format-JobsSetupButtonDuration $stamp $finish) -ceq '21' -and (Format-JobsSetupButtonDuration $stamp $frozen) -ceq '8') '圆键复用扣除输入等待后的时钟'
 $overlap=@{PausedAt=$null;Excluded=[TimeSpan]::Zero}
 [void](Get-JobsSetupClockTime $overlap ($stamp.AddSeconds(3)) waiting)
 [void](Get-JobsSetupClockTime $overlap ($stamp.AddSeconds(7)) pause)
 [void](Get-JobsSetupClockTime $overlap ($stamp.AddSeconds(10)) resume)
 Assert ((Get-JobsSetupClockTime $overlap ($stamp.AddSeconds(14))) -eq $stamp.AddSeconds(3)) '手动继续不能解除终端等待'
 [void](Get-JobsSetupClockTime $overlap ($stamp.AddSeconds(19)) running)
 [void](Get-JobsSetupClockTime $overlap ($stamp.AddSeconds(20)) pause)
 [void](Get-JobsSetupClockTime $overlap ($stamp.AddSeconds(25)) resume)
 Assert ((Get-JobsSetupClockTime $overlap ($stamp.AddSeconds(30))) -eq $stamp.AddSeconds(9)) '重叠停顿不重复扣时'
 Assert ((Get-JobsSetupStationCaption $group running $starts $ends ($stamp.AddSeconds(9)) zh-Hans) -ceq '耗时：00:09') '阶段实时显示单个耗时'
 $ends['platform.tools']=$stamp.AddSeconds(10)
 Assert ((Get-JobsSetupStationCaption $group done $starts $ends ($stamp.AddSeconds(13)) zh-Hans) -ceq '耗时：00:10') '阶段完成后用时固定'
 Assert ((Get-JobsSetupStationCaption $group paused $starts $ends ($stamp.AddSeconds(9)) zh-Hans) -ceq '已暂停  00:00:09') '暂停提示与耗时同时保留'
 Assert ((Get-JobsSetupStationCaption $group running $starts $ends ($stamp.AddSeconds(3661)) en) -ceq 'Elapsed: 01:01:01') '超一小时的阶段保留小时'
 Assert ((Get-JobsSetupStationCaption $group pending @{} @{} $stamp en) -ceq (Get-JobsSetupText pending en)) '未开始没有用时占位'
 Assert ($dashboard.IndexOf('$column.Controls.Add($head)') -lt $dashboard.IndexOf('$column.Controls.Add($station)') -and $dashboard.IndexOf('$column.Controls.Add($station)') -lt $dashboard.IndexOf('$details.Controls.Add($summary)')) '站名在线上，状态和耗时在线下'
 Assert (-not $dashboard.Contains('$versionLabel') -and $dashboard.Contains('$caption=Get-JobsSetupChildCaption $key $state $lang') -and $dashboard.Contains('$toolTips.SetToolTip($label,$hint)')) '子步骤在一行显示状态图标和名称，完整诊断在提示'
 foreach ($case in @(@('platform.tools','hdc list targets failed','hdcHelp'),@('platform.tools','DevEco missing','devHelp'),@('sdk.flutter','version mismatch','sdkHelp'),@('sdk.flutter','鸿蒙 SDK 已就绪，工程待适配。','harmonyReadyHelp'),@('deps.harmonyPlugins','plugin unsupported','pluginHelp'))) {
    Assert ((Get-JobsSetupHelpKey $case[0] $case[1]) -ceq $case[2]) ('处理指引使用实际原因和节点 '+$case[2])
 }
 $clickAst=$dashboardAst.Find({param($item)$item -is [Management.Automation.Language.InvokeMemberExpressionAst] -and $item.Expression.Extent.Text -ceq '$help' -and $item.Member.Value -ceq 'Add_Click'},$true)
 $click=$clickAst.Arguments[0].ScriptBlock.GetScriptBlock()
 $button=[pscustomobject]@{Tag='platform.tools';Height=19}
 $helpTitle=[pscustomobject]@{Text=''}
 $helpBody=[pscustomobject]@{Text=''};$helpBody|Add-Member ScriptMethod Select {param($first,$length)}
 $helpPopup=[pscustomobject]@{Anchor=$null;Position=$null};$helpPopup|Add-Member ScriptMethod Show {param($anchor,$position)$this.Anchor=$anchor;$this.Position=$position}
 $helpLogs=[pscustomobject]@{Text=''}
 foreach ($width in @(81,180,301)) {
    foreach ($offset in @(0,17)) {
        foreach ($pieces in @(@(22,0,38),@(0,0,64),@(0,0,400),@(22,63,34),@(0,63,55))) {
            $bounds=Get-JobsSetupHelpBounds ($width-$offset) $pieces[0] $pieces[1] $pieces[2] $width
            $end=$bounds.ClockLeft+$bounds.ClockWidth
            Assert ($bounds.LabelLeft -eq $bounds.ButtonLeft+$pieces[0] -and $bounds.ClockLeft -eq $bounds.LabelLeft+$bounds.LabelWidth -and $end -le $width-$offset -and [Math]::Abs($bounds.ButtonLeft+$end-$width) -le 1) "图标、状态和计时整体与节点同心，长文或滚动条不偏移 $width/$offset/$pieces"
        }
    }
 }
 Assert ($dashboard -notmatch '\$(?:platformTitle|platformDot|platformRow|platformTime)\b' -and $dashboard.Contains('$check.Text=$symbol+') -and $dashboard.Contains('$selectorHead.Add_Paint(')) '平台和时间在左侧同步保留，徽标独立绘制'
 Assert ($dashboard.Contains('[Drawing.Brushes]::Firebrick') -and $dashboard.Contains('$button.Font,$bounds,[Drawing.Color]::White') -and $dashboard.Contains('$helpCard.Padding=New-Object Windows.Forms.Padding(20,16,20,16)')) '红底白问号和指引卡留白'
 Assert ($dashboard.Contains('DwmSetWindowAttribute(hwnd,38') -and $dashboard.Contains('[Windows.Forms.SystemInformation]::HighContrast') -and $dashboard.Contains("'EnableTransparency',1") -and $dashboard.Contains('if ($control -eq $console) { continue }')) '玻璃材质尊重系统透明度和高对比，终端独立'
 $session=Join-Path $temp '本次运行'
 $script:language='en'
 $nodeVersions=@{'platform.tools'='HDC 3.2'}
 $currentRow.EventDetails=@{'platform.tools'='HDC device unauthorized: abc-123'}
 $currentRow.Versions=$nodeVersions
 $helpRows=@{}
 $helpRows[$button]=$currentRow
 $eventDetails=@{'platform.tools'='another platform'}
 & $click $button $null
 Assert ($helpBody.Text.StartsWith("Reason`r`n") -and $helpBody.Text.Contains("Next step`r`n") -and $helpTitle.Text -ceq (Get-JobsSetupText 'platform.tools' en)) '标题与原因、下一步分组'
 Assert ([object]::ReferenceEquals($helpPopup.Anchor,$button) -and $helpPopup.Position.Y -eq 19 -and $helpBody.Text.Contains('abc-123') -and $helpBody.Text.Contains('HDC 3.2') -and $helpBody.Text.Contains('hdc list targets') -and $helpBody.Text.Contains((Join-Path $session 'raw.log'))) '点击实际处理回调后在触发图标下展示原因、指引、当前日志'
 Assert ($dashboard.Contains('$button.Tag=$child; break') -and $dashboard.Contains('$stationHelpButtons+=$stationHelp')) '主站处理按钮关联该阶段真实异常子节点'
 Assert ($dashboard.Contains('$helpPopup.Show($button,') -and $dashboard.Contains('$eventDetails[$event.node]=[string]$event.detail') -and $dashboard.Contains("Join-Path `$session 'raw.log'")) '气泡锚定问号并展示本次事件详情和日志路径'
 foreach ($lang in @('zh-Hans','zh-Hant','bo','en','ja','fr','es','de','ru','ko')) {
    Assert (-not [string]::IsNullOrWhiteSpace((Get-JobsSetupText hdcHelp $lang))) "本地化 HDC 操作建议 $lang"
 }
 Write-Host ('PASS: FlutterProjectSetupDashboard.Tests.ps1 ('+$count+' assertions; native WinForms/conhost embedding not exercised here)')
}finally{
 Remove-Module $module,$progress
 if($null-eq$oldSession){Remove-Item Env:JOBS_SETUP_SESSION -ErrorAction SilentlyContinue}else{$env:JOBS_SETUP_SESSION=$oldSession}
 Remove-Item -LiteralPath $temp -Recurse -Force
}

# END JOBS_TERMINAL_STYLE_ORIGINAL_BODY
} finally {
    Stop-JobsTerminalStyle $__jobsTerminalStyleState
}
