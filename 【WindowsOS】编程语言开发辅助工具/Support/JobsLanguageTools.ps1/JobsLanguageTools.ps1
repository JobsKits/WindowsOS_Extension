#requires -Version 5.1
<#
JobsLanguageTools.ps1 | 在选中的工程根目录执行一个已登记的命令。
仅用于可信工程。空回车开始，Ctrl+C 取消。清理另需全大写 YES。
-Plan 只核对动作与目录。独立体检不执行工程的构建脚本，也不主动安装工具。
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Action,
    [Parameter(Mandatory)][string]$ProjectPath,
    [string]$ContextMenuTitle,
    [switch]$Plan
)

$script:Actions = @{
    rust   = 'doctor fetch check build release run test fmt clippy doc clean'
    java   = 'doctor deps build run test clean'
    go     = 'doctor deps build run test vet fmt tidy'
    cpp    = 'doctor configure build release run test clean'
    c      = 'doctor configure build release run test clean'
    ruby   = 'doctor deps check run test tasks'
    python = 'doctor venv deps check run test build'
}
$Kind, $Operation = $Action -csplit '-', 2
$script:LogFile = $null
$script:Root = $null
$script:Code = 0
$script:Manager = ''
$script:WindowsHost = [IO.Path]::DirectorySeparatorChar -eq '\'

# 日志不保留外部版本命令携带的控制序列。
function Write-JobsMessage {
    param([string]$Text, [string]$Color = '', [switch]$Prompt)
    $Text = $Text -replace '\x1b\[[0-?]*[ -/]*[@-~]', ''
    $plain = [Console]::IsOutputRedirected -or $Host.Name -ne 'ConsoleHost' -or
        $null -ne [Environment]::GetEnvironmentVariable('NO_COLOR') -or
        $env:TERM -eq 'dumb' -or $env:PLAIN_OUTPUT -eq '1' -or $env:IS_SOURCETREE_RUNTIME -eq '1'
    if ($plain -or !$Color) {
        Write-Host $Text -NoNewline:$Prompt
    } elseif ($Host.UI.PSObject.Properties['SupportsVirtualTerminal'] -and $Host.UI.SupportsVirtualTerminal) {
        $style = switch ($Color) { Red { '1;31' } Yellow { '1;33' } default { '1;32' } }
        Write-Host ("$([char]27)[$($style)m$Text$([char]27)[0m") -NoNewline:$Prompt
    } else {
        Write-Host $Text -NoNewline:$Prompt -ForegroundColor $Color
    }
    if ($script:LogFile -and !$Prompt) {
        [IO.File]::AppendAllText($script:LogFile, $Text + [Environment]::NewLine, [Text.UTF8Encoding]::new($false))
    }
}

# 保留实际失败码，统一在出口打印结果。
function Stop-JobsAction {
    param([string]$Text, [int]$Code = 1)
    $script:Code = $Code
    throw $Text
}

# 先拒绝未登记的动作，业务只接受空回车。
function Show-JobsIntroduction {
    $title = if ($ContextMenuTitle) { $ContextMenuTitle } else { '编程语言开发辅助工具' }
    Write-JobsMessage $title Green
    Write-JobsMessage "操作 $Action   工程 $ProjectPath" Green
    if ($Action -cnotmatch '^[a-z]+-[a-z]+$' -or !$script:Actions.ContainsKey($Kind) -or
        $Operation -cnotin ($script:Actions[$Kind] -split ' ')) {
        Stop-JobsAction '不支持的动作。' 64
    }
    if ($Plan) { return }
    if ($Operation -eq 'doctor') {
        Write-JobsMessage '检查本地命令和版本，不主动安装、不构建、不运行工程。' Green
    } else {
        Write-JobsMessage '仅用于可信项目。可能通过 WinGet、版本管理器或包管理器补齐工具，执行项目脚本、更新依赖或写入产物。' Green
        if ($Operation -eq 'clean') { Write-JobsMessage '清理会删除构建产物，执行前还需确认。' Green }
        if ($Action -eq 'go-tidy') { Write-JobsMessage '整理依赖会更新 go.mod 和 go.sum。' Green }
    }
    Write-JobsMessage '状态日志写入系统临时目录。原生命令在当前终端输出，Ctrl+C 停止。' Green
    do {
        Write-JobsMessage '按空回车继续，Ctrl+C 取消。' Red -Prompt
        $answer = [Console]::ReadLine()
        if ($null -eq $answer) { Stop-JobsAction '已取消。' 130 }
    } until ($answer.Length -eq 0)
}

# 标志文件不得通过重解析点跳到其它位置。
function Test-JobsFile([string]$Name) {
    $file = Join-Path $script:Root $Name
    return [IO.File]::Exists($file) -and !([IO.File]::GetAttributes($file) -band [IO.FileAttributes]::ReparsePoint)
}

