#requires -Version 5.1
# 在临时目录核验计划、工程边界与取消。使用当前 PowerShell，不安装、注册或启动工程。
$ErrorActionPreference = 'Stop'
$script:Checks = 0
$script:Entry = Join-Path $PSScriptRoot '../../【WindowsOS】编程语言开发辅助工具/Support/JobsLanguageTools.ps1/JobsLanguageTools.ps1'

# 确认调用结束后恢复工作目录，返回业务退出码。
function Assert-JobsOperation {
    param([int]$Expected, [string]$Action, [string]$Folder, [switch]$Cancel)
    $before = $PWD.Path
    $log = & $script:Entry -Action $Action -ProjectPath $Folder -Plan:(!$Cancel) *>&1
    if ($LASTEXITCODE -ne $Expected -or $before -cne $PWD.Path) {
        throw "期望 $Expected，实际 $LASTEXITCODE，工程 $Folder，操作 $Action。$log"
    }
    $script:Checks++
}

# 用临时项目逐项检查菜单白名单与识别条件。
function Test-JobsOperations {
    param([string]$Root)
    $child = Join-Path $Root 'src'
    $null = [IO.Directory]::CreateDirectory($child)
    foreach ($marker in 'Cargo.toml','go.mod','Gemfile','requirements.txt','pom.xml') {
        [IO.File]::WriteAllText((Join-Path $Root $marker), '')
    }
    $cmake = Join-Path $Root 'CMakeLists.txt'
    [IO.File]::WriteAllText($cmake, 'project(Demo LANGUAGES C CXX)')
    $operations = @{
        rust = 'doctor fetch check build release run test fmt clippy doc clean'
        java = 'doctor deps build run test clean'
        go = 'doctor deps build run test vet fmt tidy'
        cpp = 'doctor configure build release run test clean'
        c = 'doctor configure build release run test clean'
        ruby = 'doctor deps check run test tasks'
        python = 'doctor venv deps check run test build'
    }
    foreach ($language in $operations.Keys) {
        foreach ($op in ($operations[$language] -split ' ')) {
            Assert-JobsOperation 0 "$language-$op" $Root
        }
        Assert-JobsOperation 66 "$language-doctor" $child
    }
    Assert-JobsOperation 64 'rust-run;date' $Root
    Assert-JobsOperation 64 'python-clean' $Root
    Assert-JobsOperation 66 'rust-run' (Join-Path $Root 'Cargo.toml')
    [IO.File]::WriteAllText($cmake, 'project(C) #[[enable_language(CXX)]]')
    Assert-JobsOperation 66 'cpp-run' $Root
    Assert-JobsOperation 66 'c-run' $Root
    [IO.File]::WriteAllText($cmake, "#[=[`nproject(Foo LANGUAGES CXX)`nmain.c`n]=]`nproject(Bar DESCRIPTION C LANGUAGES NONE)")
    Assert-JobsOperation 66 'cpp-run' $Root
    Assert-JobsOperation 66 'c-run' $Root
    [IO.File]::WriteAllText($cmake, 'project("lib#1" LANGUAGES C)')
    Assert-JobsOperation 0 'c-run' $Root
    [IO.File]::WriteAllText((Join-Path $child 'demo.CPP'), '')
    Assert-JobsOperation 0 'cpp-run' $Root
    [IO.File]::Delete((Join-Path $Root 'pom.xml'))
    $gradle = Join-Path $Root 'build.gradle.kts'
    [IO.File]::WriteAllText($gradle, 'plugins { id("application") }')
    Assert-JobsOperation 0 'java-build' $Root
    [IO.File]::WriteAllText($gradle, 'plugins { id("com.android.application") }')
    Assert-JobsOperation 66 'java-build' $Root
    [IO.File]::WriteAllText($gradle, 'println "id ''java''"')
    Assert-JobsOperation 66 'java-build' $Root
    [IO.File]::WriteAllText($gradle, 'val url = "https://example.org"; plugins { java }')
    Assert-JobsOperation 0 'java-build' $Root
    $original = [Console]::In
    $reader = [IO.StringReader]::new((' ' + [Environment]::NewLine + 'no' + [Environment]::NewLine))
    try {
        [Console]::SetIn($reader)
        Assert-JobsOperation 130 'rust-build' $Root -Cancel
        Assert-JobsOperation 130 'rust-test' $Root -Cancel
    } finally {
        [Console]::SetIn($original)
        $reader.Dispose()
    }
}

