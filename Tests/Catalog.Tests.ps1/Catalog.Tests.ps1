# Catalog.Tests.ps1
# WindowsOS@Extension
# Created by Jobs on 2026年10月18日，星期日.

[CmdletBinding()]
param()
# JOBS_SOURCE_LAYOUT_ROOT_V1：只解析本文件逻辑目录，发布 flat 副本保持原资源基准。
$script:JobsLayoutCatalogTestsRoot = $(if ([IO.Path]::GetFileName($PSScriptRoot) -ceq 'Catalog.Tests.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot })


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
$script:assertions = 0
function Assert-True {
    param([bool]$Condition, [string]$Because)
    $script:assertions++
    if (-not $Condition) { throw "断言失败：$Because" }
}

$sourceRoot = Split-Path -Parent ${script:JobsLayoutCatalogTestsRoot}
$testRoot = Join-Path ([IO.Path]::GetTempPath()) ('JobsCatalog-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($testRoot)
$module = $null
try {
    # 用清单登记的只有本包生命周期接口的夹具，不运行真正安装、注册表或右键业务。
    Copy-Item -LiteralPath (Join-Path $sourceRoot 'Extensions.json') -Destination $testRoot
    $parsed = Get-Content -LiteralPath (Join-Path $testRoot 'Extensions.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    $entries = @($parsed)
    Assert-True (@($entries | Where-Object { $_.Id -ceq 'open-sourcetree' }).Count -eq 0) '已移除的 Sourcetree 入口不再出现在总面板清单'
    $repairEntries = @($entries | Where-Object { $_.Id -ceq 'android-simulator-repair' })
    Assert-True ($repairEntries.Count -eq 1 -and $repairEntries[0].Name -ceq 'JobsAndroidSimulatorRepairer') 'Android 模拟器修复以唯一独立身份接入总清单'
    $harmonyEntries = @($entries | Where-Object { $_.Id -ceq 'harmony-simulator-create' })
    Assert-True ($harmonyEntries.Count -eq 1 -and $harmonyEntries[0].Name -ceq 'JobsHarmonySimulatorCreator') '鸿蒙模拟器以唯一独立身份接入总清单'
    foreach ($entry in $entries) {
        $package = Join-Path $testRoot $entry.Folder
        $scripts = Join-Path $package 'Scripts'
        [void][IO.Directory]::CreateDirectory($scripts)
        Copy-Item -LiteralPath (Join-Path $sourceRoot ($entry.Folder + '/Extension.json')) -Destination $package
        foreach ($name in @('Manage.ps1', 'Common.psm1', 'Invoke.ps1', 'Action.psm1')) {
            [IO.File]::WriteAllText((Join-Path $scripts $name), '# Fixture only')
        }
        $installer = @'
function Invoke-JobsPackageChange {
    param([string]$PackagePath, [ValidateSet("Install","Uninstall")][string]$Mode)
    [pscustomobject]@{ PackagePath = $PackagePath; Mode = $Mode }
}
function Clear-JobsPackageBuildArtifacts {
    param([string]$PackagePath)
    [IO.File]::WriteAllText((Join-Path $PackagePath 'cleanup.called'),'fixture')
}
Export-ModuleMember -Function Invoke-JobsPackageChange
'@
        [IO.File]::WriteAllText((Join-Path $scripts 'PackageInstaller.psm1'), $installer)
    }
    $module = Import-Module (Join-Path $sourceRoot '管理面板/Scripts/Catalog.psm1') -PassThru -DisableNameChecking
    $update = @($entries | Where-Object { $_.Id -ceq 'environment-update' })
    Assert-True ($update.Count -eq 1 -and $update[0].Name -ceq 'JobsEnvironmentUpdater' -and $update[0].Folder -ceq '【WindowsOS】更新开发环境（update）') '更新环境保留唯一安装身份和中文目录'
    $catalogPath = Join-Path $testRoot 'Extensions.json'
    $original = [IO.File]::ReadAllBytes($catalogPath)
    $firstFolder = $entries[0].Folder
    try {
        foreach ($invalid in @($entries[1].Folder, '【WindowsOS】../越界', '【WindowsOS】子目录\模块', '【WindowsOS】非法:', '【WindowsOS】结尾.')) {
            $entries[0].Folder = $invalid
            ConvertTo-Json -InputObject $entries | Set-Content -LiteralPath $catalogPath -Encoding UTF8
            $rejected = $false
            try { [void](Get-JobsFeaturePackages -Root $testRoot) }
            catch { $rejected = $_.Exception.Message.Contains('源码目录') }
            Assert-True $rejected ('拒绝重复或不合法的一级目录名：' + $invalid)
        }
    } finally {
        $entries[0].Folder = $firstFolder
        [IO.File]::WriteAllBytes($catalogPath, $original)
    }
    $nativePackages = @(Get-JobsFeaturePackages -Root $testRoot)
    Assert-True ($nativePackages.Count -eq $entries.Count) '当前 PowerShell 加载清单登记的独立包'
    Assert-True (@($nativePackages | Where-Object { $_ -is [Management.Automation.PSModuleInfo] }).Count -eq 0) '包清单输出没有模块对象'
    $harmony = @($nativePackages | Where-Object { $_.Id -ceq 'harmony-simulator-create' })
    Assert-True ($harmony.Count -eq 1 -and $harmony[0].Label -ceq '🌈 新建 Harmony 模拟器' -and $harmony[0].Console -eq $true) '总面板读取鸿蒙菜单名称并保留可见终端'
    $realPackages = @(Get-JobsFeaturePackages -Root $sourceRoot)
    $retiredRejected = $false
    try { [void](Get-JobsPackageOperationPlan -Packages $realPackages -Selected @('open-sourcetree') -Mode Install) }
    catch { $retiredRejected = $_.Exception.Message.Contains('未知功能标识') }
    Assert-True $retiredRejected '退役项目不能用旧 ID 在总面板创建安装计划'
    $allIds = @(Get-JobsSelectableFeatures -Packages $realPackages | ForEach-Object Id)
    $cleanPlan = @(Get-JobsPackageOperationPlan -Packages $realPackages -Selected $allIds -Mode Cleanup)
    Assert-True ($cleanPlan.Count -eq $realPackages.Count) '清理按实际安装包合并'
    $cleanIds = @($cleanPlan | ForEach-Object FeatureIds)
    Assert-True (($cleanIds -join ',') -ceq ($allIds -join ',')) '所有可选动作恰好映射一次且顺序稳定'
    foreach ($wrong in @('unknown', 'flutter-no-such-action', 'frontend-fake', 'language-unknown', 'FLUTTER-run')) {
        $rejected = $false
        try { [void](Get-JobsPackageOperationPlan -Packages $realPackages -Selected @($allIds[0],$wrong) -Mode Cleanup) }
        catch { $rejected = $_.Exception.Message.Contains('未知功能标识') }
        Assert-True $rejected ('拒绝未知清理目标 ' + $wrong)
    }
    $distinct = @(Get-JobsPackageOperationPlan -Packages $realPackages -Selected @('flutter-run','flutter-run','flutter-codegen') -Mode Cleanup)
    Assert-True ($distinct.Count -eq 1 -and ($distinct[0].FeatureIds -join ',') -ceq 'flutter-run,flutter-codegen') '同一清理动作只跟踪一次'
    $cleanupPlan = @(Get-JobsPackageOperationPlan -Packages $nativePackages -Selected @($harmony[0].Id) -Mode Cleanup)
    $cleanupResult = Invoke-JobsPackageOperations -Plan $cleanupPlan
    Assert-True ($cleanupResult.Success -and ($cleanupResult.Completed -join ',') -ceq 'Cleanup:harmony-simulator-create') '清理调用包内清理函数，不走安装或卸载'
    Assert-True ([IO.File]::Exists((Join-Path $harmony[0].PackagePath 'cleanup.called'))) '只调用隔离夹具中的清理函数'
    $harmonyPlan = @(Get-JobsPackageOperationPlan -Packages $nativePackages -Selected @('harmony-simulator-create') -Installed @() -Mode Install)
    Assert-True ($harmonyPlan.Count -eq 1 -and $harmonyPlan[0].Id -ceq 'harmony-simulator-create') '仅勾选鸿蒙时只编排本包'
    $harmonyResult = Invoke-JobsPackageOperations -Plan $harmonyPlan
    Assert-True ($harmonyResult.Success -and @($harmonyResult.Completed).Count -eq 1 -and $harmonyResult.Completed[0] -ceq 'Install:harmony-simulator-create') '鸿蒙组合安装只调用本包隔离生命周期'
    $incompletePath = Join-Path $testRoot $entries[1].Folder
    Remove-Item -LiteralPath (Join-Path $incompletePath 'Scripts/Action.psm1') -Force
    $incomplete = @(Get-JobsFeaturePackages -Root $testRoot)
    Assert-True ($incomplete.Count -eq $entries.Count) '未选包缺少业务源码不阻止枚举其它功能'
    [IO.File]::WriteAllText((Join-Path $incompletePath 'Extension.json'), '{"Id":"wrong-owner","Name":"JobsWrong"}')
    $unavailable = @(Get-JobsFeaturePackages -Root $testRoot)
    Assert-True ($unavailable.Count -eq $entries.Count -and $unavailable[1].Id -ceq $entries[1].Id) '身份损坏仅保留本项错误占位，不终止全清单'
    Assert-True ($null -ne $unavailable[1].PSObject.Properties['CatalogError']) '清单错误保留具体诊断，执行时仍需身份校验'
    $visible = @(Get-JobsSelectableFeatures -Packages $unavailable)
    Assert-True (@($visible | Where-Object { $_.Id -ceq $entries[0].Id }).Count -eq 1) 'Flutter 动作表缺失也不隐藏其它功能'
    & $module {
        # Windows PowerShell 5.1 的 JSON 顶层数组作为单个管道对象输出。
        function script:ConvertFrom-Json {
            [CmdletBinding()]
            param([Parameter(ValueFromPipeline = $true)][string]$InputObject)
            process {
                $parsedValue = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $InputObject
                return ,$parsedValue
            }
        }
    }
    $legacyPackages = @(Get-JobsFeaturePackages -Root $testRoot)
    Assert-True ($legacyPackages.Count -eq $entries.Count) '模拟 PowerShell 5.1 JSON 非枚举输出仍加载清单登记的包'
    for ($index = 0; $index -lt $entries.Count; $index++) {
        Assert-True ($legacyPackages[$index].Id -ceq $entries[$index].Id) ('5.1 包身份保持：' + $entries[$index].Id)
        Assert-True ($legacyPackages[$index].PackagePath -eq (Join-Path $testRoot $entries[$index].Folder)) ('5.1 包路径保持：' + $entries[$index].Id)
    }
    Assert-True ((Get-Command ConvertFrom-Json).CommandType -eq [Management.Automation.CommandTypes]::Cmdlet) '模拟 JSON helper 只留在 Catalog 模块内'
    $selected = @($entries[0].Id, $entries[3].Id)
    $plan = @(Get-JobsPackageOperationPlan -Packages $legacyPackages -Selected $selected -Installed @() -Mode Install)
    Assert-True ($plan.Count -eq 2) '只为勾选的两个功能生成安装计划'
    Assert-True (@($plan | Where-Object { $_.Id -notin $selected -or $_.Mode -ne 'Install' }).Count -eq 0) '未勾选功能不进入初次安装'
    $resultItems = @(Invoke-JobsPackageOperations -Plan $plan)
    Assert-True ($resultItems.Count -eq 1) '逐包编排只返回一份结果'
    Assert-True ($resultItems[0].Success -and @($resultItems[0].Completed).Count -eq 2) '两个本包生命周期均执行完成'
    Assert-True (@($resultItems | Where-Object { $_ -is [Management.Automation.PSModuleInfo] }).Count -eq 0) '安装器模块对象不泄漏到编排结果'
    Assert-True (@(Get-Module | Where-Object { $_.Path -eq (Join-Path $testRoot ($entries[1].Folder + '/Scripts/PackageInstaller.psm1')) }).Count -eq 0) '未勾选功能安装器不参与执行'
    Write-Host ("Catalog tests passed: {0} assertions." -f $script:assertions)
}
finally {
    if ($null -ne $module) { Remove-Module $module }
    foreach ($loaded in @(Get-Module | Where-Object { $_.Path -and $_.Path.StartsWith($testRoot, [StringComparison]::OrdinalIgnoreCase) })) {
        Remove-Module $loaded
    }
    Remove-Item -LiteralPath $testRoot -Recurse -Force
}

# END JOBS_TERMINAL_STYLE_ORIGINAL_BODY
} finally {
    Stop-JobsTerminalStyle $__jobsTerminalStyleState
}