# 只读与 Explorer 一致的 128 KiB 声明片段。
function Read-JobsMarker([string]$Name) {
    $file = [IO.File]::OpenRead((Join-Path $script:Root $Name))
    try {
        $bytes = [byte[]]::new(131072)
        $n = $file.Read($bytes, 0, $bytes.Length)
        $text = [Text.Encoding]::UTF8.GetString($bytes, 0, $n).TrimStart([char]0xFEFF)
    } finally { $file.Dispose() }

    # 与 Explorer 一样，保留引号中的 URL 和井号，去掉行注释及块注释。
    $quoted = '"(?:\\.|[^"\\])*(?:"|\z)'
    if ($Name -eq 'CMakeLists.txt') {
        $pattern = '(?<literal>' + $quoted + ')|(?s:#\[(?<level>=*)\[.*?(?:\]\k<level>\]|\z))|#[^\n]*'
    } else {
        $pattern = '(?<literal>' + $quoted + '|''(?:\\.|[^''\\])*(?:''|\z))|(?s:/\*.*?(?:\*/|\z))|//[^\n]*'
    }
    return [regex]::Replace($text, $pattern, {
        param($item)
        if ($item.Groups['literal'].Success) { return $item.Value }
        return ' '
    })
}

# 排除 Android Gradle，识别 Java 插件或源码目录。
function Test-JobsGradle {
    $scripts = ''
    foreach ($marker in 'build.gradle','build.gradle.kts') {
        if (Test-JobsFile $marker) { $scripts += (Read-JobsMarker $marker) + "`n" }
    }
    if (!$scripts -or $scripts -cmatch 'com\.android\.|libs\.plugins\.android\.' -or
        (Test-JobsFile 'src/main/AndroidManifest.xml')) { return $false }
    $java = Join-Path $script:Root 'src/main/java'
    if ([IO.Directory]::Exists($java)) {
        Assert-JobsDirectory 'src/main/java'
        return $true
    }

    # 按声明识别 Groovy/Kotlin 插件。字符串里的示例和 task 名不视为插件。
    $last = $previous = ''
    $tokens = '[\n;{}]|"[^"]*"|''[^'']*''|`[^`]*`|[^\s;{}():"''`]+'
    foreach ($token in [regex]::Matches($scripts, $tokens)) {
        $value = $token.Value
        if ($value -cmatch '^[\n;{}]$') { $last = ''; continue }
        if ($value -cmatch '^["''`]') {
            $plugin = $value.Substring(1,$value.Length-2)
            if ($plugin -cin 'java','java-library','application' -and
                ($last -ceq 'id' -or ($last -ceq 'plugin' -and $previous -ceq 'apply') -or
                (!$last -and $value[0] -eq [char]96))) { return $true }
            $last = 'quoted'
            continue
        }
        if (!$last -and $value -cin 'java','application' -and
            $scripts.Substring($token.Index + $token.Length) -cmatch '^[ \t\r]*(?:[\n;}]|\z)') { return $true }
        $previous = $last
        $last = $value
    }
    return $false
}

# C 与 C++ 各自需要语言声明或源码依据。
function Test-JobsCMake {
    if (!(Test-JobsFile CMakeLists.txt)) { return $false }
    $lang = if ($Kind -eq 'c') { 'C' } else { 'CXX' }
    $suffix = if ($Kind -eq 'c') { '\.c' } else { '\.(cpp|cc|cxx)' }
    $text = Read-JobsMarker CMakeLists.txt
    if ($text -match ($suffix + '(?=[\s";)]|\z)')) { return $true }
    foreach ($declaration in [regex]::Matches($text, '(?i)(?:^|[\s)])(project|enable_language)\s*\(([^)]*)\)')) {
        # project(C) 的首参只是工程名，跳过版本、说明与网址的参数。
        $skip = $declaration.Groups[1].Value -eq 'project'
        foreach ($token in [regex]::Matches($declaration.Groups[2].Value, '"[^"]*"|\S+')) {
            if (!$skip -and $token.Value -eq $lang) { return $true }
            $skip = $token.Value -in 'DESCRIPTION','HOMEPAGE_URL','VERSION'
        }
    }
    foreach ($dir in $script:Root,(Join-Path $script:Root 'src')) {
        if (![IO.Directory]::Exists($dir) -or ([IO.File]::GetAttributes($dir) -band [IO.FileAttributes]::ReparsePoint)) { continue }
        $count = 0
        foreach ($entry in [IO.Directory]::EnumerateFiles($dir)) {
            if ([IO.File]::GetAttributes($entry) -band [IO.FileAttributes]::ReparsePoint) { continue }
            if ([IO.Path]::GetFileName($entry) -match ('.' + $suffix + '$')) { return $true }
            if (++$count -ge 4096) { break }
        }
    }
    return $false
}

# 只复核当前动作所属语言。
function Test-JobsProject {
    switch ($Kind) {
        rust { return Test-JobsFile Cargo.toml }
        go { return Test-JobsFile go.mod }
        java {
            if (Test-JobsFile pom.xml) { $script:Manager = 'mvn'; return $true }
            if (Test-JobsGradle) { $script:Manager = 'gradle'; return $true }
        }
        ruby { return (Test-JobsFile Gemfile) -or (Test-JobsFile Rakefile) }
        python { return (Test-JobsFile pyproject.toml) -or (Test-JobsFile setup.py) -or (Test-JobsFile requirements.txt) -or (Test-JobsFile Pipfile) }
        { $_ -in 'cpp','c' } { return Test-JobsCMake }
    }
    return $false
}

