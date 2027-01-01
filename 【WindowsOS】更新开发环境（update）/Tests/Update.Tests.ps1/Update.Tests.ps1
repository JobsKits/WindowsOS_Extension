#requires -Version 5.1
# JOBS_SOURCE_LAYOUT_ROOT_V1
# Update.Tests.ps1 | 仅运行临时子进程和内存夹具，不联网、不调用包管理器。
[CmdletBinding()]
param()
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$testDir = $PSScriptRoot
if ((Split-Path $testDir -Leaf) -eq 'Update.Tests.ps1') { $testDir = Split-Path $testDir -Parent }
$source = Join-Path (Split-Path $testDir -Parent) 'Scripts/Update.ps1'
if (Test-Path -LiteralPath $source -PathType Container) { $source = Join-Path $source 'Update.ps1' }
if ([IO.File]::ReadAllText($source) -notmatch 'InvocationName -eq ''\.''') { throw '缺少仅加载函数的入口，拒绝执行。' }
. $source

$script:Checks = 0
function Assert-UpdateTest([bool]$Condition, [string]$Title) {
    if (!$Condition) { throw "检查失败  $Title" }
    $script:Checks++
    Write-Host "PASS  $Title"
}
function New-FixtureResult([string[]]$Data = @(), [int]$Code = 0) {
    return [pscustomobject]@{ Lines=$Data; Code=$Code; ErrorLine=$false }
}

