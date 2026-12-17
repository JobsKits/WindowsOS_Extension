# ProjectSetupRun.ps1 | 随 ProjectSetup 模块加载的平台准备与配置检查。
# Created by Jobs on 2026年10月28日，星期三.
# 复用 JobsCommand@Flutter/Flutter@WindowsOS 原生 setup、Android 与设备内核思路；本包独立运行。
# 当前进程专用原始输出采集器，不过滤终端日志。

# JOBS_SOURCE_LAYOUT_ROOT_V1：只解析本文件逻辑目录，发布 flat 副本保持原资源基准。
$script:JobsLayoutProjectSetupRunRoot = $(if ([IO.Path]::GetFileName($PSScriptRoot) -ceq 'ProjectSetupRun.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot })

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
function New-JobsSetupLiveProcess {
 param($Start,[switch]$InputEnabled)
 if(-not('Jobs.SetupProcess'-as[type])){Add-Type -Path (Join-Path ${script:JobsLayoutProjectSetupRunRoot} 'ProjectSetupProcess.cs')}
 $raw=if($env:JOBS_SETUP_SESSION){Join-Path $env:JOBS_SETUP_SESSION 'raw.log'}elseif(Get-Variable SetupLog -Scope Script -ErrorAction SilentlyContinue){$script:SetupLog+'.raw.log'}else{''}
 return New-Object Jobs.SetupProcess($Start,$raw,[bool]$InputEnabled)
}
# 仅停止本次启动的进程树；不按程序名杀其它会话。
function Stop-JobsSetupProcessTree {
 param([int]$ProcessId)
 $result=Invoke-JobsProcess -FilePath (Join-Path ([Environment]::GetFolderPath('System')) 'taskkill.exe') -Arguments @('/PID',[string]$ProcessId,'/T','/F') -TimeoutSeconds 10
 if($result.ExitCode-ne0){throw('无法停止本次进程树 PID '+$ProcessId)}
}
# 实时工具输出保留到独立 raw.log，超时/取消停止本次子树。
function Invoke-JobsSetupLiveProcess {
 param($Start,[int]$TimeoutSeconds)
 $runner=New-JobsSetupLiveProcess $Start
 $clock=[Diagnostics.Stopwatch]::StartNew();$begun=$false
 try{
  $runner.Start();$begun=$true
  while(-not$runner.HasExited){
   if($clock.Elapsed.TotalSeconds-ge$TimeoutSeconds){Stop-JobsSetupProcessTree $runner.Id;throw '工具超时，已停止本次进程树。'}
   Start-Sleep -Milliseconds 50
  }
  if(-not$runner.Drain(5000)){throw '工具输出管道未及时关闭，原始日志保留。'}
  if($runner.OutputFailure){throw('原始日志保存失败：'+$runner.OutputFailure)}
  return [pscustomobject]@{ExitCode=$runner.ExitCode;StdOut=$runner.StdOut;StdErr=$runner.StdErr}
 }finally{if($begun-and-not$runner.HasExited){Stop-JobsSetupProcessTree $runner.Id};$runner.Dispose()}
}
# 一键配置允许为应用补齐 windows/。分项依赖入口仍只列已有目录。
function Select-JobsSetupPlatform {
 param([string]$Project,[string]$Fzf)
 $items=@(@('Android','Web','WindowsOS','Ohos') | Where-Object {
    $_ -ceq 'WindowsOS' -or [IO.Directory]::Exists((Join-Path $Project $_.ToLowerInvariant()))
 })
 $selected=Select-JobsSetupChoice $Fzf '选择本次配置的平台' $items -RequireConfirmation
 if ($selected -ceq 'WindowsOS') { return 'Windows' }
 return $selected
}
# 增量更新一个 local.properties 字段并保留原文备份。
function Set-JobsSetupLocalProperty {
 param([string]$Project,[string]$Key,[string]$Value)
 $path=Join-Path $Project 'android/local.properties';Assert-JobsSetupFile $path
 $before=if([IO.File]::Exists($path)){[IO.File]::ReadAllText($path)}else{''}
 $escaped=$Value.Replace('\','\\').Replace(':','\:').Replace(' ','\ ')
 $next=[regex]::Replace($before,('(?m)^\s*'+[regex]::Escape($Key)+'\s*=.*(?:\r?\n|$)'),'').TrimEnd("`r","`n")+"`r`n"+$Key+'='+$escaped+"`r`n"
 if($next-cne$before){if([IO.File]::Exists($path)){Copy-Item -LiteralPath $path -Destination ($path+'.jobs-'+[guid]::NewGuid().ToString('N')+'.bak')};[IO.File]::WriteAllText($path,$next,(New-Object Text.UTF8Encoding($false)))}
}
# source.properties / 文件版本读取均来自本机已安装文件，不把期望值当检测值。
function Get-JobsSetupPropertyValue {
 param([string]$File,[string]$Name)
 if([IO.File]::Exists($File)){$text=[IO.File]::ReadAllText($File);if($text-match('(?m)^\s*'+[regex]::Escape($Name)+'\s*=\s*([^\r\n]+)')){return $Matches[1].Trim()}}
 return '未检测'
}
# Flutter 先找 latest，再找版本目录；引导工具的 jobs-* 目录仅供安装器使用。
function Find-JobsSetupAvdManager {
 param([string]$Sdk)
 $parent = Join-Path $Sdk 'cmdline-tools'
 $latest = Join-Path $parent 'latest/bin/avdmanager.bat'
 if ([IO.File]::Exists($latest)) { return $latest }
 $versions = @(Get-ChildItem -LiteralPath $parent -Directory -ErrorAction SilentlyContinue |
     Where-Object { $_.Name -match '^\d+(?:\.\d+){0,2}$' } |
     Sort-Object { if ($_.Name.Contains('.')) { [version]$_.Name } else { [version]($_.Name + '.0') } } -Descending)
 foreach ($version in $versions) {
     $file = Join-Path $version.FullName 'bin/avdmanager.bat'
     if ([IO.File]::Exists($file)) { return $file }
 }
 $legacy = Join-Path $Sdk 'tools/bin/avdmanager.bat'
 if ([IO.File]::Exists($legacy)) { return $legacy }
}

function Test-JobsSetupAndroidImage {
 param([string]$Sdk, [string]$Id)
 $root = Join-Path $Sdk ($Id.Replace(';', [IO.Path]::DirectorySeparatorChar))
 foreach ($file in @('package.xml', 'system.img')) {
     $info = [IO.FileInfo](Join-Path $root $file)
     if (-not $info.Exists -or $info.Length -eq 0) { return $false }
 }
 return $true
}

function Initialize-JobsSetupAndroidEmulator {
 param([string]$Project, [string]$Sdk, [string]$Java, [string]$Tools, [string]$Listing, $Support)
 try { $abi = &$Support { Get-JobsAndroidArchitecture } }
 catch {
     Write-JobsSetupMessage ('模拟器组件不适用于此宿主，继续准备 Android 真机工具：' + $_.Exception.Message)
     return
 }
 $images = @(&$Support { param($l,$a) Get-JobsAndroidImages $l $a } $Listing $abi |
     Where-Object { $_ -cmatch '^system-images;android-\d+;google_apis_playstore;' })
 if (-not $images.Count) { throw ('Android SDK 稳定目录没有 Flutter 可创建的 Google Play 整数 API 镜像：' + $abi) }
 $image = $images | Where-Object { Test-JobsSetupAndroidImage $Sdk $_ } | Select-Object -First 1
 $packages = @()
 if (-not (Find-JobsSetupAvdManager $Sdk)) { $packages += 'cmdline-tools;latest' }
 if (-not $image) { $image = $images[0]; $packages += $image }
 if ($packages.Count) {
     Write-JobsSetupMessage ('补齐 Flutter 模拟器组件：' + ($packages -join ', ') + '。系统镜像可能下载数 GB。')
     &$Support { param($s,$j,$t,$p) Invoke-JobsAndroidTool $j $t 'sdkmanager' (@(('--sdk_root='+$s),'--install') + $p) -Interactive } $Sdk $Java $Tools $packages
 }
 $manager = Find-JobsSetupAvdManager $Sdk
 if (-not $manager) { throw '安装后 Flutter 仍无法定位 avdmanager.bat。' }
 if (-not (Test-JobsSetupAndroidImage $Sdk $image)) { throw ('Android 系统镜像复检失败：' + $image) }
 $previousJava = $env:JAVA_HOME
 try {
     $env:JAVA_HOME = Split-Path -Parent (Split-Path -Parent $Java)
     $devices = Invoke-JobsSetupProcess $manager @('list','device','-c') $Project 30
     if ($devices.StdOut -notmatch '(?m)^\s*pixel(?:_xl)?\s*$') { throw 'avdmanager 未列出 Flutter 默认使用的 Pixel 设备定义。' }
 } finally { $env:JAVA_HOME = $previousJava }
 &$Support { param($s,$j,$t) Repair-JobsAndroidComponents $s $j $t } $Sdk $Java $Tools
 Write-JobsSetupMessage ('Android Emulator 与 avdmanager 已复检，Flutter 可用镜像：' + $image)
}

function Get-JobsSetupAndroidSdk {
 param([string]$Project, $Support)
 $projectSdk = $null
 $local = Join-Path $Project 'android/local.properties'
 if ([IO.File]::Exists($local) -and [IO.File]::ReadAllText($local) -match '(?m)^\s*sdk\.dir\s*=\s*(.+)$') {
     $projectSdk = [regex]::Replace($Matches[1].Trim(), '\\([\\:=#! ])', '$1')
 }
 if ($env:APPDATA) {
     $settings = Join-Path $env:APPDATA '.flutter_settings'
     if ([IO.File]::Exists($settings)) {
         $config = [IO.File]::ReadAllText($settings) | ConvertFrom-Json
         $entry = $config.PSObject.Properties['android-sdk']
         if ($entry -and $entry.Value) {
             $flutterSdk = [string]$entry.Value
             Assert-JobsSetupDirectory $flutterSdk
             if ($projectSdk) {
                 Assert-JobsSetupDirectory $projectSdk
                 if ([IO.Path]::GetFullPath($projectSdk).TrimEnd('\','/') -ine [IO.Path]::GetFullPath($flutterSdk).TrimEnd('\','/')) {
                     throw ('Flutter 的 android-sdk 与工程 sdk.dir 不一致，请先统一路径。Flutter：' + $flutterSdk + '；工程：' + $projectSdk)
                 }
             }
             return $flutterSdk
         }
     }
 }
 if ($projectSdk) { return $projectSdk }
 return &$Support { Get-JobsAndroidSdk }
}

# 官方 Android 工具内核补齐平台、build-tools、NDK/CMake；许可交给本人确认。
function Initialize-JobsSetupAndroid {
 param([string]$Project,$Flutter,$Java,[string]$Fzf)
 $support=Import-Module (Join-Path ${script:JobsLayoutProjectSetupRunRoot} 'Actions/android-support/Scripts/Action.psm1') -PassThru -DisableNameChecking
 $sdk = Get-JobsSetupAndroidSdk $Project $support
 Assert-JobsSetupDirectory $sdk;[void][IO.Directory]::CreateDirectory($sdk)
 $env:ANDROID_HOME=$sdk;$env:ANDROID_SDK_ROOT=$sdk
 $toolJava=$Java.Java
 if($Java.Major-lt21){Write-JobsSetupMessage 'Android 命令行工具需要独立 Java21+；Gradle 仍使用所选项目 JDK。';$toolJava=&$support{Get-JobsAndroidJava}}
 $tools=&$support{param($s,$j)Get-JobsAndroidHealthyTools $s $j}$sdk $toolJava
 $listing=&$support{param($s,$j,$t)Invoke-JobsAndroidTool $j $t 'sdkmanager' @(('--sdk_root='+$s),'--list','--channel=0') -TimeoutSeconds 120}$sdk $toolJava $tools
 $source=''
 foreach($relative in @('android/app/build.gradle','android/app/build.gradle.kts')){$path=Join-Path $Project $relative;if([IO.File]::Exists($path)){$source += [IO.File]::ReadAllText($path)+"`n"}}
 $flutterDefaults=Join-Path $Flutter.Root 'packages/flutter_tools/gradle/src/main/kotlin/FlutterExtension.kt'
 if([IO.File]::Exists($flutterDefaults)){$source += [IO.File]::ReadAllText($flutterDefaults)}
 $apis=@([regex]::Matches($listing,'(?m)^\s*platforms;android-(\d+)\s*\|')|ForEach-Object{$_.Groups[1].Value}|Select-Object -Unique|Sort-Object{[int]$_}-Descending)
 $builds=@([regex]::Matches($listing,'(?m)^\s*build-tools;(\d+\.\d+\.\d+)\s*\|')|ForEach-Object{$_.Groups[1].Value}|Select-Object -Unique|Sort-Object{[version]$_}-Descending)
 if($source-match'compileSdk(?:Version)?\s*(?::\s*Int\s*)?=?\s*(\d+)'){$api=$Matches[1]}else{$api=Select-JobsSetupChoice $Fzf '无法静态确定 compileSdk，请选择工程所需 API' $apis}
 if($source-match'buildToolsVersion\s*=?\s*["''](\d+\.\d+\.\d+)["'']'){$build=$Matches[1]}else{$build=Select-JobsSetupChoice $Fzf '选择 Android Build Tools' $builds}
 $packages=@('platform-tools',('platforms;android-'+$api),('build-tools;'+$build))
 if($source-match'ndkVersion\s*(?::\s*String\s*)?=?\s*["'']([0-9.]+)["'']'){$packages+=('ndk;'+$Matches[1])}
 if($source-match'(?s)cmake\s*\{[^}]*version\s*=?\s*["'']([0-9.]+)["'']'){$packages+=('cmake;'+$Matches[1])}
 Set-JobsSetupProgress platform.licenses waiting '请在下方原始终端逐项阅读 Android SDK 许可；不自动回答 yes'
 &$support{param($s,$j,$t)Invoke-JobsAndroidTool $j $t 'sdkmanager' @(('--sdk_root='+$s),'--licenses') -Interactive}$sdk $toolJava $tools
 Set-JobsSetupProgress platform.licenses done '许可工具已返回；组件安装会复核许可'
 &$support{param($s,$j,$t,$p)Invoke-JobsAndroidTool $j $t 'sdkmanager' (@(('--sdk_root='+$s),'--install')+$p) -Interactive}$sdk $toolJava $tools $packages
 foreach($path in @('platform-tools/adb.exe',('platforms/android-'+$api+'/android.jar'),('build-tools/'+$build+'/aapt2.exe'))){if(-not[IO.File]::Exists((Join-Path $sdk $path))){throw('Android 组件复检失败：'+$path)}}
 foreach($package in $packages){if($package.StartsWith('ndk;')){$required=Join-Path $sdk ('ndk/'+$package.Substring(4)+'/ndk-build.cmd')}elseif($package.StartsWith('cmake;')){$required=Join-Path $sdk ('cmake/'+$package.Substring(6)+'/bin/cmake.exe')}else{continue};if(-not[IO.File]::Exists($required)){throw('Android 原生组件复检失败：'+$package)}}
 Initialize-JobsSetupAndroidEmulator $Project $sdk $toolJava $tools $listing $support
 Set-JobsSetupLocalProperty $Project 'sdk.dir' $sdk
 Write-JobsSetupMessage ('Android SDK 已准备：'+$sdk+'；组件：'+($packages-join', '))
 $versions=@(('Android API '+(Get-JobsSetupPropertyValue (Join-Path $sdk ('platforms/android-'+$api+'/source.properties')) 'AndroidVersion.ApiLevel')),('Build Tools '+(Get-JobsSetupPropertyValue (Join-Path $sdk ('build-tools/'+$build+'/source.properties')) 'Pkg.Revision')),('platform-tools '+(Get-JobsSetupPropertyValue (Join-Path $sdk 'platform-tools/source.properties') 'Pkg.Revision')))
 foreach($package in $packages){if($package.StartsWith('ndk;')){$versions+=('NDK '+(Get-JobsSetupPropertyValue (Join-Path $sdk ('ndk/'+$package.Substring(4)+'/source.properties')) 'Pkg.Revision'))}elseif($package.StartsWith('cmake;')){$cmake=Invoke-JobsSetupProcess (Join-Path $sdk ('cmake/'+$package.Substring(6)+'/bin/cmake.exe')) @('--version') $Project 30;$value=if(($cmake.StdOut+$cmake.StdErr)-match'cmake version\s+([^\s]+)'){$Matches[1]}else{'未检测'};$versions+=('CMake '+$value)}}
 if(-not@($packages|Where-Object{$_.StartsWith('ndk;')}).Count){$versions+='NDK 工程未声明'}
 if(-not@($packages|Where-Object{$_.StartsWith('cmake;')}).Count){$versions+='CMake 工程未声明'}
 $toolVersion=&$support{param($s,$j,$t)Invoke-JobsAndroidTool $j $t 'sdkmanager' @(('--sdk_root='+$s),'--version') -TimeoutSeconds 30}$sdk $toolJava $tools
 $toolText=if([string]$toolVersion-match'(?m)^\s*(\d+(?:\.\d+)+)\s*$'){$Matches[1]}else{'未检测'};$versions+=('cmdline-tools '+$toolText)
 Set-JobsSetupProgress platform.tools done 'Android 已安装组件版本已读取' -Version ($versions-join' / ')
}
# 只在选中 WindowsOS 后准备桌面工程。模板在同卷生成，只移动完整的 windows/。
function Initialize-JobsSetupWindowsProject {
 param([string]$Project,$Flutter)
 $target=Join-Path $Project 'windows'
 Assert-JobsSetupDirectory $target
 if (Test-Path -LiteralPath $target) {
    $cmake=Join-Path $target 'CMakeLists.txt'
    Assert-JobsSetupFile $cmake
    if (-not [IO.File]::Exists($cmake)) { throw '现有 windows/ 缺少 CMakeLists.txt，请先修复。已保留原目录。' }
    Write-JobsSetupMessage '复用已有 WindowsOS 工程，保留原有 CMake 和 Runner 配置。'
    return
 }
 $manifest=Join-Path $Project 'pubspec.yaml'
 $metadata=Join-Path $Project '.metadata'
 Assert-JobsSetupFile $manifest
 Assert-JobsSetupFile $metadata
 $yaml=[IO.File]::ReadAllText($manifest)
 $meta=if ([IO.File]::Exists($metadata)) { [IO.File]::ReadAllText($metadata) } else { '' }
 $hasKind=$meta -match '(?m)^project_type\s*:'
 if (($hasKind -and $meta -notmatch '(?m)^project_type:\s*app\s*(?:#.*)?$') -or
     (-not $hasKind -and -not [IO.File]::Exists((Join-Path $Project 'lib/main.dart'))) -or
     $yaml -match '(?m)^[ \t]+(?:plugin|module)[ \t]*:') {
    throw '仅为 Flutter 应用生成 WindowsOS 桌面目录。请核对 .metadata 的 project_type 和 Flutter 应用入口。'
 }
 if ($yaml -cnotmatch '(?m)^name[ \t]*:[ \t]*([''"]?)([a-z_][a-z0-9_]*)\1[ \t]*(?:#.*)?\r?$') {
    throw '无法从 pubspec.yaml 确认 Flutter 工程包名，未生成 windows/。'
 }
 $name=$Matches[2]
 $stage=Join-Path $Project ('.jobs-windows-stage-'+[guid]::NewGuid().ToString('N'))
 [void][IO.Directory]::CreateDirectory($stage)
 try {
    Write-JobsSetupMessage '当前应用缺少 windows/，用所选 Flutter SDK 单独生成 WindowsOS 桌面工程。'
    [void](Invoke-JobsSetupProcess $Flutter.Flutter @('create','--platforms=windows','--no-pub','--project-name',$name,'.') $stage 300)
    $generated=Join-Path $stage 'windows'
    foreach ($file in @('CMakeLists.txt','flutter/CMakeLists.txt','runner/CMakeLists.txt','runner/main.cpp')) {
        $item=Join-Path $generated $file
        Assert-JobsSetupFile $item
        if (-not [IO.File]::Exists($item)) { throw ('WindowsOS 模板缺少 '+$file+'，未移入工程。') }
    }
    if (Test-Path -LiteralPath $target) { throw '准备期间出现了 windows/，已保留并发创建的目录。' }
    [IO.Directory]::Move($generated,$target)
 } finally {
    if ([IO.Directory]::Exists($stage)) {
        Assert-JobsSetupDirectory $stage
        [IO.Directory]::Delete($stage,$true)
    }
 }
}
# Windows 桌面缺少 C++ 工作负载时，按用户选择安装官方 Build Tools 后复检。
function Initialize-JobsSetupWindowsDesktop {
 param([string]$Project,[string]$Fzf)
 $tools = Get-JobsSetupWindowsDesktopTools $Project
 if (-not $tools.Ready) {
  Write-JobsSetupMessage ('Windows C++ 工具链未就绪：'+($tools.Issues -join '；'))
  $choice=Select-JobsSetupChoice $Fzf 'Windows C++ 工具缺失或损坏' @('安装/修复 Visual Studio C++、Windows SDK 与 CMake','已手动处理，重新检查')
  if ($choice.StartsWith('安装')) { Install-JobsSetupWindowsDesktopTools $Project $tools }
  $tools = Get-JobsSetupWindowsDesktopTools $Project
  if (-not $tools.Ready) { throw ('Windows C++ 工具链复检失败：'+($tools.Issues -join '；')) }
 }
 Set-JobsSetupProgress platform.tools done 'VC、Windows SDK 与 CMake 已完整复检' -Version $tools.VersionText
}
# 按所选平台准备工具及 Flutter precache，不生成用户未选择的平台。
function Initialize-JobsSetupPlatform {
 param([string]$Project,$Flutter,$Java,[string]$Fzf,[string]$Platform)
 if ($Platform -ceq 'Windows') {
    Set-JobsSetupProgress platform.windowsProject running '检查 WindowsOS 桌面工程'
    Initialize-JobsSetupWindowsProject $Project $Flutter
    Set-JobsSetupProgress platform.windowsProject done 'WindowsOS 桌面工程已就绪'
 }
 Set-JobsSetupProgress platform.tools running ('准备 '+$Platform+' 工具链')
 switch($Platform){
  Android{Initialize-JobsSetupAndroid $Project $Flutter $Java $Fzf}
  Windows {
    Initialize-JobsSetupWindowsDesktop $Project $Fzf
    Set-JobsSetupProgress platform.windowsCache running '预缓存 Windows 桌面引擎'
    Invoke-JobsDependencyPrecache $Project $Flutter $Platform
    Set-JobsSetupProgress platform.windowsCache done '已准备 Windows 桌面引擎' -Version (Get-JobsSetupDetectedVersion $Flutter)
    return
  }
  Web{Set-JobsSetupProgress platform.licenses skipped 'Web 平台只准备 SDK 缓存与工程依赖'}
  Ohos{Set-JobsSetupProgress platform.licenses done '已完成所选鸿蒙工具链的许可检查'}
  default{throw '未选择受支持的平台。'}
 }
 Invoke-JobsDependencyPrecache $Project $Flutter $Platform
 Set-JobsSetupProgress platform.tools done ($Platform+' 工具链与 Flutter 平台缓存已准备')
}
# 只校验选定平台的工具链与工程依赖，Web 无需浏览器。
function Invoke-JobsSetupScopedDoctor {
 param([string]$Project,$Flutter,[string]$Platform)
 $key = $Platform.ToLowerInvariant()
 if ($key -cnotin @('android','windows','web','ohos')) { throw ('不支持的体检目标：'+$Platform) }
 if ($key -ceq 'ohos') {
  $receipt = Get-Content -LiteralPath (Get-JobsSetupHarmonyRecordPath $Project) -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
  if ($receipt.Project -ine $Project -or $receipt.FlutterSdk -ine $Flutter.Root) { throw '当前 SDK 与本项目鸿蒙环境回执不符，请重新准备。' }
 }
 $module = Import-Module (Join-Path ${script:JobsLayoutProjectSetupRunRoot} 'Actions/run/Scripts/Action.psm1') -PassThru -DisableNameChecking
 $scopeFile = Join-Path $module.ModuleBase 'RunPreflight.ps1/DoctorScope.dart'
 & $module {
  param($p,$sdk,$key,$scope)
  if ($key -ceq 'web') {
   $actual=$sdk.FrameworkVersion
  } else {
   $packages = Join-Path $sdk.Root 'packages/flutter_tools/.dart_tool/package_config.json'
   $environment = @{FLUTTER_ROOT=$sdk.Root;PATH=((Join-Path $sdk.Root 'bin')+[IO.Path]::PathSeparator+$env:PATH)}
   $output = Invoke-JobsRunnerReadOnlyTool $sdk.Dart @('--disable-dart-dev',('--packages='+$packages),$scope,$key) $p 60 -AllowedExitCodes @(0,1) -Environment $environment
   $sections = ConvertFrom-JobsRunnerDoctorScope $output
   $actual = ($output | ConvertFrom-Json).base.frameworkVersion
  }
  if ($key -cne 'ohos' -and $sdk.Mode -ceq 'fvm') {
   $context = Get-JobsRunnerSdkContext $sdk.Flutter $p
   if ($context.DeclaredFlutter -cmatch '^\d+\.\d+\.\d+(?:[-+][A-Za-z0-9.+-]+)?$' -and $actual -cne $context.DeclaredFlutter) { throw ('实际 Flutter 与项目固定版本 '+$context.DeclaredFlutter+' 不一致，请重新配置。') }
  }
  if ($key -ceq 'ohos') {
   Assert-JobsRunnerHarmonyTools $sdk.Flutter $p $sdk.Dart (Join-Path $sdk.Root 'bin/cache/flutter_tools.snapshot') $sections
  } else {
   Assert-JobsRunnerProjectPackages $p -Flutter $sdk.Flutter
   if ($key -cne 'web') { Assert-JobsRunnerDoctorSection $sections $key }
  }
 } $Project $Flutter $key $scopeFile
}

# END JOBS_TERMINAL_STYLE_ORIGINAL_BODY
} finally {
    Stop-JobsTerminalStyle $__jobsTerminalStyleState
}
