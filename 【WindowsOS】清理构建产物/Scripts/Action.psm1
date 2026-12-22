# 仅清理当前工程的 Android 和 OpenHarmony 产物。保留 Flutter 共享目录和其它平台。
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'Common.psm1') -DisableNameChecking

# 所有项目标志和模块必须是本地实体。
function Test-JobsCleanItem {
    param([string]$Path, [bool]$Directory = $false)
    if (-not (Test-Path -LiteralPath $Path)) { return $false }
    $item = Get-Item -LiteralPath $Path -Force
    return ($item.PSIsContainer -eq $Directory -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0)
}

# 拒绝联接路径、驱动器根目录和账户根目录。
function Assert-JobsCleanDirectory {
    param([string]$Path)
    if (-not [IO.Path]::IsPathRooted($Path) -or -not (Test-JobsCleanItem $Path $true)) { throw '目标必须是实际文件夹。' }
    $directory = New-Object IO.DirectoryInfo ([IO.Path]::GetFullPath($Path))
    $current = $directory
    while ($null -ne $current) {
        if (($current.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw ('不处理链接或目录联接：' + $current.FullName) }
        $current = $current.Parent
    }
    $normalized = $directory.FullName.TrimEnd([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar)
    if ($null -eq $directory.Parent -or $normalized -eq [Environment]::GetFolderPath('UserProfile').TrimEnd([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar)) { throw '不能清理磁盘或用户主目录。' }
    return $normalized
}

# 与独立 Flutter SDK 工具使用相同的注释和映射解析，不运行清单里的代码。
function Remove-JobsYamlComment {
    param([string]$Line)
    $quote = [char]0
    for ($i = 0; $i -lt $Line.Length; $i++) {
        $character = $Line[$i]
        if ($quote -eq [char]34 -and $character -eq [char]92) { $i++; continue }
        if ($quote -eq [char]39 -and $character -eq [char]39 -and $i + 1 -lt $Line.Length -and $Line[$i + 1] -eq [char]39) { $i++; continue }
        if ($quote -ne [char]0) {
            if ($character -eq $quote) { $quote = [char]0 }
            continue
        }
        if ($character -eq [char]39 -or $character -eq [char]34) { $quote = $character; continue }
        if ($character -eq '#' -and ($i -eq 0 -or [char]::IsWhiteSpace($Line[$i - 1]))) {
            return $Line.Substring(0, $i).TrimEnd()
        }
    }
    return $Line.TrimEnd()
}

# 仅解开普通的单双引号标量。
function ConvertFrom-JobsYamlAtom {
    param([string]$Value)
    $valueText = $Value.Trim()
    if ($valueText -match '^''([^'']*)''$' -or $valueText -match '^"([^"\\]*)"$') { return $Matches[1] }
    return $valueText
}

# 读取单行 flow 映射，拒绝重复键及空值。
function ConvertFrom-JobsYamlFlowMap {
    param([string]$Text)
    $value = $Text.Trim()
    if (-not $value.StartsWith('{') -or -not $value.EndsWith('}')) { throw '只支持明确的 YAML 映射，不支持别名、标签或多行 flow 结构。' }
    $body = $value.Substring(1, $value.Length - 2)
    $parts = New-Object 'System.Collections.Generic.List[string]'
    $depth = 0
    $quote = [char]0
    $start = 0
    for ($i = 0; $i -lt $body.Length; $i++) {
        $character = $body[$i]
        if ($quote -eq [char]34 -and $character -eq [char]92) { $i++; continue }
        if ($quote -ne [char]0) {
            if ($character -eq $quote) { $quote = [char]0 }
            continue
        }
        if ($character -eq [char]39 -or $character -eq [char]34) { $quote = $character; continue }
        if ($character -eq '{' -or $character -eq '[') { $depth++ }
        if ($character -eq '}' -or $character -eq ']') { $depth-- }
        if ($depth -lt 0) { throw 'YAML flow 映射括号不匹配。' }
        if ($character -eq ',' -and $depth -eq 0) { $parts.Add($body.Substring($start, $i - $start)); $start = $i + 1 }
    }
    if ($quote -ne [char]0 -or $depth -ne 0) { throw 'YAML flow 映射未闭合。' }
    $parts.Add($body.Substring($start))
    $map = [Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal)
    foreach ($part in $parts) {
        if ([string]::IsNullOrWhiteSpace($part)) { continue }
        if ($part -notmatch '^\s*(?<key>[A-Za-z_][A-Za-z0-9_-]*|''[^'']+''|"[^"\\]+")\s*:\s*(?<value>.*?)\s*$' -or
            $part -match '^\s*[A-Za-z_][A-Za-z0-9_-]*\s*:\S') { throw '无法可靠读取 YAML flow 映射；未引用键的冒号后须留空格。' }
        $key = ConvertFrom-JobsYamlAtom $Matches['key']
        $entry = $Matches['value']
        if (!$entry) { throw 'YAML 缺少值。' }
        if ($map.ContainsKey($key)) { throw "YAML 存在重复键：$key" }
        $map[$key] = $entry
    }
    return $map
}

# 仅接受唯一的 dependencies.flutter.sdk 路径。
function Test-JobsFlutterPubspec {
    param([string]$Text)
    # 只解释 dependencies.flutter.sdk，不能把 description、注释或 flutter_test 当作 Flutter 项目。
    $lines = @($Text -split '\r?\n' | ForEach-Object { Remove-JobsYamlComment $_ })
    if (@($lines | Where-Object { $_ -match '^\s*\t' -or $_.Trim() -in '---','...' }).Count -gt 0) { return $false }
    $roots = @()
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -cmatch '^(?:dependencies|''dependencies''|"dependencies")\s*:\s*(.*)$') {
            $roots += [pscustomobject]@{ Index = $i; Value = $Matches[1] }
        }
    }
    if ($roots.Count -ne 1) { return $false }
    try {
        if (-not [string]::IsNullOrWhiteSpace($roots[0].Value)) {
            $dependencies = ConvertFrom-JobsYamlFlowMap $roots[0].Value
            if (-not $dependencies.ContainsKey('flutter')) { return $false }
            $flutter = ConvertFrom-JobsYamlFlowMap $dependencies['flutter']
            return $flutter.ContainsKey('sdk') -and (ConvertFrom-JobsYamlAtom $flutter['sdk']) -ceq 'flutter'
        }
        $entries = [Collections.Generic.List[object]]::new()
        for ($i = $roots[0].Index + 1; $i -lt $lines.Count; $i++) {
            if ([string]::IsNullOrWhiteSpace($lines[$i])) { continue }
            if ($lines[$i] -notmatch '^\s') { break }
            if ($lines[$i] -notmatch '^(?<indent> +)(?<key>[A-Za-z_][A-Za-z0-9_-]*|''[^'']+''|"[^"\\]+")\s*:\s*(?<value>.*)$') { continue }
            $entries.Add([pscustomobject]@{ Indent = $Matches['indent'].Length; Key = (ConvertFrom-JobsYamlAtom $Matches['key']); Value = $Matches['value']; Index = $i })
        }
        if ($entries.Count -eq 0) { return $false }
        $minimum = ($entries | Measure-Object -Property Indent -Minimum).Minimum
        $declarations = @($entries | Where-Object { $_.Indent -eq $minimum -and $_.Key -ceq 'flutter' })
        if ($declarations.Count -ne 1) { return $false }
        $declaration = $declarations[0]
        if (-not [string]::IsNullOrWhiteSpace($declaration.Value)) {
            $flutter = ConvertFrom-JobsYamlFlowMap $declaration.Value
            return $flutter.ContainsKey('sdk') -and (ConvertFrom-JobsYamlAtom $flutter['sdk']) -ceq 'flutter'
        }
        $children = [Collections.Generic.List[object]]::new()
        foreach ($entry in $entries) {
            if ($entry.Index -le $declaration.Index) { continue }
            if ($entry.Indent -le $declaration.Indent) { break }
            $children.Add($entry)
        }
        if ($children.Count -eq 0) { return $false }
        $childIndent = ($children | Measure-Object -Property Indent -Minimum).Minimum
        $sdk = @($children | Where-Object { $_.Indent -eq $childIndent -and $_.Key -ceq 'sdk' })
        return $sdk.Count -eq 1 -and (ConvertFrom-JobsYamlAtom $sdk[0].Value) -ceq 'flutter'
    }
    catch { return $false }
}

# 与 macOS 同样限制清单体积和编码，不把 lib 目录或 flutter_test 当作依据。
function Test-JobsCleanFlutter {
    param([string]$Path)
    if (!(Test-JobsCleanItem $Path) -or (Get-Item -LiteralPath $Path -Force).Length -gt 1048576) { return $false }
    try {
        $text = [Text.UTF8Encoding]::new($false,$true).GetString([IO.File]::ReadAllBytes($Path)).TrimStart([char]0xFEFF)
        if ($text.IndexOf([char]0) -ge 0) { return $false }
        return Test-JobsFlutterPubspec $text
    } catch { return $false }
}

# 多层标志也必须留在实体目录内。
function Test-JobsCleanMarker {
    param([string]$Directory, [string]$Relative)
    $path = $Directory
    $segments = $Relative.Split('/')
    for ($i = 0; $i -lt $segments.Length; $i++) {
        $path = Join-Path $path $segments[$i]
        if (!(Test-JobsCleanItem $path ($i -lt $segments.Length - 1))) { return $false }
    }
    return $true
}

# 兼容 Groovy 和 Kotlin DSL。
function Test-JobsCleanGradle {
    param([string]$Directory)
    return ((Test-JobsCleanItem (Join-Path $Directory 'build.gradle')) -or (Test-JobsCleanItem (Join-Path $Directory 'build.gradle.kts')))
}

# Gradle settings 同时标识独立构建的边界。
function Test-JobsCleanSettings {
    param([string]$Directory)
    return ((Test-JobsCleanItem (Join-Path $Directory 'settings.gradle')) -or (Test-JobsCleanItem (Join-Path $Directory 'settings.gradle.kts')))
}

# Hvigor 项目必须具备构建脚本、两份清单和应用或模块标志。
function Test-JobsCleanHarmony {
    param([string]$Directory)
    return (Test-JobsCleanItem $Directory $true) -and
        ((Test-JobsCleanMarker $Directory 'hvigorfile.ts') -or (Test-JobsCleanMarker $Directory 'hvigorfile.js')) -and
        (Test-JobsCleanMarker $Directory 'build-profile.json5') -and (Test-JobsCleanMarker $Directory 'oh-package.json5') -and
        ((Test-JobsCleanMarker $Directory 'AppScope/app.json5') -or (Test-JobsCleanMarker $Directory 'src/main/module.json5'))
}

# 两端平台都不进入链接、依赖、其它平台或嵌套的独立工程。
function Get-JobsCleanChildren {
    param([string]$Directory)
    foreach ($child in Get-ChildItem -LiteralPath $Directory -Directory -Force) {
        if ($child.Name.StartsWith('.') -or $child.Name -in @('build','node_modules','oh_modules','Pods','vendor','third_party','DerivedData','ios','macos') -or
            $child.Extension -in @('.xcodeproj', '.xcworkspace') -or ($child.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
        if ((Test-Path -LiteralPath (Join-Path $child.FullName '.git')) -or
            (Test-Path -LiteralPath (Join-Path $child.FullName 'pubspec.yaml')) -or (Test-JobsCleanSettings $child.FullName) -or
            (Test-JobsCleanMarker $child.FullName 'AppScope/app.json5')) { continue }
        $child.FullName
    }
}

# 根目录和同时具备构建配置及模块声明的子模块才有清理权限。
function Get-JobsCleanHarmonyPaths {
    param([string]$Directory, [switch]$Module)
    if (!$Module -or ((Test-JobsCleanMarker $Directory 'build-profile.json5') -and (Test-JobsCleanMarker $Directory 'src/main/module.json5'))) {
        Join-Path $Directory 'build'
        Join-Path $Directory '.hvigor'
    }
    foreach ($child in Get-JobsCleanChildren $Directory) {
        Get-JobsCleanHarmonyPaths $child -Module
    }
}

# 只读插件声明，跳过注释和普通字符串里的示例。
function Test-JobsAndroidPlugin {
    param([string]$Text)
    $plugin = '(?<plugin>(?:\bid\s*\(?\s*|\bapply\s*\(?\s*plugin\s*[:=]\s*)["'']com\.android\.(?:application|library|test|dynamic-feature|asset-pack)["''])'
    $ignored = '(?s:/\*.*?(?:\*/|\z))|//[^\n]*|"(?:\\.|[^"\\])*"|''(?:\\.|[^''\\])*'''
    foreach ($token in [regex]::Matches($Text, "$plugin|$ignored")) {
        if ($token.Groups['plugin'].Success) { return $true }
    }
    return $false
}

# 至少一个同构建内的 Gradle 模块须有 Android 依据。
function Get-JobsCleanGradleModules {
    param([string]$Directory)
    if (Test-JobsCleanGradle $Directory) {
        $android = Test-JobsCleanMarker $Directory 'src/main/AndroidManifest.xml'
        foreach ($name in @('build.gradle', 'build.gradle.kts')) {
            $file = Join-Path $Directory $name
            if (!$android -and (Test-JobsCleanItem $file)) {
                $android = Test-JobsAndroidPlugin (Get-Content -LiteralPath $file -Raw -Encoding UTF8)
            }
        }
        [pscustomobject]@{ Directory = $Directory; Android = $android }
    }
    foreach ($child in Get-JobsCleanChildren $Directory) {
        if (!(Test-JobsCleanHarmony $child)) { Get-JobsCleanGradleModules $child }
    }
}

# 普通 Java Gradle 项目不产生清理清单。
function Get-JobsCleanAndroidModules {
    param([string]$Directory)
    if (-not (Test-JobsCleanItem $Directory $true)) { return }
    if (-not (Test-JobsCleanGradle $Directory) -and -not (Test-JobsCleanSettings $Directory)) { return }
    $modules = @(Get-JobsCleanGradleModules $Directory)
    if (@($modules | Where-Object { $_.Android }).Count -gt 0) { $modules }
}

# Android 仅处理构建目录与本工程原生缓存。
function Get-JobsCleanAndroidPaths {
    param([string]$Directory, [object[]]$Modules)
    foreach ($name in @('build', '.gradle', '.kotlin')) { Join-Path $Directory $name }
    foreach ($module in $Modules) {
        foreach ($name in @('build', '.cxx', '.externalNativeBuild')) { Join-Path $module.Directory $name }
    }
}

# 预览时和删除前逐级排除非目录、链接与越界目标。
function Assert-JobsCleanPath {
    param([string]$Root, [string]$Path)
    $prefix = $Root.TrimEnd([IO.Path]::DirectorySeparatorChar) + [IO.Path]::DirectorySeparatorChar
    if (-not [IO.Path]::GetFullPath($Path).StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) { throw ('产物路径超出工程：' + $Path) }
    $current = $Path
    while ($current -ne $Root) {
        if (Test-Path -LiteralPath $current) {
            $item = Get-Item -LiteralPath $current -Force
            if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw ('拒绝清理链接路径：' + $current) }
            if (-not $item.PSIsContainer) { throw ('产物路径不是目录：' + $current) }
        }
        $current = Split-Path -Parent $current
    }
}

# Flutter 根目录仅加入已识别平台对应的路径，不枚举共享 build 下的其他目录。
function Get-JobsBuildCleanPlan {
    param([string]$Target)
    $root = Assert-JobsCleanDirectory $Target
    $pubspec = Join-Path $root 'pubspec.yaml'
    $paths = @()
    if (Test-Path -LiteralPath $pubspec) {
        if (!(Test-JobsCleanFlutter $pubspec)) { throw '当前层 pubspec.yaml 未明确声明 dependencies.flutter.sdk 为 flutter，未删除任何文件。' }
        $kind = 'Flutter'
        $android = Join-Path $root 'android'
        $modules = @(Get-JobsCleanAndroidModules $android)
        if ($modules.Count -gt 0) {
            $paths += @(Get-JobsCleanAndroidPaths $android $modules)
            $paths += Join-Path $root 'build/app'
        }
        $ohos = Join-Path $root 'ohos'
        if (Test-JobsCleanHarmony $ohos) {
            $paths += @(Get-JobsCleanHarmonyPaths $ohos)
            $paths += Join-Path $root 'build/ohos'
        }
    } elseif (Test-JobsCleanHarmony $root) {
        $kind = 'OpenHarmony'
        $paths += @(Get-JobsCleanHarmonyPaths $root)
    } else {
        $modules = @(Get-JobsCleanAndroidModules $root)
        if ($modules.Count -eq 0) { throw '未识别为当前层的 Flutter、Android 或 OpenHarmony 工程，未删除任何文件。' }
        $kind = 'Android'
        $paths += @(Get-JobsCleanAndroidPaths $root $modules)
    }
    $existing = @()
    foreach ($path in @($paths | Select-Object -Unique)) {
        Assert-JobsCleanPath $root $path
        if (Test-Path -LiteralPath $path) { $existing += $path }
    }
    [pscustomobject]@{ Root = $root; Kind = $kind; Paths = $existing }
}

# 不使用 Remove-Item -Recurse 穿过联接。产物内部的重解析项只删除链接本身。
function Remove-JobsBuildTree {
    param([string]$Path)
    $item = Get-Item -LiteralPath $Path -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        if ($item.PSIsContainer) { [IO.Directory]::Delete($item.FullName) }
        else { [IO.File]::Delete($item.FullName) }
        return
    }
    if ($item.PSIsContainer) {
        foreach ($child in Get-ChildItem -LiteralPath $Path -Force) { Remove-JobsBuildTree $child.FullName }
        [IO.Directory]::Delete($item.FullName)
    } else {
        $item.IsReadOnly = $false
        [IO.File]::Delete($item.FullName)
    }
}

# 颜色仅作用于终端，重定向降级为纯文本。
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

# 单独读取清理确认词。
function Read-JobsActionPrompt {
    param([string]$Prompt)
    Write-JobsActionLine ($Prompt + '：') Red -NoNewline
    return (Read-Host)
}

# 输入结束或重定向都不代表用户确认，空格也算输入。
function Read-JobsActionLine {
    if ([Console]::IsInputRedirected) { return $null }
    return [Console]::ReadLine()
}

# 只对确认后再次核实的完整清单执行删除。
function Invoke-JobsBuildCleanAction {
    param([string]$Directory)
    $title = $env:JOBS_CONTEXT_MENU_TITLE
    if ([string]::IsNullOrWhiteSpace($title)) { $title = '🧯 清理 Android / OpenHarmony 构建产物' }
    Write-JobsActionLine $title Green
    Write-JobsActionLine ('当前工程 ' + $Directory) Green
    Write-JobsActionLine '只列出 Android 和 OpenHarmony 平台的工程内产物。输入 CLEAN 才会删除，删除无法撤销。' Green
    Write-JobsActionLine '保留源码、依赖、锁文件、其它平台产物、Flutter 共享目录和全局缓存。' Green
    do {
        Write-JobsActionLine '按回车继续，Ctrl+C 取消：' Red -NoNewline
        $answer = Read-JobsActionLine
        if ($null -eq $answer) { return }
    } while ($answer.Length -gt 0)
    $plan = Get-JobsBuildCleanPlan $Directory
    Write-Host ('工程类型：' + $plan.Kind)
    Write-Host ('工程目录：' + $plan.Root)
    if ($plan.Paths.Count -eq 0) { Write-Host '没有可清理的构建产物。'; return }
    Write-Host '将删除以下工程内的构建产物（请先停止正在进行的构建）：'
    foreach ($path in $plan.Paths) { Write-Host ('  ' + $path) }
    $confirmation = Read-JobsActionPrompt '输入全大写 CLEAN 并回车确认清理，其它输入或输入结束取消'
    if (-not [string]::Equals($confirmation, 'CLEAN', [StringComparison]::Ordinal)) {
        Write-Host '已取消，未删除任何文件。'
        return
    }
    # 确认后重新识别；工程或清理清单发生变化时要求重新运行。
    $fresh = Get-JobsBuildCleanPlan $plan.Root
    if ($fresh.Kind -cne $plan.Kind -or ($fresh.Paths -join "`n") -cne ($plan.Paths -join "`n")) { throw '工程或清理范围已变化，请重新运行。' }
    foreach ($path in $plan.Paths) {
        Assert-JobsCleanPath $plan.Root $path
        Remove-JobsBuildTree $path
    }
    Write-JobsActionLine '构建产物清理完成。源码、锁文件、依赖与全局缓存保留。' Green
}

# 独立菜单只向清理流程传递当前目标。
function Invoke-JobsFeature {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Target)
    Invoke-JobsBuildCleanAction -Directory (Resolve-JobsTarget $Target)
}

Export-ModuleMember -Function Invoke-JobsFeature