$folder = Join-Path ([IO.Path]::GetTempPath()) ('Jobs 更新 [test] ' + [Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($folder)
try {
    $script:LogFile = Join-Path $folder 'test.log'
    $script:Color = $true
    $title = [string](Write-UpdateMessage '更新开发环境' Title 6>&1)
    $body = [string](Write-UpdateMessage '范围' Intro 6>&1)
    Assert-UpdateTest ($title -match '\x1b\[1;32m更新开发环境\x1b\[0m' -and $body -match '\x1b\[0;32m范围\x1b\[0m') '启动自述标题和正文使用绿色，逐行复位'
    if ([Console]::IsInputRedirected) {
        $cancelled = $false
        try { Confirm-EnvironmentUpdate $script:LogFile } catch [OperationCanceledException] { $cancelled = $true }
        Assert-UpdateTest $cancelled '重定向不授权升级'
    }
    $paint = [string](Write-UpdateMessage '退出码 0，Exit code: -1，退出码：130。' 6>&1)
    $script:Color = $false
    Assert-UpdateTest ($paint -match '\x1b\[1;32m0\x1b\[0m' -and $paint -match '\x1b\[1;31m-1\x1b\[0m' -and $paint -match '\x1b\[1;31m130\x1b\[0m') '数字 0 绿色、非 0 红色'
    Assert-UpdateTest ([IO.File]::ReadAllText($script:LogFile) -notmatch '\x1b') '日志无颜色'
    $savedRegion = $env:JOBS_DOWNLOAD_REGION
    try {
        $env:JOBS_DOWNLOAD_REGION = 'cn'
        Assert-UpdateTest ((Get-JobsPublicRegion '') -ceq 'CN') '明确大陆地区覆盖值'
        $env:JOBS_DOWNLOAD_REGION = 'OVERSEAS'
        Assert-UpdateTest ((Get-JobsPublicRegion '') -ceq 'OVERSEAS') '明确境外地区覆盖值'
        $env:JOBS_DOWNLOAD_REGION = 'invalid'
        Assert-UpdateTest ((Get-JobsPublicRegion '') -ceq 'unknown') '无效地区覆盖值按未知处理'
    } finally {
        $env:JOBS_DOWNLOAD_REGION = $savedRegion
    }
    $script:Samples = [Collections.Generic.List[string]]::new()
    function Read-UpdateNpmSample($Curl,$Source,$Name) {
        $script:Samples.Add($Source)
        if ($Source -ceq 'https://registry.npmjs.org') { return $script:Direct }
        if ($Source -ceq 'https://registry.npmmirror.com') { return $script:Mirror }
        throw "未允许的探测目标 $Source"
    }
    $officialUrl = 'https://registry.npmjs.org'
    $mirrorUrl = 'https://registry.npmmirror.com'
    $script:Direct = @{Rate=250000;Version='1.0.0';Integrity='A'}
    $script:Mirror = @{Rate=320000;Version='1.0.0';Integrity='A'}
    $cnRoutes = @(Get-UpdateNpmRoutes quicktype fixture CN)
    Assert-UpdateTest (($cnRoutes -join '|') -ceq "$mirrorUrl|$officialUrl" -and ($script:Samples -join '|') -ceq "$mirrorUrl|$officialUrl") '大陆先探测镜像并核对官方摘要'
    $script:Mirror.Rate=3000
    $slowMirrorRoutes = @(Get-UpdateNpmRoutes quicktype fixture CN)
    Assert-UpdateTest (($slowMirrorRoutes -join '|') -ceq "$officialUrl|$mirrorUrl") '大陆镜像过慢且官方更快时切换'
    $script:Mirror.Rate=320000
    foreach ($region in @('US','HK','TW','MO','OVERSEAS','unknown','XX','')) {
        foreach ($rate in @(250000, 2000, 0)) {
            $script:Samples.Clear()
            $script:Direct = if ($rate) { @{Rate=$rate;Version='1.0.0';Integrity='A'} } else { $null }
            $slow = $false
            $routes = @(Get-UpdateNpmRoutes quicktype fixture $region ([ref]$slow))
            Assert-UpdateTest (($script:Samples -join '|') -ceq $officialUrl -and ($routes -join '|') -ceq $officialUrl -and
                $slow -eq ($rate -lt 131072)) "地区 [$region] 官方样本 $rate 只探测并返回官方源"
        }
    }
    $script:Direct = @{Rate=250000;Version='1.0.0';Integrity='A'}
    $script:Mirror.Integrity='B'
    Assert-UpdateTest ((@(Get-UpdateNpmRoutes quicktype fixture CN) -join '|') -ceq $officialUrl) '摘要不一致只允许原站'
    $savedRegistry = $env:npm_config_registry
    try {
        $env:npm_config_registry = 'https://example.invalid'
        Assert-UpdateTest (!(Test-UpdateNpmDefault node-fixture cli)) '已有 npm registry 不启用自动选源'
    } finally {
        $env:npm_config_registry = $savedRegistry
    }
    function Test-UpdateNpmDefault { return $false }
    $script:Warnings = 0
    $frames = @(0..3 | ForEach-Object { Format-UpdateFrame 'Git.Git' '52%' $_ 11 })
    Assert-UpdateTest (($frames -join ',') -eq '52% |,52% /,52% -,52% \') '窄窗口停滞期间只变更行尾指示符'
    Assert-UpdateTest ((Format-UpdateFrame 'Git.Git' '1 MB / 20 MB' 1 40) -eq 'Git.Git 1 MB / 20 MB /') '显示真实字节'
    $state = @{ Quiet=$true; Lines=[Collections.Generic.List[string]]::new(); ErrorLine=$false; Progress='' }
    Read-UpdateLine $state '██░░ 1.0 MB / 2 MB' $false
    Assert-UpdateTest ($state.Progress -eq '50% 1.0 MB / 2 MB') '识别 WinGet 进度'
    Assert-UpdateTest ((Get-DownloadProgress 'Downloading: 512 KB / 1 MB') -eq '50% 512 KB / 1 MB') '按 WinGet 混合单位换算'
    Assert-UpdateTest ((Get-DownloadProgress '正在下载 [██░░] 33% 5 MB / 10 MB') -eq '33% 5 MB / 10 MB') '优先保留原生百分比'
    Assert-UpdateTest ((Get-DownloadProgress '10 MiB / 0 GiB') -eq '10 MiB / 0 GiB') '无有效总量不推断百分比'
    Assert-UpdateTest ((Get-DownloadProgress 'Downloading 1.5 GB / 2 GB (75%)') -eq '75% 1.5 GB / 2 GB') '支持前缀与尾部百分比'
    Read-UpdateLine $state 'Warning: at 42%' $true
    Read-UpdateLine $state 'Error: failed at 90%' $true
    Assert-UpdateTest ($state.ErrorLine -and $script:Warnings -eq 1) '告警与失败不被进度吞掉'
    Write-UpdateMessage 'https://user:password@host/file?token=secret'
    Assert-UpdateTest ([IO.File]::ReadAllText($script:LogFile) -notmatch 'secret|user:password') '剥离地址凭据和查询串'

    # 真实并发管道测试只启动同一解释器执行本测试创建的本地文本。
    $fixture = Join-Path $folder '输出 测试.ps1'
    $hostPath = [Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
    $cmd = @('-NoProfile','-NonInteractive','-File',$fixture)
    [IO.File]::WriteAllText($fixture, '[Console]::Write("`r4%`r27%`r"); [Console]::Error.WriteLine("Warning: example"); Start-Sleep -Milliseconds 220; [Console]::Write("done")', [Text.UTF8Encoding]::new($true))
    $captured = Invoke-UpdateProcess $hostPath $cmd 'demo' -Quiet
    Assert-UpdateTest ($captured.Code -eq 0 -and $captured.Lines[0] -eq 'done') '异步读完无换行尾行'
    $saved = [IO.File]::ReadAllText($script:LogFile)
    Assert-UpdateTest ($saved -match '27%' -and $saved -notmatch '4%|\x1B' -and $saved -match 'Warning: example') '重定向与日志仅保留最后进度和告警'
    [IO.File]::WriteAllText($fixture, '[Console]::Error.WriteLine("npm error offline"); exit 0')
    $masked = Invoke-UpdateProcess $hostPath $cmd 'demo' -Quiet
    Assert-UpdateTest ($masked.Code -ne 0) '明确错误覆盖伪零退出码'
    [IO.File]::WriteAllText($fixture, 'exit 130')
    $cancelled = $false
    try { $null = Invoke-UpdateProcess $hostPath $cmd 'demo' } catch [OperationCanceledException] { $cancelled = $true }
    Assert-UpdateTest $cancelled '取消退出码停止后续任务'

    function Get-UpdateExecutable([string]$Name) { return $null }
    $script:Calls = [Collections.Generic.List[string]]::new()
    $script:Mode = 'ok'
    function Invoke-UpdateProcess([string]$Exe,[string[]]$Arguments,[string]$Label,[switch]$Quiet) {
        $action = $Arguments -join ' '
        $script:Calls.Add($action)
        if ($action -eq 'list --upgrade-available --source winget --disable-interactivity') {
            return New-FixtureResult @(
                'CMake Kitware.CMake 2.50 2.51 winget', 'Git Git.Git 2.50 2.51 winget', 'Editor Microsoft.VisualStudioCode 1.99 1.100',
                'Other Other.Program 1.0 2.0', 'Wrong Kitware.CMakeHidden 1 2', 'NoVersion GitHub.cli Unknown 2.1'
            )
        }
        if ($action -eq 'pin list --source winget --disable-interactivity') {
            if ($script:Mode -eq 'bad-pin') { return New-FixtureResult @('Unable to read pins') 42 }
            return New-FixtureResult @('Editor Microsoft.VisualStudioCode winget Blocking')
        }
        if ($action -eq 'upgrade --id Kitware.CMake --exact --source winget --disable-interactivity --version 2.51 --silent') {
            if ($script:Mode -eq 'cancel') { throw [OperationCanceledException]::new() }
            return New-FixtureResult
        }
        if ($action -eq 'list --id Kitware.CMake --exact --source winget --disable-interactivity') {
            if ($script:Mode -eq 'stale') { return New-FixtureResult @('CMake Kitware.CMake 2.50 winget') }
            return New-FixtureResult @('CMake Kitware.CMake 2.51 winget')
        }
        if ($action -eq 'cli list --global --depth=0 --json --offline') {
            $version = if ($script:Calls -match '^cli update ') { '2.1.0' } else { '2.0.0' }
            return New-FixtureResult @('{"dependencies":{"quicktype":{"version":"' + $version + '"},"@openai/codex":{"version":"1.0.0","link":true},"other":{"version":"2.0.0"}}}')
        }
        if ($action -eq 'cli update --global --engine-strict --no-fund --no-audit quicktype') { return New-FixtureResult }
        if ($action -like 'cli update *--registry=https://registry.npmjs.org *') {
            return [pscustomobject]@{Code=1;NetworkError=($script:Mode -eq 'offline');ErrorLine=$true;Lines=@()}
        }
        if ($action -like 'cli update *--registry=https://registry.npmmirror.com *') { return New-FixtureResult }
        throw "不允许的命令  $action"
    }

    Invoke-WingetUpdates 'winget-fixture'
    Assert-UpdateTest ($script:Updated -eq 1 -and $script:Calls.Count -eq 4) '精确 ID、锁定、未知版本和非白名单'
    $noPins = @(Get-WingetUpdates @('CMake Kitware.CMake 2.50 2.51') @('No pins exist.'))
    Assert-UpdateTest ($noPins.Count -eq 1 -and $noPins[0].Id -eq 'Kitware.CMake') '没有锁定记录时不阻断更新'
    $script:Mode = 'bad-pin'
    $blocked = $false
    try { Invoke-WingetUpdates 'winget-fixture' } catch { $blocked = $_.Exception.Message -match '42' }
    Assert-UpdateTest ($blocked -and $script:Calls.Count -eq 6) '读取锁定失败停止升级'
    $script:Mode = 'stale'
    Invoke-WingetUpdates 'winget-fixture'
    Assert-UpdateTest ($script:Failed -eq 1 -and $script:Updated -eq 1) '版本复查不一致计为失败'
    $script:Mode = 'cancel'
    $cancelled = $false
    try { Invoke-WingetUpdates 'winget-fixture' } catch [OperationCanceledException] { $cancelled = $true }
    Assert-UpdateTest $cancelled '更新取消保持独立状态'
    $script:Calls.Clear()
    Invoke-NpmUpdates 'node-fixture' 'cli'
    Assert-UpdateTest ($script:Updated -eq 2 -and $script:Calls.Count -eq 3) 'npm 只更新已安装且未链接的清单内包，并核实新版本'
    Assert-UpdateTest (!$script:Calls.Where({ $_ -match '--registry|--maxsockets|--fetch-' }).Count) '保留用户配置时不注入源或传输参数'
    $routes = $slowMirrorRoutes
    $script:Calls.Clear()
    $script:Mode = 'offline'
    $retry = Invoke-UpdateNpmTool node-fixture cli quicktype '2.1.0' $routes
    Assert-UpdateTest ($retry.Code -eq 0 -and $script:Calls.Count -eq 3) '仅网络中断且未变更才换源重试'
    $script:Calls.Clear()
    $script:Direct = $null
    $script:Samples.Clear()
    $slow = $false
    $officialRoutes = @(Get-UpdateNpmRoutes quicktype fixture unknown ([ref]$slow))
    $offline = Invoke-UpdateNpmTool node-fixture cli quicktype '2.1.0' $officialRoutes -Slow:$slow
    Assert-UpdateTest ($offline.Code -ne 0 -and $script:Calls.Count -eq 3 -and
        $script:Calls[0] -like '*--registry=https://registry.npmjs.org *--maxsockets=2*' -and
        $script:Calls[1] -like 'cli list *--offline' -and
        $script:Calls[2] -like '*--registry=https://registry.npmjs.org *--fetch-timeout=60000*--maxsockets=1*' -and
        ($script:Samples -join '|') -ceq $officialUrl) '地区未知且官方不可用时仅官方源降并发重试，失败码保留'
    $script:Calls.Clear()
    $changed = Invoke-UpdateNpmTool node-fixture cli quicktype '2.0.0' $officialRoutes
    Assert-UpdateTest ($changed.Code -ne 0 -and $script:Calls.Count -eq 2) '版本发生变化不重放官方源更新'
    $script:Calls.Clear()
    $script:Mode = 'bad-package'
    $badOfficial = Invoke-UpdateNpmTool node-fixture cli quicktype '2.1.0' $officialRoutes
    Assert-UpdateTest ($badOfficial.Code -ne 0 -and $script:Calls.Count -eq 1) '仅官方源时本地错误不重试'
    $script:Calls.Clear()
    $blocked = Invoke-UpdateNpmTool node-fixture cli quicktype '2.1.0' $routes
    Assert-UpdateTest ($blocked.Code -eq 1 -and $script:Calls.Count -eq 1) '包本身失败不重放更新'
    $script:Failed = 0
    $script:GitChecks = 0
    function Invoke-JobsWindowsGitHealth { $script:GitChecks++ }
    $code = Invoke-EnvironmentUpdate
    Assert-UpdateTest ($script:GitChecks -eq 1) '无 WinGet 也独立体检 Git，WinGet 不再重复升级 Git'
    Assert-UpdateTest ($code -eq 1 -and $script:Failed -eq 1) '无可用入口时明确返回失败'
    Write-Host "$script:Checks 项 Windows 更新隔离检查通过。"
} finally {
    if ([IO.Directory]::Exists($folder)) { [IO.Directory]::Delete($folder,$true) }
}