# 创建独立状态日志，清理动作需要终端二次确认。
function Initialize-JobsSession {
    $script:LogFile = Join-Path ([IO.Path]::GetTempPath()) ('JobsLanguageTools-' + [guid]::NewGuid().ToString('N') + '.log')
    Write-JobsMessage "执行脚本 $PSCommandPath"
    Write-JobsMessage "状态日志 $script:LogFile"
    Write-JobsMessage "操作 $Action  工程 $script:Root"
    if ($Operation -eq 'clean') {
        Write-JobsMessage "即将清理 $script:Root 的 $Kind 构建产物，实际范围由构建配置决定。"
        if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { Stop-JobsAction '清理需要交互终端。' 130 }
        Write-JobsMessage '输入全大写 YES 确认，直接回车或其它输入均取消。' Red -Prompt
        if (![string]::Equals([Console]::ReadLine(), 'YES', [StringComparison]::Ordinal)) { Stop-JobsAction '已取消。' 130 }
    }
    if ($script:WindowsHost) { Update-JobsToolPath }
}

# 补充工具链路径，限制在当前进程。
function Update-JobsToolPath([switch]$AfterInstall) {
    if ($AfterInstall) {
        # WinGet 的子进程无法把新工具路径传回父进程，只在本次会话重读。
        foreach ($scope in 'Machine','User') {
            foreach ($key in 'JAVA_HOME','CARGO_HOME','GOROOT') {
                $value = [Environment]::GetEnvironmentVariable($key,$scope)
                if ($value -and ![Environment]::GetEnvironmentVariable($key)) {
                    [Environment]::SetEnvironmentVariable($key,$value)
                }
            }
            $paths = [Environment]::GetEnvironmentVariable('Path',$scope)
            if ($paths) { $env:PATH += ';' + [Environment]::ExpandEnvironmentVariables($paths) }
        }
    }
    foreach ($base in $env:CARGO_HOME, "$env:USERPROFILE\.cargo", $env:JAVA_HOME, $env:GOROOT, "$env:ProgramFiles\Go", "$env:ProgramFiles\CMake") {
        if ($base -and [IO.Directory]::Exists("$base\bin") -and "$base\bin" -notin ($env:PATH -split ';')) {
            $env:PATH += ";$base\bin"
        }
    }
}

# 不拼接 Shell 命令。所有项目路径都通过工作目录或独立参数传递。
function Invoke-JobsCommand {
    param([string]$Tool, [string[]]$Arguments = @())
    Write-JobsMessage ("→ " + (@($Tool) + $Arguments -join ' '))
    & $Tool @Arguments
    $result = $LASTEXITCODE
    if ($result -ne 0) { Stop-JobsAction "$Tool 执行失败，退出码 $result" $result }
}

# 只重试工具准备期间确认的临时网络错误。
function Invoke-JobsAcquisition {
    param([string]$Tool, [string[]]$Arguments)
    $delay = 2
    $attempt = 0
    $ErrorActionPreference = 'Continue'
    while ($true) {
        $attempt++
        Write-JobsMessage "准备工具 · 第 $attempt 次  $Tool"
        $transient = $false
        $blocked = $false
        & $Tool @Arguments 2>&1 | ForEach-Object {
            $line = "$_"
            Write-Host $line
            if ($line -match 'time(d)? ?out|ECONNRESET|EAI_AGAIN|could not resolve|connection (failed|refused|reset)|unable to connect|temporary failure|HTTP\D*(429|50[234])|network is unreachable|failed to download|0x80072ee[27]|连接超时|网络不可达') { $transient = $true }
            if ($line -match 'permission denied|no space left|access denied|unauthorized|forbidden|authenticat|licen[cs]e|checksum|not supported|拒绝访问|权限不足|磁盘空间不足|许可协议') { $blocked = $true }
        }
        $result = $LASTEXITCODE
        if ($result -eq 0) { return }
        if ($blocked -or !$transient -or $result -in 130,143,-1073741510) {
            Stop-JobsAction "无法准备 $Tool，退出码 $result。请检查版本、权限或工具来源。" $result
        }
        Write-JobsMessage "下载中断，$delay 秒后重试。按 Ctrl+C 停止。"
        Start-Sleep -Seconds $delay
        $delay = [Math]::Min(60, $delay * 2)
    }
}

# 仅在命令成功且版本非空时视为可用。
function Test-JobsVersion {
    param([string]$Tool, [string[]]$Arguments = @('--version'))
    $ErrorActionPreference = 'Continue'
    try {
        $version = @(& $Tool @Arguments 2>&1)
        if ($LASTEXITCODE -ne 0 -or !$version.Count) { return $false }
        $line = $version | Where-Object { "$_".Trim() } | Select-Object -First 1
        if (!$line) { return $false }
        Write-JobsMessage "✔ $Tool  $line" Green
        return $true
    } catch { return $false }
}

