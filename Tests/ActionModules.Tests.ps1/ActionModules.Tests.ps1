# ActionModules.Tests.ps1
# WindowsOS@Extension
# Created by Jobs on 2026年10月18日，星期日.

[CmdletBinding()]
param([string]$PackageId)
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
$script:JobsLayoutActionModulesTestsRoot = $(if ([IO.Path]::GetFileName($PSScriptRoot) -ceq 'ActionModules.Tests.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot })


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

$sourceRoot = Split-Path -Parent ${script:JobsLayoutActionModulesTestsRoot}
$temporary = [IO.Path]::GetTempPath()
if ([IO.Directory]::Exists('/private/tmp')) { $temporary = '/private/tmp' }
$testRoot = Join-Path $temporary ("JobsFeatureModules [中文] '& " + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($testRoot)
$savedLocalData = [Environment]::GetEnvironmentVariable('LOCALAPPDATA')
try {
    $env:LOCALAPPDATA = $testRoot
    [IO.File]::WriteAllText((Join-Path $testRoot 'settings.gradle'), 'rootProject.name = "fixture"')
    [IO.File]::WriteAllText((Join-Path $testRoot 'build.gradle'), 'plugins { id "com.android.application" }')
    $parsedCatalog = Get-Content -LiteralPath (Join-Path $sourceRoot 'Extensions.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    $catalog = @($parsedCatalog)
    Import-Module (Join-Path $sourceRoot '管理面板/Scripts/Catalog.psm1') -DisableNameChecking
    $packages = @(Get-JobsFeaturePackages -Root $sourceRoot)
    Assert-True ($packages.Count -eq $catalog.Count -and @($packages | Where-Object { $_.PSObject.Properties['CatalogError'] }).Count -eq 0) '清单登记功能包均有自己的源码'
    if ($PackageId) {
        $packages = @($packages | Where-Object Id -CEQ $PackageId)
        Assert-True ($packages.Count -eq 1) ('选择已登记的单包：' + $PackageId)
    }
    foreach ($package in $packages) {
        # 只复制当前功能的清单、模块和本包私有依赖；父目录没有安装器或其它功能可供回调。
        $standalone = Join-Path $testRoot $package.Name
        $scripts = Join-Path $standalone 'Scripts'
        [void][IO.Directory]::CreateDirectory($scripts)
        Copy-Item -LiteralPath (Join-Path $package.PackagePath 'Extension.json') -Destination $standalone
        $needsGit = $package.Id -in @(
            'open-git-remote','copy-git-remote','project-website','flutter-tools','git-init','github-init-push',
            'git-filter','git-pull-latest','git-add','git-add-commit','git-add-commit-push','git-empty-commit-push',
            'git-push','git-add-to-parent','git-rollback'
        )
        $importsToCopy = @('Common.psm1','Action.psm1')
        if ($needsGit) { $importsToCopy += 'GitHealth.psm1' }
        foreach ($name in $importsToCopy) {
            Copy-Item -LiteralPath (Join-Path $package.PackagePath ('Scripts/' + $name)) -Destination $scripts
        }
        if ($package.Name -in @('JobsAndroidSimulatorCreator', 'JobsHarmonySimulatorCreator')) {
            foreach ($name in @('SdkDownloadOutput.ps1', 'SdkDownloadRoute.ps1')) {
                Copy-Item -LiteralPath (Join-Path $package.PackagePath ('Scripts/' + $name)) -Destination $scripts -Recurse
            }
        }
        if ($package.Name -eq 'JobsCommandShortcutCreator') {
            foreach ($name in @('SelectionPanel.psm1', 'CommandShortcut.ps1')) {
                $source = Resolve-JobsScriptLayoutPath (Join-Path $package.PackagePath ('Scripts/' + $name))
                Copy-Item -LiteralPath $source -Destination $scripts
            }
        }
        if ($package.Name -eq 'JobsFileVolumes') {
            Copy-Item -LiteralPath (Resolve-JobsScriptLayoutPath (Join-Path $package.PackagePath 'Scripts/FileVolumes.ps1')) -Destination $scripts
        }
        if ($package.Name -eq 'JobsFileHasher') {
            Copy-Item -LiteralPath (Resolve-JobsScriptLayoutPath (Join-Path $package.PackagePath 'Scripts/FileHash.ps1')) -Destination $scripts
        }
        if ($package.Name -eq 'JobsFileContentViewer') {
            Copy-Item -LiteralPath (Resolve-JobsScriptLayoutPath (Join-Path $package.PackagePath 'Scripts/FileViewer.ps1')) -Destination $scripts
        }
        if ($package.Name -eq 'JobsHarmonySimulatorCreator') {
            Copy-Item -LiteralPath (Resolve-JobsScriptLayoutPath (Join-Path $package.PackagePath 'Scripts/HarmonyTools.ps1')) -Destination $scripts
        }
        if ($package.Name -in @('JobsRunAuthorizer', 'JobsRunAuthorizationRevoker')) {
            Copy-Item -LiteralPath (Resolve-JobsScriptLayoutPath (Join-Path $package.PackagePath 'Scripts/RunPermissions.ps1')) -Destination $scripts
        }
        if ($package.Name -in @('JobsAndroidStudioOpener', 'JobsVSCodeOpener')) {
            foreach ($name in @('IDEProject.cs', 'ProjectEligibility.ps1')) {
                $source = Resolve-JobsScriptLayoutPath (Join-Path $package.PackagePath ('Scripts/' + $name))
                Copy-Item -LiteralPath $source -Destination $scripts
            }
        }
        $manifest = Get-Content -LiteralPath (Join-Path $standalone 'Extension.json') -Raw -Encoding UTF8 | ConvertFrom-Json
        $actionPath = Join-Path $scripts 'Action.psm1'
        $bytes = [IO.File]::ReadAllBytes($actionPath)
        Assert-True ($bytes.Length -gt 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191) ($package.Name + ' 使用 UTF-8 BOM')
        $tokens = $null
        $errors = $null
        $ast = [Management.Automation.Language.Parser]::ParseFile($actionPath, [ref]$tokens, [ref]$errors)
        Assert-True ($errors.Count -eq 0) ($package.Name + ' 独立模块语法正确')
        $imports = @($ast.FindAll({ param($node)
            $node -is [Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Import-Module'
        }, $false))
        $standaloneAction = $manifest.Id -cin @('permanent-delete', 'frontend-tools', 'language-tools', 'disk-space-info')
        $expectedImports = @()
        if (-not $standaloneAction) {
            $expectedImports += "Import-Module (Join-Path `$PSScriptRoot 'Common.psm1') -DisableNameChecking"
        }
        if ($package.Name -eq 'JobsCommandShortcutCreator') {
            $expectedImports += "Import-Module (Join-Path `$PSScriptRoot 'SelectionPanel.psm1') -DisableNameChecking"
        }
        if ($needsGit) {
            $expectedImports += "Import-Module (Join-Path `$PSScriptRoot 'GitHealth.psm1') -DisableNameChecking -ErrorAction Stop"
        }
        Assert-True ($imports.Count -eq $expectedImports.Count) ($package.Name + ' 只导入明确的本包私有依赖')
        for ($importIndex = 0; $importIndex -lt $expectedImports.Count; $importIndex++) {
            Assert-True ($imports[$importIndex].Extent.Text -ceq $expectedImports[$importIndex]) ($package.Name + ' 本包依赖路径：' + $importIndex)
        }
        $readCommands = @($ast.FindAll({ param($node)
            $node -is [Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Get-Content'
        }, $true))
        foreach ($readCommand in $readCommands) {
            Assert-True ($readCommand.Extent.Text -match '-Encoding UTF8') ($package.Name + ' 显式按 UTF-8 读取业务文件')
        }
        # 模拟实际 Invoke：先导 Common，再导 Action；嵌套导入不能撤销入口的基础命令。
        $entryCommon = Import-Module (Join-Path $scripts 'Common.psm1') -PassThru -DisableNameChecking
        $module = Import-Module $actionPath -PassThru -DisableNameChecking
        & $module { function script:Invoke-JobsWindowsGitHealth { } }
        try {
            Assert-True ($null -ne (Get-Command Get-JobsInstallRoot -ErrorAction SilentlyContinue)) ($package.Name + ' Action 导入保留入口 Common 命令')
            Assert-True ($module.ExportedCommands.Count -eq 1 -and $module.ExportedCommands.ContainsKey('Invoke-JobsFeature')) ($package.Name + ' 只暴露统一功能入口')
            if (& $module { Test-Path Function:Confirm-JobsScriptStart }) {
                $originalInput = [Console]::In
                try {
                    $reader = New-Object IO.StringReader("skip`n `n" + [char]27 + "`n`nnext`n")
                    [Console]::SetIn($reader)
                    Assert-True (& $module { Confirm-JobsScriptStart @('入口检查') }) ($package.Name + ' 空回车放行')
                    Assert-True ([Console]::ReadLine() -ceq 'next') ($package.Name + ' 文字、空格或 Esc 均重等，保留后续输入')
                    Assert-True (-not (& $module { Confirm-JobsScriptStart @('输入结束检查') })) ($package.Name + ' EOF 不放行')
                } finally {
                    [Console]::SetIn($originalInput)
                    $reader.Dispose()
                }
            }
            $installRoot = if ($standaloneAction) { & $entryCommon { Get-JobsInstallRoot } } else { & $module { Get-JobsInstallRoot } }
            $expectedRoot = Join-Path (Join-Path $testRoot 'Jobs/WindowsExtension/extensions') $manifest.Id
            Assert-True ($installRoot -eq $expectedRoot) ($package.Name + ' 安装数据归当前功能')
            if ($standaloneAction) {
                $expectedFailure = switch ($manifest.Id) {
                    'disk-space-info' { '在独立终端中选择并确认清理' }
                    'frontend-tools' { '缺少本包的前端工具脚本' }
                    'language-tools' { '缺少本包的编程语言工具脚本' }
                    'permanent-delete' {
                        if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) { '本包 DLL 缺失' }
                        else { '永久删除仅支持 Windows' }
                    }
                }
                $failure = $null
                try {
                    if ($manifest.Id -eq 'language-tools') {
                        & $module { param($Path) Invoke-JobsFeature -Target $Path -Action 'rust-doctor' } $testRoot
                    } elseif ($manifest.Id -eq 'frontend-tools') {
                        & $module { param($Path) Invoke-JobsFeature -Target $Path -Kind 'web' -Action 'doctor' } $testRoot
                    } else {
                        & $module { param($Path) Invoke-JobsFeature -Target $Path } $testRoot
                    }
                } catch { $failure = $_.Exception.Message }
                Assert-True ($failure -and $failure.Contains($expectedFailure)) ($package.Name + ' 隔离入口保留模块缺失或交互保护')
                continue
            }
            if ($manifest.Id -eq 'flutter-tools') {
                $rejected = $false
                try { & $module { param($Target) Invoke-JobsFeature -Target $Target -Action 'unknown-action' } $testRoot } catch { $rejected = $true }
                Assert-True $rejected '统一 Flutter 入口只接受固定动作；有效绑定及打包另由 FlutterTools.Tests.ps1 覆盖'
                continue
            }
            if ($manifest.Id -eq 'open-sourcetree') {
                $rejected = $false
                try { & $module { param($Target) Invoke-JobsFeature -Target $Target } $testRoot } catch { $rejected = $true }
                Assert-True $rejected 'Sourcetree 拒绝非 Git 目录；安装检测与传输由 SourcetreeOpener.Tests.ps1 覆盖'
                continue
            }
            if ($manifest.Id -eq 'project-website') {
                $folder = Join-Path $testRoot '官网项目 [中文] & 100%'
                $hidden = Join-Path $folder '.官网/index.html'
                $visible = Join-Path $folder '官网/index.html'
                [void][IO.Directory]::CreateDirectory((Join-Path $folder 'docs/官网'))
                [void][IO.Directory]::CreateDirectory((Join-Path $folder '官网'))
                [IO.File]::WriteAllText((Join-Path $folder 'docs/官网/index.html'), 'nested')
                $browser = Join-Path $folder 'Default HTTPS browser.exe'
                [IO.File]::WriteAllText($browser, 'stub')
                $invoke = {
                    param($Path, $Answer, $Reachable)
                    function Get-JobsHttpsBrowser { return Join-Path $Path 'Default HTTPS browser.exe' }
                    $record = @{ Selected=0; Remotes=0; Probes=0; Opens=0; Destination='' }
                    function Select-JobsWebsite { $record.Selected++; return $Answer }
                    function Get-JobsRemoteAddresses {
                        $record.Remotes++
                        [pscustomobject]@{ Url='git@github.com:Example/Project.git'; Labels=@('origin/fetch'); RelativePath='' }
                    }
                    function Test-JobsPagesHome { $record.Probes++; return $Reachable }
                    function Start-Process {
                        param($FilePath, $ArgumentList, $ErrorAction)
                        $record.BrowserArgument = $ArgumentList
                        $record.Opens++
                        $record.Destination = $FilePath
                    }
                    Invoke-JobsFeature -Target $Path
                    return $record
                }
                $state = & $module $invoke $folder 0 $false
                Assert-True ($state.Selected -eq 0 -and $state.Opens -eq 0) '空官网目录及嵌套首页不提示也不打开'
                [IO.File]::WriteAllText($visible, 'public')
                [void][IO.Directory]::CreateDirectory((Join-Path $folder '.官网'))
                $state = & $module $invoke $folder 0 $false
                Assert-True ($state.Destination -ceq $browser -and $state.BrowserArgument -ceq ('"' + $visible + '"') -and $state.Remotes -eq 0 -and $state.Probes -eq 0) '非 Git 目录能打开官网，不读取远端'
                [IO.File]::WriteAllText($hidden, 'private')
                $state = & $module $invoke $folder 0 $false
                Assert-True ($state.Destination -ceq $browser -and $state.BrowserArgument -ceq ('"' + $hidden + '"') -and $state.Opens -eq 1) '默认 HTTPS 浏览器接收单个带引号的 .官网 首页路径'
                [IO.File]::Delete($browser)
                $rejected = $false
                try { & $module $invoke $folder 0 $false } catch { $rejected = $_.Exception.Message.Contains('HTTPS') }
                Assert-True $rejected '找不到 HTTPS 浏览器时拒绝回退到 HTML 关联程序'
                $state = & $module $invoke $folder $null $false
                Assert-True ($state.Opens -eq 0 -and $state.Remotes -eq 0) '取消时不打开、不联网'
                $state = & $module $invoke $folder 1 $false
                Assert-True ($state.Opens -eq 0 -and $state.Probes -eq 1) '远程官网不可用时不打开'
                $state = & $module $invoke $folder 1 $true
                Assert-True ($state.Destination -ceq 'https://example.github.io/Project/' -and $state.Opens -eq 1) '由 SSH 远程推导 Pages 地址'
                [IO.File]::WriteAllText((Join-Path $folder 'README.md'), '[Pages 目标地址](https://example.github.io/Project/dev/)')
                $state = & $module $invoke $folder 1 $true
                Assert-True ($state.Destination -ceq 'https://example.github.io/Project/dev/') 'README 明示分支官网优先'
                $url = & $module { Resolve-JobsPagesUrl @([pscustomobject]@{ Url='https://github.com.evil.test/user/project'; Labels=@('origin/fetch') }) '' }
                Assert-True ($null -eq $url) '仅接受 GitHub 主机'
                $resolve = {
                    param($Relative, $Text)
                    $remote = [pscustomobject]@{ Url='git@github.com:Example/Project.git'; Labels=@('origin/fetch') }
                    Resolve-JobsPagesUrl @($remote) $Text $Relative
                }
                $site = 'https://example.github.io/Project/'
                $pods = $site + 'byPods/JobsByPods/'
                $component = $pods + 'Demo/'
                $summary = "**[OC/JobsByPods · byPods 汇总官网]($pods)** [GitHub Pages]($pods) [查看官网](<$component>)"
                Assert-True ((& $module $resolve '' "[**Project 官网**]($($site)portal/)") -ceq ($site + 'portal/')) '根项目明确标注 portal 时不推断站点根'
                Assert-True ((& $module $resolve 'OS@Extension' "[**OS@Extension 官网**]($site)") -ceq $site) '同名目录可明示使用所属项目站点根'
                Assert-True ((& $module $resolve 'JobsByPods' $summary) -ceq $pods) '组件汇总目录合并重复链接，忽略组件列表'
                Assert-True ((& $module $resolve 'JobsByPods/Demo@Pods' "[组件官网]($component)") -ceq $component) '组件使用实际发布路径'
                Assert-True ((& $module $resolve 'JobsModules' "[GitHub Pages](<$($site)JobsModules/>)") -ceq ($site + 'JobsModules/')) '接受 GitHub Pages 明示的模块目录'
                foreach ($invalid in @('', "[项目官网]($site)", "[**Project 官网**]($site)", "[查看官网]($pods)",
                        "[组件官网]($component)", "[GitHub Pages]($($site)../JobsByPods/)",
                        '[GitHub Pages](https://other.github.io/Project/JobsByPods/)',
                        '[GitHub Pages](https://example.github.io/Other/JobsByPods/)',
                        "[GitHub Pages]($pods) [汇总官网]($($site)main/JobsByPods/)")) {
                    Assert-True ($null -eq (& $module $resolve 'JobsByPods' $invalid)) ('子目录拒绝父仓、无关组件、跨仓、越界或歧义链接 ' + $invalid)
                }
                Assert-True ($null -eq (& $module $resolve '' '[项目官网](https://other.github.io/Project/)')) '根项目明示不同所有者时停止'
                continue
            }
            if ($manifest.Id -eq 'open-readme') {
                $folder = Join-Path $testRoot '目录 [带空格] & 100%'
                $child = Join-Path $folder 'child'
                [void][IO.Directory]::CreateDirectory($child)
                [IO.File]::WriteAllText((Join-Path $child 'README.md'), 'nested')
                $direct = Join-Path $folder 'README.md'
                $invoke = {
                    param($Folder)
                    function Start-Process { param($FilePath, $Verb, $ErrorAction) $Verb + ' ' + $FilePath }
                    Invoke-JobsFeature -Target $Folder
                }
                $rejected = $false
                try { & $module $invoke $folder } catch { $rejected = $_.Exception.Message.Contains('README.md') }
                Assert-True ($rejected -and -not [IO.File]::Exists($direct)) '只有子目录含 README.md 时不打开也不创建'
                [IO.File]::WriteAllText($direct, 'direct')
                Assert-True ((& $module $invoke $folder) -ceq ('Open ' + $direct)) '只打开本层 README.md，原样传递目标路径'
                [IO.File]::Delete($direct)
                [void][IO.Directory]::CreateDirectory($direct)
                $rejected = $false
                try { & $module $invoke $folder } catch { $rejected = $_.Exception.Message.Contains('README.md') }
                Assert-True $rejected '点击前复核，拒绝 README.md 同名目录'
                continue
            }
            if ($manifest.Id -eq 'file-visibility') {
                $rejected = $false
                try { & $module { Invoke-JobsFeature -Target 'C:\fixture' -State 'Toggle' } } catch { $rejected = $true }
                Assert-True $rejected '所选项目隐藏属性拒绝模糊Toggle，原生写入另由隔离核心夹具核验'
                continue
            }
            if ($manifest.Id -eq 'environment-update') {
                $rejected = $false
                try { & $module { param($Target) Invoke-JobsFeature -Target $Target } $testRoot }
                catch { $rejected = $_.Exception.Message.Contains('桌面背景') }
                Assert-True $rejected '环境更新拒绝普通目录，不进入真实更新'
                continue
            }
            if ($manifest.Id -eq 'mermaid-export') {
                $rejected = $false
                try { & $module { param($Target) Invoke-JobsFeature -Target $Target } $testRoot }
                catch { $rejected = $_.Exception.Message.Contains('.md') }
                Assert-True $rejected '文档入口先拒绝普通目录，不触发来源询问'
                continue
            }
            if ($manifest.Id -eq 'file-volumes') {
                $rejected = $false
                try { & $module { param($Target) Invoke-JobsFeature -Mode Split -Paths @($Target) } $testRoot } catch { $rejected = $true }
                Assert-True $rejected '分卷入口拒绝目录，流式业务另由FileVolumes.Tests.ps1覆盖'
                continue
            }
            if ($manifest.Id -eq 'git-rollback') {
                $rejected = $false
                try { & $module { param($Target) Invoke-JobsFeature -Target $Target } $testRoot } catch { $rejected = $true }
                Assert-True $rejected 'Git 回退拒绝非交互入口，不放宽确认；业务由 GitRollback.Tests.ps1 隔离覆盖'
                Assert-True (-not (Test-Path -LiteralPath (Join-Path $installRoot 'logs'))) 'Git 回退在自述确认前不写日志或执行业务'
                continue
            }
            if ($manifest.Id -eq 'android-simulator-repair') {
                $rejected = $false
                try { & $module { param($Target) Invoke-JobsFeature -Target $Target } $testRoot } catch { $rejected = $true }
                Assert-True $rejected 'Android 修复入口复检并拒绝普通目录；实际业务由 AndroidSimulatorRepairer.Tests.ps1 隔离覆盖'
                continue
            }
            if ($manifest.Id -eq 'hidden-files-toggle') {
                $rejected = $false
                try { & $module { param($Target) Invoke-JobsFeature -Target $Target } $testRoot } catch { $rejected = $true }
                Assert-True $rejected '隐藏文件切换拒绝普通目录；真实偏好由专用隔离夹具替代，不改变用户状态'
                continue
            }
            $result = & $module {
                param($Id, $Target)
                function script:Set-Clipboard { param($Value) $script:Captured = $Value }
                function script:Start-Process { param($FilePath) $script:Captured = $FilePath }
                function script:Start-JobsApplication {
                    param($Executable, $Arguments, $Directory, [switch]$VisibleConsole)
                    $script:Captured = @{ Executable = $Executable; Arguments = @($Arguments); Directory = $Directory }
                }
                function script:Get-JobsGitRemote { param($Directory,[switch]$Interactive) return 'git@example.com:Jobs/Repo.git' }
                function script:Find-JobsExecutable { param($Name, $Candidates) return 'terminal.exe' }
                function script:Get-JobsVSCode { return 'code.exe' }
                function script:Get-JobsAndroidStudio { return 'studio.exe' }
                function script:Get-JobsVisualStudio { return 'devenv.exe' }
                function script:Select-JobsSolution { param($Path) return 'solution.sln' }
                function script:Confirm-JobsScriptStart { return $true }
                function script:Invoke-JobsSdkInspect { param($Directory) $script:Captured = $Directory }
                function script:Invoke-JobsFlutterDependencyAction { param($Directory) $script:Captured = $Directory }
                function script:Invoke-JobsFlutterVersionAction { param($Directory) $script:Captured = $Directory }
                function script:Invoke-JobsAndroidSimulatorAction { param($Target) $script:Captured = $Target }
                function script:Invoke-JobsHarmonyRepairAction { param($Target) $script:Captured = $Target }
                function script:Invoke-JobsFileHash { param($Target) $script:Captured = $Target }
                function script:Invoke-JobsFileContentViewer { param($Target) $script:Captured = $Target }
                function script:Invoke-JobsRunPermissionAction { param($Target, $Mode) $script:Captured = $Target }
                function script:Invoke-JobsHarmonySimulatorAction { param($Target) $script:Captured = $Target }
                function script:Invoke-JobsFlutterRunAction { param($Target) $script:Captured = $Target }
                function script:Invoke-JobsFlutterPackageAction { param($Target) $script:Captured = $Target }
                function script:Invoke-JobsFlutterDoctorAction { param($Target) $script:Captured = $Target }
                function script:Invoke-JobsFlutterCodegenAction { param($Target) $script:Captured = $Target }
                function script:Invoke-JobsBuildCleanAction { param($Directory) $script:Captured = $Directory }
                function script:Invoke-JobsFlutterAction { param($Directory) $script:Captured = $Directory }
                function script:Invoke-JobsCodeGraphAction { param($Directory) $script:Captured = $Directory }
                function script:Invoke-JobsFilterTool {
                    param($Step,$Directory)
                    if ($Step -eq 'probe') { return 'new' }
                    if ($Step -ne 'configure') { throw '未知 Git 过滤器步骤。' }
                    $script:Captured = $Directory
                    return '已模拟过滤器配置。'
                }
                function script:Invoke-JobsGitAction {
                    param($Directory)
                    $script:Captured = if ($Directory -is [IO.DirectoryInfo]) { $Directory.FullName } else { $Directory }
                }
                function script:Invoke-JobsProxyConfiguratorAction { param($Directory) $script:Captured = $Directory }
                function script:Show-JobsCommandShortcutDialog { param($Target) $script:Captured = $Target }
                Invoke-JobsFeature -Target ($Target + '|JobsPathEnd')
                return $script:Captured
            } $manifest.Id $testRoot
            switch ($manifest.Id) {
                'copy-path' { Assert-True ($result -eq $testRoot) '路径复制保留目标并剥离菜单哨兵' }
                'copy-git-remote' { Assert-True ($result -eq 'git@example.com:Jobs/Repo.git') 'Git 复制保留原始远端' }
                'open-git-remote' { Assert-True ($result -eq 'https://example.com/Jobs/Repo') 'Git 打开经本包 URL 转换' }
                'open-vscode' { Assert-True ($result.Executable -eq 'code.exe' -and $result.Arguments[0] -eq $testRoot -and $result.Directory -eq $testRoot) 'VSCode 只调用本包业务' }
                'open-android-studio' { Assert-True ($result.Executable -eq 'studio.exe' -and $result.Arguments[0] -eq $testRoot -and $result.Directory -eq $testRoot) 'Android Studio 只调用本包业务' }
                'open-visual-studio' { Assert-True ($result.Executable -eq 'devenv.exe' -and $result.Arguments[0] -eq 'solution.sln' -and $result.Directory -eq $testRoot) 'Visual Studio 使用本包项目选择' }
                'open-terminal' { Assert-True ($result.Executable -eq 'terminal.exe' -and $result.Arguments[0] -eq '-d' -and $result.Arguments[1] -eq $testRoot) '终端保留目标目录参数' }
                default { Assert-True ($result -eq $testRoot) ($package.Name + ' 同步调用本包业务且保留绝对目标') }
            }
        }
        finally {
            Remove-Module $module
            Remove-Module $entryCommon
        }
    }
    Write-Host ("ActionModules tests passed: {0} assertions." -f $script:assertions)
}
finally {
    [Environment]::SetEnvironmentVariable('LOCALAPPDATA', $savedLocalData, 'Process')
    Remove-Item -LiteralPath $testRoot -Recurse -Force
}

# END JOBS_TERMINAL_STYLE_ORIGINAL_BODY
} finally {
    Stop-JobsTerminalStyle $__jobsTerminalStyleState
}
