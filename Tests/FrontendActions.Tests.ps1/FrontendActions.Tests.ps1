#requires -Version 5.1
# FrontendActions.Tests.ps1 | JobsFrontendTools fixtures
# Created by Jobs on 2026年11月28日，星期六.
$ErrorActionPreference = 'Stop'
# JOBS_SOURCE_LAYOUT_ROOT_V1：以脚本所在目录区分同名源码包和发布副本。
$script:JobsLayoutFrontendActionsTestsRoot = $(if ([IO.Path]::GetFileName($PSScriptRoot) -ceq 'FrontendActions.Tests.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot })
$supportRoot = Join-Path (Split-Path -Parent $script:JobsLayoutFrontendActionsTestsRoot) '【WindowsOS】前端开发相关辅助工具/Support'
$entry = Join-Path $supportRoot 'JobsFrontendTools.ps1/JobsFrontendTools.ps1'
$hostCommand = (Get-Process -Id $PID).Path
$temporaryRoot = [IO.Path]::GetTempPath()
if ($temporaryRoot.StartsWith('/var/') -and [IO.Directory]::Exists('/private/var')) {
    $temporaryRoot = '/private' + $temporaryRoot
}
$fixture = Join-Path $temporaryRoot ('JobsFrontend 测试 (' + [guid]::NewGuid().ToString('N') + ')')
$script:count = 0
# Check plans in a separate PowerShell process, including nonzero exits.
function Assert-Plan {
    param([string[]]$Arguments, [int]$Status, [string]$Message)
    $output = & $hostCommand -NoProfile -File $entry @Arguments -Plan
    $actual = $LASTEXITCODE
    $combined = $output -join [Environment]::NewLine
    if ($actual -ne $Status -or $combined -notmatch [regex]::Escape($Message) -or $combined -match '温馨提示') {
        throw "Expected [$Status, $Message], got [$actual]: $combined"
    }
    $script:count++
}
# Write only an isolated fixture project.
function Set-FixtureFile {
    param([string]$Relative, [string]$Content)
    $path = Join-Path $fixture $Relative
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
    [IO.File]::WriteAllText($path, $Content)
}
# 复用脚本真实的 IDE 查找和参数构造，只在最终启动处替换进程。
function Assert-DevEcoLaunch {
    & {
        $ast = [Management.Automation.Language.Parser]::ParseFile($entry, [ref]$null, [ref]$null)
        foreach ($function in $ast.EndBlock.Statements) {
            if ($function -is [Management.Automation.Language.FunctionDefinitionAst] -and $function.Name -cin 'Find-Tool', 'Open-DevEcoProject') {
                . ([scriptblock]::Create($function.Extent.Text))
            }
        }
        $originalStudioHome = [Environment]::GetEnvironmentVariable('DEVECO_STUDIO_HOME')
        $originalRoot = $script:Root
        $launches = [Collections.Generic.List[object]]::new()
        $messages = [Collections.Generic.List[string]]::new()
        function Write-Step { param($Message) $messages.Add($Message) }
        function Start-Process {
            param($FilePath, $WorkingDirectory, $ArgumentList)
            $launches.Add(@($FilePath, $WorkingDirectory, $ArgumentList))
        }
        try {
            $env:DEVECO_STUDIO_HOME = Join-Path $fixture 'DevEco Studio'
            Set-FixtureFile 'DevEco Studio/bin/devecostudio64.exe' 'fixture'
            $launcher = Join-Path $env:DEVECO_STUDIO_HOME 'bin/devecostudio64.exe'
            $script:Root = Join-Path $fixture '鸿蒙 & 工程'
            $Plan = $true
            Open-DevEcoProject
            if ($launches.Count -ne 0 -or $messages.Count -ne 1) { throw 'DevEco 只读计划不应打开 IDE。' }
            $Plan = $false
            Open-DevEcoProject
            if ($launches.Count -ne 1 -or $launches[0][0] -cne $launcher -or
                $launches[0][1] -cne [IO.Path]::GetDirectoryName($launcher) -or
                $launches[0][2] -cne ('"' + $script:Root + '"')) {
                throw 'DevEco 必须使用配置的 IDE，并把完整工程路径作为单个参数传递。'
            }
            $script:count += 2
        } finally {
            [Environment]::SetEnvironmentVariable('DEVECO_STUDIO_HOME', $originalStudioHome)
            $script:Root = $originalRoot
        }
    }
}
# 使用宿主可运行的夹具检查中文选择、已停设备、创建项顺序与精确串号。
function Assert-DeviceRouting {
    & {
        $errors = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($entry, [ref]$null, [ref]$errors)
        if ($errors.Count) { throw ($errors -join "`n") }
        $names = @('Get-Field', 'Get-OnlineAndroidDevices', 'Get-RunningAndroidAvd', 'Select-AndroidDevice', 'Get-HarmonySimulatorInstances', 'Get-OnlineHarmonyDevices', 'Select-HarmonyDevice', 'Get-HarmonyIdentifier', 'Start-HarmonyApp', 'Invoke-ReactNative')
        foreach ($function in $ast.EndBlock.Statements) {
            if ($function -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $function.Name -cin $names) {
                . ([scriptblock]::Create($function.Extent.Text))
            }
        }
        $state = @{
            Selections = [Collections.Generic.Queue[string]]::new()
            Menus = @{}
            AndroidStarted = $false
            AndroidName = ''
            HarmonyStarted = $false
            HarmonyAuto = $false
            HarmonyAutoConnected = $false
            HarmonyGuestName = '停止的鸿蒙'
            HarmonyLaunchExit = 0
            HarmonyLaunch = $null
            HarmonyLaunchCount = 0
            HarmonyGuestReads = 0
            HarmonyForeignGuestReads = 0
            HarmonyReplaceUuid = $false
            HarmonyCalls = [Collections.Generic.List[string]]::new()
            HarmonyInstallResult = '[Info]App install path:fixture msg:install bundle successfully. AppMod finish.'
            HarmonyStartResult = 'start ability successfully.'
            Refreshed = @{}
            LastLaunch = @()
        }

        function Write-Step { param($Message) }
        function Start-Sleep { param($Seconds) }
        function Find-Tool { 'emulator.exe' }
        function Assert-HarmonyTool { param($File, $Name) }
        function Assert-RegularPath { param($Path) }
        function Invoke-HarmonyProbe {
            param($File, $Arguments, $TimeoutSeconds, [switch]$AllowFailure)
            return (Invoke-Tool $File $Arguments -Capture -Quiet).Lines
        }
        function Get-HarmonyAutoPort {
            param($Emulator, $InstancePath)
            if ($Emulator -ceq 'DevEcoEmulator.exe' -and $InstancePath -ceq (Join-Path $fixture 'HarmonyStopped')) { return '5570' }
        }
        function Start-HarmonyEmulatorProcess {
            param($Emulator, $Arguments)
            if ($Emulator -cne 'DevEcoEmulator.exe' -or $Arguments.Count -ne 4 -or
                $Arguments[0] -cne '-start' -or $Arguments[1] -cne '停止的鸿蒙' -or
                $Arguments[2] -cne '-instancePath' -or $Arguments[3] -cne (Join-Path $fixture 'HarmonyStopped')) {
                throw '没有并行启动选定的 DevEco 模拟器。'
            }
            $state.HarmonyStarted = $true
            $state.HarmonyLaunchCount++
            $mockProcess = [pscustomobject]@{ HasExited = ($state.HarmonyLaunchExit -ne 0); ExitCode = $state.HarmonyLaunchExit; Disposed = $false }
            $mockProcess | Add-Member ScriptMethod Dispose { $this.Disposed = $true }
            $state.HarmonyLaunch = $mockProcess
            return [pscustomobject]@{ Process = $mockProcess; StandardError = 'fixture stderr' }
        }
        function Select-Candidate {
            param($Label, $Choices, $Requested, [switch]$AlwaysAsk)
            $state.Menus[$Label] = @($Choices)
            if ($Label -ceq '鸿蒙调试 HAP' -and $Choices.Count -eq 1) { return $Choices[0] }
            $choice = $state.Selections.Dequeue()
            if ($choice -cnotin $Choices) { throw "找不到测试选项：$choice" }
            if ($choice -ceq '刷新设备') { $state.Refreshed[$Label] = $true }
            return $choice
        }
        function New-FrontendSimulator {
            param($Platform, $Emulator)
            if ($Platform -eq 'Android') {
                $state.AndroidStarted = $true
                $state.AndroidName = 'New_AVD'
                return [pscustomobject]@{ Id = 'emulator-5560' }
            }
            $state.HarmonyStarted = $true
            return [pscustomobject]@{ Id = '127.0.0.1:5570' }
        }
        function Start-Process {
            param($FilePath, $ArgumentList)
            if ($FilePath -cne 'emulator.exe' -or ($ArgumentList -join ' ') -cne '-avd Stopped_AVD') { throw '启动了错误的 Android 模拟器。' }
            $state.AndroidStarted = $true
            $state.AndroidName = 'Stopped_AVD'
        }
        function Invoke-Tool {
            param($File, $Arguments, [switch]$Capture, [switch]$Quiet, [switch]$AllowFailure)
            $command = $Arguments -join ' '
            $output = @()
            switch -Regex ($command) {
                '^-list-avds$' {
                    $output = @('Existing_AVD', 'Stopped_AVD')
                    if ($state.Refreshed['选择 Android 模拟器']) { $output = @('Stopped_AVD') }
                }
                '^devices -l$' {
                    $output = @('emulator-5554 device model:Simulator')
                    if ($state.Refreshed['选择 Android 真机']) { $output += 'phone-2 device model:Phone' }
                    else { $output += 'phone-1 device model:Phone' }
                    if ($state.AndroidStarted) { $output += 'emulator-5560 device model:Selected_AVD' }
                }
                '^-s emulator-5554 emu avd name$' { $output = @('Existing_AVD', 'OK') }
                '^-s emulator-5560 emu avd name$' { $output = @($state.AndroidName, 'OK') }
                '^-s emulator-5560 shell getprop sys\.boot_completed$' { $output = @('1') }
                '^-list -details$' {
                    $instancePath = Join-Path $fixture 'HarmonyStopped'
                    $selectedPort = if ($state.HarmonyAuto) { 'notset' } else { 5570 }
                    $selectedUuid = if ($state.HarmonyReplaceUuid -and $state.HarmonyStarted) { 'replacement-instance' } else { 'instance-stopped' }
                    $states = @(
                        @{ name = '运行中的鸿蒙'; instancePath = (Join-Path $fixture 'HarmonyReady'); uuid = 'instance-ready'; isRunning = $true; 'hw.hdc.port' = 5670 },
                        @{ name = '停止的鸿蒙'; instancePath = $instancePath; uuid = $selectedUuid; isRunning = $state.HarmonyStarted; hw = @{hdc = @{port = $selectedPort}} }
                    )
                    if ($state.Refreshed['选择鸿蒙模拟器']) { $states = @($states[1]) }
                    $output = @(ConvertTo-Json -InputObject $states -Depth 6 -Compress)
                }
                '^list targets$' {
                    $output = @('127.0.0.1:5670')
                    if ($state.Refreshed['选择鸿蒙真机']) { $output += 'new-hardware-id' }
                    else { $output += 'hardware-id' }
                    if ($state.HarmonyStarted -and (-not $state.HarmonyAuto -or $state.HarmonyAutoConnected)) { $output += '127.0.0.1:5570' }
                }
                '^tconn 127[.]0[.]0[.]1:5570$' { $state.HarmonyAutoConnected = $true }
                '^-t 127[.]0[.]0[.]1:5570 shell param get ohos[.]qemu[.]hvd[.]name$' {
                    $state.HarmonyGuestReads++
                    if ($state.HarmonyForeignGuestReads -gt 0) {
                        $state.HarmonyForeignGuestReads--
                        $output = @('其他模拟器')
                    } else { $output = @($state.HarmonyGuestName + ' ') }
                }
                '^-t .+ install -r ' {
                    $state.HarmonyCalls.Add($command)
                    $output = @($state.HarmonyInstallResult)
                }
                '^-t .+ shell aa start ' {
                    $state.HarmonyCalls.Add($command)
                    $output = @($state.HarmonyStartResult)
                }
                '^run:android --device phone-1$' { $state.LastLaunch = @($File, $command, $env:ANDROID_SERIAL) }
                default { throw "意外的测试命令：$command" }
            }
            if ($Capture) { return [pscustomobject]@{ Code = 0; Lines = $output } }
        }

        $android = [pscustomobject]@{ Adb = 'adb.exe'; Sdk = $fixture }
        $harmony = [pscustomobject]@{ Hdc = 'hdc.exe'; Emulator = 'DevEcoEmulator.exe' }

        $state.Selections.Enqueue('真机'); $state.Selections.Enqueue('Phone（phone-1）')
        if ((Select-AndroidDevice $android) -cne 'phone-1' -or ($state.Menus['选择 Android 真机'] -join '|') -cne 'Phone（phone-1）|刷新设备') {
            throw 'Android 真机菜单混进了模拟器或选错设备。'
        }
        $state.Selections.Enqueue('模拟器'); $state.Selections.Enqueue('Stopped_AVD')
        if ((Select-AndroidDevice $android) -cne 'emulator-5560' -or $state.Menus['选择 Android 模拟器'][-1] -cne '新建模拟器…') {
            throw 'Android 未启动所选的已停止模拟器，或创建项没有位于最后。'
        }
        $state.AndroidStarted = $false
        $state.Selections.Enqueue('模拟器'); $state.Selections.Enqueue('新建模拟器…')
        if ((Select-AndroidDevice $android) -cne 'emulator-5560') { throw 'Android 未等待新建模拟器回执中的目标。' }

        $state.Selections.Enqueue('真机'); $state.Selections.Enqueue('hardware-id')
        $physicalTarget = Select-HarmonyDevice $harmony
        if ($physicalTarget.Id -cne 'hardware-id' -or $physicalTarget.Virtual -or ($state.Menus['选择鸿蒙真机'] -join '|') -cne 'hardware-id|刷新设备') {
            throw '鸿蒙真机菜单混进了模拟器或选错设备。'
        }
        $state.Selections.Enqueue('模拟器'); $state.Selections.Enqueue('停止的鸿蒙')
        $virtualTarget = Select-HarmonyDevice $harmony
        if ($virtualTarget.Id -cne '127.0.0.1:5570' -or -not $virtualTarget.Virtual -or
            $state.HarmonyLaunch.HasExited -or -not $state.HarmonyLaunch.Disposed -or $state.Menus['选择鸿蒙模拟器'][-1] -cne '新建模拟器…') {
            throw '鸿蒙未确认原实例的 HDC 目标，或创建项没有位于最后。'
        }
        $state.HarmonyStarted = $false
        $state.Selections.Enqueue('模拟器'); $state.Selections.Enqueue('新建模拟器…')
        $newVirtual = Select-HarmonyDevice $harmony
        if ($newVirtual.Id -cne '127.0.0.1:5570' -or -not $newVirtual.Virtual) { throw '鸿蒙未使用新建实例的 HDC 目标。' }

        foreach ($exitCode in @(37, -1073741510)) {
            $state.HarmonyStarted = $false
            $state.HarmonyLaunchExit = $exitCode
            $state.Selections.Enqueue('模拟器'); $state.Selections.Enqueue('停止的鸿蒙')
            $launchError = ''
            try { Select-HarmonyDevice $harmony | Out-Null }
            catch { $launchError = $_.Exception.Message }
            if ($launchError -notmatch "$exitCode.*fixture stderr" -or -not $state.HarmonyLaunch.Disposed) {
                throw "鸿蒙启动进程提前退出未上报诊断：$launchError"
            }
        }

        $state.HarmonyStarted = $false
        $state.HarmonyLaunchExit = 137
        $state.HarmonyForeignGuestReads = 1
        $guestReads = $state.HarmonyGuestReads
        $launches = $state.HarmonyLaunchCount
        $state.Selections.Enqueue('模拟器'); $state.Selections.Enqueue('停止的鸿蒙')
        $recoveredTarget = Select-HarmonyDevice $harmony
        if ($recoveredTarget.Id -cne '127.0.0.1:5570' -or $recoveredTarget.SimulatorName -cne '停止的鸿蒙' -or
            $state.HarmonyGuestReads -ne ($guestReads + 2) -or $state.HarmonyLaunchCount -ne ($launches + 1) -or
            -not $state.HarmonyLaunch.Disposed) {
            throw 'DevEco 退出 137 后应等固定端口再次属于所选模拟器，且不能重复启动。'
        }

        $state.HarmonyStarted = $false
        $state.HarmonyReplaceUuid = $true
        $state.Selections.Enqueue('模拟器'); $state.Selections.Enqueue('停止的鸿蒙')
        $savedStatus = $script:Status
        try {
            $launchError = ''
            try { Select-HarmonyDevice $harmony | Out-Null }
            catch { $launchError = $_.Exception.Message }
            if ($launchError -notmatch '137.*身份已变化.*fixture stderr' -or $script:Status -ne 137 -or -not $state.HarmonyLaunch.Disposed) {
                throw "模拟器恢复时 UUID 已变化，应拒绝该实例并保留原退出码：$launchError"
            }
        } finally {
            $script:Status = $savedStatus
            $state.HarmonyReplaceUuid = $false
        }
        $state.HarmonyLaunchExit = 0
        $state.HarmonyStarted = $false
        $state.HarmonyAuto = $true
        $state.Selections.Enqueue('模拟器'); $state.Selections.Enqueue('停止的鸿蒙')
        $virtualTarget = Select-HarmonyDevice $harmony
        if ($virtualTarget.Id -cne '127.0.0.1:5570' -or $virtualTarget.SimulatorName -cne '停止的鸿蒙' -or -not $state.HarmonyAutoConnected) {
            throw '官方端口为 notset 时，未连接并验证所选模拟器身份。'
        }

        $savedRoot = $script:Root
        $script:Root = Join-Path $fixture 'harmony'
        try {
            Set-FixtureFile 'harmony/AppScope/app.json5' 'bundleName: "dev.jobs.fixture"'
            Set-FixtureFile 'harmony/entry/src/main/module.json5' 'mainElement: "EntryAbility"'
            Set-FixtureFile 'harmony/entry/build/default/outputs/default/entry-default-unsigned.hap' 'fixture'
            $state.HarmonyCalls.Clear()
            $state.HarmonyGuestName = '其他模拟器'
            $mismatch = ''
            try { Start-HarmonyApp $harmony 'default' $virtualTarget }
            catch { $mismatch = $_.Exception.Message }
            if ($mismatch -notmatch '身份已变化' -or $state.HarmonyCalls.Count) { throw '自动端口被复用时仍安装了 HAP。' }
            $state.HarmonyGuestName = '停止的鸿蒙'
            Start-HarmonyApp $harmony 'default' $virtualTarget
            if ($state.HarmonyCalls.Count -ne 2 -or $state.HarmonyCalls[0] -cnotmatch '127[.]0[.]0[.]1:5570 .*unsigned[.]hap$' -or
                $state.HarmonyCalls[1] -cnotmatch '127[.]0[.]0[.]1:5570 shell aa start .*dev[.]jobs[.]fixture') {
                throw "模拟器未安装运行所选的无签名调试 HAP：$($state.HarmonyCalls -join '|')"
            }
            $state.HarmonyCalls.Clear()
            $signatureError = ''
            try { Start-HarmonyApp $harmony 'default' $physicalTarget }
            catch { $signatureError = $_.Exception.Message }
            if ($signatureError -notmatch '调试签名' -or $state.HarmonyCalls.Count) { throw '真机未拒绝无签名调试 HAP。' }

            Set-FixtureFile 'harmony/entry/build/default/outputs/default/entry-default-signed.hap' 'signed fixture'
            $state.HarmonyInstallResult = '[Fail]install bundle failed.'
            $installError = ''
            try { Start-HarmonyApp $harmony 'default' $physicalTarget }
            catch { $installError = $_.Exception.Message }
            if ($installError -notmatch '未确认 HAP 安装成功' -or $state.HarmonyCalls.Count -ne 1 -or
                $state.HarmonyCalls[0] -cnotmatch 'hardware-id .*[-]signed[.]hap$') {
                throw 'HDC 零退出码加安装失败回显仍进入了 aa start。'
            }

            $state.HarmonyCalls.Clear()
            $state.HarmonyInstallResult = 'install bundle successfully.'
            $state.HarmonyStartResult = 'error: failed to start ability.'
            $abilityError = ''
            try { Start-HarmonyApp $harmony 'default' $physicalTarget }
            catch { $abilityError = $_.Exception.Message }
            if ($abilityError -notmatch '未确认应用启动成功' -or $state.HarmonyCalls.Count -ne 2) {
                throw 'HDC 零退出码加启动失败回显被误判为成功。'
            }
        } finally { $script:Root = $savedRoot }
        $state.HarmonyAuto = $false

        $state.Selections.Enqueue('真机'); $state.Selections.Enqueue('刷新设备'); $state.Selections.Enqueue('Phone（phone-2）')
        if ((Select-AndroidDevice $android) -cne 'phone-2' -or
            ($state.Menus['选择 Android 真机'] -join '|') -cne 'Phone（phone-2）|刷新设备') { throw 'Android 真机刷新未移除旧设备或展现新设备。' }
        $state.Selections.Enqueue('模拟器'); $state.Selections.Enqueue('刷新设备'); $state.Selections.Enqueue('Stopped_AVD')
        $state.AndroidStarted = $false
        if ((Select-AndroidDevice $android) -cne 'emulator-5560' -or
            ($state.Menus['选择 Android 模拟器'] -join '|') -cne 'Stopped_AVD|刷新设备|新建模拟器…') { throw 'Android 模拟器刷新未移除旧实例。' }
        $state.Selections.Enqueue('真机'); $state.Selections.Enqueue('刷新设备'); $state.Selections.Enqueue('new-hardware-id')
        if ((Select-HarmonyDevice $harmony).Id -cne 'new-hardware-id' -or
            ($state.Menus['选择鸿蒙真机'] -join '|') -cne 'new-hardware-id|刷新设备') { throw '鸿蒙真机刷新未展现新设备。' }
        $state.Selections.Enqueue('模拟器'); $state.Selections.Enqueue('刷新设备'); $state.Selections.Enqueue('停止的鸿蒙')
        $state.HarmonyStarted = $false
        if ((Select-HarmonyDevice $harmony).Id -cne '127.0.0.1:5570' -or
            ($state.Menus['选择鸿蒙模拟器'] -join '|') -cne '停止的鸿蒙|刷新设备|新建模拟器…') { throw '鸿蒙模拟器刷新未移除旧实例。' }
        $state.Refreshed.Clear()

        function Initialize-AndroidTools { $android }
        function Install-DeclaredAndroidComponents {}
        function Get-PackageTool { [pscustomobject]@{ File = 'unused'; Prefix = @() } }
        function Resolve-ProjectExpo { [pscustomobject]@{ File = 'fixture-expo'; Prefix = @() } }
        $Action = 'run'
        $Plan = $false
        $script:Root = $fixture
        $script:JsRoot = $fixture
        $script:IsExpo = $true
        $script:Package = $null
        $originalSerial = $env:ANDROID_SERIAL
        $state.Selections.Enqueue('真机'); $state.Selections.Enqueue('Phone（phone-1）')
        Invoke-ReactNative
        if (($state.LastLaunch -join '|') -cne 'fixture-expo|run:android --device phone-1|phone-1' -or $env:ANDROID_SERIAL -cne $originalSerial) {
            throw 'Expo 收到的设备不是中文选择器指定的确切设备。'
        }
    }
}
# 用不下载依赖的夹具回归残缺目录、锁定修复与安装后复检。
function Assert-JavaScriptRun {
    & {
        $errors = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($entry, [ref]$null, [ref]$errors)
        if ($errors.Count) { throw ($errors -join "`n") }
        $names = @('Get-Field', 'Find-Tool', 'Get-DeclaredScripts', 'Select-Candidate', 'Install-JavaScriptDependencies', 'Test-ProjectUniCli', 'Get-UniH5BrowserMode', 'Invoke-JavaScriptProject')
        foreach ($function in $ast.EndBlock.Statements) {
            if ($function -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $function.Name -cin $names) {
                . ([scriptblock]::Create($function.Extent.Text))
            }
        }
        $script:Root = Join-Path $fixture 'workspace/apps/uni'
        $script:JsRoot = Join-Path $fixture 'workspace'
        $script:Manager = 'npm'
        $script:LockName = 'package-lock.json'
        $script:Package = '{"devDependencies":{"@dcloudio/vite-plugin-uni":"1.0.0"},"scripts":{"dev:h5":"uni -p h5","build:h5":"uni build -p h5"}}' | ConvertFrom-Json
        $Kind = 'uniapp'
        $Action = 'run'
        $Target = 'dev:h5'
        $Plan = $false
        $binary = if ([IO.Path]::DirectorySeparatorChar -eq '\') { 'uni.cmd' } else { 'uni' }
        $shim = "workspace/node_modules/.bin/$binary"
        Set-FixtureFile 'workspace/node_modules/.partial' ''
        $calls = [Collections.Generic.List[string]]::new()
        $probe = @{ Code = 0 }
        $browserHint = @(
            '温馨提示'
            '浏览器中的页面由此终端运行的开发服务提供。使用页面时请保持终端开启，可以最小化窗口。'
            '关闭终端会停止开发服务。需要结束运行时，请在终端按 Ctrl+C。'
        )
        $visibleHint = [Collections.Generic.List[string]]::new()
        $startup = @{ Hint = '' }
        function Write-Step {
            param($Message)
            if ($Message -cin $browserHint) { $visibleHint.Add($Message) }
        }
        function Get-PackageTool {
            $startup.Hint = $visibleHint -join "`n"
            [pscustomobject]@{ File = $script:Manager; Prefix = @() }
        }
        function Invoke-NpmDependencyCommand {
            param($Runner, $Arguments)
            $calls.Add($Arguments -join ' ')
            Set-FixtureFile $shim ''
        }
        function Invoke-Tool {
            param($File, $Arguments, [switch]$Capture, [switch]$AllowFailure, [switch]$Quiet)
            $calls.Add($Arguments -join ' ')
            if ($Capture) { return [pscustomobject]@{ Code = $probe.Code } }
        }
        Invoke-JavaScriptProject
        if (($calls -join '|') -cne 'ci --include=dev|--version|run dev:h5 -- --open') { throw "残缺 uni 依赖没有补齐：$calls" }
        if ($startup.Hint -cne ($browserHint -join "`n")) { throw 'uni-app H5 提示没有在依赖准备前完整输出。' }
        $calls.Clear()
        $visibleHint.Clear()
        $Action = 'build'
        $Target = 'build:h5'
        Invoke-JavaScriptProject
        if (($calls -join '|') -cne '--version|run build:h5') { throw "已安装的工作区 uni CLI 未被复用：$calls" }
        if ($visibleHint.Count) { throw 'H5 打包误显示浏览器运行提示。' }
        $calls.Clear()
        $probe.Code = 1
        try {
            Invoke-JavaScriptProject
            throw '复检失败后应停止构建。'
        } catch {
            if ($_.Exception.Message -notlike '*依赖已安装，但当前工程的 uni CLI 不可用*') { throw }
        }
        if (($calls -join '|') -cne '--version|ci --include=dev|--version') { throw "uni CLI 复检失败后未停止：$calls" }
        $calls.Clear()
        $probe.Code = 130
        try {
            Invoke-JavaScriptProject
            throw '取消 CLI 检查后应停止构建。'
        } catch {
            if ($_.Exception.Message -cne 'uni CLI 检查已中止。') { throw }
        }
        if ($script:Status -ne 130 -or ($calls -join '|') -cne '--version') { throw "取消后仍执行修复或启动：$calls" }
        $calls.Clear()
        $probe.Code = 0
        $script:Manager = 'yarn'
        Set-FixtureFile 'workspace/.pnp.cjs' ''
        Invoke-JavaScriptProject
        if (($calls -join '|') -cne 'run -B uni --version|run build:h5') { throw "Yarn PnP 未复用工程命令：$calls" }
        $Action = 'run'
        $Target = 'dev:h5'
        foreach ($case in @(
            @{ Manager = 'npm'; Command = 'uni'; Expected = 'run dev:h5 -- --open'; Browser = $true },
            @{ Manager = 'npm'; Command = '  uni dev --platform h5 --port 8080  '; Expected = 'run dev:h5 -- --open'; Browser = $true },
            @{ Manager = 'yarn'; Command = 'uni --platform=h5'; Expected = 'run dev:h5 --open'; Browser = $true },
            @{ Manager = 'pnpm'; Command = 'uni -p=h5'; Expected = 'run dev:h5 --open'; Browser = $true },
            @{ Manager = 'bun'; Command = 'uni -p h5'; Expected = 'run dev:h5 --open'; Browser = $true },
            @{ Manager = 'npm'; Command = 'uni -p web'; Expected = 'run dev:h5 -- --open'; Browser = $true },
            @{ Manager = 'npm'; Command = 'uni --platform=app'; Expected = 'run dev:h5' },
            @{ Manager = 'npm'; Command = 'uni --platform'; Expected = 'run dev:h5' },
            @{ Manager = 'npm'; Command = 'uni -pmp-weixin'; Expected = 'run dev:h5' },
            @{ Manager = 'npm'; Command = 'uni -p mp-weixin -p h5'; Expected = 'run dev:h5' },
            @{ Manager = 'npm'; Command = 'uni --open=/demo'; Expected = 'run dev:h5'; Browser = $true },
            @{ Manager = 'npm'; Command = 'uni --no-open'; Expected = 'run dev:h5'; Browser = $true },
            @{ Manager = 'npm'; Command = 'uni --ssr'; Expected = 'run dev:h5' },
            @{ Manager = 'npm'; Command = 'uni -ssr=true'; Expected = 'run dev:h5' },
            @{ Manager = 'npm'; Command = 'uni -p h5 -- foo'; Expected = 'run dev:h5' },
            @{ Manager = 'npm'; Command = 'uni build -p h5'; Expected = 'run dev:h5' },
            @{ Manager = 'npm'; Command = 'uni -p h5 && echo next'; Expected = 'run dev:h5' },
            @{ Manager = 'npm'; Command = 'vite'; Expected = 'run dev:h5' }
        )) {
            $script:Manager = $case.Manager
            $script:Package.scripts.'dev:h5' = $case.Command
            $calls.Clear()
            $visibleHint.Clear()
            Invoke-JavaScriptProject
            if ($calls.Count -ne 2 -or $calls[1] -cne $case.Expected) {
                throw "工程命令 [$($case.Command)] 在 $($case.Manager) 得到意外参数：$calls"
            }
            $expectedHint = if ($case.Browser) { $browserHint -join "`n" } else { '' }
            if ($startup.Hint -cne $expectedHint -or ($visibleHint -join "`n") -cne $expectedHint) {
                throw "工程命令 [$($case.Command)] 的浏览器运行提示不符。"
            }
            $script:count++
        }
        $Kind = 'web'
        $Target = 'dev'
        foreach ($command in 'vite --host 127.0.0.1 --open', 'vite --open') {
            $script:Package = [pscustomobject]@{ scripts = [pscustomobject]@{ dev = $command } }
            $calls.Clear()
            $visibleHint.Clear()
            Invoke-JavaScriptProject
            if ($startup.Hint -cne ($browserHint -join "`n") -or ($calls -join '|') -cne 'run dev') {
                throw "Web 工程命令 [$command] 未在启动前显示提示或启动参数发生变化。"
            }
            $script:count++
        }
        $Target = ''
        $script:Package = $null
        $script:Root = Join-Path $fixture 'static'
        Set-FixtureFile 'static/index.html' '<html></html>'
        function Start-Process {
            param([string]$FilePath)
            $calls.Add($FilePath)
        }
        $calls.Clear()
        $visibleHint.Clear()
        Invoke-JavaScriptProject
        if ($visibleHint.Count -or ($calls -join '|') -cne (Join-Path $script:Root 'index.html')) {
            throw '静态网页入口应直接打开并跳过开发服务提示。'
        }
        $script:count++
    }
}
try {
    Set-FixtureFile 'rn/package.json' '{"dependencies":{"expo":"1.0.0"},"scripts":{"android":"expo run:android"}}'
    Set-FixtureFile 'uni/package.json' '{"dependencies":{"@dcloudio/uni-app":"1.0.0","react-native":"1.0.0"},"scripts":{"dev:h5":"vite","dev:mp-weixin":"test","build:app":"test","build:h5":"test"}}'
    Set-FixtureFile 'android/settings.gradle.kts' 'include(":app")'
    Set-FixtureFile 'android/app/src/main/AndroidManifest.xml' '<manifest />'
    Set-FixtureFile 'android/gradle/libs.versions.toml' '[versions]'
    Set-FixtureFile 'android-plugin/build.gradle.kts' 'plugins { id("com.android.library") }'
    Set-FixtureFile 'android-false/settings.gradle' "include ':core'"
    Set-FixtureFile 'android-false/build.gradle.bak' "plugins { id 'com.android.application' }"
    Set-FixtureFile 'android-false/build.gradle' @'
// "com.android.application"
/* id("com.android.test") */
plugins { id("com.android.applicationExtra") }
'@
    Set-FixtureFile 'inline-flutter/pubspec.yaml' 'flutter: {}'
    Set-FixtureFile 'inline-flutter/index.html' ''
    Set-FixtureFile 'typed/package.json' '{"dependencies":{"expo":false,"vite":3,"React-Native":"1"}}'
    Set-FixtureFile 'mixed/package.json' '{"dependencies":{"vue":"3"},"peerDependencies":{"expo":"1"},"optionalDependencies":{"@dcloudio/uni-app":"2"}}'
    Set-FixtureFile 'oversized/package.json' ((' ' * 1MB) + '{"dependencies":{"expo":"1"}}')
    Set-FixtureFile 'linked/build.gradle' 'plugins {}'
    Set-FixtureFile 'linked/app/src/local' ''
    $linkType = if ([IO.Path]::DirectorySeparatorChar -eq '\') { 'Junction' } else { 'SymbolicLink' }
    Assert-Plan @('-Project', (Join-Path $fixture 'android-plugin'), '-Kind', 'android', '-Action', 'configure') 0 'android'
    Assert-Plan @('-Project', (Join-Path $fixture 'android-false'), '-Kind', 'android', '-Action', 'configure') 1 'unknown'
    $link = Join-Path $fixture 'linked/app/src/main'
    $targetDirectory = Join-Path $fixture 'android/app/src/main'
    [void](New-Item -ItemType $linkType -Path $link -Target $targetDirectory)
    try {
        Assert-Plan @('-Project', (Join-Path $fixture 'linked'), '-Kind', 'android', '-Action', 'configure') 1 'unknown'
    } finally {
        # Windows PowerShell 5.1 清理树前先解除联接，避免递归删除进入目标目录。
        [IO.Directory]::Delete($link, $false)
    }
    if (-not [IO.File]::Exists((Join-Path $targetDirectory 'AndroidManifest.xml'))) { throw '清理链接误删了目标。' }
    $script:count++
    Assert-Plan @('-Project', (Join-Path $fixture 'inline-flutter'), '-Kind', 'web', '-Action', 'configure') 1 'flutter'
    Assert-Plan @('-Project', (Join-Path $fixture 'typed'), '-Kind', 'rn', '-Action', 'configure') 1 'unknown'
    Assert-Plan @('-Project', (Join-Path $fixture 'mixed'), '-Kind', 'rn', '-Action', 'configure') 1 'uniapp'
    Assert-Plan @('-Project', (Join-Path $fixture 'oversized'), '-Kind', 'rn', '-Action', 'configure') 1 '1 MiB'
    $menuTitle = '🚀 配置开发环境'
    $heading = @(& $hostCommand -NoProfile -File $entry -Kind android -Action configure -Project (Join-Path $fixture 'android') -ContextMenuTitle $menuTitle -Plan)
    if ($LASTEXITCODE -ne 0 -or $heading[0] -cne $menuTitle) { throw '右键标题没有在普通输出中放在自述首行。' }
    $direct = @(& $hostCommand -NoProfile -File $entry -Kind android -Action configure -Project (Join-Path $fixture 'android') -Plan)
    if ($LASTEXITCODE -ne 0 -or $direct[0] -cne 'JobsFrontendTools.ps1') { throw '直接调用的脚本名后备标题无效。' }
    Set-FixtureFile 'harmony/build-profile.json5' '{}'
    Set-FixtureFile 'harmony/oh-package.json5' '{}'
    Set-FixtureFile 'harmony/entry/oh-package-lock.json5' '{}'
    Set-FixtureFile 'web/package.json' '{"dependencies":{"vite":"1.0.0"},"scripts":{"dev":"vite","build":"vite build","test":"test"}}'
    Set-FixtureFile 'web/package-lock.json' '{"lockfileVersion":3}'
    Set-FixtureFile 'web/dist/index.html' '<html></html>'
    Set-FixtureFile 'backend/package.json' '{"dependencies":{"express":"1.0.0","webpack":"2.0.0"}}'
    Set-FixtureFile 'backend/webpack.config.js' ''
    Set-FixtureFile 'flutter/package.json' '{"dependencies":{"expo":"1.0.0"}}'
    Set-FixtureFile 'flutter/pubspec.yaml' "name: fixture$([Environment]::NewLine)  uses-material-design: true"
    Set-FixtureFile 'focus/package.json' '{"workspaces":["apps/*"]}'
    Set-FixtureFile 'focus/yarn.lock' ''
    Set-FixtureFile 'focus/apps/site/package.json' '{"dependencies":{"vite":"1.0.0"},"scripts":{"dev":"vite"}}'
    Assert-Plan @('-Project', (Join-Path $fixture 'rn'), '-Kind', 'rn', '-Action', 'run') 0 'Expo run:android --device'
    Assert-Plan @('-Project', (Join-Path $fixture 'uni'), '-Kind', 'uniapp', '-Action', 'run') 0 'npm run dev:h5'
    Assert-Plan @('-Project', (Join-Path $fixture 'uni'), '-Kind', 'uniapp', '-Action', 'build', '-Target', 'build:app') 0 'npm run build:app'
    Set-FixtureFile 'uni-h5/package.json' '{"dependencies":{"@dcloudio/uni-app":"1.0.0"},"scripts":{"dev:h5":"uni -p h5"}}'
    Assert-Plan @('-Project', (Join-Path $fixture 'uni-h5'), '-Kind', 'uniapp', '-Action', 'run') 0 'npm run dev:h5 -- --open'
    Assert-Plan @('-Project', (Join-Path $fixture 'android'), '-Kind', 'android', '-Action', 'export') 0 'gradle/libs.versions.toml'
    Assert-Plan @('-Project', (Join-Path $fixture 'harmony'), '-Kind', 'harmony', '-Action', 'export') 0 'entry/oh-package-lock.json5'
    Assert-Plan @('-Project', (Join-Path $fixture 'harmony'), '-Kind', 'harmony', '-Action', 'open-deveco') 0 '用已安装的 DevEco Studio 打开当前鸿蒙工程根目录'
    Assert-Plan @('-Project', (Join-Path $fixture 'android'), '-Kind', 'android', '-Action', 'open-deveco') 1 '请选择原生鸿蒙工程根目录'
    Assert-DevEcoLaunch
    Assert-Plan @('-Project', (Join-Path $fixture 'web'), '-Kind', 'web', '-Action', 'automation') 0 'npm run test'
    Assert-Plan @('-Project', (Join-Path $fixture 'web'), '-Kind', 'web', '-Action', 'clean') 0 '拟清理'
    if (-not [IO.File]::Exists((Join-Path $fixture 'web/dist/index.html'))) { throw 'Clean plan modified the fixture.' }
    Assert-Plan @('-Project', (Join-Path $fixture 'backend'), '-Kind', 'web', '-Action', 'run') 1 'unknown'
    Assert-Plan @('-Project', (Join-Path $fixture 'flutter'), '-Kind', 'rn', '-Action', 'run') 1 'flutter'
    Assert-Plan @('-Project', (Join-Path $fixture 'focus/apps/site'), '-Kind', 'web', '-Action', 'run') 0 'yarn run dev'
    Set-FixtureFile 'snapshot/files/package.json' ([IO.File]::ReadAllText((Join-Path $fixture 'web/package.json')))
    Set-FixtureFile 'snapshot/files/package-lock.json' '{"lockfileVersion":3,"fixture":true}'
    $tab = [char]9
    $manifest = @('JobsFrontendDependencies/1' + $tab + 'web')
    foreach ($name in 'package.json', 'package-lock.json') {
        $hash = (Get-FileHash -LiteralPath (Join-Path $fixture "snapshot/files/$name")).Hash.ToLowerInvariant()
        $manifest += "$hash$tab$name"
    }
    Set-FixtureFile 'snapshot/manifest.tsv' ($manifest -join [Environment]::NewLine)
    $restore = @('-Project', (Join-Path $fixture 'web'), '-Kind', 'web', '-Action', 'import', '-SnapshotPath', (Join-Path $fixture 'snapshot'))
    Assert-Plan $restore 0 '拟恢复：package-lock.json'
    Set-FixtureFile 'snapshot/files/package-lock.json' 'corrupt'
    Assert-Plan $restore 1 '快照校验失败'
    $manifest[2] = ('0' * 64) + $tab + '../package-lock.json'
    Set-FixtureFile 'snapshot/manifest.tsv' ($manifest -join [Environment]::NewLine)
    Assert-Plan $restore 1 '路径越界'
    # 复用真实配置调度，替换所有需要终端、SDK 或网络的边界。
    & {
        $ast = [Management.Automation.Language.Parser]::ParseFile($entry, [ref]$null, [ref]$null)
        foreach ($fn in $ast.EndBlock.Statements) {
            if ($fn -is [Management.Automation.Language.FunctionDefinitionAst] -and $fn.Name -cin
                @('Invoke-WithStatus','Invoke-ProjectAction','Write-JobsRNSetupEvent',
                    'Invoke-JobsRNSetup','Invoke-JobsRNTarget','Invoke-JobsRNPlatformProject','Read-JsonFile','Get-ProjectKind','Test-ProjectMarker','Test-AndroidPlugin','Get-ProjectModules','Initialize-PackageManager','Invoke-JobsRNHarmony','Invoke-JobsRNWindows','Assert-RegularPath','Get-Field','Invoke-JobsRNWeb','Confirm-JobsRNInstall')) {
                . ([scriptblock]::Create($fn.Extent.Text))
            }
        }
        $script:SetupEvents = Join-Path $fixture 'events.jsonl'
        $script:Root = Join-Path $fixture 'rn'
        $script:Manager = 'npm'
        $script:LockName = 'package-lock.json'
        $script:IsExpo = $true
        $script:Status = 0
        $Kind='rn'
        $Action='configure'
        $Plan=$false
        $trace = [Collections.Generic.List[string]]::new()
        function Write-Step {}
        function Show-Intro { Write-JobsRNSetupEvent waiting; if ($cancel) { throw [OperationCanceledException]::new() } }
        function Initialize-Project { $trace.Add('project') }
        function Initialize-AndroidTools { $trace.Add('jdk'); return @{Sdk='fixture'} }
        function Install-DeclaredAndroidComponents { $trace.Add('sdk'); if ($failSdk) { throw 'sdk' } }
        function Install-JavaScriptDependencies { $trace.Add('js') }
        function Invoke-ReactNative { throw '配置入口错误启动了 RN' }
        $cancel=$true
        $failSdk=$false
        Invoke-WithStatus
        if ($script:Status -ne 130 -or $trace.Count) { throw '取消后不应配置工程' }
        $script:Package=[pscustomobject]@{ dependencies=[pscustomobject]@{
            'react-dom'='*'; 'react-native-web'='*'; '@expo/metro-runtime'='*'
        } }
        function Get-PackageTool { return @{ File='npm'; Prefix=@() } }
        function Get-JobsRNRuntime { return @{ File='node'; Prefix=@() } }
        function Resolve-ProjectExpo { $trace.Add('expo'); return @{ File='expo-cli'; Prefix=@() } }
        $cancel=$false
        $failSdk=$true
        function Receive-JobsRNPlatform { param([int]$Sequence) return $queue[$Sequence-1] }
        function Assert-JobsRNModules { param([string[]]$Names) $trace.Add(($Names -join '+')) }
        function Get-JobsRNWindowsMSBuild { $trace.Add('vs'); return 'MSBuild.exe' }
        function Invoke-Tool {
            param($File,$Arguments,$Directory,[switch]$Capture,[switch]$ConsoleOnly)
            if ($File -eq 'MSBuild.exe' -and $Arguments -contains '-t:Restore' -and
                -not ($Arguments -match '(?i)-t:build') -and $Directory -eq (Join-Path $script:Root 'windows')) {
                $trace.Add('restore'); return
            }
            if ($File -in 'expo-cli','npm') { $trace.Add($File+' '+($Arguments -join ' ')); return }
            if ($File -eq 'node' -and $Arguments[0] -eq '-p') { return @{ Lines=@('19.1.2') } }
            if ($File -eq 'node' -and $Arguments[0] -eq $script:RNResolver) {
                $trace.Add($Arguments[-1])
                return @{ Lines=@('0.82.6') }
            }
            throw '意外的外部调用'
        }
        $queue=@('android','web','end')
        $script:Status=0
        Invoke-WithStatus
        if ($script:Status -ne 1 -or ($trace -join ',') -ne 'project,js,expo,jdk,sdk,react-native-web,react-dom+@expo/metro-runtime') {
            throw "Android 失败不应影响已选 Web 目标，且须保留退出码。$trace"
        }
        $trace.Clear()
        $script:Status=0
        $failSdk=$false
        $queue=@('android','end')
        Invoke-WithStatus
        if ($script:Status -ne 0 -or ($trace -join ',') -ne 'project,js,expo,jdk,sdk') { throw '必须沿用 Android 配置、锁定安装和 Expo 校验' }
        $events=@([IO.File]::ReadAllLines($script:SetupEvents) | ForEach-Object { $_ | ConvertFrom-Json })
        $started=@($events | Where-Object state -EQ 'running')
        if (($started.stage -join ',') -ne 'project,packages,tools,sdk,web,dom,project,packages,tools,sdk') { throw '节点事件必须匹配执行顺序' }
        $trace.Clear()
        $queue=@('end')
        Invoke-WithStatus
        if ($script:Status -ne 0 -or ($trace -join ',') -ne 'project,js,expo') { throw '空选不能访问原生工具链。' }
        $trace.Clear()
        $queue=@('windows','ohos','end')
        Invoke-WithStatus
        if ($script:Status -ne 65 -or ($trace -join ',') -ne 'project,js,expo') { throw '缺少原生工程应待处理，不能直接开始安装。' }
        $originalPackage = $script:Package
        $originalRoot = $script:Root
        $script:Package = [pscustomobject]@{ jobsRNPlatforms = [pscustomobject]@{ windows='Platforms/windows' } }
        Set-FixtureFile 'rn/Platforms/windows/package.json' '{"dependencies":{"react-native":"0.85.3","react-native-windows":"0.85.4"}}'
        Set-FixtureFile 'rn/Platforms/windows/package-lock.json' '{}'
        Set-FixtureFile 'rn/Platforms/windows/windows/Jobs.sln' 'fixture'
        $trace.Clear()
        $script:Status=0
        Invoke-JobsRNTarget windows
        if ($script:Root -ne $originalRoot -or -not $script:IsExpo -or ($trace -join ',') -ne 'js,react-native-windows,vs,restore') {
            throw "独立平台应使用子工程安装依赖并恢复根工程。$trace"
        }
        $script:Package.jobsRNPlatforms.windows='../outside'
        try { Invoke-JobsRNTarget windows; throw '不应接受目录逃逸' } catch { if ($script:Status -ne 65) { throw } }
        $script:Package=$originalPackage
        $script:Status=0
        Set-FixtureFile 'rn/windows/Jobs Demo.sln' 'isolated fixture'
        $trace.Clear()
        $queue=@('windows','end')
        Invoke-WithStatus
        if ($script:Status -ne 0 -or ($trace -join ',') -ne 'project,js,expo,react-native-windows,vs,restore') {
            throw "Windows 只应恢复 NuGet，不应调用 Android 或 build。$trace"
        }
        $trace.Clear()
        $queue=@('web','web','end')
        Invoke-WithStatus
        if ($script:Status -eq 0 -or ($trace -join ',') -ne 'project,js,expo,react-native-web,react-dom+@expo/metro-runtime') { throw '不得重复领取平台。' }
        $trace.Clear()
        $queue=@('web','end')
        $script:Status=0
        $script:Package=[pscustomobject]@{ dependencies=[pscustomobject]@{ 'react-dom'='*' } }
        Invoke-WithStatus
        if ($script:Status -ne 0 -or ($trace -join ',') -ne 'project,js,expo,expo,expo-cli install react-native-web @expo/metro-runtime,react-native-web,react-dom+@expo/metro-runtime') {
            throw "Expo 仅应补齐缺失 Web 依赖。$trace"
        }
        $trace.Clear()
        $script:IsExpo=$false
        $script:Package=[pscustomobject]@{ dependencies=[pscustomobject]@{ 'react-native-web'='*' } }
        Invoke-WithStatus
        if ($script:Status -ne 0 -or ($trace -join ',') -ne 'project,js,npm install react-dom@19.1.2,react-native-web,react-dom') {
            throw "RN Web 的 react-dom 应与工程 React 对齐。$trace"
        }
        $script:IsExpo=$true
        $trace.Clear()
        $queue=@('ohos','end')
        Set-FixtureFile 'rn/ohos/oh-package.json5' '{}'
        $script:RNResolver = Join-Path $supportRoot 'ResolveRNOH.cjs/ResolveRNOH.cjs'
        $initialOhpm = $env:JOBS_RNOH_OHPM
        function Get-HarmonyTools { return @{ Ohpm='ohpm.cmd'; Hvigor='hvigorw.bat' } }
        function Assert-HarmonyTool { param($File,$Name,$Directory) $trace.Add($Name) }
        function Read-JobsFrontendPrompt { $trace.Add('prompt'); return $choice }
        $choice=''
        Invoke-WithStatus
        if ($script:Status -ne 0 -or ($trace -join ',') -ne 'project,js,expo,--select,OHPM,Hvigor,prompt,0.82.6' -or $env:JOBS_RNOH_OHPM -cne $initialOhpm) {
            throw "必须确认最高兼容版本并恢复 OHPM 环境。$trace"
        }
        $trace.Clear()
        $choice='skip'
        Invoke-WithStatus
        if ($script:Status -ne 65 -or ($trace -join ',') -ne 'project,js,expo,--select,OHPM,Hvigor,prompt') {
            throw "未确认不能安装鸿蒙适配包。$trace"
        }
        $trace.Clear()
        $script:SetupEvents=$null
        $script:Status=0
        Invoke-WithStatus
        if ($script:Status -ne 0 -or ($trace -join ',') -ne 'project,jdk,sdk,js,expo') { throw '原独立环境配置入口必须保持原顺序。' }
        $script:count += 13
    }
    Assert-DeviceRouting
    Assert-JavaScriptRun
    $script:count += 12
    Write-Host "$script:count frontend action assertions passed."
} finally {
    if ([IO.Directory]::Exists($fixture)) { [IO.Directory]::Delete($fixture, $true) }
}