# 商店占位符可能排在真实解释器前，先过滤再取第一个匹配。
function Find-JobsTool([string]$Name) {
    $cmd = Get-Command -Name $Name -All -CommandType Application -ErrorAction SilentlyContinue |
        Where-Object { $_.Source -notmatch '\\WindowsApps\\python(3)?\.exe$' } | Select-Object -First 1
    if ($cmd) { return $cmd.Source }
}

# 体检只读。业务缺少命令时按明确的包映射准备并复检。
function Require-JobsTool {
    param([string]$Name, [string]$Package = '', [string[]]$Arguments = @('--version'))
    $tool = Find-JobsTool $Name
    if ($tool) {
        if (Test-JobsVersion $tool $Arguments) { return $tool }
        Stop-JobsAction "已有 $tool 无法正常运行，请检查项目指定的版本和安装状态。"
    }
    if ($Package -and $Operation -ne 'doctor' -and $script:WindowsHost) {
        $winget = Find-JobsTool winget
        if ($winget -and (Test-JobsVersion $winget)) {
            Invoke-JobsAcquisition $winget @('install','--id',$Package,'--exact','--source','winget','--no-upgrade')
            Update-JobsToolPath -AfterInstall
            $tool = Find-JobsTool $Name
            if ($tool -and (Test-JobsVersion $tool $Arguments)) { return $tool }
        }
    }
    Stop-JobsAction "未找到可用的 $Name。请检查 PATH、工具版本和安装状态。"
}

# 只接受本次候选列表中的单个入口。
function Select-JobsTarget([string[]]$Targets) {
    if (!$Targets.Count) { Stop-JobsAction '没有可运行的入口。' }
    if ($Targets.Count -eq 1) { return $Targets[0] }
    $fzf = Require-JobsTool fzf 'junegunn.fzf'
    $env:FZF_DEFAULT_OPTS = ''
    $env:FZF_DEFAULT_OPTS_FILE = if ($script:WindowsHost) { 'NUL' } else { '/dev/null' }
    $OutputEncoding = [Text.UTF8Encoding]::new($false)
    $previousEncoding = [Console]::OutputEncoding
    try {
        # Windows PowerShell 5.1 分别使用管道编码和控制台输出编码。
        if ($script:WindowsHost) { [Console]::OutputEncoding = $OutputEncoding }
        $target = $Targets | & $fzf --no-multi --height=50% --layout=reverse
    } finally {
        if ($script:WindowsHost) { [Console]::OutputEncoding = $previousEncoding }
    }
    if ($LASTEXITCODE -ne 0 -or !$target -or $target -cnotin $Targets) { Stop-JobsAction '已取消。' 130 }
    return $target
}


# 普通资源管理器会话通常不在开发者命令提示符内。
function Test-JobsVisualCpp([string]$Target) {
    $base = [Environment]::GetFolderPath('ProgramFilesX86')
    if (!$base) { return $false }
    $vswhere = Join-Path $base 'Microsoft Visual Studio/Installer/vswhere.exe'
    if (!(Test-Path -LiteralPath $vswhere -PathType Leaf)) { return $false }
    $component = if ($Target -match '^(arm64|aarch64)') { 'ARM64' } else { 'x86.x64' }
    $location = & $vswhere -latest -products '*' -requires "Microsoft.VisualStudio.Component.VC.Tools.$component" -property installationPath
    if ($LASTEXITCODE -ne 0 -or !$location) { return $false }
    Write-JobsMessage "✔ Visual C++ 工具 $location" Green
    return $true
}

# 检查 Rust 默认链接工具，尊重显式指定的目标和链接器。工程内部配置由 Cargo 解析。
function Test-JobsRustLinker([string]$Rustc) {
    $target = $env:CARGO_BUILD_TARGET
    if (!$target) {
        $version = & $Rustc -vV
        $line = $version | Where-Object { $_ -match '^host:\s+' } | Select-Object -First 1
        if ($LASTEXITCODE -ne 0 -or !$line) { return $false }
        $target = $line -replace '^host:\s+', ''
    }
    if ($target -notmatch '^[\w-]+-windows-(msvc|gnu)$') {
        Write-JobsMessage '⚠ 非默认 Windows 目标，链接器由项目工具链检查。' Yellow
        return $true
    }
    $key = 'CARGO_TARGET_' + $target.ToUpperInvariant().Replace('-','_') + '_LINKER'
    $custom = [Environment]::GetEnvironmentVariable($key)
    if ($custom) {
        $tool = Find-JobsTool $custom
        if (!$tool) { return $false }
        Write-JobsMessage "✔ $key  $tool" Green
        return $true
    }
    if ($target.EndsWith('-msvc')) {
        if (Test-JobsVisualCpp $target) { return $true }
        $link = Find-JobsTool 'link.exe'
        return $link -and (Test-JobsVersion $link @('/?'))
    }
    $sysroot = & $Rustc --print sysroot
    if ($LASTEXITCODE -eq 0 -and $sysroot) {
        $bundled = Join-Path $sysroot "lib/rustlib/$target/bin/gcc.exe"
        if ([IO.File]::Exists($bundled) -and (Test-JobsVersion $bundled)) { return $true }
    }
    $gcc = Find-JobsTool gcc
    return $gcc -and (Test-JobsVersion $gcc)
}

