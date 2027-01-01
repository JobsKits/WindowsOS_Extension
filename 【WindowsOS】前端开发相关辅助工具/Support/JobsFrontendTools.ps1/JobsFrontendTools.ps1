#requires -Version 5.1
<#
JobsFrontendTools.ps1 | Windows 项目开发辅助工具
Created by Jobs on 2026年11月28日，星期六.

从资源管理器或交互终端运行一个已选工程操作。-Plan 只核对工程类型与候选入口。
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('rn', 'android', 'harmony', 'web', 'uniapp')][string]$Kind,
    [Parameter(Mandatory)][ValidateSet('run', 'configure', 'build', 'pull', 'export', 'import', 'upgrade', 'automation', 'doctor', 'clean', 'open-deveco')][string]$Action,
    [Parameter(Mandatory)][string]$Project,
    [string]$Target,
    [string]$SnapshotPath,
    [string]$ContextMenuTitle,
    [ValidatePattern('^[a-f0-9]{32}$')][string]$SetupId,
    [switch]$Plan
)
# JOBS_SOURCE_LAYOUT_ROOT_V1：源码采用同名目录，发布版与旧安装继续使用 Support 下的单层路径。
$script:SupportRoot = if ([IO.Path]::GetFileName($PSScriptRoot) -ceq 'JobsFrontendTools.ps1') {
    Split-Path -Parent $PSScriptRoot
} else { $PSScriptRoot }
$script:LogFile = $null
$script:Root = $null
$script:Status = 0
$script:Package = $null
$script:Manager = $null
$script:LockName = $null
$script:JsRoot = $null
$script:IsExpo = $false
$script:SetupEvents = $null
$script:RNResolver = Join-Path $script:SupportRoot 'ResolveRNOH.cjs/ResolveRNOH.cjs'
if ($SetupId) {
    if ($Kind -cne 'rn' -or $Action -cne 'configure' -or $Plan) { throw '只允许 RN 配置窗口使用进度会话。' }
    $session = Join-Path ([IO.Path]::GetTempPath()) ('JobsRNSetup-' + $SetupId)
    if (-not [IO.Directory]::Exists($session)) { throw 'RN 配置会话已失效。' }
    $script:SetupEvents = Join-Path $session 'events.jsonl'
    $script:LogFile = Join-Path $session 'steps.log'
}