# 只导入受测分支，用工具桩记录参数，不运行解释器或安装工具。
function Test-JobsTools([string]$Root) {
    $script:Root = $Root
    $script:WindowsHost = $true
    $entry = [scriptblock]::Create((Get-Content -LiteralPath $script:Entry -Raw -Encoding UTF8))
    $functions = $entry.Ast.FindAll({
        param($node)
        $node -is [Management.Automation.Language.FunctionDefinitionAst] -and
            $node.Name -in 'Test-JobsFile','Assert-JobsDirectory','Stop-JobsAction','Require-JobsPythonModule','Invoke-JobsPython',
                'Test-JobsRustLinker','Invoke-JobsGo'
    }, $false)
    foreach ($definition in $functions) { . ([scriptblock]::Create($definition.Extent.Text)) }

    $calls = [Collections.Generic.List[string]]::new()
    function Test-JobsVersion($tool, $arguments) {
        $calls.Add("probe $arguments")
        return !($missingBuild -and ($arguments -join ' ') -eq '-I -m build --version')
    }
    function Invoke-JobsAcquisition($tool, $arguments) { $calls.Add("prepare $arguments") }
    function Invoke-JobsCommand($tool, $arguments) { $calls.Add("run $arguments") }
    function Write-JobsMessage($text) { $calls.Add($text) }
    function Test-JobsVisualCpp($target) { return $hasVisualCpp }
    function Find-JobsTool($name) {
        if ($name -eq 'gofmt') { return 'Invoke-FakeFormat' }
        if ($name -eq 'gcc' -and $hasGcc) { return 'gcc' }
        if ($name -eq 'custom.exe') { return $name }
    }
    function Require-JobsTool($name) { return $name }
    function Invoke-FakeFormat { process { $script:LASTEXITCODE = 0; if (!$broken) { $_ } } }
    function Invoke-FakeRust {
        $script:LASTEXITCODE = 0
        if ($args[0] -eq '-vV') { return 'host: x86_64-pc-windows-msvc' }
        return $Root
    }

    $previous = @{}
    foreach ($key in 'PATH','VIRTUAL_ENV','GOTOOLCHAIN','CARGO_BUILD_TARGET',
             'CARGO_TARGET_X86_64_PC_WINDOWS_MSVC_LINKER','CARGO_TARGET_X86_64_PC_WINDOWS_GNU_LINKER') {
        $previous[$key] = [Environment]::GetEnvironmentVariable($key)
    }
    foreach ($name in 'build.py','pip.py') { [IO.File]::WriteAllText((Join-Path $Root $name), '') }
    Push-Location -LiteralPath $Root
    try {
        $operation = 'doctor'
        $broken = $false
        Invoke-JobsGo
        if ('✔ gofmt' -notin $calls) { throw 'gofmt 缺少健康状态。' }
        $script:Checks++
        $broken = $true
        $stopped = $false
        try { Invoke-JobsGo } catch { $stopped = $_.Exception.Message -match 'gofmt' }
        if (!$stopped) { throw 'gofmt 无有效输出却通过了体检。' }
        $script:Checks++
        $env:CARGO_BUILD_TARGET = $null
        $env:CARGO_TARGET_X86_64_PC_WINDOWS_MSVC_LINKER = $null
        $env:CARGO_TARGET_X86_64_PC_WINDOWS_GNU_LINKER = $null
        foreach ($hasVisualCpp in $false,$true) {
            if ((Test-JobsRustLinker Invoke-FakeRust) -ne $hasVisualCpp) { throw 'MSVC 链接工具诊断不一致。' }
            $script:Checks++
        }
        $env:CARGO_BUILD_TARGET = 'x86_64-pc-windows-gnu'
        foreach ($hasGcc in $false,$true) {
            if ((Test-JobsRustLinker Invoke-FakeRust) -ne $hasGcc) { throw 'GNU 链接工具诊断不一致。' }
            $script:Checks++
        }
        $hasGcc = $false
        $env:CARGO_TARGET_X86_64_PC_WINDOWS_GNU_LINKER = 'custom.exe'
        if (!(Test-JobsRustLinker Invoke-FakeRust)) { throw '应识别自定义链接器。' }
        $script:Checks++
        $missingBuild = $false
        $venv = Join-Path $Root '.venv'
        $calls.Clear()
        Invoke-JobsPython
        if ($calls.Count -ne 1 -or $calls[0] -ne 'probe -I -m pip --version' -or [IO.Directory]::Exists($venv)) {
            throw "没有 .venv 时体检只应检查系统工具。$calls"
        }
        $script:Checks++
        [IO.File]::WriteAllText($venv, 'fixture')
        $calls.Clear()
        $stopped = $false
        try { Invoke-JobsPython } catch { $stopped = $_.Exception.Message.Contains('.venv') }
        if (!$stopped -or $calls.Count -or [IO.File]::ReadAllText($venv) -cne 'fixture') {
            throw '同名文件存在时应保留原件并停止，不能回退到系统工具。'
        }
        $script:Checks++
        [IO.File]::Delete($venv)
        $null = [IO.Directory]::CreateDirectory((Join-Path $venv 'Scripts'))
        [IO.File]::WriteAllText((Join-Path $venv 'pyvenv.cfg'), '')
        foreach ($operation in 'doctor','check','deps','build') {
            $calls.Clear()
            Invoke-JobsPython
            if ($env:VIRTUAL_ENV -cne $venv -or !($calls -like 'run -I -c *') -or 'probe -I -m pip --version' -notin $calls -or
                ($calls -like 'run -m *') -or ($calls -like 'prepare *')) {
                throw "Python $operation 未使用已验证的隔离工具。$calls"
            }
            $script:Checks++
        }
        $calls.Clear()
        $missingBuild = $true
        $operation = 'build'
        $stopped = $false
        try { Invoke-JobsPython } catch { $stopped = $_.Exception.Message -match 'build' }
        if (!$stopped -or 'prepare -I -m pip install build' -notin $calls -or 'run -I -m build' -in $calls -or
            @($calls -eq 'probe -I -m build --version').Count -ne 2) { throw "工具复检失败后应终止。$calls" }
        $script:Checks++
    } finally {
        foreach ($key in $previous.Keys) { [Environment]::SetEnvironmentVariable($key, $previous[$key]) }
        Pop-Location
    }
}

# 只回收本轮的临时工程。
function Main {
    Write-Host '编程语言命令隔离测试 · 只使用临时工程。Ctrl+C 停止。'
    $folder = Join-Path ([IO.Path]::GetTempPath()) ('JobsLanguages 中文 & [测试] ' + [guid]::NewGuid().ToString('N'))
    try {
        Test-JobsOperations $folder
        Test-JobsTools $folder
        Write-Host "PASS $script:Checks checks"
    } finally {
        if ([IO.Directory]::Exists($folder)) { [IO.Directory]::Delete($folder, $true) }
    }
}
Main