# 根据动作检查 Rust 工具链及附加组件。
function Invoke-JobsRust {
    if ($Operation -eq 'doctor') {
        $env:RUSTUP_AUTO_INSTALL = '0'
    } elseif (($rustup = Find-JobsTool rustup) -and !(Test-JobsVersion 'rustc')) {
        Invoke-JobsAcquisition $rustup @('toolchain','install')
    }
    $cargo = Require-JobsTool cargo 'Rustlang.Rustup'
    $rustc = Require-JobsTool rustc 'Rustlang.Rustup'
    $missing = @()
    if ($script:WindowsHost -and $Operation -in 'doctor','build','release','test','run' -and !(Test-JobsRustLinker $rustc)) {
        if ($Operation -eq 'doctor') { $missing += 'Rust 链接器（MSVC 桌面开发组件或 GNU 工具链）' }
        else { Write-JobsMessage '⚠ 未检测到默认链接工具，继续由 Cargo 核实项目的链接配置。' Yellow }
    }
    foreach ($component in 'fmt','clippy') {
        if ($Operation -notin 'doctor',$component) { continue }
        $version = @($component,'--version')
        if (Test-JobsVersion $cargo $version) { continue }
        $package = if ($component -eq 'fmt') { 'rustfmt' } else { 'clippy' }
        $rustup = Find-JobsTool rustup
        if ($Operation -ne 'doctor' -and $rustup) {
            Invoke-JobsAcquisition $rustup @('component','add',$package)
            if (Test-JobsVersion $cargo $version) { continue }
        }
        $missing += $package
    }
    if ($missing.Count) { Stop-JobsAction ('缺少工具组件 ' + ($missing -join ', ')) }
    switch ($Operation) {
        doctor { return }
        release { Invoke-JobsCommand $cargo @('build','--release') }
        doc { Invoke-JobsCommand $cargo @('doc','--no-deps') }
        fmt { Invoke-JobsCommand $cargo @('fmt','--all','--','--check') }
        clippy { Invoke-JobsCommand $cargo @('clippy','--all-targets') }
        default { Invoke-JobsCommand $cargo @($Operation) }
    }
}

# 优先使用工程声明的构建工具和版本。
function Invoke-JobsJava {
    $null = Require-JobsTool java 'Microsoft.OpenJDK.21' @('-version')
    $null = Require-JobsTool javac 'Microsoft.OpenJDK.21' @('-version')
    $wrapper = if ($script:Manager -eq 'mvn') { 'mvnw.cmd' } else { 'gradlew.bat' }
    if (Test-JobsFile $wrapper) {
        $tool = ".\$wrapper"
        if ((Get-Item -LiteralPath $tool).Length -eq 0) { Stop-JobsAction "$wrapper 为空。" }
        if ($Operation -eq 'doctor') {
            Write-JobsMessage "发现 $wrapper。实际版本在业务执行前核验，体检不运行项目脚本。"
            return
        }
        Invoke-JobsAcquisition $tool @('--version')
    } else {
        if (!(Find-JobsTool $script:Manager)) { Stop-JobsAction "请安装 $script:Manager 或提供工程自带的 $wrapper。" }
        $tool = Require-JobsTool $script:Manager
    }
    switch ("$script:Manager-$Operation") {
        'mvn-doctor' { return }
        'gradle-doctor' { return }
        'mvn-deps' { Invoke-JobsCommand $tool @('dependency:resolve') }
        'mvn-build' { Invoke-JobsCommand $tool @('package') }
        'mvn-run' { Invoke-JobsCommand $tool @('compile','exec:java') }
        'gradle-deps' { Invoke-JobsCommand $tool @('dependencies') }
        default { Invoke-JobsCommand $tool @($Operation) }
    }
}

# 独立体检限定本地工具链，验证 gofmt 也能运行。
function Invoke-JobsGo {
    if ($Operation -eq 'doctor') { $env:GOTOOLCHAIN = 'local' }
    $go = Find-JobsTool go
    if ($go -and $Operation -ne 'doctor') {
        Invoke-JobsAcquisition $go @('version')
    } else {
        $go = Require-JobsTool go 'GoLang.Go' @('version')
    }
    switch ($Operation) {
        doctor {
            $gofmt = Find-JobsTool gofmt
            if (!$gofmt) { Stop-JobsAction '缺少 gofmt。' }
            $sample = @('package health' | & $gofmt)
            if ($LASTEXITCODE -ne 0 -or $sample.Count -ne 1 -or $sample[0] -cne 'package health') {
                Stop-JobsAction 'gofmt 未通过格式化自检。'
            }
            Write-JobsMessage '✔ gofmt' Green
        }
        deps { Invoke-JobsCommand $go @('mod','download') }
        tidy { Invoke-JobsCommand $go @('mod','tidy') }
        run { Invoke-JobsCommand $go @('run','.') }
        fmt {
            $gofmt = Find-JobsTool gofmt
            if (!$gofmt) { Stop-JobsAction '缺少 gofmt，请检查 Go 安装目录及 PATH。' }
            Invoke-JobsCommand $gofmt @('-l','.')
        }
        default { Invoke-JobsCommand $go @($Operation,'./...') }
    }
}

