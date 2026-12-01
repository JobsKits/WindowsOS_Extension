#requires -Version 5.1
# FrontendActions.Tests.ps1 | JobsFrontendTools fixtures
# Created by Jobs on 2026年11月28日，星期六.
$ErrorActionPreference = 'Stop'
$entry = Join-Path (Split-Path -Parent $PSScriptRoot) '【WindowsOS】JobsFrontendTools/Support/JobsFrontendTools.ps1'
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
# 使用宿主可运行的夹具检查中文选择、已停设备、创建项顺序与精确串号。
function Assert-DeviceRouting {
    & {
        $errors = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($entry, [ref]$null, [ref]$errors)
        if ($errors.Count) { throw ($errors -join "`n") }
        $names = @('Get-Field', 'Get-OnlineAndroidDevices', 'Get-RunningAndroidAvd', 'Select-AndroidDevice', 'Get-HarmonySimulatorInstances', 'Get-OnlineHarmonyDevices', 'Select-HarmonyDevice', 'Invoke-ReactNative')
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
            Refreshed = @{}
            LastLaunch = @()
        }

        function Write-Step { param($Message) }
        function Start-Sleep { param($Seconds) }
        function Find-Tool { 'emulator.exe' }
        function Assert-HarmonyTool { param($File, $Name) }
        function Select-Candidate {
            param($Label, $Choices, $Requested, [switch]$AlwaysAsk)
            $state.Menus[$Label] = @($Choices)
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
                    $states = @(
                        @{ name = '运行中的鸿蒙'; instancePath = (Join-Path $fixture 'HarmonyReady'); uuid = 'instance-ready'; isRunning = $true; 'hw.hdc.port' = 5670 },
                        @{ name = '停止的鸿蒙'; instancePath = $instancePath; uuid = 'instance-stopped'; isRunning = $state.HarmonyStarted; hw = @{hdc = @{port = 5570}} }
                    )
                    if ($state.Refreshed['选择鸿蒙模拟器']) { $states = @($states[1]) }
                    $output = @(ConvertTo-Json -InputObject $states -Depth 6 -Compress)
                }
                '^-start 停止的鸿蒙 -instancePath ' { $state.HarmonyStarted = $true }
                '^list targets$' {
                    $output = @('127.0.0.1:5670')
                    if ($state.Refreshed['选择鸿蒙真机']) { $output += 'new-hardware-id' }
                    else { $output += 'hardware-id' }
                    if ($state.HarmonyStarted) { $output += '127.0.0.1:5570' }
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
        if ((Select-HarmonyDevice $harmony) -cne 'hardware-id' -or ($state.Menus['选择鸿蒙真机'] -join '|') -cne 'hardware-id|刷新设备') {
            throw '鸿蒙真机菜单混进了模拟器或选错设备。'
        }
        $state.Selections.Enqueue('模拟器'); $state.Selections.Enqueue('停止的鸿蒙')
        if ((Select-HarmonyDevice $harmony) -cne '127.0.0.1:5570' -or $state.Menus['选择鸿蒙模拟器'][-1] -cne '新建模拟器…') {
            throw '鸿蒙未确认原实例的 HDC 目标，或创建项没有位于最后。'
        }
        $state.HarmonyStarted = $false
        $state.Selections.Enqueue('模拟器'); $state.Selections.Enqueue('新建模拟器…')
        if ((Select-HarmonyDevice $harmony) -cne '127.0.0.1:5570') { throw '鸿蒙未使用新建实例的 HDC 目标。' }

        $state.Selections.Enqueue('真机'); $state.Selections.Enqueue('刷新设备'); $state.Selections.Enqueue('Phone（phone-2）')
        if ((Select-AndroidDevice $android) -cne 'phone-2' -or
            ($state.Menus['选择 Android 真机'] -join '|') -cne 'Phone（phone-2）|刷新设备') { throw 'Android 真机刷新未移除旧设备或展现新设备。' }
        $state.Selections.Enqueue('模拟器'); $state.Selections.Enqueue('刷新设备'); $state.Selections.Enqueue('Stopped_AVD')
        $state.AndroidStarted = $false
        if ((Select-AndroidDevice $android) -cne 'emulator-5560' -or
            ($state.Menus['选择 Android 模拟器'] -join '|') -cne 'Stopped_AVD|刷新设备|新建模拟器…') { throw 'Android 模拟器刷新未移除旧实例。' }
        $state.Selections.Enqueue('真机'); $state.Selections.Enqueue('刷新设备'); $state.Selections.Enqueue('new-hardware-id')
        if ((Select-HarmonyDevice $harmony) -cne 'new-hardware-id' -or
            ($state.Menus['选择鸿蒙真机'] -join '|') -cne 'new-hardware-id|刷新设备') { throw '鸿蒙真机刷新未展现新设备。' }
        $state.Selections.Enqueue('模拟器'); $state.Selections.Enqueue('刷新设备'); $state.Selections.Enqueue('停止的鸿蒙')
        $state.HarmonyStarted = $false
        if ((Select-HarmonyDevice $harmony) -cne '127.0.0.1:5570' -or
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
    Assert-DeviceRouting
    Assert-JavaScriptRun
    $script:count += 12
    Write-Host "$script:count frontend action assertions passed."
} finally {
    if ([IO.Directory]::Exists($fixture)) { [IO.Directory]::Delete($fixture, $true) }
}