# 仅向本次面板报送阶段边界，不截获原生终端输入输出。
function Write-JobsRNSetupEvent {
    param([string]$State, [string]$Stage = '')
    if (-not $script:SetupEvents) { return }
    $record = @{ state=$State; stage=$Stage; time=[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() }
    $line = ($record | ConvertTo-Json -Compress) + [Environment]::NewLine
    [IO.File]::AppendAllText($script:SetupEvents, $line, [Text.UTF8Encoding]::new($false))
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

function Read-JobsFrontendPrompt {
    param([string]$Prompt)
    Write-JobsActionLine ($Prompt + '：') Red -NoNewline
    return (Read-Host)
}

# 同步记录实际操作。工具原始输出留在当前交互窗口。
function Write-Step {
    param([string]$Message, [switch]$Success)
    if ($Message -match '^(.*退出码\s*)([+-]?[0-9]+)(.*)$') {
        $prefix = $Matches[1]
        $number = $Matches[2]
        $suffix = $Matches[3]
        $color = if ($number -match '^[+-]?0+$') { 'Green' } else { 'Red' }
        Write-Host $prefix -NoNewline
        Write-JobsActionLine $number $color -NoNewline
        Write-Host $suffix
    } elseif ($Success) { Write-JobsActionLine $Message Green }
    else { Write-Host $Message }
    if ($script:LogFile) {
        [IO.File]::AppendAllText($script:LogFile, $Message + [Environment]::NewLine)
    }
}
# 安全读取对象字段，并统一处理可选声明及空对象。
function Get-Field {
    param($Object, [string]$Name)
    if ($null -ne $Object -and $null -ne $Object.PSObject.Properties[$Name]) {
        return $Object.PSObject.Properties[$Name].Value
    }
}
# 对已存在的路径逐层检查，避免清理或导入经过目录联接与链接。
function Assert-RegularPath {
    param([string]$Path)
    $fullPath = [IO.Path]::GetFullPath($Path)
    do {
        $item = Get-Item -LiteralPath $fullPath -Force -ErrorAction SilentlyContinue
        if ($null -ne $item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "路径含链接或联接，需使用实际文件系统位置：$fullPath"
        }
        $fullPath = [IO.Path]::GetDirectoryName($fullPath)
    } while ($fullPath)
}
# 只从 JSON 声明读取工程入口，不执行配置代码。
function Read-JsonFile {
    param([string]$Path)
    if ([IO.File]::Exists($Path)) {
        if ([IO.Path]::GetFileName($Path) -eq 'package.json') {
            Assert-RegularPath $Path
            if ([IO.FileInfo]::new($Path).Length -gt 1MB) { throw 'package.json 超过 1 MiB，无法复核工程类型。' }
        }
        return (Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json)
    }
}
# 复核各层路径，避免通过 src 或 main 的联接使用工程外的标记。
function Test-ProjectMarker {
    param([string]$Path)
    if (-not [IO.File]::Exists($Path)) { return $false }
    try { Assert-RegularPath $Path }
    catch { return $false }
    return $true
}
# 只考虑正式 Gradle 文件中注释之外的完整插件标识及构建依赖。
function Test-AndroidPlugin {
    param([IO.FileInfo]$File)
    if ($File.Length -gt 1MB) { return $false }
    $text = [IO.File]::ReadAllText($File.FullName)
    $tokens = '(?s)//[^\r\n]*|/\*.*?(?:\*/|\z)|(["''])(com\.android\.(?:application|library|test|dynamic-feature|tools\.build:gradle:[^"''\r\n]+))\1|"(?:[^"\\]|\\.)*"|''(?:[^''\\]|\\.)*'''
    foreach ($token in [regex]::Matches($text, $tokens)) {
        if ($token.Groups[2].Success) { return $true }
    }
    return $false
}
# 从根及一级工程模块读取实际 Gradle 或 Harmony 模块标记。
function Get-ProjectModules {
    param([string]$Path, [string]$Marker)
    Get-ChildItem -LiteralPath $Path -Directory | Where-Object {
        $_.Name -notmatch '^(?:\.|node_modules$|oh_modules$|build$|dist$|Pods$|DerivedData$)' -and
        -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -and
        (Test-ProjectMarker (Join-Path $_.FullName $Marker))
    }
}
# 以明确项目标记复核右键命令。多框架目录使用专用类型优先级。
function Get-ProjectKind {
    param([string]$Path, $Package)
    $pubspec = Join-Path $Path 'pubspec.yaml'
    if ((Test-ProjectMarker $pubspec) -and [IO.FileInfo]::new($pubspec).Length -le 1MB -and
        [IO.File]::ReadAllText($pubspec) -cmatch '(?m)^\s*(?:sdk\s*:\s*flutter\b|uses-material-design\s*:)|^flutter\s*:') {
        return 'flutter'
    }
    $deps = @(
        foreach ($field in 'dependencies', 'devDependencies', 'peerDependencies', 'optionalDependencies') {
            if ($null -eq $Package) { continue }
            $section = $Package.PSObject.Properties[$field]
            if ($null -eq $section -or $section.Name -cne $field -or $section.Value -isnot [PSCustomObject]) { continue }
            foreach ($entry in $section.Value.PSObject.Properties) {
                if ($entry.Value -is [string]) { $entry.Name }
            }
        }
    )
    foreach ($directory in @($Path, (Join-Path $Path 'src'))) {
        if ((Test-ProjectMarker (Join-Path $directory 'manifest.json')) -and
            (Test-ProjectMarker (Join-Path $directory 'pages.json'))) { return 'uniapp' }
    }
    if ($deps -ccontains '@dcloudio/uni-app') { return 'uniapp' }
    if ($deps -ccontains 'expo' -or $deps -ccontains 'react-native') { return 'rn' }
    if ((Test-ProjectMarker (Join-Path $Path 'build-profile.json5')) -and
        (Test-ProjectMarker (Join-Path $Path 'oh-package.json5'))) { return 'harmony' }

    $files = @(Get-ChildItem -LiteralPath $Path -File -Force | Where-Object {
        -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint)
    })
    $gradle = @($files | Where-Object Name -Match '^(settings|build)\.gradle(\.kts)?$')
    if ($gradle.Count) {
        foreach ($file in $gradle) {
            if (Test-AndroidPlugin $file) { return 'android' }
        }
        if ((Test-ProjectMarker (Join-Path $Path 'src/main/AndroidManifest.xml')) -or
            @(Get-ProjectModules $Path 'src/main/AndroidManifest.xml').Count) { return 'android' }
    }
    if ($deps -cmatch '^(vite|react-dom|next|vue|nuxt3?|@angular/core|@sveltejs/kit|svelte|astro|webpack-dev-server|parcel|react-scripts|@vitejs/plugin-react|@vue/cli-service|@remix-run/react|solid-js|preact|@builder\.io/qwik)$') {
        return 'web'
    }
    if ($files | Where-Object Name -Match '^(index\.html|angular\.json|(vite|next|nuxt|svelte|astro|remix)\.config\.(js|ts|mjs|mts|cjs|cts))$') {
        return 'web'
    }
    return 'unknown'
}
# 仅将明确声明的工作区父目录作为包管理根。
function Initialize-PackageManager {
    $script:JsRoot = $script:Root
    $manifest = $script:Package
    $lockByManager = @{
        npm = @('npm-shrinkwrap.json', 'package-lock.json')
        yarn = @('yarn.lock')
        pnpm = @('pnpm-lock.yaml')
        bun = @('bun.lock', 'bun.lockb')
    }
    $directory = $script:Root
    $allLocks = @()
    while ($directory) {
        $candidate = Read-JsonFile (Join-Path $directory 'package.json')
        $workspace = Get-Field $candidate 'workspaces'
        if ($workspace -is [pscustomobject]) { $workspace = Get-Field $workspace 'packages' }
        $yamlPath = Join-Path $directory 'pnpm-workspace.yaml'
        if ([IO.File]::Exists($yamlPath)) {
            $workspace = @($workspace) + @(Get-Content -LiteralPath $yamlPath -Encoding UTF8 | ForEach-Object {
                if ($_ -match '^\s+-\s+[''"]?([A-Za-z0-9_.@+/*-]+)[''"]?\s*(?:#.*)?$') { $Matches[1] }
            })
        }
        $isOwner = $directory -eq $script:Root
        if (-not $isOwner -and $workspace) {
            $relative = $script:Root.Substring($directory.Length).TrimStart('\', '/').Replace('\', '/')
            $isOwner = @($workspace | Where-Object {
                $_ -and -not $_.StartsWith('!') -and
                ($relative -cmatch ('^' + ([regex]::Escape($_).Replace('\*\*', '.*').Replace('\*', '[^/]*')) + '$'))
            }).Count -gt 0
        }
        if ($isOwner -and ($null -ne $candidate -or [IO.File]::Exists($yamlPath))) {
            $allLocks = @(
                foreach ($name in $lockByManager.Keys) {
                    foreach ($file in $lockByManager[$name]) {
                        if ([IO.File]::Exists((Join-Path $directory $file))) {
                            [pscustomobject]@{ Manager = $name; Name = $file }
                            break
                        }
                    }
                }
            )
            $declared = Get-Field $candidate 'packageManager'
            if ($declared -or $allLocks.Count) {
                $script:JsRoot = $directory
                $manifest = $candidate
                break
            }
        }
        $directory = [IO.Path]::GetDirectoryName($directory)
    }
    $declared = Get-Field $manifest 'packageManager'
    if ($declared) {
        if ($declared -notmatch '^(npm|yarn|pnpm|bun)@[^@\s]+$') { throw '工程声明了无法识别的 packageManager。' }
        $script:Manager = $Matches[1]
        if ($allLocks -and $allLocks.Manager -notcontains $script:Manager) {
            throw 'packageManager 与现存锁文件不一致。'
        }
    } elseif (@($allLocks).Count -gt 1) {
        throw '存在多种锁文件，请在 package.json 中声明 packageManager。'
    } elseif ($allLocks) {
        $script:Manager = $allLocks[0].Manager
    } else {
        $script:Manager = 'npm'
    }
    $script:LockName = @($allLocks | Where-Object Manager -EQ $script:Manager | Select-Object -ExpandProperty Name)[0]
}
# 项目名称来自实际目录，供终端标题和纯文本日志共用。
function Get-RunProjectHeading {
    param([string]$Path)
    $name = [IO.Path]::GetFileName($Path.TrimEnd([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar))
    if (-not $name) { $name = $Path }
    return ('运行项目：' + ($name -replace '[\p{Cc}\p{Zl}\p{Zp}]', '?'))
}
# 展示自述，然后按当前动作的风险接收键盘确认。
function Show-Intro {
    $title = $ContextMenuTitle
    if ([string]::IsNullOrWhiteSpace($title)) { $title = $env:JOBS_CONTEXT_MENU_TITLE }
    if ([string]::IsNullOrWhiteSpace($title) -or $title -match '[\p{Cc}\p{Zl}\p{Zp}]') {
        $title = [IO.Path]::GetFileName($PSCommandPath)
    }
    $headings = @($title)
    if ($Action -eq 'run') {
        try { $projectPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Project) }
        catch { $projectPath = $Project }
        $headings += Get-RunProjectHeading $projectPath
    }
    foreach ($heading in $headings) { Write-JobsActionLine $heading Green }
    Write-JobsActionLine "Jobs 前端开发辅助工具 | $Kind / $Action" Green
    Write-JobsActionLine "工程：$Project" Green
    Write-JobsActionLine '按工程声明使用本机工具。运行、打包、依赖和自动化会执行这个工程的代码，仅对受信工程继续。' Green
    Write-JobsActionLine 'Ctrl+C 可中止。导入、升级与清理会在显示具体目标后另行确认。' Green
    if ($Plan -or $Action -eq 'open-deveco' -or ($Action -eq 'doctor' -and [Console]::IsInputRedirected)) { return }
    if ([Console]::IsInputRedirected -or $Host.Name -ne 'ConsoleHost') {
        throw '需要交互终端以确认操作。-Plan 可无副作用预览。'
    }
    if ($script:SetupEvents) {
        Write-JobsActionLine '本次按锁文件安装公共 JS 依赖，按窗口勾选准备 Android、Windows、Web 或鸿蒙。只配置，不构建或运行应用。' Green
        Write-JobsActionLine 'Web 会补齐缺少的适配依赖，可能更新清单和锁文件。鸿蒙安装版本另行确认。' Green
        Write-JobsActionLine "本轮日志：$script:LogFile" Green
        Write-JobsRNSetupEvent waiting
    }
    do {
        $introAnswer = Read-JobsFrontendPrompt '按回车继续，Ctrl+C 取消'
        if ($null -eq $introAnswer) { throw [OperationCanceledException]::new('输入已结束，未执行。') }
    } until ($introAnswer.Length -eq 0)
}
# 解析目标、复核类型，只在实际执行时初始化独立日志。
function Initialize-Project {
    $item = Get-Item -LiteralPath $Project -Force
    if (-not $item.PSIsContainer -or $item.PSProvider.Name -ne 'FileSystem') { throw '请选择一个工程目录。' }
    $script:Root = $item.FullName
    Assert-RegularPath $script:Root
    $script:Package = Read-JsonFile (Join-Path $script:Root 'package.json')
    $found = Get-ProjectKind $script:Root $script:Package
    if ($found -ne $Kind) { throw "当前目录识别为 $found，无法执行 $Kind 操作。" }
    if ($Action -ceq 'open-deveco') {
        if ($found -cne 'harmony') { throw '请选择原生鸿蒙工程根目录。' }
        Assert-RegularPath (Join-Path $script:Root 'build-profile.json5')
        Assert-RegularPath (Join-Path $script:Root 'oh-package.json5')
    }
    if ($null -ne $script:Package -and $Kind -in 'rn', 'web', 'uniapp') {
        Initialize-PackageManager
        if ($Kind -eq 'rn') {
            $script:IsExpo = [bool]((Get-Field (Get-Field $script:Package 'dependencies') 'expo') -or
                (Get-Field (Get-Field $script:Package 'devDependencies') 'expo'))
        }
    }
    if (-not $Plan -and $Action -ne 'doctor') {
        if (-not $script:SetupEvents) {
            $script:LogFile = Join-Path ([IO.Path]::GetTempPath()) ('Jobs-Frontend-' + [Guid]::NewGuid().ToString('N') + '.log')
        }
        if ($Action -eq 'run') {
            [IO.File]::WriteAllLines($script:LogFile, [string[]]@((Get-RunProjectHeading $script:Root), "工程：$script:Root"))
        }
        Write-Step "日志：$script:LogFile"
    }
}
# 从已知的候选工具中解析应用路径，避免调用别名或用户 profile 函数。
function Find-Tool {
    param([string[]]$Names)
    foreach ($name in $Names) {
        if ([IO.Path]::IsPathRooted($name)) {
            if ([IO.File]::Exists($name)) { return $name }
            continue
        }
        $tool = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($tool) { return $tool.Source }
    }
}
# 在给定工程根运行外部工具，同时保留真正的退出码和交互终端。
function Invoke-Tool {
    param([string]$File, [string[]]$Arguments, [string]$Directory = $script:Root, [switch]$Capture,
        [switch]$AllowFailure, [switch]$Quiet, [switch]$ConsoleOnly)
    if (-not $File) { throw '缺少当前步骤需要的工具。' }
    if (-not $Quiet) { Write-Step ('> ' + $File + ' ' + ($Arguments -join ' ')) }
    Push-Location -LiteralPath $Directory
    try {
        $ErrorActionPreference = 'Continue'
        if ($Capture) {
            $output = & $File @Arguments 2>&1 | ForEach-Object {
                if ($ConsoleOnly) { Write-Host "$_" }
                "$_"
            }
        } else {
            & $File @Arguments
        }
        $exitCode = $LASTEXITCODE
        if ($Capture -and -not $Quiet -and -not $ConsoleOnly) {
            foreach ($line in $output) { Write-Step $line }
        }
        if ($exitCode -ne 0 -and -not $AllowFailure) {
            $script:Status = $exitCode
            throw "命令失败（退出码 $exitCode）：$File"
        }
        if ($Capture) { return [pscustomobject]@{ Code = $exitCode; Lines = @($output) } }
    } finally {
        Pop-Location
    }
}
# 工程本地脚本优先。没有声明的包管理器只能按已知的项目锁确定。
function Get-PackageTool {
    $node = Find-Tool @('node.exe', 'node')
    if (-not $node) { throw '找不到 Node.js。请按工程的 engines.node 或 .node-version 准备 Node.js。' }
    Invoke-Tool $node @('--version') -Capture | Out-Null
    $tool = Find-Tool @("$script:Manager.cmd", "$script:Manager.exe", $script:Manager)
    $prefix = @()
    if ($script:Manager -in 'pnpm', 'yarn' -and (Find-Tool @('corepack.cmd', 'corepack'))) {
        $declared = Get-Field (Read-JsonFile (Join-Path $script:JsRoot 'package.json')) 'packageManager'
        if ($declared) {
            $tool = Find-Tool @('corepack.cmd', 'corepack')
            $prefix = @($script:Manager)
        }
    }
    if (-not $tool) { throw "找不到 $script:Manager。请按工程 packageManager 声明准备对应工具。" }
    Invoke-Tool $tool ($prefix + @('--version')) $script:JsRoot -Capture | Out-Null
    return [pscustomobject]@{ File = $tool; Prefix = $prefix }
}
# npm 缓存权限异常时切换到当前用户缓存，再重试同一条命令。
function Invoke-NpmDependencyCommand {
    param($Runner, [string[]]$Arguments)
    $cacheResult = Invoke-Tool $Runner.File @('config', 'get', 'cache') $script:JsRoot -Capture -Quiet
    $cache = [string]($cacheResult.Lines | Select-Object -Last 1)
    $result = Invoke-Tool $Runner.File $Arguments $script:JsRoot -Capture -AllowFailure -ConsoleOnly
    if ($result.Code -eq 0) { return }
    $fallback = if ($env:LOCALAPPDATA) { Join-Path $env:LOCALAPPDATA 'JobsFrontendTools/npm-cache' }
    if ($fallback -and $cache -and [IO.Path]::IsPathRooted($cache) -and $result.Code -notin @(130, 143)) {
        $prefix = $cache.TrimEnd('/', '\') + [IO.Path]::DirectorySeparatorChar
        $cachePathError = $result.Lines -match ('error path ' + [regex]::Escape($prefix))
        $permissionError = $result.Lines -match 'error code (EACCES|EPERM)(\s|$)'
        $renamePermissionError = ($result.Lines -match 'error code EEXIST(\s|$)') -and
            ($result.Lines -match ('error dest ' + [regex]::Escape($prefix))) -and
            ($result.Lines -match 'error .*\b(EACCES|EPERM):.*\brename\b')
        if ($cachePathError -and ($permissionError -or $renamePermissionError) -and ($cache.TrimEnd('/', '\') -ne $fallback)) {
            $directory = [IO.Directory]::CreateDirectory($fallback)
            if ($directory.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "npm 备用缓存是重解析点：$fallback" }
            Write-Step 'npm 缓存权限错误，切换到当前用户的备用缓存并重试。'
            $env:npm_config_cache = $fallback
            Invoke-Tool $Runner.File $Arguments $script:JsRoot
            return
        }
    }
    $script:Status = $result.Code
    throw "命令失败（退出码 $($result.Code)）：$($Runner.File)"
}
# 依赖按现存锁文件安装，避免一个工程生成另一包管理器的锁。
function Install-JavaScriptDependencies {
    param($Runner, [switch]$IncludeDevelopment)
    if (-not $Runner) { $Runner = Get-PackageTool }
    $arguments = @('install')
    if ($script:LockName) {
        switch ($script:Manager) {
            npm { $arguments = @('ci') }
            yarn {
                $release = Invoke-Tool $runner.File ($runner.Prefix + @('--version')) $script:JsRoot -Capture
                $immutable = if (($release.Lines | Select-Object -Last 1) -match '^1\.') { '--frozen-lockfile' } else { '--immutable' }
                $arguments += $immutable
            }
            default { $arguments += '--frozen-lockfile' }
        }
    }
    if ($script:Manager -eq 'npm') {
        if ($IncludeDevelopment) { $arguments += '--include=dev' }
        Invoke-NpmDependencyCommand $Runner $arguments
        return
    }
    Invoke-Tool $Runner.File ($Runner.Prefix + $arguments) $script:JsRoot
}
# 复检项目脚本能调用的本地 uni，兼顾工作区提升安装和 Yarn PnP。
function Test-ProjectUniCli {
    param($Runner)
    if ($script:Manager -eq 'yarn' -and [IO.File]::Exists((Join-Path $script:JsRoot '.pnp.cjs'))) {
        $probe = Invoke-Tool $Runner.File ($Runner.Prefix + @('run', '-B', 'uni', '--version')) -Capture -AllowFailure -Quiet
    } else {
        $binaries = if ([IO.Path]::DirectorySeparatorChar -eq '\') { 'uni.exe', 'uni.cmd' } else { 'uni' }
        $directory = $script:Root
        while ($directory) {
            $candidate = Find-Tool @($binaries | ForEach-Object { Join-Path $directory "node_modules/.bin/$_" })
            if ($candidate) { break }
            $directory = [IO.Path]::GetDirectoryName($directory)
        }
        if (-not $candidate) { return $false }
        try {
            $probe = Invoke-Tool $candidate @('--version') -Capture -AllowFailure -Quiet
        } catch [System.Management.Automation.ApplicationFailedException], [System.Management.Automation.CommandNotFoundException] {
            return $false
        }
    }
    if ($probe.Code -in @(130, 143, -1073741510)) {
        $script:Status = $probe.Code
        throw 'uni CLI 检查已中止。'
    }
    return $probe.Code -eq 0
}
# 从当前工作区解析 Expo 的 bin 声明并实测 CLI。Yarn PnP 使用 yarn node。
function Resolve-ProjectExpo {
    param($Runner)
    $runtime = Find-Tool @('node.exe', 'node')
    $prefix = @()
    if ($script:Manager -eq 'yarn' -and [IO.File]::Exists((Join-Path $script:JsRoot '.pnp.cjs'))) {
        $runtime = $Runner.File
        $prefix = $Runner.Prefix + @('node')
    }
    if (-not $runtime) { return }
    $resolver = "const p = require('path'); const manifest = require.resolve('expo/package.json', {paths:[process.cwd()]}); const bin = require(manifest).bin; const cli = typeof bin === 'string' ? bin : bin && bin.expo; if (!cli) process.exit(1); process.stdout.write(p.resolve(p.dirname(manifest), cli));"
    $resolved = Invoke-Tool $runtime ($prefix + @('-e', $resolver)) $script:Root -Capture -AllowFailure -Quiet
    if ($resolved.Code -ne 0 -or $resolved.Lines.Count -ne 1) { return }
    $command = $prefix + @($resolved.Lines[0])
    $probe = Invoke-Tool $runtime ($command + @('--version')) $script:Root -Capture -AllowFailure -Quiet
    if ($probe.Code -eq 0) { return [pscustomobject]@{ File = $runtime; Prefix = $command } }
}
# 提供验过的候选值，显式参数只能选列表中的入口。
function Select-Candidate {
    param([string]$Label, [string[]]$Choices, [string]$Requested, [switch]$AlwaysAsk)
    if (-not $Choices.Count) { throw "未找到$Label。" }
    if ($Requested) {
        if ($Choices -cnotcontains $Requested) { throw "不支持的$Label：$Requested。可用值：$($Choices -join ', ')" }
        return $Requested
    }
    Write-Step "$Label：$($Choices -join ', ')"
    if ($Plan -or ($Choices.Count -eq 1 -and -not $AlwaysAsk)) { return $Choices[0] }
    for ($i = 0; $i -lt $Choices.Count; $i++) { Write-Host "[$($i + 1)] $($Choices[$i])" }
    $answer = Read-JobsFrontendPrompt '输入序号（回车选择第一项，q 取消）'
    if ($answer -eq '' -and $null -ne $answer) { return $Choices[0] }
    if ($answer -match '^[1-9][0-9]{0,3}$' -and [int]$answer -le $Choices.Count) {
        return $Choices[[int]$answer - 1]
    }
    throw [OperationCanceledException]::new('已取消选择。')
}
# 找出真实 npm scripts 或可直接打开的静态 HTML。
function Get-DeclaredScripts {
    param([string]$Operation)
    $scripts = Get-Field $script:Package 'scripts'
    if (-not $scripts) { return }
    $pattern = switch ($Operation) {
        run { '^(dev(?::[^ ]+)?|start|serve)$' }
        build { '^build(?::[^ ]+)?$' }
        automation { '^(typecheck|check|lint|test|codegen|generate)(?::[^ ]+)?$' }
    }
    $matches = @($scripts.PSObject.Properties.Name | Where-Object { $_ -cmatch $pattern -and $_ -notmatch '[:](ios|native-ios)$' })
    $preferred = switch ("$Kind/$Operation") {
        'uniapp/run' { 'dev:h5' }
        'uniapp/build' { 'build:h5' }
        'web/run' { 'dev' }
        'web/build' { 'build' }
    }
    if ($preferred -and $matches -ccontains $preferred) { $preferred }
    $matches | Where-Object { $_ -cne $preferred }
}
# 识别单条 uni H5 开发命令，并保留项目显式声明的浏览器选项。
function Get-UniH5BrowserMode {
    param([string]$Command)
    $command = $Command.Trim()
    if ($command -cnotmatch '^uni(?:[ \t]+dev)?(?:[ \t]+-[-A-Za-z0-9_./:=@,+]+(?:[ \t]+[-A-Za-z0-9_./:=@,+]+)*)?$') {
        return
    }
    $mode = 'open'
    $arguments = $command -split '[ \t]+'
    for ($index = 1; $index -lt $arguments.Count; $index++) {
        $argument = $arguments[$index]
        if ($argument -cmatch '^(?:--$|--?ssr(?:=|$))') { return }
        if ($argument -cmatch '^--(?:open|no-open)(?:=|$)') { $mode = 'configured' }
        if ($argument -cin '-p', '--platform') {
            $index++
            if ($arguments[$index] -cnotin 'h5', 'web') { return }
        } elseif ($argument -cmatch '^(?:-p|--platform)=') {
            if ($argument -cnotmatch '^(?:-p|--platform)=(?:h5|web)$') { return }
        } elseif ($argument.StartsWith('-p', [StringComparison]::Ordinal)) {
            return
        }
    }
    return $mode
}
# 选择已声明的脚本，再校验并补齐本次操作所需的依赖。
function Invoke-JavaScriptProject {
    $choices = @(Get-DeclaredScripts $Action)
    $static = Join-Path $script:Root 'index.html'
    if ($Kind -eq 'web' -and -not $choices.Count -and [IO.File]::Exists($static) -and $Action -in 'run', 'build') {
        Write-Step "静态网页入口：$static"
        if (-not $Plan -and $Action -eq 'run') { Start-Process -FilePath $static }
        return
    }
    $name = Select-Candidate '工程脚本' $choices $Target
    $arguments = @('run', $name)
    $uniH5BrowserMode = if ($Kind -eq 'uniapp' -and $Action -eq 'run') {
        Get-UniH5BrowserMode (Get-Field (Get-Field $script:Package 'scripts') $name)
    }
    if ($uniH5BrowserMode -eq 'open') {
        if ($script:Manager -eq 'npm') { $arguments += '--' }
        $arguments += '--open'
    }
    if ($Plan) { Write-Step "计划：$script:Manager $($arguments -join ' ')"; return }
    if ($Action -eq 'run' -and ($Kind -eq 'web' -or $uniH5BrowserMode)) {
        Write-Step '温馨提示'
        Write-Step '浏览器中的页面由此终端运行的开发服务提供。使用页面时请保持终端开启，可以最小化窗口。'
        Write-Step '关闭终端会停止开发服务。需要结束运行时，请在终端按 Ctrl+C。'
    }
    $runner = Get-PackageTool
    $usesUniCli = $false
    if ($Kind -eq 'uniapp' -and $Action -in 'run', 'build') {
        foreach ($field in 'dependencies', 'devDependencies', 'peerDependencies', 'optionalDependencies') {
            if (Get-Field (Get-Field $script:Package $field) '@dcloudio/vite-plugin-uni') {
                $usesUniCli = $true
                break
            }
        }
    }
    if ($usesUniCli) {
        if (-not (Test-ProjectUniCli $runner)) {
            Write-Step '当前工程的 uni CLI 缺失或不可用，正在按工程锁文件安装依赖。'
            Install-JavaScriptDependencies -Runner $runner -IncludeDevelopment
            if (-not (Test-ProjectUniCli $runner)) {
                throw '依赖已安装，但当前工程的 uni CLI 不可用。请检查 @dcloudio/vite-plugin-uni、锁文件及包管理器输出。'
            }
        }
    } elseif (-not [IO.Directory]::Exists((Join-Path $script:JsRoot 'node_modules')) -and
        -not [IO.File]::Exists((Join-Path $script:JsRoot '.pnp.cjs'))) {
        Install-JavaScriptDependencies -Runner $runner
    }
    Invoke-Tool $runner.File ($runner.Prefix + $arguments)
}
# 识别项目与 Android Studio 常用 SDK/JDK 位置，且只调整当前进程环境。
function Initialize-AndroidTools {
    $native = if ($Kind -eq 'rn') { Join-Path $script:Root 'android' } else { $script:Root }
    $properties = Join-Path $native 'local.properties'
    $projectSdk = if ([IO.File]::Exists($properties)) {
        $line = Get-Content -LiteralPath $properties -Encoding UTF8 | Where-Object { $_ -match '^\s*sdk\.dir\s*=' } | Select-Object -First 1
        if ($line) { ($line -split '=', 2)[1].Trim().Replace('\:', ':').Replace('\\', '\') }
    }
    $sdk = @($projectSdk, $env:ANDROID_HOME, $env:ANDROID_SDK_ROOT)
    if ($env:LOCALAPPDATA) { $sdk += (Join-Path $env:LOCALAPPDATA 'Android/Sdk') }
    $sdkPath = $sdk | Where-Object { $_ -and [IO.Path]::IsPathRooted($_) -and [IO.Directory]::Exists($_) } | Select-Object -First 1
    if (-not $sdkPath) { throw '缺少 Android SDK。请对照项目的 compileSdk 和 Android Studio SDK Manager 补齐。' }
    $env:ANDROID_HOME = $sdkPath
    if ($env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT = $sdkPath }
    $java = @()
    if ($env:JAVA_HOME) { $java += (Join-Path $env:JAVA_HOME 'bin/java.exe') }
    if ($env:ProgramFiles) { $java += (Join-Path $env:ProgramFiles 'Android/Android Studio/jbr/bin/java.exe') }
    $java += @('java.exe', 'java')
    $javaTool = Find-Tool $java
    if (-not $javaTool) { throw '缺少 JDK。请按项目的 Gradle/AGP 要求选择 JDK。' }
    $version = Invoke-Tool $javaTool @('-XshowSettings:properties', '-version') -Capture
    $javaHome = @($version.Lines | ForEach-Object { if ($_ -match '^\s*java\.home\s*=\s*(.+)$') { $Matches[1].Trim() } })
    if ($javaHome.Count -eq 1) { $env:JAVA_HOME = $javaHome[0] }
    $adb = Find-Tool @((Join-Path $sdkPath 'platform-tools/adb.exe'), 'adb.exe', 'adb')
    return [pscustomobject]@{ Adb = $adb; Sdk = $sdkPath }
}
# 补齐从工程声明中能准确推导的 Android SDK 组件，沿用当前 SDK 与许可证。
function Install-DeclaredAndroidComponents {
    param($Tools, [string]$Directory)
    $packages = @()
    if (-not $Tools.Adb) { $packages += 'platform-tools' }
    if ([IO.Directory]::Exists($Directory)) {
        $manifest = Join-Path $Directory 'gradle/android-sdk-packages.txt'
        if ([IO.File]::Exists($manifest)) {
            foreach ($line in (Get-Content -LiteralPath $manifest -Encoding UTF8)) {
                $name = ($line -split '#', 2)[0].Trim()
                if (-not $name) { continue }
                if ($name -notmatch '^(platform-tools|emulator|platforms;android-[0-9]+(?:\.[0-9]+)?|(?:build-tools|ndk|cmake);[0-9]+(?:\.[0-9]+){1,3})$') {
                    throw "无效的 Android SDK 包声明：$name"
                }
                if (-not [IO.Directory]::Exists((Join-Path $Tools.Sdk $name.Replace(';', '/')))) {
                    $packages += $name
                }
            }
        }
        $modulePaths = @($Directory) + @(Get-ProjectModules $Directory 'src/main/AndroidManifest.xml' | Select-Object -ExpandProperty FullName)
        $sources = @(
            foreach ($module in $modulePaths) {
                foreach ($name in 'build.gradle', 'build.gradle.kts', 'gradle.properties') {
                    $file = Join-Path $module $name
                    if ([IO.File]::Exists($file)) { Get-Content -LiteralPath $file -Raw -Encoding UTF8 }
                }
            }
        )
        $declarations = @{
            platforms = '(?m)^\s*(?:androidCompileSdk|compileSdkVersion|compileSdk)\s*=?\s*[(]?\s*[''"]?([0-9]+)(?:[''"]|[)\s;]|$)'
            'build-tools' = '(?m)^\s*(?:androidBuildToolsVersion|buildToolsVersion)\s*=?\s*[(]?\s*[''"]([0-9]+(?:\.[0-9]+){2})[''"]'
            ndk = '(?m)^\s*(?:androidNdkVersion|ndkVersion)\s*=?\s*[(]?\s*[''"]([0-9]+(?:\.[0-9]+){2})[''"]'
        }
        foreach ($component in $declarations.Keys) {
            foreach ($result in [regex]::Matches(($sources -join [Environment]::NewLine), $declarations[$component])) {
                $value = $result.Groups[1].Value
                if ($component -eq 'platforms') {
                    if (($sources -join [Environment]::NewLine) -match '(?m)^\s*androidCompileSdkMinor\s*=\s*([1-9][0-9]*)\b') { $value += '.' + $Matches[1] }
                    $value = 'android-' + $value
                }
                if (-not [IO.Directory]::Exists((Join-Path $Tools.Sdk "$component/$value"))) {
                    $packages += "$component;$value"
                }
            }
        }
    }
    $packages = @($packages | Select-Object -Unique)
    if (-not $packages.Count) { return }
    $sdkManager = @((Join-Path $Tools.Sdk 'cmdline-tools/latest/bin/sdkmanager.bat'))
    $clt = Join-Path $Tools.Sdk 'cmdline-tools'
    if ([IO.Directory]::Exists($clt)) {
        $sdkManager += @(Get-ChildItem -LiteralPath $clt -Directory | Sort-Object Name -Descending | ForEach-Object {
            Join-Path $_.FullName 'bin/sdkmanager.bat'
        })
    }
    $sdkManager += 'sdkmanager.bat'
    $tool = Find-Tool $sdkManager
    if (-not $tool) { throw "缺少 Android Command-line Tools，无法安装：$($packages -join ', ')。请从 Android Studio SDK Manager 启用该组件。" }
    Write-Step "通过 Android sdkmanager 下载到 $($Tools.Sdk)：$($packages -join ', ')"
    Invoke-Tool $tool (@("--sdk_root=$($Tools.Sdk)", '--install') + $packages)
    foreach ($item in $packages) {
        if (-not [IO.Directory]::Exists((Join-Path $Tools.Sdk $item.Replace(';', '/')))) {
            throw "Android SDK 组件安装后仍未找到：$item"
        }
    }
    if ($packages -contains 'platform-tools') {
        $Tools.Adb = Find-Tool @((Join-Path $Tools.Sdk 'platform-tools/adb.exe'), 'adb.exe', 'adb')
        Invoke-Tool $Tools.Adb @('version') -Capture | Out-Null
    }
}
# 从源码或已安装的独立功能包定位创建器，沿用其会话回执。
function Find-FrontendSimulatorCreator {
    param([ValidateSet('Android', 'Harmony')][string]$Platform)
    $name = "Jobs${Platform}SimulatorCreator"
    $id = $Platform.ToLowerInvariant() + '-simulator-create'
    $relative = "Scripts/Create${Platform}Simulator.ps1"
    $frontend = Split-Path -Parent $script:SupportRoot
    $source = Split-Path -Parent $frontend
    $roots = @((Join-Path $script:SupportRoot "SimulatorCreators/$Platform"))
    if ($source) {
        $roots += (Join-Path $source "【WindowsOS】新建 $Platform 模拟器"), (Join-Path $source $name)
    }
    $bases = @()
    if ($env:LOCALAPPDATA -and [IO.Path]::IsPathRooted($env:LOCALAPPDATA)) {
        $bases += (Join-Path $env:LOCALAPPDATA 'Jobs/WindowsExtension')
    }
    $deployment = Read-JsonFile (Join-Path $frontend 'deployment.json')
    $deploymentBase = Get-Field $deployment 'BasePath'
    if ($deploymentBase -and [IO.Path]::IsPathRooted($deploymentBase)) { $bases += $deploymentBase }
    foreach ($base in ($bases | Select-Object -Unique)) {
        $root = Join-Path $base "extensions/$id"
        $settingsFile = Join-Path $root 'settings.json'
        if (-not [IO.File]::Exists($settingsFile)) { continue }
        Assert-RegularPath $settingsFile
        $settings = Read-JsonFile $settingsFile
        $release = Get-Field $settings 'ReleasePath'
        if ((Get-Field $settings 'Id') -cne $id -or -not $release -or -not [IO.Path]::IsPathRooted($release)) { continue }
        $releaseDirectory = [IO.Path]::GetFullPath((Join-Path $root 'releases')) + [IO.Path]::DirectorySeparatorChar
        $normalized = [IO.Path]::GetFullPath($release)
        if ($normalized.StartsWith($releaseDirectory, [StringComparison]::OrdinalIgnoreCase)) { $roots += $normalized }
    }
    foreach ($root in ($roots | Select-Object -Unique)) {
        $file = Join-Path $root $relative
        if ([IO.Directory]::Exists($file)) { $file = Join-Path $file ([IO.Path]::GetFileName($file)) }
        if (-not [IO.File]::Exists($file)) { continue }
        Assert-RegularPath $file
        return $file
    }
}
# 创建新实例之后只接收该创建器确认的目标，保留子进程交互。
function New-FrontendSimulator {
    param([ValidateSet('Android','Harmony')][string]$Platform, [string]$Emulator)
    $creator = Find-FrontendSimulatorCreator $Platform
    $platformName = if ($Platform -ceq 'Android') { 'Android' } else { '鸿蒙' }
    if (-not $creator) { throw "找不到「新建 $platformName 模拟器」入口。请在右键管理器安装同名功能后重试。" }
    $runtime = Find-Tool @((Join-Path $PSHOME 'powershell.exe'), 'powershell.exe')
    if (-not $runtime) { throw '找不到运行模拟器创建器所需的 Windows PowerShell。' }
    $folder = Join-Path ([IO.Path]::GetTempPath()) ('JobsFrontendDevice-' + [guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($folder)
    $receipt = Join-Path $folder 'device.tsv'
    $previousReceipt = $env:JOBS_FLUTTER_CREATED_DEVICE_FILE
    try {
        $env:JOBS_FLUTTER_CREATED_DEVICE_FILE = $receipt
        $arguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $creator + '"'))
        if ($Platform -ceq 'Android') {
            # 通用创建器已有中文选择器，避免依赖 Flutter 运行菜单。
            $arguments += '-Create'
        } else {
            $arguments += '-RunAfterCreate'
            if ($Emulator) { $arguments += '-EmulatorBin', ('"' + $Emulator + '"') }
        }
        $start = New-Object Diagnostics.ProcessStartInfo
        $start.FileName = $runtime
        $start.Arguments = $arguments -join ' '
        $start.UseShellExecute = $false
        $process = [Diagnostics.Process]::Start($start)
        try {
            Wait-Process -InputObject $process
            if ($process.ExitCode -in @(3, 130, 143, -1073741510)) { throw [OperationCanceledException]::new('已取消新建模拟器。') }
            if ($process.ExitCode -ne 0) { throw "模拟器创建失败（退出码 $($process.ExitCode)）。" }
        } finally {
            try {
                if (-not $process.HasExited) {
                    $process.Kill()
                    [void]$process.WaitForExit(1000)
                }
            } finally { $process.Dispose() }
        }
        if (-not [IO.File]::Exists($receipt)) { throw '模拟器创建流程未确认可运行的设备。' }
        Assert-RegularPath $receipt
        $identity = [IO.File]::ReadAllText($receipt)
        if ($Platform -ceq 'Android' -and $identity -cmatch '\AAndroid\t(emulator-[0-9]+)\r?\n?\z') {
            return [pscustomobject]@{ Id = $Matches[1] }
        }
        if ($Platform -ceq 'Harmony' -and $identity -cmatch '\AHarmony\t(127\.0\.0\.1:([0-9]{1,5}))\r?\n?\z' -and [int]$Matches[2] -ge 1 -and [int]$Matches[2] -le 65535) {
            return [pscustomobject]@{ Id = $Matches[1] }
        }
        throw '创建器返回了无法核对的目标设备。'
    } finally {
        $env:JOBS_FLUTTER_CREATED_DEVICE_FILE = $previousReceipt
        [IO.File]::Delete($receipt)
        [IO.Directory]::Delete($folder)
    }
}
# 检查已获得 ADB 调试授权的目标。
function Get-OnlineAndroidDevices {
    param($Tools)
    $query = Invoke-Tool $Tools.Adb @('devices', '-l') -Capture -Quiet
    foreach ($line in $query.Lines) {
        if ($line -cmatch '^([A-Za-z0-9_.:\[\]-]+)\s+device(?:\s|$)') {
            $serial = $Matches[1]
            $model = if ($line -match '\bmodel:([A-Za-z0-9_.-]+)') { $Matches[1] } else { '' }
            $label = if ($model) { "$model（$serial）" } else { $serial }
            [pscustomobject]@{ Id = $serial; Label = $label; Virtual = ($serial -cmatch '^emulator-[0-9]+$') }
        }
    }
}
# 用模拟器控制台确认 AVD 名称，区分不同实例或回执过期。
function Get-RunningAndroidAvd {
    param($Tools, [string]$Name, [string]$ExpectedSerial)
    $matches = @(
        foreach ($device in @(Get-OnlineAndroidDevices $Tools)) {
            if (-not $device.Virtual -or ($ExpectedSerial -and $device.Id -cne $ExpectedSerial)) { continue }
            $query = Invoke-Tool $Tools.Adb @('-s', $device.Id, 'emu', 'avd', 'name') -Capture -Quiet -AllowFailure
            if ($query.Code -eq 0 -and $query.Lines -ccontains $Name) { $device.Id }
        }
    )
    if ($matches.Count -gt 1) { throw "同一 Android 模拟器名称对应多个在线设备：$Name" }
    if ($matches.Count -eq 1) { return $matches[0] }
}
# 设备类型先由用户选择，已有模拟器与新建模拟器都复检确切的 ADB 串号。
function Select-AndroidDevice {
    param($Tools)
    $type = Select-Candidate '选择 Android 运行目标' @('真机', '模拟器') ''
    $refresh = '刷新设备'
    if ($type -ceq '真机') {
        while ($true) {
            $devices = @(Get-OnlineAndroidDevices $Tools | Where-Object { -not $_.Virtual })
            if (-not $devices.Count) { Write-Step '未找到已授权的 Android 真机，请连接设备并开启调试后刷新。' }
            $choice = Select-Candidate '选择 Android 真机' (@($devices | ForEach-Object Label) + $refresh) '' -AlwaysAsk
            if ($choice -ceq $refresh) { continue }
            $serial = ($devices | Where-Object { $_.Label -ceq $choice }).Id
            if ($serial -cin @(Get-OnlineAndroidDevices $Tools | Where-Object { -not $_.Virtual } | Select-Object -ExpandProperty Id)) { return $serial }
            Write-Step "所选 Android 真机已断开：$serial"
        }
    }
    $create = '新建模拟器…'
    do {
        $emulator = Find-Tool @((Join-Path $Tools.Sdk 'emulator/emulator.exe'), 'emulator.exe', 'emulator')
        $names = @()
        if ($emulator) {
            $avds = Invoke-Tool $emulator @('-list-avds') -Capture -Quiet
            $names = @($avds.Lines | Where-Object { $_ -cmatch '^[A-Za-z0-9_.-]+$' } | Sort-Object -Unique)
        }
        $avd = Select-Candidate '选择 Android 模拟器' ($names + @($refresh, $create)) '' -AlwaysAsk
    } while ($avd -ceq $refresh)
    $serial = $null
    if ($avd -ceq $create) {
        $created = New-FrontendSimulator Android
        $serial = $created.Id
        $query = Invoke-Tool $Tools.Adb @('-s', $serial, 'emu', 'avd', 'name') -Capture -Quiet
        $createdNames = @($query.Lines | Where-Object { $_ -cne 'OK' -and $_ -cmatch '^[A-Za-z0-9_.-]+$' })
        if ($createdNames.Count -ne 1) { throw '新建 Android 模拟器没有返回可核对的 AVD 名称。' }
        $avd = $createdNames[0]
    } else {
        $serial = Get-RunningAndroidAvd $Tools $avd
        if (-not $serial) {
            Write-Step "正在启动 Android 模拟器 $avd。"
            Start-Process -FilePath $emulator -ArgumentList @('-avd', $avd)
        }
    }
    Write-Step "正在等待 Android 模拟器就绪：$avd"
    for ($i = 0; $i -lt 45; $i++) {
        $online = Get-RunningAndroidAvd $Tools $avd $serial
        if ($online) {
            $boot = Invoke-Tool $Tools.Adb @('-s', $online, 'shell', 'getprop', 'sys.boot_completed') -Capture -Quiet -AllowFailure
            if ($boot.Code -eq 0 -and $boot.Lines -contains '1') { return $online }
        }
        Start-Sleep -Seconds 3
    }
    throw "所选 Android 模拟器启动超时：$avd"
}
# 前台执行 Gradle；辅助运行空间仅在等待期间向同一终端报告耗时。
function Invoke-AndroidUpgradeGradle {
    param([string]$Wrapper, [string[]]$Arguments, [string]$Directory, [string]$Phase, [switch]$DependencyReport)
    Write-Step "正在${Phase}。Gradle 配置工程或访问依赖仓库时可能暂时没有输出。"
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $completed = [Threading.ManualResetEventSlim]::new($false)
    $heartbeat = [PowerShell]::Create()
    $pending = $null
    try {
        [void]$heartbeat.AddScript({
            param($Completed, $Timer, $Phase)
            while (-not $Completed.Wait(10000)) {
                $seconds = [Math]::Floor($Timer.Elapsed.TotalSeconds)
                [Console]::WriteLine("仍在${Phase}，已用 $seconds 秒。按 Ctrl+C 取消。")
            }
        }).AddArgument($completed).AddArgument($timer).AddArgument($Phase)
        $pending = $heartbeat.BeginInvoke()
        $result = Invoke-Tool $Wrapper $Arguments $Directory -Capture -ConsoleOnly -AllowFailure
    } finally {
        $completed.Set()
        try {
            if ($null -ne $pending) { [void]$heartbeat.EndInvoke($pending) }
        } finally {
            $heartbeat.Dispose()
            $completed.Dispose()
        }
    }
    $elapsed = [Math]::Floor($timer.Elapsed.TotalSeconds)
    if ($result.Code -ne 0 -or ($DependencyReport -and $result.Lines -match '\bFAILED\b')) {
        if ($result.Lines -match 'Remote host terminated the handshake|requested TLS protocol versions|SSLHandshakeException|PKIX path building failed') {
            Write-Step 'Gradle 报告 TLS 握手或证书校验失败。请检查当前网络、代理和 JDK 证书链。'
        }
        if ($result.Lines -match 'Read timed out|Connect(?:ion)? timed out|SocketTimeoutException') {
            Write-Step 'Gradle 访问依赖仓库超时。请检查到失败仓库的网络连通性。'
        }
        if ($result.Code -ne 0) {
            $script:Status = $result.Code
            throw "${Phase}失败（用时 $elapsed 秒，Gradle 退出码 $($result.Code)）。"
        }
        throw "${Phase}失败（用时 $elapsed 秒）。Gradle 依赖报告包含无法解析的项目。"
    }
    Write-Step "${Phase}完成（用时 $elapsed 秒）。" -Success
    return $result
}
# 只从目标 Wrapper 列出的真实任务生成可选 Gradle 工作流。
function Get-GradleTasks {
    param([string]$Wrapper, [string]$Directory, [string]$Pattern, [switch]$Upgrade)
    $arguments = @('tasks', '--all', '--console=plain')
    $tasks = if ($Upgrade) {
        Invoke-AndroidUpgradeGradle $Wrapper $arguments $Directory '读取工程 Gradle 任务'
    } else {
        Invoke-Tool $Wrapper $arguments $Directory -Capture
    }
    @($tasks.Lines | ForEach-Object {
        if ($_ -cmatch ('^\s*((?:[A-Za-z0-9_.-]+:)*(?:' + $Pattern + '))(?=\s|$)')) { $Matches[1] }
    } | Select-Object -Unique)
}
# 从本次 Gradle 变体的输出元数据获取安装文件及应用标识。
function Install-AndroidVariant {
    param([string]$Directory, [string]$Task, $Tools, [string]$Serial)
    $pieces = $Task.Split(':')
    $variant = $pieces[-1].Substring('assemble'.Length)
    $module = $Directory
    for ($i = 0; $i -lt $pieces.Count - 1; $i++) { $module = Join-Path $module $pieces[$i] }
    $outputs = Join-Path $module 'build/outputs/apk'
    if (-not [IO.Directory]::Exists($outputs)) { throw "未找到变体 $variant 的 APK 输出目录。" }
    $metadata = @(Get-ChildItem -LiteralPath $outputs -Filter 'output-metadata.json' -File -Recurse | ForEach-Object {
        $data = Read-JsonFile $_.FullName
        if ((Get-Field $data 'variantName') -ieq $variant) { [pscustomobject]@{ File = $_; Data = $data } }
    })
    if ($metadata.Count -ne 1) { throw "未能唯一定位变体 $variant 的 APK 元数据。" }
    $data = $metadata[0].Data
    $elements = @((Get-Field $data 'elements') | Where-Object { -not (Get-Field $_ 'filters') })
    if ($elements.Count -ne 1) { throw '当前变体没有唯一通用 APK，请在 Android Studio 选择适用的 APK。' }
    $outputFile = Get-Field $elements[0] 'outputFile'
    $appId = Get-Field $data 'applicationId'
    if ($outputFile -notmatch '^[^\\/:\x00-\x1f]+\.apk$' -or $appId -notmatch '^[A-Za-z][A-Za-z0-9_]*(?:\.[A-Za-z0-9_]+)+$') {
        throw 'APK 元数据包含异常文件名或应用标识。'
    }
    $apk = Join-Path $metadata[0].File.DirectoryName $outputFile
    Assert-RegularPath $apk
    if (-not [IO.File]::Exists($apk)) { throw "APK 不存在：$apk" }
    Invoke-Tool $Tools.Adb @('-s', $Serial, 'install', '-r', $apk)
    $intent = @('-a', 'android.intent.action.MAIN', '-c', 'android.intent.category.LAUNCHER')
    $resolved = Invoke-Tool $Tools.Adb (@('-s', $Serial, 'shell', 'cmd', 'package', 'resolve-activity', '--brief', '--user', 'current') +
        $intent + @('-p', $appId)) -Capture
    $componentPattern = '^' + [regex]::Escape($appId) + '/(?:\.[A-Za-z_$]|[A-Za-z_$])[A-Za-z0-9_.$]*$'
    $component = $resolved.Lines | Where-Object { $_ -cmatch $componentPattern } | Select-Object -First 1
    if (-not $component) { throw "APK 已安装，设备上找不到 $appId 的桌面启动入口。" }
    $launched = Invoke-Tool $Tools.Adb (@('-s', $Serial, 'shell', 'am', 'start', '-W', '--user', 'current') +
        $intent + @('-n', "'$component'")) -Capture
    if (-not ($launched.Lines -match '^\s*Status:\s+ok\s*$')) {
        throw "APK 已安装，Activity Manager 启动失败或未确认启动（$component）。"
    }
}
# Gradle 构建、安装、依赖报告和项目检查共用现有 Wrapper。
function Invoke-GradleAction {
    param([string]$Directory, [string]$Operation, $Tools)
    $patterns = @{
        run = 'assemble[A-Z][A-Za-z0-9]*Debug|assembleDebug'
        build = 'bundle[A-Z][A-Za-z0-9]*Release|bundleRelease|assemble[A-Z][A-Za-z0-9]*(?:Debug|Release)|assembleDebug|assembleRelease'
        pull = 'dependencies'
        automation = 'lint[A-Z][A-Za-z0-9]*|lint|test[A-Z][A-Za-z0-9]*|test|check|verify[A-Z][A-Za-z0-9]*'
    }
    $wrapper = Find-Tool @((Join-Path $Directory 'gradlew.bat'))
    if (-not $wrapper) { throw "没有找到工程自带的 gradlew.bat：$Directory" }
    $choices = @(Get-GradleTasks $wrapper $Directory $patterns[$Operation] | Sort-Object -Property @{ Expression = { $_ -notmatch '(^|:)app:' } }, { $_ -notmatch 'assembleDebug$' }, { $_ })
    $task = Select-Candidate 'Gradle 任务' $choices $Target
    $serial = if ($Operation -eq 'run') { Select-AndroidDevice $Tools }
    if ($Operation -eq 'pull') {
        $result = Invoke-Tool $wrapper @($task, '--console=plain') $Directory -Capture
        if ($result.Lines -match '\bFAILED\b') { throw 'Gradle 依赖报告包含无法解析的项目。' }
        Write-Step 'Gradle 依赖图已解析。构建时还会下载当前变体需要的制品。'
    } else {
        Invoke-Tool $wrapper @($task, '--console=plain') $Directory
    }
    if ($Operation -eq 'run') { Install-AndroidVariant $Directory $task $Tools $serial }
    if ($Operation -eq 'build') { Write-Step "构建完成。查看工程模块的 build/outputs，正式签名沿用工程配置。" -Success }
}
# 使用工程本地 Expo CLI，并按原生目录的存在状态准备 Android 项目。
function Invoke-ReactNative {
    if ($Plan) {
        $detail = switch ($Action) {
            run { if ($script:IsExpo) { '选择 Android 真机或模拟器后执行 Expo run:android --device' } else { '选择 Android 真机或模拟器后运行工程 Android 入口' } }
            build { '工程 Android Gradle APK/AAB；Expo 缺少原生目录时生成 Android 工程' }
            automation { '工程 lint/typecheck/test/codegen' }
        }
        Write-Step "计划：$detail"
        return
    }
    if ($Action -eq 'automation') { Invoke-JavaScriptProject; return }
    $tools = Initialize-AndroidTools
    Install-DeclaredAndroidComponents $tools (Join-Path $script:Root 'android')
    $runner = Get-PackageTool
    if ($script:IsExpo) {
        $expo = Resolve-ProjectExpo $runner
        if (-not $expo) {
            Write-Step '当前工程的 Expo CLI 缺失或不可用，正在按工程锁文件安装依赖。'
            Install-JavaScriptDependencies
            $expo = Resolve-ProjectExpo $runner
            if (-not $expo) { throw '依赖已安装，但当前工程的 Expo CLI 不可用。请检查 expo 声明、锁文件及包管理器输出。' }
        }
    } elseif (-not [IO.Directory]::Exists((Join-Path $script:JsRoot 'node_modules')) -and
        -not [IO.File]::Exists((Join-Path $script:JsRoot '.pnp.cjs'))) { Install-JavaScriptDependencies }
    $android = Join-Path $script:Root 'android'
    $androidScript = Get-Field (Get-Field $script:Package 'scripts') 'android'
    if ($Action -eq 'run') {
        $serial = Select-AndroidDevice $tools
        $previousSerial = $env:ANDROID_SERIAL
        $env:ANDROID_SERIAL = $serial
        try {
            Write-Step "正在运行到所选 Android 设备：$serial"
            if ($script:IsExpo) {
                $arguments = @('--device', $serial)
                if ($script:Manager -eq 'npm' -and $androidScript -match '^\s*expo\s+run:android(?:\s|$)' -and
                    $androidScript -notmatch '(?:^|\s)(?:--device(?:=|\s|$)|-d(?:=|\s|$))' -and
                    [IO.File]::Exists((Join-Path $script:JsRoot 'node_modules/.bin/expo.cmd'))) {
                    Invoke-Tool $runner.File ($runner.Prefix + @('run', 'android', '--') + $arguments)
                } else {
                    Invoke-Tool $expo.File ($expo.Prefix + @('run:android') + $arguments)
                }
                return
            }
            $reactNative = Join-Path $script:JsRoot 'node_modules/.bin/react-native.cmd'
            if ($androidScript -and $androidScript -notmatch '^\s*react-native\s+run-android(?:\s|$)') {
                Invoke-Tool $runner.File ($runner.Prefix + @('run', 'android'))
                return
            }
            if (-not [IO.File]::Exists($reactNative)) { throw '找不到工程本地 React Native Android 命令。' }
            $probe = Invoke-Tool $reactNative @('run-android', '--help') -Capture -Quiet
            $flag = if ($probe.Lines -match '(?:^|[\s,])--device(?:\s|[=<])') { '--device' }
                elseif ($probe.Lines -match '(?:^|[\s,])--deviceId(?:\s|[=<])') { '--deviceId' }
            if (-not $flag) { throw '工程 React Native Android 命令未公布设备参数，无法指定已选设备。' }
            if ($androidScript -and $script:Manager -eq 'npm' -and
                $androidScript -notmatch '(?:^|\s)(?:--device(?:Id)?|--list-devices|--interactive)(?:=|\s|$)') {
                Invoke-Tool $runner.File ($runner.Prefix + @('run', 'android', '--', $flag, $serial))
            } else {
                Invoke-Tool $reactNative @('run-android', $flag, $serial)
            }
        } finally { $env:ANDROID_SERIAL = $previousSerial }
        return
    }
    if ($script:IsExpo -and -not [IO.File]::Exists((Join-Path $android 'gradlew.bat'))) {
        Invoke-Tool $expo.File ($expo.Prefix + @('prebuild', '--platform', 'android', '--no-install'))
        Install-DeclaredAndroidComponents $tools $android
    }
    Invoke-GradleAction $android 'build' $tools
}

# 使用已安装的 IDE，把当前项目根目录作为单个参数传递。
function Open-DevEcoProject {
    if ($Plan) {
        Write-Step '计划：用已安装的 DevEco Studio 打开当前鸿蒙工程根目录。'
        return
    }
    $roots = @($env:DEVECO_STUDIO_HOME)
    foreach ($base in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if ($base) { $roots += (Join-Path $base 'Huawei/DevEco Studio'), (Join-Path $base 'Huawei/DevEcoStudio') }
    }
    if ($env:LOCALAPPDATA) { $roots += Join-Path $env:LOCALAPPDATA 'Programs/Huawei/DevEco Studio' }
    $names = @('devecostudio64.exe', 'devecostudio.exe')
    $candidates = @(
        foreach ($installRoot in $roots) {
            if (-not $installRoot -or -not [IO.Path]::IsPathRooted($installRoot)) { continue }
            foreach ($name in $names) { Join-Path $installRoot ('bin/' + $name) }
        }
    )
    $executable = Find-Tool ($candidates + $names)
    if (-not $executable) { throw '未找到 DevEco Studio。请安装 IDE，或用 DEVECO_STUDIO_HOME 指向安装目录。' }
    # Windows 路径不含双引号，末尾反斜杠按 Windows 命令行规则加倍。
    $argument = '"' + ($script:Root -replace '\\+$', '$0$0') + '"'
    Start-Process -FilePath $executable -WorkingDirectory ([IO.Path]::GetDirectoryName($executable)) -ArgumentList $argument
}

# 复用现有 DevEco 工具链，只调整当前进程环境。
function Get-HarmonyTools {
    param([string]$NativeRoot = $script:Root, [switch]$SetupOnly)
    $roots = @($env:JOBS_HARMONY_CLT_HOME, $env:DEVECO_STUDIO_HOME, $env:TOOL_HOME)
    foreach ($base in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if ($base) { $roots += (Join-Path $base 'Huawei/DevEco Studio'), (Join-Path $base 'Huawei/DevEcoStudio') }
    }
    if ($env:LOCALAPPDATA) {
        $cache = Join-Path $env:LOCALAPPDATA 'Jobs/HarmonySimulator/tools'
        if ([IO.Directory]::Exists($cache)) {
            $roots += @(Get-ChildItem -LiteralPath $cache -Directory -Filter 'clt-*' | Sort-Object LastWriteTime -Descending | Select-Object -ExpandProperty FullName)
        }
    }
    $emulators = @()
    if (-not $SetupOnly -and $env:HARMONY_EMULATOR_BIN) {
        if (-not [IO.Path]::IsPathRooted($env:HARMONY_EMULATOR_BIN) -or -not [IO.File]::Exists($env:HARMONY_EMULATOR_BIN)) {
            throw 'HARMONY_EMULATOR_BIN 指定的鸿蒙模拟器工具不存在或路径不是绝对路径。'
        }
        $emulators += $env:HARMONY_EMULATOR_BIN
    }
    $ohpm = @('ohpm.cmd', 'ohpm.bat', 'ohpm')
    $hvigor = @((Join-Path $NativeRoot 'hvigorw.bat'), 'hvigorw.bat', 'hvigorw.cmd', 'hvigorw')
    $hdc = @('hdc.exe', 'hdc')
    $sdk = @($env:DEVECO_SDK_HOME)
    foreach ($homePath in @($roots | Where-Object { $_ -and [IO.Directory]::Exists($_) } | Select-Object -Unique)) {
        $emulators += (Join-Path $homePath 'tools/emulator/Emulator.exe'), (Join-Path $homePath 'emulator/Emulator.exe')
        $ohpm += (Join-Path $homePath 'ohpm/bin/ohpm.bat'), (Join-Path $homePath 'ohpm/bin/ohpm.cmd'), (Join-Path $homePath 'tools/ohpm/bin/ohpm.bat')
        $hvigor += (Join-Path $homePath 'hvigor/bin/hvigorw.bat'), (Join-Path $homePath 'hvigor/bin/hvigorw.cmd'), (Join-Path $homePath 'tools/hvigor/bin/hvigorw.bat')
        $sdk += (Join-Path $homePath 'sdk')
        $node = Find-Tool @((Join-Path $homePath 'tool/node/bin/node.exe'), (Join-Path $homePath 'tool/node/node.exe'), (Join-Path $homePath 'tools/node/node.exe'), (Join-Path $homePath 'node/bin/node.exe'))
        if ($node) {
            $nodeDirectory = [IO.Path]::GetDirectoryName($node)
            $env:Path = $nodeDirectory + [IO.Path]::PathSeparator + $env:Path
            if (-not $env:DEVECO_NODE_HOME) { $env:DEVECO_NODE_HOME = $nodeDirectory }
        }
    }
    foreach ($sdkPath in @($sdk | Where-Object { $_ -and [IO.Directory]::Exists($_) })) {
        if (-not $env:DEVECO_SDK_HOME) { $env:DEVECO_SDK_HOME = $sdkPath }
        $hdc += (Join-Path $sdkPath 'default/openharmony/toolchains/hdc.exe'), (Join-Path $sdkPath 'default/harmonyos/toolchains/hdc.exe')
    }
    return [pscustomobject]@{ Ohpm = (Find-Tool $ohpm); Hvigor = (Find-Tool $hvigor); Hdc = (Find-Tool $hdc); Emulator = (Find-Tool $emulators) }
}
# 按工具实际版本检查运行能力。
function Assert-HarmonyTool {
    param([string]$File, [string]$Name, [string]$Directory = $script:Root)
    if (-not $File) {
        throw "缺少 $Name。使用已核验的 DevEco 工具链缓存，或从 https://libsdl.org/harmonyos-devtools/ 准备匹配 Windows 的工具后通过 JOBS_HARMONY_CLT_HOME 指向解压目录。"
    }
    Invoke-Tool $File @('-v') $Directory -Capture | Out-Null
}
# 当前包随附的官方工具适配器提供 Windows argv 和有界进程读取。
function Invoke-HarmonyProbe {
    param([string]$File, [string[]]$Arguments, [int]$TimeoutSeconds = 10, [switch]$AllowFailure)
    $module = Import-Module (Join-Path $script:SupportRoot 'SimulatorCreators/Harmony/Scripts/Common.psm1') -PassThru -DisableNameChecking -Scope Local
    $result = & $module {
        param($Executable, $NativeArguments, $Timeout)
        Invoke-JobsProcess -FilePath $Executable -Arguments $NativeArguments -TimeoutSeconds $Timeout
    } $File $Arguments $TimeoutSeconds
    if ($result.ExitCode -ne 0) {
        if ($AllowFailure) { return }
        if ($result.StdErr) { Write-Step $result.StdErr.Trim() }
        $script:Status = $result.ExitCode
        throw "鸿蒙设备查询失败（退出码 $($result.ExitCode)）：$File"
    }
    return ($result.StdOut -split '\r?\n')
}
# Windows 启动适配器保留 DevEco 输出，调用方只等待设备就绪。
function Start-HarmonyEmulatorProcess {
    param([string]$Emulator, [string[]]$Arguments)
    $creator = Find-FrontendSimulatorCreator Harmony
    if (-not $creator) { throw '找不到随包鸿蒙模拟器启动工具，请更新完整的前端开发辅助工具。' }
    $module = Import-Module (Join-Path (Split-Path -Parent $creator) 'Action.psm1') -PassThru -DisableNameChecking -Scope Local
    return & $module {
        param($Executable, $NativeArguments, $LogPrefix)
        Start-JobsHarmonyEmulator $Executable $NativeArguments $LogPrefix
    } $Emulator $Arguments $script:LogFile
}
function Get-HarmonyAutoPort {
    param([string]$Emulator, [string]$InstancePath)
    $creator = Find-FrontendSimulatorCreator Harmony
    if (-not $creator) { return }
    $module = Import-Module (Join-Path (Split-Path -Parent $creator) 'Action.psm1') -PassThru -DisableNameChecking -Scope Local
    return & $module {
        param($Executable, $Path)
        Get-JobsHarmonyAutoPort $Executable $Path
    } $Emulator $InstancePath
}
# 读取官方工具返回的实例详情，包含运行中及已经停止的实例。
function Get-HarmonySimulatorInstances {
    param([string]$Emulator)
    $text = ((Invoke-HarmonyProbe $Emulator @('-list', '-details')) -join "`n").Trim()
    if ($text -ceq '[Empty]') { return }
    if (-not $text.StartsWith('[') -or -not $text.EndsWith(']')) { throw 'DevEco 模拟器清单格式无法识别。' }
    $items = ConvertFrom-Json -InputObject $text -ErrorAction Stop
    $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($item in $items) {
        $name = Get-Field $item 'name'
        $path = Get-Field $item 'instancePath'
        $uuid = Get-Field $item 'uuid'
        if ($name -isnot [string] -or [string]::IsNullOrWhiteSpace($name) -or $name -match '["\x00-\x1f]' -or -not $names.Add($name)) {
            throw 'DevEco 模拟器清单包含无效或重复名称。'
        }
        if ($path -isnot [string] -or -not [IO.Path]::IsPathRooted($path) -or $path -match '["\x00-\x1f]' -or [string]::IsNullOrWhiteSpace([string]$uuid)) {
            throw "无法确认鸿蒙模拟器身份：$name"
        }
        $state = Get-Field $item 'isRunning'
        if ([string]$state -notin @('true','false')) { throw "无法确认鸿蒙模拟器运行状态：$name" }
        $flat = [string](Get-Field $item 'hw.hdc.port')
        $nested = [string](Get-Field (Get-Field (Get-Field $item 'hw') 'hdc') 'port')
        if ($flat -and $nested -and $flat -cne $nested) { throw "鸿蒙模拟器返回了互相冲突的 HDC 端口：$name" }
        $port = if ($flat) { $flat } else { $nested }
        if ($port -ieq 'notset') { $port = '' }
        if ($port -and ($port -cnotmatch '^[0-9]{1,5}$' -or [int]$port -lt 1 -or [int]$port -gt 65535)) {
            throw "鸿蒙模拟器返回了无效的 HDC 端口：$name"
        }
        [pscustomobject]@{
            Name = $name
            Path = $path
            Uuid = [string]$uuid
            Running = ([string]$state -ieq 'true')
            Port = $port
            ImageRoot = Get-Field $item 'imageRoot'
        }
    }
}
# 仅识别合法 HDC 目标，过滤空清单、提示文本和其它连接状态。
function Get-OnlineHarmonyDevices {
    param($Tools)
    foreach ($line in @(Invoke-HarmonyProbe $Tools.Hdc @('list', 'targets'))) {
        $targetId = $line.Trim()
        if ($targetId -cmatch '^[A-Za-z0-9_.:\[\]-]+$' -and $targetId -cne '[Empty]') {
            [pscustomobject]@{ Id = $targetId; Virtual = ($targetId -match '^(?:127\.0\.0\.1|localhost|\[::1\]|::1):[0-9]+$') }
        }
    }
}
# 始终按所选实例路径、UUID 和 HDC 端口确认启动目标。
function Select-HarmonyDevice {
    param($Tools)
    $type = Select-Candidate '选择鸿蒙运行目标' @('真机','模拟器') ''
    $refresh = '刷新设备'
    if ($type -ceq '真机') {
        Assert-HarmonyTool $Tools.Hdc 'HDC'
        while ($true) {
            $devices = @(Get-OnlineHarmonyDevices $Tools | Where-Object { -not $_.Virtual } | Select-Object -ExpandProperty Id)
            if (-not $devices.Count) { Write-Step '未找到已连接的鸿蒙真机，请连接设备并授权调试后刷新。' }
            $choice = Select-Candidate '选择鸿蒙真机' ($devices + $refresh) '' -AlwaysAsk
            if ($choice -ceq $refresh) { continue }
            if ($choice -cin @(Get-OnlineHarmonyDevices $Tools | Where-Object { -not $_.Virtual } | Select-Object -ExpandProperty Id)) {
                return [pscustomobject]@{ Id = $choice; Virtual = $false }
            }
            Write-Step "所选鸿蒙真机已断开：$choice"
        }
    }
    $create = '新建模拟器…'
    do {
        $instances = @()
        if ($Tools.Emulator) {
            Write-Step '正在读取 DevEco 模拟器清单。'
            $instances = @(Get-HarmonySimulatorInstances $Tools.Emulator)
        }
        $optionNames = @{}
        foreach ($instance in $instances) {
            $label = $instance.Name
            while ($label -cin @($refresh, $create) -or $optionNames.ContainsKey($label)) { $label += '（已有）' }
            $optionNames[$label] = $instance.Name
        }
        $names = @($optionNames.Keys | Sort-Object)
        $choice = Select-Candidate '选择鸿蒙模拟器' ($names + @($refresh, $create)) '' -AlwaysAsk
        if ($choice -ceq $refresh) {
            if (-not $Tools.Emulator) { $Tools.Emulator = (Get-HarmonyTools).Emulator }
        }
    } while ($choice -ceq $refresh)
    if ($choice -ceq $create) {
        $created = New-FrontendSimulator Harmony $Tools.Emulator
        if (-not $Tools.Hdc) { $Tools.Hdc = (Get-HarmonyTools).Hdc }
        Assert-HarmonyTool $Tools.Hdc 'HDC'
        if ($created.Id -cnotin @(Get-OnlineHarmonyDevices $Tools | Where-Object Virtual | Select-Object -ExpandProperty Id)) {
            throw "新建鸿蒙模拟器的 HDC 目标已断开：$($created.Id)"
        }
        return [pscustomobject]@{ Id = $created.Id; Virtual = $true }
    }
    Assert-HarmonyTool $Tools.Hdc 'HDC'
    $choice = $optionNames[$choice]
    $selected = $instances | Where-Object { $_.Name -ceq $choice }
    $current = Get-HarmonySimulatorInstances $Tools.Emulator | Where-Object { $_.Name -ceq $choice }
    if (-not $current -or $current.Path -cne $selected.Path -or $current.Uuid -cne $selected.Uuid) {
        throw "所选鸿蒙模拟器身份已变化：$choice"
    }
    $startup = $null
    if (-not $current.Running) {
        $arguments = @('-start', $choice, '-instancePath', $selected.Path)
        if ($current.ImageRoot) {
            if (-not [IO.Path]::IsPathRooted($current.ImageRoot) -or $current.ImageRoot -match '["\x00-\x1f]') {
                throw "无法确认鸿蒙模拟器镜像目录：$choice"
            }
            $arguments += '-imageRoot', $current.ImageRoot
        }
        Write-Step "正在启动鸿蒙模拟器 $choice。"
        $startup = Start-HarmonyEmulatorProcess $Tools.Emulator $arguments
        Write-Step "DevEco 启动诊断：$($startup.StandardError)"
    }
    Write-Step "正在等待鸿蒙模拟器就绪：$choice"
    $deadline = [DateTime]::UtcNow.AddSeconds(180)
    $recoveryExit = 0
    try {
        do {
            if (-not $recoveryExit -and $startup -and $startup.Process.HasExited -and $startup.Process.ExitCode -ne 0) {
                $exitCode = $startup.Process.ExitCode
                if ($exitCode -ne 137) {
                    throw "DevEco 启动进程提前退出（退出码 $exitCode）。诊断：$($startup.StandardError)"
                }
                $recoveryExit = $exitCode
                Write-Step "DevEco 启动进程已退出（退出码 $recoveryExit），等待所选模拟器自行恢复：$choice"
            }
            $online = @(Get-HarmonySimulatorInstances $Tools.Emulator)
            $current = $online | Where-Object { $_.Name -ceq $choice }
            if (-not $current -or $current.Path -cne $selected.Path -or $current.Uuid -cne $selected.Uuid) {
                throw "所选鸿蒙模拟器身份已变化：$choice"
            }
            $port = $current.Port
            $autoPort = -not $port
            if ($current.Running -and $autoPort) { $port = Get-HarmonyAutoPort $Tools.Emulator $current.Path }
            if ($current.Running -and $port) {
                if (@($online | Where-Object { $_.Running -and $_.Name -cne $choice -and $_.Port -ceq $port }).Count) {
                    throw "多个鸿蒙模拟器共享 HDC 端口 $port，无法定位 $choice。"
                }
                $target = '127.0.0.1:' + $port
                if ($target -cin @(Get-OnlineHarmonyDevices $Tools | Where-Object Virtual | Select-Object -ExpandProperty Id)) {
                    if (-not $autoPort -and -not $recoveryExit) { return [pscustomobject]@{ Id = $target; Virtual = $true } }
                    $identity = ((Invoke-HarmonyProbe $Tools.Hdc @('-t', $target, 'shell', 'param', 'get', 'ohos.qemu.hvd.name') 6 -AllowFailure) -join "`n").Trim()
                    if ($identity -ceq $choice) { return [pscustomobject]@{ Id = $target; Virtual = $true; SimulatorName = $choice } }
                } else {
                    Invoke-HarmonyProbe $Tools.Hdc @('tconn', $target) 6 -AllowFailure | Out-Null
                }
            }
            Start-Sleep -Seconds 3
        } while ([DateTime]::UtcNow -lt $deadline)
        throw "所选鸿蒙模拟器启动超时：$choice"
    } catch [OperationCanceledException], [System.Management.Automation.PipelineStoppedException] {
        throw
    } catch {
        if ($recoveryExit) {
            $script:Status = $recoveryExit
            throw "DevEco 启动进程提前退出（退出码 $recoveryExit），所选模拟器未恢复。$($_.Exception.Message)。诊断：$($startup.StandardError)"
        }
        throw
    } finally {
        if ($startup) { $startup.Process.Dispose() }
    }
}
# 解析 Stage 声明中的固定字段，避免执行 JSON5 配置。
function Get-HarmonyIdentifier {
    param([string]$Path, [string]$Key)
    if (-not [IO.File]::Exists($Path)) { throw "找不到 Stage 应用声明：$Path" }
    $pattern = '(?m)^\s*["'']?' + $Key + '["'']?\s*:\s*["'']([A-Za-z_][A-Za-z0-9_.]*)["'']'
    if ((Get-Content -LiteralPath $Path -Raw -Encoding UTF8) -match $pattern) { return $Matches[1] }
    throw "无法读取应用声明字段 $Key：$Path"
}
# 真机需要项目签名，只有所选模拟器可以回退到该产品的未签名调试包。
function Start-HarmonyApp {
    param($Tools, [string]$Product, $Device)
    $connected = @(Get-OnlineHarmonyDevices $Tools | Where-Object { $_.Id -ceq $Device.Id -and $_.Virtual -eq $Device.Virtual })
    if ($connected.Count -ne 1) { throw "所选鸿蒙设备已断开或类型发生变化：$($Device.Id)" }
    $simulatorName = Get-Field $Device 'SimulatorName'
    if ($simulatorName -and ((Invoke-HarmonyProbe $Tools.Hdc @('-t', $Device.Id, 'shell', 'param', 'get', 'ohos.qemu.hvd.name') 6) -join "`n").Trim() -cne $simulatorName) {
        throw "所选鸿蒙模拟器身份已变化：$simulatorName"
    }
    $module = Join-Path $script:Root 'entry'
    $output = Join-Path $module "build/$Product/outputs"
    $artifacts = @(if ([IO.Directory]::Exists($output)) { Get-ChildItem -LiteralPath $output -File -Filter '*.hap' -Recurse })
    $candidates = @($artifacts | Where-Object { $_.Name -match '(?:^|[-_])signed\.hap$' })
    if (-not $candidates.Count) {
        if (-not $Device.Virtual) { throw '未定位到已签名 HAP。请先在 DevEco Studio 为真机配置调试签名。' }
        $candidates = @($artifacts | Where-Object { $_.Name -match '(?:^|[-_])unsigned\.hap$' })
        if (-not $candidates.Count) { throw "未定位到所选模拟器的调试 HAP：$output" }
    }
    $hap = Select-Candidate '鸿蒙调试 HAP' @($candidates.FullName) ''
    Assert-RegularPath $hap
    $bundle = Get-HarmonyIdentifier (Join-Path $script:Root 'AppScope/app.json5') 'bundleName'
    $ability = Get-HarmonyIdentifier (Join-Path $module 'src/main/module.json5') 'mainElement'
    $installation = Invoke-Tool $Tools.Hdc @('-t', $Device.Id, 'install', '-r', $hap) -Capture
    if (($installation.Lines -join "`n") -notmatch '(?i)\binstall bundle successfully\b') {
        throw "HDC 未确认 HAP 安装成功：$($Device.Id)"
    }
    $launch = Invoke-Tool $Tools.Hdc @('-t', $Device.Id, 'shell', 'aa', 'start', '-a', $ability, '-b', $bundle, '-m', 'entry') -Capture
    if (($launch.Lines -join "`n") -notmatch '(?i)\bstart ability successfully\b') {
        throw "HDC 未确认应用启动成功：$bundle/$ability"
    }
}
# 使用工程声明的产品执行 Hvigor，签名沿用项目配置。
function Invoke-HarmonyAction {
    param([string]$Operation)
    if ($Plan) {
        $detail = switch ($Operation) {
            run { '选择鸿蒙真机或模拟器后安装并启动调试 HAP，真机要求签名' }
            build { 'OHPM install + Hvigor assembleHap/assembleApp' }
            automation { 'Hvigor tasks' }
            upgrade { 'ohpm update --all' }
            default { 'ohpm install --all' }
        }
        Write-Step "计划：$detail"
        return
    }
    $tools = Get-HarmonyTools
    $device = if ($Operation -eq 'run') { Select-HarmonyDevice $tools }
    if ($Operation -eq 'run' -and (-not $tools.Ohpm -or -not $tools.Hvigor)) { $tools = Get-HarmonyTools }
    if ($Operation -in 'configure', 'pull', 'run', 'build', 'upgrade') {
        Assert-HarmonyTool $tools.Ohpm 'OHPM'
        $managerAction = if ($Operation -eq 'upgrade') { 'update' } else { 'install' }
        Invoke-Tool $tools.Ohpm @($managerAction, '--all', '--strict_ssl', 'true')
    }
    if ($Operation -in 'pull', 'upgrade') { return }
    Assert-HarmonyTool $tools.Hvigor 'Hvigor'
    if ($Operation -eq 'configure') { return }
    if ($Operation -eq 'automation') { Invoke-Tool $tools.Hvigor @('tasks', '--no-daemon'); return }
    $task = if ($Operation -eq 'run') { 'assembleHap' } else { Select-Candidate '鸿蒙打包格式' @('assembleHap', 'assembleApp') $Target }
    $profile = Get-Content -LiteralPath (Join-Path $script:Root 'build-profile.json5') -Raw -Encoding UTF8
    $productSection = [regex]::Match($profile, '(?s)["'']?products["'']?\s*:\s*\[(?<body>.*?)\]')
    $products = @([regex]::Matches($productSection.Groups['body'].Value, '["'']?name["'']?\s*:\s*["'']([A-Za-z0-9_.-]+)["'']') |
        ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
    if (-not $products.Count) { $products = @('default') }
    $product = Select-Candidate '鸿蒙产品' $products ''
    $mode = if ($Operation -eq 'build') { 'release' } else { 'debug' }
    $scope = if ($task -eq 'assembleApp') { 'project' } else { 'module' }
    Invoke-Tool $tools.Hvigor @($task, '--mode', $scope, '-p', "product=$product", '-p', "buildMode=$mode", '--no-daemon')
    if ($Operation -eq 'run') { Start-HarmonyApp $tools $product $device }
    else { Write-Step '查看工程或模块的 build/outputs，签名沿用项目配置。' }
}
# Gradle 源码与属性只写摘要，用于跨端确认工程版本。
function Test-AndroidSnapshotFingerprint {
    param([string]$Name)
    return $Name -cmatch '^(settings\.gradle(\.kts)?|gradle\.properties|gradle/wrapper/gradle-wrapper\.properties|([^/]+/)?build\.gradle(\.kts)?)$'
}
# 按跨端白名单核对可复制依赖文件与只读摘要项。
function Test-SnapshotName {
    param([string]$Name)
    foreach ($part in $Name.Split('/')) {
        if ($part -notmatch '^[\p{L}\p{N}_@.+-]+$' -or $part.StartsWith('.') -or $part.EndsWith('.') -or
            $part -match '^(?:(?:node_modules|oh_modules|Pods|dist|build)$|(?:con|prn|aux|nul|com[1-9]|lpt[1-9])(?:\.|$))') {
            return $false
        }
    }
    switch ($Kind) {
        { $_ -in 'rn', 'web', 'uniapp' } {
            return $Name -cmatch '^(package\.json|package-lock\.json|npm-shrinkwrap\.json|pnpm-lock\.yaml|pnpm-workspace\.yaml|yarn\.lock|bun\.lockb?)$'
        }
        android {
            return (Test-AndroidSnapshotFingerprint $Name) -or
                $Name -cmatch '^(gradle/(libs\.versions\.toml|android-sdk-packages\.txt)|([^/]+/)?gradle\.lockfile|gradle/dependency-locks/[^/]+\.lockfile)$'
        }
        harmony { return $Name -cmatch '^([^/]+/){0,2}oh-package(-lock)?\.json5$' }
    }
}
# 仅浏览受控层级的项目文件，排除生成目录、缓存与重解析点。
function Get-SnapshotFolders {
    param([string]$Directory)
    Get-ChildItem -LiteralPath $Directory -Directory | Where-Object {
        $_.Name -notmatch '^(?:\.|node_modules$|oh_modules$|build$|dist$|Pods$)' -and
        -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint)
    }
}
# 返回本工程的现存依赖声明和锁文件。
function Get-SnapshotFiles {
    $paths = switch ($Kind) {
        { $_ -in 'rn', 'web', 'uniapp' } { 'package.json', 'package-lock.json', 'npm-shrinkwrap.json', 'pnpm-lock.yaml', 'pnpm-workspace.yaml', 'yarn.lock', 'bun.lock', 'bun.lockb' }
        android {
            'settings.gradle', 'settings.gradle.kts', 'build.gradle', 'build.gradle.kts', 'gradle.properties'
            'gradle/wrapper/gradle-wrapper.properties', 'gradle/android-sdk-packages.txt'
            'gradle/libs.versions.toml'
            'gradle.lockfile'
            foreach ($module in (Get-SnapshotFolders $script:Root)) {
                "$($module.Name)/build.gradle", "$($module.Name)/build.gradle.kts", "$($module.Name)/gradle.lockfile"
            }
            $legacy = Join-Path $script:Root 'gradle/dependency-locks'
            if ([IO.Directory]::Exists($legacy)) {
                Assert-RegularPath $legacy
                Get-ChildItem -LiteralPath $legacy -Filter '*.lockfile' -File | ForEach-Object { "gradle/dependency-locks/$($_.Name)" }
            }
        }
        harmony {
            $directories = @('')
            foreach ($module in (Get-SnapshotFolders $script:Root)) {
                $directories += "$($module.Name)/"
                $directories += @(Get-SnapshotFolders $module.FullName | ForEach-Object { "$($module.Name)/$($_.Name)/" })
            }
            foreach ($directory in $directories) {
                $directory + 'oh-package.json5'
                $directory + 'oh-package-lock.json5'
            }
        }
    }
    foreach ($relative in $paths) {
        $file = Join-Path $script:Root $relative
        if ((Test-SnapshotName $relative) -and [IO.File]::Exists($file)) {
            Assert-RegularPath $file
            $relative
        }
    }
}
# 获取写入与校验共用的 SHA-256 文本。
function Get-Sha256 {
    param([string]$Path)
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}
# 临时目录内完成完整快照后将其改名发布。
function Export-DependencySnapshot {
    param([string[]]$Files, [string]$Destination = $SnapshotPath)
    if (-not $Files.Count) { throw '没有可提取的依赖声明或锁文件。' }
    $Files | ForEach-Object { Write-Step "提取：$_" }
    if ($Kind -eq 'android') { Write-Step 'Gradle 构建脚本和属性仅记录 SHA-256，供导入核对。' }
    if ($Plan) { return }
    if (-not $Destination) { $Destination = Read-JobsFrontendPrompt '输入或拖入快照输出父目录（回车使用工程父目录）' }
    if (-not $Destination) { $Destination = [IO.Path]::GetDirectoryName($script:Root) }
    $base = (Get-Item -LiteralPath $Destination.Trim('"')).FullName
    Assert-RegularPath $base
    if (-not [IO.Directory]::Exists($base)) { throw '输出位置必须是现存目录。' }
    $nonce = [Guid]::NewGuid().ToString('N').Substring(0, 8)
    $final = Join-Path $base ("JobsFrontendDependencies-$Kind-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + "-$nonce")
    $temporary = $final + '.partial'
    [void][IO.Directory]::CreateDirectory($temporary)
    try {
        $tab = [char]9
        $version = if ($Kind -eq 'android') { 2 } else { 1 }
        $lines = @("JobsFrontendDependencies/$version$tab$Kind")
        [void][IO.Directory]::CreateDirectory((Join-Path $temporary 'files'))
        foreach ($relative in $Files) {
            $source = Join-Path $script:Root $relative
            Assert-RegularPath $source
            $checksum = Get-Sha256 $source
            $lines += "$checksum$tab$relative"
            if ($Kind -eq 'android' -and (Test-AndroidSnapshotFingerprint $relative)) { continue }
            if ($Kind -eq 'android' -and $relative -eq 'gradle/android-sdk-packages.txt' -and
                (Select-String -LiteralPath $source -Pattern 'https?://[^/@\s]+@' -Quiet)) {
                throw "文件疑似含内嵌 URL 凭据：$relative"
            }
            $copy = Join-Path (Join-Path $temporary 'files') $relative
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($copy))
            [IO.File]::Copy($source, $copy)
            if ((Get-Sha256 $copy) -cne $checksum) { throw "提取期间源文件发生变化：$relative" }
        }
        [IO.File]::WriteAllLines((Join-Path $temporary 'manifest.tsv'), [string[]]$lines, [Text.UTF8Encoding]::new($false))
        [IO.Directory]::Move($temporary, $final)
        Write-Step "依赖快照：$final"
    } finally {
        if ([IO.Directory]::Exists($temporary)) { [IO.Directory]::Delete($temporary, $true) }
    }
}
# 只有精确配对的依赖清单才允许恢复快照里的锁文件。
function Test-DependencyDeclaration {
    param([string]$Name)
    return $Name -cmatch '(^|/)(package\.json|oh-package\.json5|libs\.versions\.toml|pnpm-workspace\.yaml)$' -or
        ($Kind -eq 'android' -and ($Name -ceq 'gradle/android-sdk-packages.txt' -or (Test-AndroidSnapshotFingerprint $Name)))
}
# 先核对快照白名单、重复、哈希和当前声明，再构建锁文件恢复计划。
function Get-SnapshotChanges {
    param([string]$Directory, [string[]]$ExistingFiles)
    $manifest = Join-Path $Directory 'manifest.tsv'
    Assert-RegularPath $manifest
    $rows = [IO.File]::ReadAllLines($manifest)
    $tab = [char]9
    $fingerprintFormat = $rows.Length -gt 0 -and $Kind -eq 'android' -and $rows[0] -ceq "JobsFrontendDependencies/2${tab}android"
    if ($rows.Length -lt 2 -or ($rows[0] -cne "JobsFrontendDependencies/1$tab$Kind" -and -not $fingerprintFormat)) {
        throw '快照格式或工程类型不匹配。'
    }
    $seen = @{}
    $changes = @(
        foreach ($line in $rows | Select-Object -Skip 1) {
            $parts = $line.Split($tab)
            if ($parts.Count -ne 2 -or $parts[0] -cnotmatch '^[0-9a-f]{64}$' -or
                -not (Test-SnapshotName $parts[1]) -or $seen.ContainsKey($parts[1])) {
                throw '快照包含重复项目、路径越界或声明格式错误。'
            }
            $relative = $parts[1]
            $incoming = Join-Path (Join-Path $Directory 'files') $relative
            $current = Join-Path $script:Root $relative
            Assert-RegularPath $incoming
            Assert-RegularPath $current
            $seen[$relative] = $true
            $existingHash = if ([IO.File]::Exists($current)) { Get-Sha256 $current }
            if ($Kind -eq 'android' -and (Test-AndroidSnapshotFingerprint $relative)) {
                if (-not $fingerprintFormat -or (Test-Path -LiteralPath $incoming) -or $existingHash -cne $parts[0]) {
                    throw "Gradle 声明摘要不一致：$relative。请使用同一版本的工程。"
                }
                continue
            }
            if ((Get-Sha256 $incoming) -cne $parts[0]) { throw "快照校验失败：$relative" }
            if (Test-DependencyDeclaration $relative) {
                if ($existingHash -cne $parts[0]) { throw "依赖声明不同，不能用快照锁覆盖：$relative" }
            } elseif ($existingHash -cne $parts[0]) {
                if (-not [IO.Directory]::Exists([IO.Path]::GetDirectoryName($current))) {
                    throw "目标模块目录不存在：$relative"
                }
                [pscustomobject]@{ Path = $current; Source = $incoming; Name = $relative; Before = $existingHash; After = $parts[0] }
            }
        }
    )
    foreach ($file in $ExistingFiles) {
        if ($Kind -eq 'android' -and -not $fingerprintFormat -and
            ($file -ceq 'gradle/android-sdk-packages.txt' -or (Test-AndroidSnapshotFingerprint $file))) { continue }
        if ((Test-DependencyDeclaration $file) -and -not $seen.ContainsKey($file)) { throw "快照缺少目标声明：$file" }
    }
    return $changes
}
# 确认并发基线后逐文件写入，同卷替换会保留该文件备份。
function Import-DependencySnapshot {
    param([string[]]$Files)
    $source = $SnapshotPath
    if (-not $source) {
        if ($Plan) { Write-Step '使用 -SnapshotPath 指定已有快照目录可进行只读预检。'; return }
        $source = Read-JobsFrontendPrompt '输入或拖入依赖快照目录（回车取消）'
    }
    if (-not $source) { throw [OperationCanceledException]::new('已取消。') }
    $source = (Get-Item -LiteralPath $source.Trim('"')).FullName
    Assert-RegularPath $source
    $changes = @(Get-SnapshotChanges $source $Files)
    if (-not $changes.Count) { Write-Step '现有锁与快照一致，无需修改。'; return }
    $changes | ForEach-Object { Write-Step "拟恢复：$($_.Name)" }
    if ($Plan) { return }
    if ((Read-JobsFrontendPrompt '输入全大写 YES 恢复，其他输入取消') -cne 'YES') {
        throw [OperationCanceledException]::new('已取消恢复。')
    }
    $rechecked = @(Get-SnapshotChanges $source @(Get-SnapshotFiles))
    if (($changes | ConvertTo-Json -Compress) -cne ($rechecked | ConvertTo-Json -Compress)) {
        throw '确认期间快照或目标发生变化，请重新发起导入。'
    }
    foreach ($change in $changes) {
        Assert-RegularPath $change.Path
        $tmp = "$($change.Path).jobs-tmp-" + [Guid]::NewGuid().ToString('N')
        try {
            [IO.File]::Copy($change.Source, $tmp)
            if ((Get-Sha256 $tmp) -cne $change.After) { throw "导入期间快照变化：$($change.Name)" }
            if ($change.Before) {
                if ((Get-Sha256 $change.Path) -cne $change.Before) { throw "导入期间目标变化：$($change.Name)" }
                $backup = "$($change.Path).jobs-backup-" + [Guid]::NewGuid().ToString('N')
                [IO.File]::Replace($tmp, $change.Path, $backup)
                Write-Step "已保留备份：$backup"
            } else {
                [IO.File]::Move($tmp, $change.Path)
            }
            Write-Step "已恢复：$($change.Name)" -Success
        } finally {
            if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) }
        }
    }
}
# 升级前保存依赖声明与锁，使用项目已有的升级命令。
function Update-ProjectDependencies {
    if ($Plan) { Write-Step '计划：备份当前声明与锁，执行项目支持的依赖升级。'; return }
    if ($Kind -eq 'android') {
        Initialize-AndroidTools | Out-Null
        $versionTool = Find-Tool @((Join-Path $script:Root 'gradlew.bat'))
        if (-not $versionTool) { throw "没有找到工程自带的 gradlew.bat：$script:Root" }
        $discovered = @(Get-GradleTasks $versionTool $script:Root 'versionCatalogUpdate|refreshVersions|useLatestVersions|dependencies' -Upgrade)
        $reports = @($discovered | Where-Object { $_ -match '(^|:)dependencies$' } | ForEach-Object { ':' + $_.TrimStart(':') })
        $choices = @($discovered | Where-Object { $_ -notmatch '(^|:)dependencies$' })
        $locks = @(Get-SnapshotFiles | Where-Object { $_ -match '\.lockfile$' })
        if ($locks.Count -and $reports.Count) { $choices += '刷新依赖锁' }
        if (-not $choices.Count) {
            if (-not $reports.Count) { throw 'Gradle 未列出可用的依赖任务。请检查项目设置。' }
            $choices = @('刷新依赖解析')
        }
        $task = Select-Candidate '工程依赖升级方式' $choices $Target
        if ($task -eq '刷新依赖解析') {
            Write-Step '工程没有自动升级任务或依赖锁。将按当前版本声明刷新依赖解析。'
            Write-Step '如需升级固定版本，请修改工程的 build.gradle、build.gradle.kts 或版本目录，再运行验证。'
            $message = '直接按回车刷新依赖解析，输入任意字符后按回车取消。'
            Write-JobsActionLine "$message " Red -NoNewline
            $answer = [Console]::ReadLine()
            if ($null -eq $answer -or $answer -cne '') {
                throw [OperationCanceledException]::new('已取消刷新依赖解析。')
            }
            Update-AndroidDependencyResolution $versionTool $reports
            return
        }
    } elseif ($Kind -ne 'harmony' -and -not $script:Manager) {
        throw '工程没有声明包管理依赖。'
    }
    if ($script:JsRoot -and $script:JsRoot -ne $script:Root) {
        throw "此项目锁由外层工作区管理，升级会影响 $script:JsRoot，请在该工作区执行包管理器的升级命令。"
    }
    $files = @(Get-SnapshotFiles)
    $files | ForEach-Object { Write-Step "计划备份：$_" }
    if ((Read-JobsFrontendPrompt '输入全大写 YES 确认升级，其他输入取消') -cne 'YES') {
        throw [OperationCanceledException]::new('已取消升级。')
    }
    if ($files.Count) { Export-DependencySnapshot $files ([IO.Path]::GetTempPath()) }
    if ($Kind -eq 'android') {
        if ($task -eq '刷新依赖锁') { Update-AndroidDependencyResolution $versionTool $reports -WriteLocks }
        else {
            Invoke-Tool $versionTool @($task, '--console=plain')
            Write-Step "Gradle 任务 $task 已完成。" -Success
        }
        return
    }
    if ($Kind -eq 'harmony') {
        Invoke-HarmonyAction 'upgrade'
        Write-Step 'OHPM 依赖升级完成。' -Success
        return
    }
    $runner = Get-PackageTool
    $command = if ($script:Manager -eq 'yarn') {
        $version = Invoke-Tool $runner.File ($runner.Prefix + @('--version')) $script:JsRoot -Capture
        if (($version.Lines | Select-Object -Last 1) -match '^1\.') { 'upgrade' }
        else { 'up', '-R', '*', '@*/*' }
    } else { 'update' }
    if ($script:Manager -eq 'npm') { Invoke-NpmDependencyCommand $runner @($command) }
    else { Invoke-Tool $runner.File ($runner.Prefix + @($command)) $script:JsRoot }
    Write-Step 'JavaScript 依赖升级完成。' -Success
}
# 重新解析 Gradle 依赖，并识别退出码为零的依赖报告错误。
function Update-AndroidDependencyResolution {
    param([string]$Wrapper, [string[]]$Reports, [switch]$WriteLocks)
    $arguments = $Reports + @('--refresh-dependencies', '--console=plain')
    $phase = '刷新依赖解析'
    if ($WriteLocks) {
        $arguments += '--write-locks'
        $phase = '刷新依赖锁'
    }
    $null = Invoke-AndroidUpgradeGradle $Wrapper $arguments $script:Root $phase -DependencyReport
}
# 仅列出工具链的项目级产物，清理前拒绝重解析路径。
function Get-GeneratedDirectories {
    $paths = switch ($Kind) {
        rn {
            '.expo'
            'android/.gradle'
            'android/build'
            if ([IO.Directory]::Exists((Join-Path $script:Root 'android'))) {
                Get-ProjectModules (Join-Path $script:Root 'android') 'src/main/AndroidManifest.xml' | ForEach-Object { "android/$($_.Name)/build" }
            }
        }
        android {
            '.gradle', 'build'
            Get-ProjectModules $script:Root 'src/main/AndroidManifest.xml' | ForEach-Object { "$($_.Name)/build" }
        }
        harmony {
            '.hvigor', 'build'
            Get-ProjectModules $script:Root 'src/main/module.json5' | ForEach-Object { "$($_.Name)/build" }
        }
        web { 'dist', 'build', '.next', '.nuxt', '.output', '.svelte-kit', '.astro', '.angular/cache' }
        uniapp { 'dist', 'unpackage/dist' }
    }
    foreach ($relative in $paths) {
        $path = Join-Path $script:Root $relative
        if ([IO.Directory]::Exists($path)) {
            Assert-RegularPath $path
            $relative
        }
    }
}
# 深度检查目录，避免 Windows PowerShell 递归删除穿越 junction。
function Assert-CleanTree {
    param([string]$Directory)
    foreach ($entry in (Get-ChildItem -LiteralPath $Directory -Force)) {
        if (($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $entry.Name -eq '.git') {
            throw "候选目录含链接或独立仓库，已停止清理：$($entry.FullName)"
        }
        if ($entry.PSIsContainer) { Assert-CleanTree $entry.FullName }
    }
}
# 确认清理前检查 Git 跟踪和目录内容，保留项目依赖。
function Clear-GeneratedDirectories {
    $paths = @(Get-GeneratedDirectories)
    if (-not $paths.Count) { Write-Step '没有找到当前工程的可清理构建产物。'; return }
    if (-not $Plan) {
        Import-Module (Join-Path (Split-Path -Parent $script:SupportRoot) 'Scripts/GitHealth.psm1') -DisableNameChecking -ErrorAction Stop
        Invoke-JobsWindowsGitHealth
    }
    $git = Find-Tool @('git.exe', 'git')
    if (-not $git -and -not $Plan) { throw 'Git 复检失败，未清理任何文件。' }
    if ($git) {
        Push-Location -LiteralPath $script:Root
        try {
            $repo = Invoke-Tool $git @('rev-parse', '--is-inside-work-tree') -Capture -AllowFailure
            if ($repo.Code -eq 0) {
                $tracked = & $git ls-files -- @paths
                if ($LASTEXITCODE -ne 0 -or $tracked) { throw '清理范围有 Git 跟踪文件或无法核对，已停止。' }
            }
        } finally { Pop-Location }
    }
    $paths | ForEach-Object { Write-Step "拟清理：$(Join-Path $script:Root $_)" }
    foreach ($relative in $paths) { Assert-CleanTree (Join-Path $script:Root $relative) }
    if ($Plan) { return }
    if ((Read-JobsFrontendPrompt '输入全大写 YES 永久删除这些产物，其他输入取消') -cne 'YES') {
        throw [OperationCanceledException]::new('已取消清理。')
    }
    foreach ($relative in $paths) {
        $directory = Join-Path $script:Root $relative
        Assert-RegularPath $directory
        Assert-CleanTree $directory
        Remove-Item -LiteralPath $directory -Force -Recurse
        Write-Step "已清理：$directory" -Success
    }
}
# 体检报告实际版本和当前工程已有的工具线索。
function Invoke-EnvironmentDoctor {
    $checks = @()
    if ($script:Manager) {
        $checks += @{ Name = 'Node.js'; File = (Find-Tool @('node.exe', 'node')); Argument = '--version' }
        $checks += @{ Name = $script:Manager; File = (Find-Tool @("$script:Manager.cmd", "$script:Manager.exe", $script:Manager)); Argument = '--version' }
        Write-Step "包管理根：$script:JsRoot；锁：$script:LockName"
    }
    if ($Kind -in 'rn', 'android') {
        try {
            $androidTools = Initialize-AndroidTools
            Write-Step "Android SDK：$($androidTools.Sdk)"
            $checks += @{ Name = 'ADB'; File = $androidTools.Adb; Argument = 'version' }
        } catch {
            Write-Step "待处理：$($_.Exception.Message)"
            $script:Status = 1
        }
        $nativeRoot = if ($Kind -eq 'rn') { Join-Path $script:Root 'android' } else { $script:Root }
        Write-Step "工程内 Gradle Wrapper：$([IO.File]::Exists((Join-Path $nativeRoot 'gradlew.bat')))"
    }
    if ($Kind -eq 'harmony') {
        $harmonyTools = Get-HarmonyTools
        $checks += @{ Name = 'OHPM'; File = $harmonyTools.Ohpm; Argument = '-v' },
            @{ Name = 'HDC'; File = $harmonyTools.Hdc; Argument = '-v' }
        Write-Step "Hvigor 位置：$($harmonyTools.Hvigor)"
        if (-not $harmonyTools.Hvigor) { $script:Status = 1 }
    }
    foreach ($check in $checks) {
        if (-not $check.File) { Write-Step "待处理：缺少 $($check.Name)"; $script:Status = 1; continue }
        $test = Invoke-Tool $check.File @($check.Argument) -Capture -AllowFailure
        if ($test.Code -ne 0) { $script:Status = 1 }
    }
    Write-Step '体检完成。' -Success
}
# 由窗口在收到请求时选出下一个平台，避免把开始按钮按下时的选择固化整轮。
function Receive-JobsRNPlatform {
    param([int]$Sequence)
    $reply = Join-Path (Split-Path -Parent $script:SetupEvents) ("target-$Sequence")
    Write-JobsRNSetupEvent request ([string]$Sequence)
    $watch = [Diagnostics.Stopwatch]::StartNew()
    while (-not [IO.File]::Exists($reply)) {
        if ($watch.Elapsed.TotalSeconds -ge 60) { throw 'RN 配置窗口没有响应，停止领取平台。' }
        Start-Sleep -Milliseconds 120
    }
    return [IO.File]::ReadAllText($reply)
}

function Get-JobsRNRuntime {
    if ($script:Manager -eq 'yarn' -and [IO.File]::Exists((Join-Path $script:JsRoot '.pnp.cjs'))) {
        $runner = Get-PackageTool
        return [pscustomobject]@{ File=$runner.File; Prefix=($runner.Prefix + @('node')) }
    }
    return [pscustomobject]@{ File=(Find-Tool @('node.exe','node')); Prefix=@() }
}

# 公共安装已处理工程声明的依赖。仅为选择了 Web 的工程补齐缺项。
function Invoke-JobsRNWeb {
    Write-JobsRNSetupEvent running web
    $required = @('react-native-web','react-dom')
    if ($script:IsExpo) { $required += '@expo/metro-runtime' }
    $missing = @(foreach ($name in $required) {
        $declared = $false
        foreach ($field in 'dependencies','devDependencies','peerDependencies','optionalDependencies') {
            if (Get-Field (Get-Field $script:Package $field) $name) { $declared=$true; break }
        }
        if (-not $declared) { $name }
    })
    if ($missing.Count) {
        $runner = Get-PackageTool
        if ($script:IsExpo) {
            $cli = Resolve-ProjectExpo $runner
            if (-not $cli) { throw '工程 Expo CLI 不可用。' }
            Invoke-Tool $cli.File ($cli.Prefix + @('install') + $missing)
        } else {
            $dom = [Array]::IndexOf($missing,'react-dom')
            if ($dom -ge 0) {
                $node = Get-JobsRNRuntime
                $probe = Invoke-Tool $node.File ($node.Prefix + @('-p',"require('react/package.json').version")) -Capture
                $version = [string]($probe.Lines | Select-Object -Last 1)
                if ($version -notmatch '^\d+\.\d+\.\d+$') {
                    $script:Status=65
                    throw '无法确定与项目 React 配对的 React DOM 版本。'
                }
                $missing[$dom]="react-dom@$version"
            }
            $operation = if ($script:Manager -eq 'npm') { 'install' } else { 'add' }
            Invoke-Tool $runner.File ($runner.Prefix + @($operation) + $missing)
        }
    }
    Assert-JobsRNModules @('react-native-web')
    Write-JobsRNSetupEvent running dom
    Assert-JobsRNModules $required[1..($required.Count-1)]
}

# 以当前工程为基准查找已安装包，兼容 workspace 提升和 Yarn PnP。
function Assert-JobsRNModules {
    param([string[]]$Names)
    $node = Get-JobsRNRuntime
    $probe = @'
const fs = require('fs');
for (const name of process.argv.slice(1)) {
  let manifest;
  try {
    manifest = require.resolve(name + '/package.json');
  } catch {
    require.resolve(name);
    console.log(name);
    continue;
  }
  const version = JSON.parse(fs.readFileSync(manifest,'utf8')).version;
  if (!version) process.exit(1);
  console.log(name + '@' + version);
}
'@
    # Windows PowerShell 5.1 通过 cmd 转发时不能依赖多行参数。
    $result = Invoke-Tool $node.File ($node.Prefix + @('-e',($probe -replace '[\r\n]+',' ')) + $Names) -Capture -AllowFailure -Quiet
    foreach ($line in $result.Lines) { Write-Step $line }
    if ($result.Code -ne 0) {
        if ($result.Code -in @(130,1223,-1073741510)) { throw [OperationCanceledException]::new('已取消。') }
        $script:Status = 65
        throw ('请按当前工程的版本约束接入依赖后重试：' + ($Names -join '、'))
    }
}

function Get-JobsRNWindowsMSBuild {
    $candidates = @('vswhere.exe')
    if (${env:ProgramFiles(x86)}) {
        $candidates += (Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe')
    }
    $vswhere = Find-Tool $candidates
    if (-not $vswhere) { throw '找不到 vswhere.exe，请检查 Visual Studio 安装程序。' }
    $argsVS = @('-latest','-products','*','-requires','Microsoft.Component.MSBuild',
        'Microsoft.VisualStudio.Component.VC.Tools.x86.x64','-property','installationPath')
    $vs = Invoke-Tool $vswhere $argsVS -Capture
    $homeVS = [string]($vs.Lines | Select-Object -Last 1)
    if (-not $homeVS) { throw '未检测到含 MSBuild 和 MSVC x64/x86 的 Visual Studio。' }
    $build = Find-Tool @((Join-Path $homeVS 'MSBuild/Current/Bin/amd64/MSBuild.exe'),
        (Join-Path $homeVS 'MSBuild/Current/Bin/MSBuild.exe'))
    if (-not $build) { throw '未找到 Visual Studio 的 MSBuild。' }

    $sdkRoots = @($env:WindowsSdkDir)
    $registry = 'HKLM:\SOFTWARE\Microsoft\Windows Kits\Installed Roots'
    $sdkRoots += Get-ItemPropertyValue -LiteralPath $registry -Name KitsRoot10 -ErrorAction SilentlyContinue
    if (${env:ProgramFiles(x86)}) { $sdkRoots += (Join-Path ${env:ProgramFiles(x86)} 'Windows Kits/10') }
    foreach ($rootSdk in @($sdkRoots | Where-Object { $_ } | Select-Object -Unique)) {
        $headers = Join-Path $rootSdk 'Include'
        if (-not [IO.Directory]::Exists($headers)) { continue }
        foreach ($version in (Get-ChildItem -LiteralPath $headers -Directory | Sort-Object Name -Descending)) {
            if ([IO.File]::Exists((Join-Path $version.FullName 'um/Windows.h')) -and
                [IO.File]::Exists((Join-Path $rootSdk "Lib/$($version.Name)/um/x64/kernel32.lib"))) {
                Write-Step "Windows SDK $($version.Name)"
                return $build
            }
        }
    }
    throw '未找到完整的 Windows SDK 头文件和 x64 库。请在 Visual Studio Installer 中补齐。'
}

function Invoke-JobsRNWindows {
    Write-JobsRNSetupEvent running rnw
    $native = Join-Path $script:Root 'windows'
    Assert-RegularPath $native
    $solutions = @()
    if ([IO.Directory]::Exists($native)) {
        $solutions = @(Get-ChildItem -LiteralPath $native -File | Where-Object { $_.Extension -in '.sln','.slnx' })
    }
    if ($solutions.Count -ne 1) {
        $script:Status = 65
        throw '请先接入 React Native for Windows，确保 windows 目录下有唯一的 .sln 或 .slnx。'
    }
    Assert-RegularPath $solutions[0].FullName
    Assert-JobsRNModules @('react-native-windows')
    Write-JobsRNSetupEvent running vs
    $msbuild = Get-JobsRNWindowsMSBuild
    Write-JobsRNSetupEvent running nuget
    Invoke-Tool $msbuild @($solutions[0].FullName,'-nologo','-t:Restore','-p:RestorePackagesConfig=true') $native
}

function Confirm-JobsRNInstall {
    param([string]$Prompt)
    Write-JobsRNSetupEvent waiting
    try {
        if ((Read-JobsFrontendPrompt $Prompt) -cne '') {
            $script:Status=65
            throw '本平台的额外依赖变更未确认，保留现状。'
        }
    } finally { Write-JobsRNSetupEvent resume }
}

function Invoke-JobsRNHarmony {
    Write-JobsRNSetupEvent running harmony
    $roots = @(foreach ($name in 'harmony','ohos') {
        $native = Join-Path $script:Root $name
        if ([IO.File]::Exists((Join-Path $native 'oh-package.json5'))) { $native }
    })
    if ($roots.Count -ne 1) {
        $script:Status = 65
        throw '请确认仅有一份 harmony 或 ohos 原生工程，目录中需有 oh-package.json5。'
    }
    $native = $roots[0]
    Assert-RegularPath (Join-Path $native 'oh-package.json5')
    $node = Get-JobsRNRuntime
    $resolver = $script:RNResolver
    if (-not [IO.File]::Exists($resolver)) { throw '本包缺少 ResolveRNOH.cjs。' }
    $selection = Invoke-Tool $node.File ($node.Prefix + @($resolver, $script:Root, '--select')) -Capture
    $selected = [string]($selection.Lines | Select-Object -Last 1)
    if ($selected -notmatch '^\d+\.\d+\.\d+$') { throw '未得到有效的 RNOH 版本。' }
    Write-JobsRNSetupEvent running clt
    $saved = @{}
    foreach ($key in 'Path','DEVECO_NODE_HOME','DEVECO_SDK_HOME','JOBS_RNOH_OHPM') {
        $saved[$key]=[Environment]::GetEnvironmentVariable($key,'Process')
    }
    try {
        $tools = Get-HarmonyTools -NativeRoot $native -SetupOnly
        Assert-HarmonyTool $tools.Ohpm 'OHPM' $native
        Assert-HarmonyTool $tools.Hvigor 'Hvigor' $native
        $env:JOBS_RNOH_OHPM = $tools.Ohpm
        Write-JobsRNSetupEvent running rnoh
        Confirm-JobsRNInstall "将安装与项目兼容的最高稳定版 RNOH@$selected，可能更新 JS 与 OHPM 清单及锁文件。回车继续，其它输入跳过本平台"
        $version = Invoke-Tool $node.File ($node.Prefix + @($resolver, $script:Root, $selected)) -Capture
        if (($version.Lines | Select-Object -Last 1) -cne $selected) { throw 'RNOH 的实际版本与确认版本不符。' }
        Write-Step "RNOH@$selected" -Success
    } finally {
        foreach ($key in $saved.Keys) {
            if ($null -eq $saved[$key]) { Remove-Item -LiteralPath "Env:$key" -ErrorAction SilentlyContinue }
            else { [Environment]::SetEnvironmentVariable($key,$saved[$key],'Process') }
        }
    }
}

# 独立 RN 工程使用自己的依赖树，异常和取消时也必须恢复原工程。
function Invoke-JobsRNPlatformProject {
    param([string]$Platform)
    $relative = Get-Field (Get-Field $script:Package 'jobsRNPlatforms') $Platform
    $saved = @($script:Root, $script:Package, $script:JsRoot, $script:Manager, $script:LockName, $script:IsExpo)
    try {
        if ($relative) {
            if ($relative -cne "Platforms/$Platform") {
                $script:Status = 65
                throw "请核对独立工程路径 Platforms/$Platform。"
            }
            $script:Root = Join-Path $script:Root $relative
            Assert-RegularPath (Join-Path $script:Root 'node_modules')
            foreach ($file in 'package.json','package-lock.json') {
                $path = Join-Path $script:Root $file
                Assert-RegularPath $path
                if (-not [IO.File]::Exists($path)) {
                    $script:Status = 65
                    throw "独立工程缺少 $relative/$file。"
                }
            }
            $script:Package = Read-JsonFile (Join-Path $script:Root 'package.json')
            if ((Get-ProjectKind $script:Root $script:Package) -ne 'rn') { throw '独立工程缺少 RN 声明。' }
            $script:IsExpo = $false
            Initialize-PackageManager
            if ($script:Manager -ne 'npm' -or $script:JsRoot -ne $script:Root) { throw '请核对独立工程的 npm 锁文件。' }
            Write-Step "使用独立 RN 工程 $relative"
            Install-JavaScriptDependencies -IncludeDevelopment
        }
        if ($Platform -eq 'windows') { Invoke-JobsRNWindows } else { Invoke-JobsRNHarmony }
    } finally {
        $script:Root, $script:Package, $script:JsRoot, $script:Manager, $script:LockName, $script:IsExpo = $saved
    }
}

function Invoke-JobsRNTarget {
    param([string]$Platform)
    switch ($Platform) {
        android {
            Write-JobsRNSetupEvent running tools
            $tools = Initialize-AndroidTools
            Write-JobsRNSetupEvent running sdk
            Install-DeclaredAndroidComponents $tools (Join-Path $script:Root 'android')
        }
        windows { Invoke-JobsRNPlatformProject windows }
        web { Invoke-JobsRNWeb }
        ohos { Invoke-JobsRNPlatformProject ohos }
    }
}

# 先按锁文件处理公共依赖。单个平台的失败不影响其它独立目标。
function Invoke-JobsRNSetup {
    Write-JobsRNSetupEvent running packages
    Install-JavaScriptDependencies
    if ($script:IsExpo -and -not (Resolve-ProjectExpo (Get-PackageTool))) {
        throw '依赖已安装，但当前工程的 Expo CLI 不可用。请检查 expo 声明、锁文件及包管理器输出。'
    }
    Write-JobsRNSetupEvent passed common
    $claimed = @()
    $firstError = 0
    while ($true) {
        $platform = Receive-JobsRNPlatform ($claimed.Count+1)
        if ($platform -ceq 'end') { break }
        if ($platform -cnotin @('android','windows','web','ohos') -or $claimed -contains $platform) {
            throw '无效或重复的 RN 配置目标。'
        }
        $claimed += $platform
        $script:Status = 0
        try {
            Invoke-JobsRNTarget $platform
            Write-JobsRNSetupEvent passed $platform
            Write-Step "$platform 配置完成。" -Success
        } catch [OperationCanceledException] {
            throw
        } catch {
            if ($script:Status -in @(130,1223,-1073741510)) { throw [OperationCanceledException]::new('已取消。') }
            if (-not $script:Status) { $script:Status = 1 }
            if (-not $firstError -or $firstError -eq 65) { $firstError = $script:Status }
            $result = if ($script:Status -eq 65) { 'attention' } else { 'error' }
            Write-JobsRNSetupEvent $result $platform
            Write-Step "$platform · $($_.Exception.Message)"
        }
    }
    $script:Status = $firstError
}

# 按工程类型与当前动作分派，计划目标保持只读。
function Invoke-ProjectAction {
    Write-Step "类型：$Kind；根：$script:Root"
    switch ($Action) {
        'open-deveco' { Open-DevEcoProject; return }
        doctor { Invoke-EnvironmentDoctor; return }
        clean { Clear-GeneratedDirectories; return }
        export { Export-DependencySnapshot @(Get-SnapshotFiles); return }
        import { Import-DependencySnapshot @(Get-SnapshotFiles); return }
        upgrade { Update-ProjectDependencies; return }
    }
    if ($Kind -eq 'harmony') { Invoke-HarmonyAction $Action; return }
    if ($Kind -eq 'android') {
        if ($Plan) {
            if ($Action -eq 'run') { Write-Step '计划：选择 Android 真机或模拟器，再由工程 Gradle Wrapper 构建并启动。' }
            else { Write-Step "计划：工程 Gradle Wrapper 发现并执行 $Action 对应任务。" }
            return
        }
        $tools = Initialize-AndroidTools
        if ($Action -in 'configure', 'run', 'build') { Install-DeclaredAndroidComponents $tools $script:Root }
        $operation = if ($Action -eq 'configure') { 'pull' } else { $Action }
        Invoke-GradleAction $script:Root $operation $tools
        return
    }
    if ($Action -in 'configure', 'pull') {
        if (-not $script:Manager) { Write-Step '此工程没有需要拉取的 JavaScript 依赖。'; return }
        Write-Step "包管理器：$script:Manager；锁：$script:LockName"
        if ($Plan) { return }
        if ($script:SetupEvents) { Invoke-JobsRNSetup; return }
        if ($Kind -eq 'rn' -and $Action -eq 'configure') {
            $tools = Initialize-AndroidTools
            Install-DeclaredAndroidComponents $tools (Join-Path $script:Root 'android')
        }
        Install-JavaScriptDependencies
        if ($Kind -eq 'rn' -and $Action -eq 'configure' -and $script:IsExpo -and -not (Resolve-ProjectExpo (Get-PackageTool))) {
            throw '依赖已安装，但当前工程的 Expo CLI 不可用。请检查 expo 声明、锁文件及包管理器输出。'
        }
        return
    }
    if ($Kind -eq 'rn') { Invoke-ReactNative; return }
    Invoke-JavaScriptProject
}
# 统一处理取消与失败并保留外部退出码。
function Invoke-WithStatus {
    $ErrorActionPreference = 'Stop'
    try {
        Show-Intro           # 确认工程的真实执行范围。
        if ($script:SetupEvents) { Write-JobsRNSetupEvent running project }
        Initialize-Project  # 解析本次操作的目标、类型和日志。
        if ($script:SetupEvents -and -not $script:Manager) { throw '无法确定当前 RN 工程的包管理器。' }
        Invoke-ProjectAction # 执行或只读预演所选动作。
    } catch [OperationCanceledException] {
        Write-Step $_.Exception.Message
        $script:Status = 130
    } catch {
        Write-Step $_.Exception.Message
        if ($Action -ceq 'open-deveco' -and -not $Plan) { throw }
        if (-not $script:Status) { $script:Status = 1 }
    }
}
# 汇总唯一执行入口。
function Main {
    Invoke-WithStatus # 调度项目并保留执行或取消的最终状态。
}
Main
if ($script:SetupEvents) {
    $result = if ($script:Status -eq 0) { 'done' } elseif ($script:Status -in @(130,1223,-1073741510)) { 'cancelled' } else { 'failed' }
    Write-JobsRNSetupEvent $result
}
exit $script:Status