# 逐层核实工程内路径。
function Assert-JobsDirectory([string]$Name) {
    $current = $script:Root
    foreach ($segment in $Name -split '[/\\]') {
        $current = Join-Path $current $segment
        if (Test-Path -LiteralPath $current) {
            if ([IO.File]::GetAttributes($current) -band [IO.FileAttributes]::ReparsePoint) {
                Stop-JobsAction "拒绝使用重解析点 $current"
            }
        }
    }
}

# 仅执行本次构建目录中 File API 返回的 Debug 目标。
function Start-JobsCMakeProgram([string]$Directory) {
    $reply = Join-Path $Directory '.cmake/api/v1/reply'
    $indexFile = Get-ChildItem -LiteralPath $reply -Filter 'index-*.json' -File | Sort-Object Name -Descending | Select-Object -First 1
    if (!$indexFile) { Stop-JobsAction '未收到 CMake File API 的索引。' }
    $index = Get-Content -LiteralPath $indexFile.FullName -Encoding UTF8 -Raw | ConvertFrom-Json
    $modelName = $index.reply.'codemodel-v2'.jsonFile
    if ($modelName -notmatch '^codemodel-[^/\\:]+\.json$') { Stop-JobsAction 'CMake 未返回可用的目标清单。' }
    $model = Get-Content -LiteralPath (Join-Path $reply $modelName) -Encoding UTF8 -Raw | ConvertFrom-Json
    $programs = @()
    foreach ($configuration in $model.configurations) {
        if ($configuration.name -notin 'Debug','') { continue }
        foreach ($target in $configuration.targets) {
            if ($target.jsonFile -notmatch '^target-[^/\\:]+\.json$') { continue }
            $data = Get-Content -LiteralPath (Join-Path $reply $target.jsonFile) -Encoding UTF8 -Raw | ConvertFrom-Json
            if ($data.type -ne 'EXECUTABLE' -or !$data.artifacts) { continue }
            $binary = $data.artifacts[0].path
            if ([IO.Path]::IsPathRooted($binary) -or $binary -match '(^|[/\\])\.\.([/\\]|$)|:') { continue }
            if ($script:WindowsHost -and $binary -notmatch '\.exe$') { continue }
            $name = "$Directory/$binary"
            Assert-JobsDirectory $name
            if (Test-JobsFile $name) { $programs += $name }
        }
    }
    $choice = Select-JobsTarget $programs
    Invoke-JobsCommand (Join-Path $script:Root $choice)
}

# 两种语言共用构建目录，清理前核对源目录。
function Invoke-JobsCMake {
    $cmake = Require-JobsTool cmake 'Kitware.CMake'
    $config = if ($Operation -eq 'release') { 'Release' } else { 'Debug' }
    $dir = 'build/jobs-' + $config.ToLowerInvariant()
    if ($Operation -in 'doctor','test') { $ctest = Require-JobsTool ctest 'Kitware.CMake' }
    if ($Operation -eq 'doctor') {
        $candidates = if ($Kind -eq 'cpp') { @($env:CXX,'clang++','g++','cl') } else { @($env:CC,'clang','gcc','cl') }
        foreach ($name in $candidates) {
            if (!$name) { continue }
            $compiler = Find-JobsTool $name
            if (!$compiler) { continue }
            if ($name -eq 'cl') {
                if (Test-JobsVersion $compiler @('/?')) { return }
            } elseif (Test-JobsVersion $compiler) { return }
        }
        if (Test-JobsVisualCpp $env:PROCESSOR_ARCHITECTURE) { return }
        Stop-JobsAction '请安装 Visual Studio 的 C++ 桌面开发组件或可用的 Clang / GCC 工具链。'
    }
    if ($Operation -eq 'clean') {
        foreach ($type in 'Debug','Release') {
            $current = 'build/jobs-' + $type.ToLowerInvariant()
            Assert-JobsDirectory "$current/CMakeCache.txt"
            if (!(Test-JobsFile "$current/CMakeCache.txt")) { continue }
            $source = 'CMAKE_HOME_DIRECTORY:INTERNAL=' + $script:Root.Replace('\','/')
            if ((Get-Content -LiteralPath "$current/CMakeCache.txt" -Encoding UTF8) -contains $source) {
                Invoke-JobsCommand $cmake @('--build',$current,'--config',$type,'--target','clean')
            }
        }
        return
    }
    Assert-JobsDirectory "$dir/CMakeCache.txt"
    if ($Operation -eq 'run') {
        $query = "$dir/.cmake/api/v1/query"
        Assert-JobsDirectory "$query/codemodel-v2"
        $null = [IO.Directory]::CreateDirectory((Join-Path $script:Root $query))
        if (!(Test-JobsFile "$query/codemodel-v2")) {
            [IO.File]::Open((Join-Path $script:Root "$query/codemodel-v2"), [IO.FileMode]::CreateNew).Dispose()
        }
    }
    # 配置阶段实际探测生成器与编译器，支持不在 PATH 里的 Visual Studio 工具链。
    Invoke-JobsCommand $cmake @('-S','.','-B',$dir,"-DCMAKE_BUILD_TYPE=$config")
    if ($Operation -eq 'configure') { return }
    Invoke-JobsCommand $cmake @('--build',$dir,'--config',$config)
    if ($Operation -eq 'test') { Invoke-JobsCommand $ctest @('--test-dir',$dir,'-C','Debug','--output-on-failure','--no-tests=error') }
    if ($Operation -eq 'run') { Start-JobsCMakeProgram $dir }
}


# 有 Gemfile 时遵循项目的 Bundler 环境。
function Invoke-JobsRuby {
    $ruby = Require-JobsTool ruby 'RubyInstallerTeam.RubyWithDevKit.3.4'
    $bundler = $null
    if (Test-JobsFile Gemfile) {
        $bundler = Require-JobsTool bundle
        $env:BUNDLE_GEMFILE = Join-Path $script:Root 'Gemfile'
    } elseif ($Operation -in 'deps','check') {
        Stop-JobsAction '该工程没有 Gemfile，不能使用 Bundler 管理依赖。'
    }
    switch ($Operation) {
        doctor {
            if (Test-JobsFile Rakefile) { $null = Require-JobsTool rake }
            return
        }
        deps { Invoke-JobsCommand $bundler @('install'); return }
        check { Invoke-JobsCommand $bundler @('check'); return }
        run {
            $entries = @('main.rb','app.rb' | Where-Object { Test-JobsFile $_ })
            if (!$entries.Count) {
                $entries = @(Get-ChildItem -LiteralPath . -File -Filter '*.rb' | ForEach-Object { './' + $_.Name })
                if (Test-Path -LiteralPath 'bin' -PathType Container) {
                    $entries += @(Get-ChildItem -LiteralPath bin -File | ForEach-Object { 'bin/' + $_.Name })
                }
            }
            $choice = Select-JobsTarget $entries
            # Windows 的 bundle.bat 会经 cmd.exe 二次解释文件名，用 Ruby 原生载入同一 Bundler 环境。
            if ($bundler -and $bundler -match '\.(cmd|bat)$') { Invoke-JobsCommand $ruby @('-rbundler/setup','--',$choice) }
            elseif ($bundler) { Invoke-JobsCommand $bundler @('exec','ruby','--',$choice) }
            else { Invoke-JobsCommand $ruby @('--',$choice) }
            return
        }
    }
    if (Test-JobsFile Rakefile) {
        $tool = 'rake'
        $arguments = if ($Operation -eq 'tasks') { @('-T') } else { @('test') }
    } elseif ($Operation -eq 'test' -and (Test-Path -LiteralPath spec -PathType Container)) {
        $tool = 'rspec'
        $arguments = @()
    } else { Stop-JobsAction '请提供 Rakefile 或使用含 spec/ 的测试工程。' }
    if ($bundler) { Invoke-JobsCommand $bundler (@('exec',$tool) + $arguments) }
    else { Invoke-JobsCommand (Require-JobsTool $tool) $arguments }
}

# 工具模块用隔离模式，避免把工程里的 pip.py 或 build.py 当成工具。
function Require-JobsPythonModule([string]$Python, [string]$Module) {
    $version = @('-I','-m',$Module,'--version')
    if (Test-JobsVersion $Python $version) { return }
    if ($Operation -eq 'doctor') { Stop-JobsAction "请检查 $Python 的 $Module 模块。" }
    if ($Module -eq 'pip') {
        Invoke-JobsCommand $Python @('-I','-m','ensurepip')
    } else {
        Invoke-JobsAcquisition $Python @('-I','-m','pip','install',$Module)
    }
    if (!(Test-JobsVersion $Python $version)) { Stop-JobsAction "准备后仍不能运行 $Module。" }
}

# 体检与业务共用虚拟环境归属检查，仅业务允许创建目录。
function Invoke-JobsPython {
    $subdir = if ($script:WindowsHost) { '.venv/Scripts' } else { '.venv/bin' }
    $exe = if ($script:WindowsHost) { 'python.exe' } else { 'python' }
    $py = Join-Path $script:Root "$subdir/$exe"
    $venv = Join-Path $script:Root '.venv'
    Assert-JobsDirectory $subdir
    # Windows PowerShell 5.1 在含方括号的工程内可能误判相对路径。
    if ([IO.File]::Exists($venv)) { Stop-JobsAction '请检查 .venv，已有文件不会被覆盖。' }
    if (![IO.Directory]::Exists($venv)) {
        $base = if (Find-JobsTool python3) { 'python3' } else { 'python' }
        $system = Require-JobsTool $base 'Python.Python.3.13'
        if ($Operation -eq 'doctor') {
            Require-JobsPythonModule $system 'pip'
            return
        }
        Invoke-JobsCommand $system @('-I','-m','venv','.venv')
    }
    if (!(Test-JobsFile '.venv/pyvenv.cfg') -or !(Test-JobsVersion $py)) {
        Stop-JobsAction '请检查 .venv，已有目录不会被覆盖。'
    }
    Invoke-JobsCommand $py @('-I','-c',"import os,sys;sys.exit(sys.version_info.major!=3 or sys.prefix==sys.base_prefix or not os.path.samefile(sys.prefix,'.venv'))")
    if ($Operation -eq 'venv') { return }
    $env:VIRTUAL_ENV = $venv
    $env:PATH = (Join-Path $script:Root $subdir) + [IO.Path]::PathSeparator + $env:PATH
    if ($Operation -in 'doctor','deps','check','build') {
        Require-JobsPythonModule $py 'pip'
    }
    switch ($Operation) {
        doctor { return }
        deps {
            if (Test-JobsFile requirements.txt) { Invoke-JobsCommand $py @('-I','-m','pip','install','-r','requirements.txt') }
            elseif ((Test-JobsFile pyproject.toml) -or (Test-JobsFile setup.py)) { Invoke-JobsCommand $py @('-I','-m','pip','install','.') }
            else {
                Require-JobsPythonModule $py 'pipenv'
                $env:PIPENV_PIPFILE = Join-Path $script:Root 'Pipfile'
                Invoke-JobsCommand $py @('-I','-m','pipenv','install')
            }
        }
        check { Invoke-JobsCommand $py @('-I','-m','pip','check') }
        build {
            Require-JobsPythonModule $py 'build'
            Invoke-JobsCommand $py @('-I','-m','build')
        }
        test {
            if (Test-JobsVersion $py @('-m','pytest','--version')) { Invoke-JobsCommand $py @('-m','pytest') }
            elseif (Test-Path -LiteralPath 'tests' -PathType Container) { Invoke-JobsCommand $py @('-m','unittest','discover','-s','tests') }
            else { Invoke-JobsCommand $py @('-m','unittest','discover') }
        }
        run {
            $entries = @('main.py','app.py','__main__.py' | Where-Object { Test-JobsFile $_ })
            if (!$entries.Count) {
                $entries = @(Get-ChildItem -LiteralPath . -File -Filter '*.py' | Where-Object { $_.Name -ne 'setup.py' } | ForEach-Object { './' + $_.Name })
                if (Test-JobsFile 'src/main.py') { $entries += 'src/main.py' }
                foreach ($folder in Get-ChildItem -LiteralPath . -Directory) {
                    if (!(($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)) -and (Test-JobsFile "$($folder.Name)/__main__.py")) {
                        $entries += "./$($folder.Name)/__main__.py"
                    }
                }
            }
            $choice = Select-JobsTarget $entries
            Invoke-JobsCommand $py @($choice)
        }
    }
}

# 进入真实工程根目录，在派发命令前重新核对项目标志。
function Invoke-JobsLanguage {
    Show-JobsIntroduction
    $target = Get-Item -LiteralPath $ProjectPath -Force
    if ($target -isnot [IO.DirectoryInfo] -or ($target.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        Stop-JobsAction '请选择单个真实工程目录。' 66
    }
    $script:Root = $target.FullName
    Push-Location -LiteralPath $script:Root
    try {
        if (!(Test-JobsProject)) { Stop-JobsAction '工程标志已失效，或与所选语言不匹配。' 66 }
        if ($Plan) { Write-JobsMessage "已识别 $Action $script:Manager $script:Root"; return }
        Initialize-JobsSession
        switch ($Kind) {
            rust { Invoke-JobsRust }
            java { Invoke-JobsJava }
            go { Invoke-JobsGo }
            c { Invoke-JobsCMake }
            cpp { Invoke-JobsCMake }
            ruby { Invoke-JobsRuby }
            python { Invoke-JobsPython }
        }
        Write-JobsMessage "✔ $Action 已完成" Green
    } finally { Pop-Location }
}

# 恢复本次调用修改的进程环境并返回业务退出码。
function Main {
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $false
    $previous = @{}
    foreach ($name in 'PATH','JAVA_HOME','CARGO_HOME','GOROOT','RUSTUP_AUTO_INSTALL','GOTOOLCHAIN','VIRTUAL_ENV','PIPENV_PIPFILE','BUNDLE_GEMFILE','FZF_DEFAULT_OPTS','FZF_DEFAULT_OPTS_FILE') {
        $previous[$name] = [Environment]::GetEnvironmentVariable($name)
    }
    try {
        Invoke-JobsLanguage
    } catch {
        if (!$script:Code) { $script:Code = 1 }
        Write-JobsMessage "✖ $Action 停止，退出码 $script:Code。$($_.Exception.Message)" Red
    } finally {
        foreach ($name in $previous.Keys) { [Environment]::SetEnvironmentVariable($name, $previous[$name]) }
    }
    exit $script:Code
}

Main
