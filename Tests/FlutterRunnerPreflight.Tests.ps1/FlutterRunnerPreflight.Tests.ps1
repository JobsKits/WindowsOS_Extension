# FlutterRunnerPreflight.Tests.ps1 | WindowsOS@Extension
# Created by Jobs on 2026年11月10日，星期二.
# 临时 SDK / 工程与假工具；不运行用户工程、不联网、不注册扩展。
[CmdletBinding()]
param()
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


function Assert-Preflight {
    param([bool]$Value, [string]$Message)
    if (-not $Value) { throw ('FAIL: ' + $Message) }
    $script:checks++
}

# 双版本工程保留真实的选择、校验和运行编排，边界工具不访问网络或用户 SDK。
function Test-RunnerProjectRoutes {
    param([string]$ModulePath, [string]$Temporary)
    $source = Join-Path $Temporary '源工程 & 100%'
    $copy = Join-Path $Temporary '鸿蒙副本'
    $demo = 'lib/demos/中文 Demo.dart'
    foreach ($path in @($source, $copy)) {
        foreach ($dir in @('lib/demos', 'bin', 'android')) { [void][IO.Directory]::CreateDirectory((Join-Path $path $dir)) }
        [IO.File]::WriteAllText((Join-Path $path $demo), 'void main() {}')
        [IO.File]::WriteAllText((Join-Path $path 'bin/flutter.bat'), 'fixture')
        [IO.File]::WriteAllText((Join-Path $path 'pubspec.yaml'), "name: jobs_flutter_base_config`ndependencies:`n  flutter:`n    sdk: flutter`n")
    }
    [void][IO.Directory]::CreateDirectory((Join-Path $copy 'ohos'))
    [void][IO.Directory]::CreateDirectory((Join-Path $source 'Scripts/Tools/flutter.rb'))
    [IO.File]::WriteAllText((Join-Path $source 'Scripts/Tools/flutter.rb/flutter.rb'), 'fixture')
    [IO.File]::WriteAllText((Join-Path $source 'pubspec.ohos.yaml'), 'fixture')
    [IO.File]::WriteAllText((Join-Path $source '.fvmrc'), '{"flutter":"stable"}')
    $module = Import-Module $ModulePath -Force -PassThru -DisableNameChecking
    try {
        & $module {
            param($Source, $Copy)
            $script:Source = $Source
            $script:Copy = $Copy
            $script:ExpectedPackage = ''
            function script:Find-JobsExecutable { param($Name) if ($Name -ceq 'ruby.exe') { return 'fixture-ruby' }; throw '禁止重选版本' }
            function script:Invoke-JobsSdkLiveProcess {
                param($Start)
                $path = Join-Path $script:Source 'Scripts/Tools/flutter.rb/flutter.rb'
                $option = if ($script:ExpectedPackage) { ' --package ' + (Quote-JobsArgument $script:ExpectedPackage) } else { '' }
                if ($Start.WorkingDirectory -cne $script:Source -or $Start.FileName -cne 'fixture-ruby' -or
                    $Start.Arguments -cnotmatch ('^' + [regex]::Escape((Quote-JobsArgument $path)) + ' (stable|ohos)' + [regex]::Escape($option) + ' launcher$')) { throw '入口参数错误' }
                $platform = $Matches[1]
                $script:Calls += $platform
                $root = $script:Source
                if ($platform -ceq 'ohos') {
                    if ($script:Scenario -ceq 'exit') { return @{ ExitCode=42; StdOut='' } }
                    if ($script:Scenario -ceq 'bad-json') { return @{ ExitCode=0; StdOut='broken' } }
                    $root = if ($script:Scenario -ceq 'same-root') { $script:Source + [IO.Path]::DirectorySeparatorChar } else { $script:Copy }
                }
                $flutter = Join-Path $root 'bin/flutter.bat'
                if ($script:ExpectedPackage) { $root = Join-Path $root ('JobsByPubs/' + $script:ExpectedPackage) }
                return @{ ExitCode=0; StdOut=(@{ root=$root; flutter=$flutter } | ConvertTo-Json -Compress) }
            }
            function script:Write-JobsRunnerDisplayText {}
            function script:Write-JobsRunnerMilestone {}
            function script:Write-JobsRunnerPreflight {}
            function script:Get-JobsRunnerSession { return $null }
            function script:Get-JobsRunnerProjectRoot { return 'original-session' }
            function script:Invoke-JobsRunnerTool {
                param($Flutter,$Arguments)
                if ($Arguments[0] -ceq 'devices') {
                    return '[{"id":"android-1","targetPlatform":"android-arm64","name":"Android"},{"id":"ohos-1","targetPlatform":"ohos-arm64","name":"Harmony"}]'
                }
                return '{"frameworkVersion":"3.41.9","dartSdkVersion":"3.11.0"}'
            }
            function script:Get-JobsRunnerPreflight {
                param($Flutter,$Project)
                $root = if ($script:ExpectedPackage) { [IO.DirectoryInfo]::new($Project).Parent.Parent.Parent.FullName } else { $Project }
                if ($Flutter -cne (Join-Path $root 'bin/flutter.bat')) { throw '工程与 SDK 不匹配' }
                $state = if ($root -ceq $script:Copy -and $script:Scenario -cne 'gate') { 'ready' } else { 'failed' }
                return @{ base=@{State='ready'}; android=@{State='ready'}; ohos=@{State=$state; Detail='fixture'} }
            }
            function script:Repair-JobsRunnerRequiredEnvironment { param($Flutter) return $Flutter }
            function script:Request-JobsRunnerOtherEnvironmentPreparation { throw '不允许后台为双版本工程另选 SDK' }
            function script:Get-JobsRunnerHarmonyDiagnostics { return [pscustomobject]@{Kind='HarmonyDiagnostic';Id='usb-1';Name='HDC'} }
            function script:Select-JobsRunnerChoice {
                if (-not $script:Choices.Count) { throw '选择序列耗尽' }
                $index = $script:Choices.Dequeue()
                if ($index -lt 0) { return [pscustomobject]@{Kind='Back'} }
                return [pscustomobject]@{Kind='Selected'; Index=$index}
            }
            function script:Test-JobsPrepareCompatibility { return @{ compatible=($script:Scenario -cne 'incompatible'); projectName='jobs_flutter_base_config' } }
            function script:Invoke-JobsRunnerReadOnlyTool { return '  hap   fixture' }
            function script:Invoke-JobsRunnerPrepareHarmony {
                param($Flutter,$Project,$DiagnosticKey)
                $sdk = Initialize-JobsPrepareSdk $Flutter $Project -RefreshCompatible
                return @{Flutter=$sdk.Flutter; DiagnosticKey=$DiagnosticKey; DeviceId=$DiagnosticKey; DevicePlatform='ohos-arm64'; Environment=@{}}
            }
            function script:Start-JobsRunnerExistingHarmony {
                param($Flutter,$Project)
                if ($Project -cne $script:Copy -or $Flutter -cne (Join-Path $script:Copy 'bin/flutter.bat')) { throw '虚拟设备没有切换副本' }
                if ($script:Scenario -ceq 'back') { return @{Kind='Back'} }
                $id = Start-JobsRunnerHarmonyPreparation $Flutter $Project '127.0.0.1:5555'
                return @{Kind='Ready'; Id=$id; Platform='ohos-arm64'; Environment=@{}}
            }
            function script:Initialize-JobsRunnerPlatformSdk {}
            function script:Start-JobsRunnerSession {
                param($Project,$Flutter,$Device,$Root,$Entry)
                $script:Session = @($Project,$Flutter,$Device,$Root,$Entry)
                return 'fixture'
            }
            function script:Show-JobsRunnerLog {}
        } $source $copy
        $ids = @{android='android-1'; physical='ohos-1'; diagnostic='usb-1'; virtual='127.0.0.1:5555'; back='android-1'}
        $errors = @{exit='退出码 42'; 'bad-json'='单行 JSON'; 'same-root'='独立副本'; incompatible='工程指定的鸿蒙 SDK'; gate='运行前体检未通过'}
        foreach ($scenario in @('android','physical','diagnostic','virtual','back','exit','bad-json','same-root','incompatible','gate')) {
            & $module {
                param($Scenario)
                $script:Scenario = $Scenario
                $script:Session = $null
                $script:Calls = @()
                $script:Choices = New-Object System.Collections.Queue
                $choices = switch ($Scenario) {
                    'android' { 0,0 }
                    'diagnostic' { 0,2 }
                    'virtual' { 1,1 }
                    'back' { 1,1,-1,0,0 }
                    default { 0,1 }
                }
                foreach ($choice in $choices) { $script:Choices.Enqueue($choice) }
            } $scenario
            $failure = ''
            try { & $module { param($Target) Invoke-JobsFlutterRunAction $Target } (Join-Path $source $demo) }
            catch { $failure = $_.Exception.Message }
            $session = & $module { $script:Session }
            $calls = & $module { $script:Calls -join ',' }
            $expectedCalls = if ($scenario -ceq 'android') { 'stable' } else { 'stable,ohos' }
            Assert-Preflight ($calls -ceq $expectedCalls) ("$scenario 按平台调用工程入口。$failure")
            if ($ids.ContainsKey($scenario)) {
                $target = if ($scenario -in @('android','back')) { $source } else { $copy }
                $expected = @($target,(Join-Path $target 'bin/flutter.bat'),$ids[$scenario],'original-session',(Join-Path $target $demo))
                Assert-Preflight (-not $failure -and ($session -join '|') -ceq ($expected -join '|')) ("$scenario 工程、SDK、设备与入口一致。$failure")
            } else {
                Assert-Preflight ($failure -match $errors[$scenario] -and -not $session) ("$scenario 失败不启动。$failure")
            }
        }
        # 示例没有自己的普通版 SDK，运行目录与入口保留最近的 example 包边界。
        $examples = @(
            @{ Package='JobsRefreshByPub/example'; Name='jobs_refresh_load_example'; Demos=@('上拉加载&下拉刷新/Refresh.dart','上拉加载&下拉刷新/JobsRefreshLoad.dart') },
            @{ Package='JobsRunnersByPub/example'; Name='jobs_runners_example'; Demos=@('lib/main.dart') }
        )
        foreach ($example in $examples) {
            $relative = 'JobsByPubs/' + $example.Package
            $original = Join-Path $source $relative
            $harmony = Join-Path $copy $relative
            foreach ($project in @($original,$harmony)) {
                foreach ($file in $example.Demos) {
                    $path = Join-Path $project $file
                    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
                    [IO.File]::WriteAllText($path,'void main() {}')
                }
                [IO.File]::WriteAllText((Join-Path $project 'pubspec.yaml'), ("name: " + $example.Name + "`ndependencies:`n  flutter:`n    sdk: flutter`n"))
            }
            $marker = Join-Path $original 'pubspec.ohos.yaml'
            if ([IO.File]::Exists($marker)) { [IO.File]::Delete($marker) }
            Assert-Preflight ($null -eq (& $module { param($Path) Get-JobsRunnerProjectLauncher $Path } $original)) '缺少示例专版清单不使用主工程入口'
            [IO.File]::WriteAllText($marker, 'fixture')
            if ($example.Package -ceq 'JobsRefreshByPub/example') {
                $failure = ''
                try { & $module { param($Target) Invoke-JobsFlutterRunAction $Target } $original }
                catch { $failure = $_.Exception.Message }
                Assert-Preflight ($failure -match 'Refresh\.dart.*JobsRefreshLoad\.dart') '多入口目录要求选择具体 Demo'
            }
            foreach ($file in $example.Demos) {
                & $module {
                    param($Package)
                    $script:ExpectedPackage = $Package
                    $script:Scenario = 'physical'
                    $script:Calls = @()
                    $script:Session = $null
                    $script:Choices = New-Object System.Collections.Queue
                    $script:Choices.Enqueue(0)
                    $script:Choices.Enqueue(0)
                } $example.Package
                & $module { param($Target) Invoke-JobsFlutterRunAction $Target } (Join-Path $original $file)
                $session = & $module { $script:Session }
                $expected = @($harmony,(Join-Path $copy 'bin/flutter.bat'),'ohos-1','original-session',(Join-Path $harmony $file))
                Assert-Preflight ((& $module { $script:Calls -join ',' }) -ceq 'stable,ohos') ("$file 沿用主工程入口和精确 --package 参数")
                Assert-Preflight (($session -join '|') -ceq ($expected -join '|')) ("$file 鸿蒙运行目录与 Demo 同属示例副本")
            }
        }
        Assert-Preflight ([IO.File]::ReadAllText((Join-Path $source '.fvmrc')) -ceq '{"flutter":"stable"}' -and -not [IO.Directory]::Exists((Join-Path $source 'ohos'))) '保留主工程 FVM 及目录'
        [IO.File]::WriteAllText((Join-Path $source 'pubspec.yaml'), "name: unrelated`n  name: jobs_flutter_base_config`n")
        Assert-Preflight ($null -eq (& $module { param($Path) Get-JobsRunnerProjectLauncher $Path } $source)) '其他包同名文件不触发项目入口'
        Assert-Preflight ($null -eq (& $module { param($Path) Get-JobsRunnerProjectLauncher $Path } $original)) '主工程身份改变后示例不再借用入口'
    } finally { Remove-Module $module }
}

function Invoke-PreflightTests {
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    $temporary = Join-Path ([IO.Path]::GetTempPath()) ('JobsRunnerPreflight-' + [guid]::NewGuid().ToString('N'))
    $script:checks = 0
    $oldToolHome = $env:TOOL_HOME
    $oldStudioHome = $env:DEVECO_STUDIO_HOME
    $oldAndroidHome = $env:ANDROID_HOME
    $oldAndroidRoot = $env:ANDROID_SDK_ROOT
    try {
        $project = Join-Path $temporary '工程 中文 & 100%'
        $sdk = Join-Path $temporary 'sdk'
        $android = Join-Path $temporary 'android'
        $harmony = Join-Path $temporary 'deveco'
        foreach ($directory in @($project, (Join-Path $project '.dart_tool'), (Join-Path $project 'android'), (Join-Path $project 'windows'), (Join-Path $project 'web'), (Join-Path $project 'ohos/AppScope'), (Join-Path $sdk 'bin/cache/dart-sdk/bin'), (Join-Path $sdk 'packages/flutter_tools/.dart_tool'), (Join-Path $sdk 'packages/flutter'), (Join-Path $android 'platform-tools'), (Join-Path $harmony 'sdk/default/openharmony/ets'), (Join-Path $harmony 'sdk/default/openharmony/native'), (Join-Path $harmony 'sdk/default/openharmony/toolchains'))) { [void][IO.Directory]::CreateDirectory($directory) }
        foreach ($path in @((Join-Path $sdk 'bin/flutter.bat'), (Join-Path $sdk 'bin/cache/dart-sdk/bin/dart.exe'), (Join-Path $sdk 'bin/cache/flutter_tools.snapshot'), (Join-Path $sdk 'packages/flutter_tools/.dart_tool/package_config.json'), (Join-Path $project 'android/gradlew.bat'), (Join-Path $android 'platform-tools/adb.exe'), (Join-Path $project 'ohos/build-profile.json5'), (Join-Path $project 'ohos/oh-package.json5'), (Join-Path $project 'ohos/AppScope/app.json5'), (Join-Path $project 'ohos/hvigorfile.ts'))) { [IO.File]::WriteAllText($path, 'fixture') }
        [IO.File]::WriteAllText((Join-Path $project 'pubspec.yaml'), "name: fixture`ndependencies:`n  flutter:`n    sdk: flutter`n")
        [IO.File]::WriteAllText((Join-Path $sdk 'packages/flutter/pubspec.yaml'), 'name: flutter')
        $validPackages=@{configVersion=2;packages=@(@{name='fixture';rootUri='../'},@{name='flutter';rootUri=[Uri]::new((Join-Path $sdk 'packages/flutter/') ).AbsoluteUri})}|ConvertTo-Json -Depth 8
        [IO.File]::WriteAllText((Join-Path $project '.dart_tool/package_config.json'),$validPackages)
        foreach ($name in @('node.exe', 'ohpm.bat', 'hvigorw.bat', 'hdc.exe', 'java.exe')) { [IO.File]::WriteAllText((Join-Path $harmony $name), 'fixture') }
        $tools = Join-Path $android 'cmdline-tools/latest/lib'
        [void][IO.Directory]::CreateDirectory($tools)
        foreach ($name in @('sdkmanager-classpath.jar', 'avdmanager-classpath.jar')) { [IO.File]::WriteAllText((Join-Path $tools $name), 'fixture') }
        $env:ANDROID_HOME = $android
        $env:ANDROID_SDK_ROOT = $android
        $healthyDoctor = "[✓] Flutter (Channel stable, 3.47.8)`n[✓] Android toolchain - develop for Android devices`n[!] Xcode - unavailable on Windows`n[✓] Visual Studio - develop Windows apps`n[✓] Chrome - develop for web`n[!] Connected device (no devices available)"
        $healthyScope = '{"schemaVersion":1,"complete":true,"validators":[{"title":"Android toolchain - develop for Android devices","type":"success","statusInfo":"fixture","messages":[]},{"title":"Visual Studio - develop Windows apps","type":"success","statusInfo":"fixture","messages":[]},{"title":"Chrome - develop for web","type":"success","statusInfo":"fixture","messages":[]}]}'
        foreach ($relative in @('【WindowsOS】从终端运行 Flutter 项目/Scripts/Action.psm1', '【WindowsOS】Flutter开发相关辅助工具/Scripts/Actions/run/Scripts/Action.psm1')) {
            $module = Import-Module (Join-Path $root $relative) -Force -PassThru -DisableNameChecking
            $paths = &$module { Get-JobsRunnerPreflightAndroidPaths }
            Assert-Preflight ($paths.Sdk -ceq $android -and $paths.Tools -ceq (Split-Path -Parent $tools)) '复用现有Android定位器且不进入修复或创建流程'
            if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) {
                $value = &$module { param($Project) Invoke-JobsRunnerReadOnlyTool '/usr/bin/printf' @('preflight-value') $Project 3 } $project
                Assert-Preflight ($value -ceq 'preflight-value') '真实隔离子进程完整捕获输出，不依赖Flutter或下载器'
                $failed = $false
                try { &$module { param($Project) Invoke-JobsRunnerReadOnlyTool '/usr/bin/false' @() $Project 3 } $project } catch { $failed = $true }
                Assert-Preflight $failed '真实子进程失败码不能判作通过'
            }
            & $module {
                param($Doctor, $Android, $Harmony)
                $script:Doctor = $Doctor
                $script:Android = $Android
                $script:Harmony = $Harmony
                $script:HasHap = $true
                $script:PreflightCalls = [Collections.Generic.List[string]]::new()
                function script:Invoke-JobsRunnerReadOnlyTool {
                    param($Executable, $Arguments)
                    $script:PreflightCalls.Add(($Arguments -join ' '))
                    if (@($Arguments | Where-Object { $_ -match 'DoctorScope\.dart$' }).Count) { return $script:Doctor }
                    if ($Arguments -contains 'plugins') {
                        $projectArg=$Arguments[[Array]::IndexOf($Arguments,'plugins')-1]
                        if ((Get-Content -LiteralPath (Join-Path $projectArg 'pubspec.yaml') -Raw) -match 'plugin:') { throw '原生插件尚未声明 ohos 支持。' }
                        return 'ok'
                    }
                    if ($Arguments -contains '--machine') { return '{"frameworkVersion":"3.47.8","dartSdkVersion":"3.13.7"}' }
                    if ($Arguments -contains 'build') { if ($script:HasHap) { return "Available subcommands:`n  hap  Build Harmony application" }; return 'Only apk and ios build commands' }
                    return 'fixture-version'
                }
                function script:Get-JobsRunnerSdkContext { return [pscustomobject]@{ DeclaredFlutter = '3.47.8'; FlutterVersion = '3.47.8' } }
                function script:Get-JobsRunnerPreflightAndroidPaths { return [pscustomobject]@{ Sdk = $script:Android; Tools = 'existing-cmdline-tools' } }
                function script:Get-JobsRunnerHarmonyRoot { return $script:Harmony }
                function script:Invoke-JobsSdkAcquireProcess { throw '检查禁止获取 SDK' }
            } $healthyScope $android $harmony
            $report = & $module { param($Flutter, $Project) Get-JobsRunnerPreflight $Flutter $Project } (Join-Path $sdk 'bin/flutter.bat') $project
            Assert-Preflight ($report.base.State -ceq 'ready' -and $report.android.State -ceq 'ready' -and $report.ohos.State -ceq 'ready') ($relative + ' 三端检查及公共环境完整通过：' + ($report|ConvertTo-Json -Depth 6 -Compress))
            Assert-Preflight ($report.ios.State -ceq 'not-applicable') 'Windows明确显示iOS不适用'
            $failed = $false
            try { & $module { param($Output) ConvertFrom-JobsRunnerDoctorScope $Output } ('[   +2 ms] ' + $healthyScope) } catch { $failed = $true }
            Assert-Preflight $failed '结构化体检拒绝带verbose时间前缀的畸形JSON，不凭残余正文放行'
            & $module { param($Report) Assert-JobsRunnerPreflight $Report 'android' } $report
            Assert-Preflight ((@(& $module { $script:PreflightCalls.ToArray() }) -join '|') -notmatch '(?:precache|pub get|flutter run|install|create)') '只读检查未调用安装、缓存获取、生成或运行'

            $indexPath=Join-Path $project '.dart_tool/package_config.json'
            $savedIndex=[IO.File]::ReadAllText($indexPath)
            $wrongSdk=Join-Path $temporary 'Wrong SDK'
            [void][IO.Directory]::CreateDirectory((Join-Path $wrongSdk 'packages/flutter'))
            [IO.File]::WriteAllText((Join-Path $wrongSdk 'packages/flutter/pubspec.yaml'),'name: flutter')
            $wrongConfig=$savedIndex|ConvertFrom-Json
            @($wrongConfig.packages|Where-Object{$_.name-ceq'flutter'})[0].rootUri=[Uri]::new((Join-Path $wrongSdk 'packages/flutter/')).AbsoluteUri
            [IO.File]::WriteAllText($indexPath,($wrongConfig|ConvertTo-Json -Depth 8))
            $blocked=$false
            try{&$module {param($Project,$Flutter)Assert-JobsRunnerProjectPackages $Project -Flutter $Flutter} $project (Join-Path $sdk 'bin/flutter.bat')}catch{$blocked=$_.Exception.Message-match'本次所选 Flutter SDK'}
            Assert-Preflight $blocked '依赖目录存在但flutter包指向另一SDK时不能判定公共依赖健康'
            [IO.File]::WriteAllText($indexPath,$savedIndex)
            $linkSdk=Join-Path $temporary ('FvmSdkLink-'+[guid]::NewGuid().ToString('N'))
            $linked=$false
            try{[void](New-Item -ItemType SymbolicLink -Path $linkSdk -Target $sdk -ErrorAction Stop);$linked=$true}catch{}
            if($linked){
                & $module {param($Project,$Flutter)Assert-JobsRunnerProjectPackages $Project -Flutter $Flutter} $project (Join-Path $linkSdk 'bin/flutter.bat')
                Assert-Preflight $true 'FVM链接入口与真实SDK包路径经实际链接解析可判为同一SDK'
            }
            [IO.File]::Move((Join-Path $harmony 'hdc.exe'), (Join-Path $harmony 'hdc.exe.saved'))
            & $module { function script:Find-JobsExecutable { return $null } }
            $missingHdc = & $module { param($Flutter, $Project) Get-JobsRunnerPreflight $Flutter $Project } (Join-Path $sdk 'bin/flutter.bat') $project
            Assert-Preflight ($missingHdc.ohos.State -ceq 'failed' -and $missingHdc.ohos.Detail -match 'hdc') '缺少HDC单独显示鸿蒙失败而非设备列表消失'
            [IO.File]::Move((Join-Path $harmony 'hdc.exe.saved'), (Join-Path $harmony 'hdc.exe'))
            [IO.File]::Move((Join-Path $project 'ohos/AppScope/app.json5'), (Join-Path $project 'ohos/AppScope/app.json5.saved'))
            $missingProject = & $module { param($Flutter, $Project) Get-JobsRunnerPreflight $Flutter $Project } (Join-Path $sdk 'bin/flutter.bat') $project
            Assert-Preflight ($missingProject.ohos.State -ceq 'failed' -and $missingProject.ohos.Detail -match 'app.json5') '缺少鸿蒙工程清单不通过且不生成平台'
            [IO.File]::Move((Join-Path $project 'ohos/AppScope/app.json5.saved'), (Join-Path $project 'ohos/AppScope/app.json5'))
            $specPath = Join-Path $project 'pubspec.yaml'
            $originalSpec = [IO.File]::ReadAllText($specPath)
            [IO.File]::WriteAllText($specPath, $originalSpec + "flutter:`n  plugin:`n    platforms:`n      android:`n        package: fixture`n")
            $missingPlugin = & $module { param($Flutter, $Project) Get-JobsRunnerPreflight $Flutter $Project } (Join-Path $sdk 'bin/flutter.bat') $project
            Assert-Preflight ($missingPlugin.ohos.State -ceq 'failed' -and $missingPlugin.ohos.Detail -match '原生插件') '原生插件没有ohos声明拒绝鸿蒙运行'
            [IO.File]::WriteAllText($specPath, $originalSpec)
            & $module { $script:HasHap = $false }
            $ordinarySdk = & $module { param($Flutter, $Project) Get-JobsRunnerPreflight $Flutter $Project } (Join-Path $sdk 'bin/flutter.bat') $project
            Assert-Preflight ($ordinarySdk.android.State -ceq 'ready' -and $ordinarySdk.ohos.State -ceq 'failed' -and $ordinarySdk.ohos.Detail -match 'HAP') '普通Flutter仍显示鸿蒙HAP能力缺失，Android保持可运行'
            & $module { $script:HasHap = $true }

            $report.ohos.State = 'failed'
            $report.ohos.Detail = '缺少 HDC / ohos 工程'
            & $module { param($Report) Assert-JobsRunnerPreflight $Report 'android' } $report
            Assert-Preflight $true '鸿蒙未就绪不阻断健康Android目标'
            $failed = $false
            try { & $module { param($Report) Assert-JobsRunnerPreflight $Report 'ohos-arm64' } $report } catch { $failed = $_.Exception.Message -match '缺少 HDC' }
            Assert-Preflight $failed '选择未健康鸿蒙目标明确阻断'
            $failed = $false
            try { & $module { param($Report) Assert-JobsRunnerPreflight $Report '' } $report } catch { $failed = $true }
            Assert-Preflight $failed '设备未声明平台时拒绝运行'

            & $module { $script:Doctor = '[!] Android toolchain - no license'; }
            $report = & $module { param($Flutter, $Project) Get-JobsRunnerPreflight $Flutter $Project } (Join-Path $sdk 'bin/flutter.bat') $project
            Assert-Preflight ($report.base.State -ceq 'failed') '畸形doctor输出无法宣称基础环境健康'
            & $module { param($Doctor) $script:Doctor = $Doctor.Replace('"type":"success"', '"type":"partial"') } $healthyScope
            $report = & $module { param($Flutter, $Project) Get-JobsRunnerPreflight $Flutter $Project } (Join-Path $sdk 'bin/flutter.bat') $project
            Assert-Preflight ($report.base.State -ceq 'ready' -and $report.android.State -ceq 'failed') 'doctor退出成功但平台警告仍失败'
            $failed = $false
            try { & $module { param($Report) Assert-JobsRunnerPreflight $Report 'android' } $report } catch { $failed = $true }
            Assert-Preflight $failed '警告平台无法进入flutter run'

            & $module { param($Doctor) $script:Doctor = $Doctor; function script:Get-JobsRunnerSdkContext { return [pscustomobject]@{ DeclaredFlutter='3.47.8'; FlutterVersion='3.41.9+ohos-1.0.2' } } } $healthyScope
            $report = & $module { param($Flutter, $Project) Get-JobsRunnerPreflight $Flutter $Project } (Join-Path $sdk 'bin/flutter.bat') $project
            Assert-Preflight ($report.base.State -ceq 'failed' -and $report.base.Detail -match 'FVM 声明') 'SDK与工程声明不匹配明确失败'
            & $module { function script:Get-JobsRunnerSdkContext { return [pscustomobject]@{ DeclaredFlutter='3.47.8'; FlutterVersion='3.47.8' } }; function script:Invoke-JobsRunnerReadOnlyTool { throw 'fixture timeout' } }
            $report = & $module { param($Flutter, $Project) Get-JobsRunnerPreflight $Flutter $Project } (Join-Path $sdk 'bin/flutter.bat') $project
            Assert-Preflight ($report.base.State -ceq 'failed' -and $report.base.Detail -match 'timeout') '命令超时或执行失败保持失败状态'
            Remove-Module $module

            Test-RunnerProjectRoutes (Join-Path $root $relative) $temporary

            # 保留真实运行编排与门禁，仅替代边界上的 SDK / 设备 / 宿主。
            foreach ($scenario in @('pass', 'base-fail', 'target-fail', 'cancel')) {
                $module = Import-Module (Join-Path $root $relative) -Force -PassThru -DisableNameChecking
                & $module {
                    param($Scenario)
                    $script:Scenario = $Scenario
                    $script:Checks = 0; $script:Starts = 0; $script:Precache = 0; $script:Selections = 0; $script:Discovery = 0
                    function script:Assert-JobsFlutterProject { }
                    function script:Get-JobsRunnerProjectRoot { return 'fixture-runs' }
                    function script:Get-JobsRunnerSession { return $null }
                    function script:Get-JobsRunnerFlutter { return 'fixture-flutter' }
                    function script:Invoke-JobsRunnerTool { return '{"frameworkVersion":"fixture"}' }
                    function script:Initialize-JobsRunnerDiscoverySdk { $script:Discovery++ }
                    function script:Get-JobsRunnerPreflight {
                        $script:Checks++
                        $base = if ($script:Scenario -ceq 'base-fail') { 'failed' } else { 'ready' }
                        $android = if ($script:Scenario -ceq 'target-fail' -and $script:Checks -gt 1) { 'failed' } else { 'ready' }
                        return @{ base = (New-JobsRunnerPreflightStatus 'Flutter' $base 'fixture'); android = (New-JobsRunnerPreflightStatus 'Android' $android 'fixture'); ohos = (New-JobsRunnerPreflightStatus '鸿蒙' 'failed' '缺少 HDC') }
                    }
                    function script:Repair-JobsRunnerRequiredEnvironment { param($Flutter) return $Flutter }
                    function script:Request-JobsRunnerOtherEnvironmentPreparation { }
                    function script:Write-JobsRunnerPreflight { }
                    function script:Select-JobsRunnerDevice { $script:Selections++; if ($script:Scenario -ceq 'cancel') { return $null }; $script:RunnerSelectedPlatform = 'android'; return 'phone-1' }
                    function script:Initialize-JobsRunnerPlatformSdk { $script:Precache++ }
                    function script:Start-JobsRunnerSession { $script:Starts++; return 'fixture-session' }
                    function script:Show-JobsRunnerLog { }
                } $scenario
                $failed = $false
                try { & $module { param($Project) Invoke-JobsFlutterRunAction $Project } $project } catch { $failed = $true }
                $counts = & $module { @($script:Starts, $script:Precache, $script:Selections, $script:Checks, $script:Discovery) }
                Assert-Preflight ($counts[4] -eq 1) '保留独立SDK准备流程'
                if ($scenario -ceq 'pass') { Assert-Preflight (-not $failed -and $counts[0] -eq 1 -and $counts[1] -eq 1 -and $counts[3] -eq 3) '健康目标准备后复查三次，缓存准备与应用启动各一次' }
                elseif ($scenario -ceq 'base-fail') { Assert-Preflight ($failed -and $counts[0] -eq 0 -and $counts[1] -eq 0 -and $counts[2] -eq 0) '公共依赖先修复并复检，仍失败时不选择设备或准备平台SDK' }
                elseif ($scenario -ceq 'target-fail') { Assert-Preflight ($failed -and $counts[0] -eq 0 -and $counts[1] -eq 0) '目标复检失败时不获取目标缓存、不启动应用' }
                else { Assert-Preflight (-not $failed -and $counts[0] -eq 0 -and $counts[1] -eq 0 -and $counts[3] -eq 1) '取消后不复检、不准备目标、不启动应用' }
                Remove-Module $module
            }
        }
        foreach ($relative in @('【WindowsOS】从终端运行 Flutter 项目/Scripts/Action.psm1', '【WindowsOS】Flutter开发相关辅助工具/Scripts/Actions/run/Scripts/Action.psm1')) {
            $module=Import-Module (Join-Path $root $relative) -Force -PassThru -DisableNameChecking
            $usb=@(
                [pscustomobject]@{FriendlyName='HDC Device';InstanceId='USB\VID_12D1&PID_1101\phone-ready'},
                [pscustomobject]@{FriendlyName='HDC Interface';InstanceId='USB\VID_12D1&PID_1101&MI_00\7&generated'},
                [pscustomobject]@{FriendlyName='HUAWEI Keyboard';InstanceId='USB\VID_12D1&PID_9999\keyboard'},
                [pscustomobject]@{FriendlyName='HDC Keyboard';InstanceId='USB\VID_1234&PID_9999\other-keyboard'},
                [pscustomobject]@{FriendlyName='HUAWEI ADB Interface';InstanceId='USB\VID_12D1&PID_107E\android-phone'},
                [pscustomobject]@{FriendlyName='HDC Controller';InstanceId='PCI\VID_1234&PID_1101\controller'},
                [pscustomobject]@{FriendlyName='HDC Device';InstanceId='USB\VID_12D1&PID_1101\old-phone';Present=$false}
            )
            $filtered=@(&$module {param($Usb) ConvertFrom-JobsRunnerHarmonyUsb $Usb} $usb)
            Assert-Preflight ($filtered.Count-eq1-and$filtered[0].Serial-ceq'phone-ready') 'USB识别排除普通华为外设、ADB、非USB与断开记录，并合并HDC父子接口'
            &$module {
                param($Usb)
                $script:UsbFixture=$Usb;$script:HdcFixture='fixture-hdc';$script:TargetText="phone-ready`nphone-unready`n[Empty]`nphone-unready"
                function script:Get-JobsRunnerHdcExecutable {return $script:HdcFixture}
                function script:Get-JobsRunnerUsbInventory {return $script:UsbFixture}
                function script:Invoke-JobsRunnerReadOnlyTool {return $script:TargetText}
            } $usb
            $runnable=@([pscustomobject]@{id='phone-ready';targetPlatform='ohos-arm64'})
            $rows=@(&$module {param($Devices,$Project) Get-JobsRunnerHarmonyDiagnostics $Devices $Project} $runnable $project)
            Assert-Preflight ($rows.Count-eq1-and$rows[0].Id-ceq'phone-unready'-and$rows[0].Kind-ceq'HarmonyDiagnostic') 'HDC目标去重可运行Flutter设备并排除空清单与重复ID'
            &$module {$script:TargetText='127.0.0.1:5555';$script:UsbFixture=@([pscustomobject]@{Name='HDC Device';PNPDeviceID='USB\VID_12D1&PID_1101&MI_00\7&untrusted';Present=$true})}
            $rows=@(&$module {param($Project) Get-JobsRunnerHarmonyDiagnostics -Devices @([pscustomobject]@{id='127.0.0.1:5555'}) -Project $Project} $project)
            Assert-Preflight ($rows.Count-eq1-and$rows[0].Name-ceq'鸿蒙USB设备—已连接，环境未就绪') '其它可运行HDC模拟器不能掩盖尚未映射的USB真机，兼容CIM设备字段'
            &$module {param($Usb) $script:UsbFixture=$Usb} $usb
            $noOhos=Join-Path $temporary 'no-ohos';[void][IO.Directory]::CreateDirectory($noOhos)
            &$module {$script:HdcFixture=$null}
            $rows=@(&$module {param($Project) Get-JobsRunnerHarmonyDiagnostics -Devices @() -Project $Project -Preflight @{ohos=@{State='failed';Detail='缺少HAP支持'}}} $noOhos)
            Assert-Preflight ($rows.Count-eq1-and$rows[0].Name-ceq'鸿蒙USB设备—已连接，环境未就绪') '无HDC工具时仍以原生USB证据显示已连接鸿蒙'
            Assert-Preflight ($rows[0].Detail-match'没有找到 hdc'-and$rows[0].Detail-match'没有 ohos/'-and$rows[0].Detail-match'HAP') 'USB诊断包含真实工具、工程及SDK缺项'
            &$module {$script:HdcFixture='fixture-hdc';$script:TargetText='[Empty]'}
            $rows=@(&$module {param($Project) Get-JobsRunnerHarmonyDiagnostics -Devices @() -Project $Project} $project)
            Assert-Preflight ($rows.Count-eq1-and$rows[0].Detail-match'USB 调试授权') 'HDC无目标但USB可见时提示手机授权，不假造可运行ID'
            &$module {function script:Invoke-JobsRunnerReadOnlyTool {throw 'fixture HDC timeout'}}
            $rows=@(&$module {param($Project) Get-JobsRunnerHarmonyDiagnostics -Devices @() -Project $Project} $project)
            Assert-Preflight ($rows.Count-eq1-and$rows[0].Detail-match'timeout') 'HDC超时仍保留USB诊断及失败原因'
            &$module {$script:HdcFixture=$null;$script:UsbFixture=@([pscustomobject]@{FriendlyName='HUAWEI Keyboard';InstanceId='USB\VID_12D1&PID_9999\keyboard'})}
            $rows=@(&$module {param($Project) Get-JobsRunnerHarmonyDiagnostics -Devices @() -Project $Project} $project)
            Assert-Preflight ($rows.Count-eq0) '没有HDC调试证据时不把普通华为外设冒充鸿蒙手机'
            Remove-Module $module
        }
        $setupRoot=Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts'
        $setupSource=[IO.File]::ReadAllText((Join-Path $setupRoot 'ProjectSetup.psm1'))
        $toolsSource=[IO.File]::ReadAllText((Resolve-JobsScriptLayoutPath (Join-Path $setupRoot 'ProjectSetupRun.ps1')))
        Assert-Preflight ($setupSource.Contains('Invoke-JobsSetupScopedDoctor') -and $setupSource -notmatch 'Invoke-JobsSetupRunVerification|run\.launch') '一键配置仅保留指定工具链检查'
        Assert-Preflight ($toolsSource -notmatch 'Select-JobsSetupDevice|New-JobsSetupAvd|app\.started|Invoke-JobsSetupRunVerification') '项目配置不再提供设备和应用运行入口'
        foreach ($relative in @('【WindowsOS】从终端运行 Flutter 项目/Scripts/Action.psm1','【WindowsOS】Flutter开发相关辅助工具/Scripts/Actions/run/Scripts/Action.psm1')) {
            $module=Import-Module (Join-Path $root $relative) -Force -PassThru -DisableNameChecking
            & $module {
                $script:Rows=[Collections.Generic.List[object]]::new()
                function script:Write-JobsRunnerDisplayText { param($Object,$ForegroundColor) $script:Rows.Add([pscustomobject]@{Text=[string]$Object;Color=[string]$ForegroundColor}) }
                function script:Write-JobsRunnerMilestone { }
            }
            & $module { Write-JobsRunnerPreflight @{base=(New-JobsRunnerPreflightStatus 'Flutter' 'ready' '检查1；检查2');android=(New-JobsRunnerPreflightStatus 'Android' 'failed' "缺项1`n缺项2")} }
            $rows=@(& $module {$script:Rows.ToArray()})
            Assert-Preflight ($rows.Count-eq4-and$rows[0].Text.StartsWith('✅')-and$rows[1].Color-ceq'Green'-and$rows[2].Text.StartsWith('❌')-and$rows[3].Color-ceq'Red') '体检每条独立换行，通过绿勾，不满足整条红叉'
            $scopeRoot=Join-Path $temporary ('report-scope-'+[guid]::NewGuid().ToString('N'))
            $scopeProject=Join-Path $scopeRoot 'Project A';$otherProject=Join-Path $scopeRoot 'Project B'
            $scopeSdk=Join-Path $scopeRoot 'Sdk A';$otherSdk=Join-Path $scopeRoot 'Sdk B'
            foreach($directory in @($scopeProject,$otherProject,(Join-Path $scopeSdk 'bin/internal'),(Join-Path $otherSdk 'bin/internal'))){[void][IO.Directory]::CreateDirectory($directory)}
            [IO.File]::WriteAllText((Join-Path $scopeSdk 'bin/internal/engine.version'),'engine-one')
            [IO.File]::WriteAllText((Join-Path $otherSdk 'bin/internal/engine.version'),'engine-two')
            $scopeFlutter=Join-Path $scopeSdk 'bin/flutter.bat';$otherFlutter=Join-Path $otherSdk 'bin/flutter.bat'
            & $module {
                param($Flutter,$Project)
                Reset-JobsRunnerPreflightDisplay
                $script:Rows.Clear()
                $script:DisplayReport=@{base=(New-JobsRunnerPreflightStatus 'Flutter' 'ready' '基础检查通过');ohos=(New-JobsRunnerPreflightStatus '鸿蒙' 'failed' "未适配插件：`n- plugin_a`n- plugin_b")}
                Write-JobsRunnerPreflight $script:DisplayReport $Flutter $Project
            } $scopeFlutter $scopeProject
            $rows=@(&$module {$script:Rows.ToArray()})
            Assert-Preflight ($rows.Count-eq4-and($rows.Text-join'|').Contains('plugin_b')) '同轮首份体检完整展示全部状态及插件明细'
            & $module {param($Flutter,$Project)$script:Rows.Clear();Write-JobsRunnerPreflight $script:DisplayReport $Flutter $Project} $scopeFlutter $scopeProject
            Assert-Preflight ((&$module {$script:Rows.Count})-eq0) '相同scope且结果未变化时不重复完整插件清单'
            $gateFailed=$false
            try{&$module {Assert-JobsRunnerPreflight $script:DisplayReport 'ohos-arm64'}}catch{$gateFailed=$_.Exception.Message.Contains('plugin_a')}
            Assert-Preflight $gateFailed '展示未变化仍保留完整真实报告，运行门禁继续阻断失败平台'
            & $module {param($Flutter,$Project)$script:Rows.Clear();$script:DisplayReport.ohos.Detail="未适配插件：`n- plugin_a`n- plugin_b`n- plugin_c";Write-JobsRunnerPreflight $script:DisplayReport $Flutter $Project} $scopeFlutter $scopeProject
            $rows=@(&$module {$script:Rows.ToArray()})
            Assert-Preflight ($rows.Count-eq4-and($rows.Text-join'|').Contains('plugin_c')-and($rows.Text-join'|')-notmatch'Flutter') '原报告对象的插件详情变化时完整展示该项，其它平台不重复'
            & $module {param($Flutter,$Project)$script:Rows.Clear();$script:DisplayReport.ohos=New-JobsRunnerPreflightStatus '鸿蒙' 'ready' '工具链与插件检查通过';Write-JobsRunnerPreflight $script:DisplayReport $Flutter $Project} $scopeFlutter $scopeProject
            $rows=@(&$module {$script:Rows.ToArray()})
            Assert-Preflight ($rows.Count-eq1-and$rows[0].Color-ceq'Green'-and$rows[0].Text.StartsWith('✅')) '未就绪恢复通过时只展示恢复项，旧错误清单不重放'
            [IO.File]::WriteAllText((Join-Path $scopeSdk 'bin/internal/engine.version'),'engine-updated-at-same-path')
            & $module {param($Flutter,$Project)$script:Rows.Clear();Write-JobsRunnerPreflight $script:DisplayReport $Flutter $Project} $scopeFlutter $scopeProject
            Assert-Preflight ((&$module {$script:Rows.Count})-eq2) '同SDK路径的engine身份改变时重新全量展示'
            [IO.File]::WriteAllText((Join-Path $scopeProject '.fvmrc'),'{"flutter":"other-pinned-version"}')
            & $module {param($Flutter,$Project)$script:Rows.Clear();Write-JobsRunnerPreflight $script:DisplayReport $Flutter $Project} $scopeFlutter $scopeProject
            Assert-Preflight ((&$module {$script:Rows.Count})-eq2) '工程FVM声明改变时不复用旧展示快照'
            & $module {param($Flutter,$Project)$script:Rows.Clear();Write-JobsRunnerPreflight $script:DisplayReport $Flutter $Project} $scopeFlutter $otherProject
            Assert-Preflight ((&$module {$script:Rows.Count})-eq2) '切换工程时重新全量展示，不沿用另一工程快照'
            & $module {param($Flutter,$Project)$script:Rows.Clear();Write-JobsRunnerPreflight $script:DisplayReport $Flutter $Project} $otherFlutter $otherProject
            Assert-Preflight ((&$module {$script:Rows.Count})-eq2) '切换Flutter入口与SDK时重新全量展示'
            & $module {param($Flutter,$Project)$script:Rows.Clear();Reset-JobsRunnerPreflightDisplay;Write-JobsRunnerPreflight $script:DisplayReport $Flutter $Project} $otherFlutter $otherProject
            Assert-Preflight ((&$module {$script:Rows.Count})-eq2) '开始新一轮运行时显式重置，首份报告仍为全量'
            & $module {$script:Rows.Clear();Write-JobsRunnerPreflight $script:DisplayReport;Write-JobsRunnerPreflight $script:DisplayReport}
            Assert-Preflight ((&$module {$script:Rows.Count})-eq4) '未提供工程及SDK身份的独立调用保留每次全量，不误用旧快照'
            & $module { Initialize-JobsRunnerDisplay }
            $comparison=[Jobs.RunnerDisplayV1.Formatter]::Format('官网来源：https://example.org/a / https://example.org/b。',$true,$true,'92',$true)
            Assert-Preflight ($comparison.Contains("$([char]27)[94;4mhttps://example.org/a$([char]27)[24;92m / $([char]27)[94;4mhttps://example.org/b$([char]27)[24;92m。")) '版本对照链接蓝色加下划线，两个链接后均恢复绿色正文'
            $coloured=[Jobs.RunnerDisplayV1.Formatter]::Format('[错误] failed https://example.com/a(b)?x=1。',$true,$true,'37')
            Assert-Preflight ($coloured.Contains("$([char]27)[31m")-and$coloured.Contains("$([char]27)[32;4mhttps://example.com/a(b)?x=1$([char]27)[24;31m。")) '错误正文红字，URL绿下划线后恢复红字且句读不染色'
            $escape = [string][char]27
            $styled = "${escape}[35m前缀 https://[::1]（另一个 https://example.test/a(b)?x=1）后缀${escape}[0m"
            $formatted = [Jobs.RunnerDisplayV1.Formatter]::Format($styled, $true, $true, '37')
            Assert-Preflight ($formatted.Contains("${escape}[32;4mhttps://[::1]${escape}[0m${escape}[37m${escape}[35m（")) 'IPv6 成对括号完整着色，地址后恢复原有紫色'
            Assert-Preflight ($formatted.Contains("${escape}[32;4mhttps://example.test/a(b)?x=1${escape}[0m${escape}[37m${escape}[35m）后缀")) '一行多个地址的括号、查询串与正文样式均保留'
            $plainStyled = [Jobs.RunnerDisplayV1.Formatter]::Format($styled, $false, $false, '37')
            Assert-Preflight ($plainStyled -ceq '前缀 https://[::1]（另一个 https://example.test/a(b)?x=1）后缀') '平面文本保留原有地址，去掉全部样式'
            $plain=[Jobs.RunnerDisplayV1.Formatter]::Format(([string][char]27+'[31m[会话] [依赖] [警告] [错误] https://example.com'+[string][char]27+'[0m'),$false,$false,'37')
            Assert-Preflight ($plain.Contains('💬 [会话]')-and$plain.Contains('📦 [依赖]')-and$plain.Contains('⚠️ [警告]')-and$plain.Contains('❌ [错误]')-and-not$plain.Contains([string][char]27)) '结构标签保留并补emoji，纯文本无ANSI'
            $writerTarget=New-Object IO.StringWriter
            $writer=New-Object Jobs.RunnerDisplayV1.Writer $writerTarget,$false,$false
            $writer.Write('[会');$writer.Write("话] fixture`n");$writer.Flush()
            Assert-Preflight ($writerTarget.ToString().StartsWith('💬 [会话] fixture')) 'SDK双流展示跨块标签完整渲染'
            & $module {
                $script:RepairCalls=[Collections.Generic.List[string]]::new()
                function script:Repair-JobsRunnerAndroidEnvironment { $script:RepairCalls.Add('repair:Android') }
                function script:Invoke-JobsPrepareHarmonyPipeline {param($Flutter,$Project,$DiagnosticKey,[switch]$EnvironmentOnly) if(-not$EnvironmentOnly){throw 'wrong mode'};$script:RepairCalls.Add('repair:Harmony');return [pscustomobject]@{Flutter='prepared-harmony';Environment=@{}}}
                function script:Read-JobsRunnerInput { throw '所选平台不得再次确认安装' }
            }
            $selected=&$module { Repair-JobsRunnerRequiredEnvironment 'flutter' 'project' 'android' @{base=@{State='ready'};android=@{State='failed'}} }
            Assert-Preflight ($selected-ceq'flutter'-and(@(&$module {$script:RepairCalls.ToArray()})-join'|')-ceq'repair:Android') '所选Android缺项直接准备一次，不额外询问'
            $selected=&$module { Repair-JobsRunnerRequiredEnvironment 'flutter' 'project' 'ohos-arm64' @{base=@{State='ready'};ohos=@{State='failed'}} }
            Assert-Preflight ($selected-ceq'prepared-harmony'-and(@(&$module {$script:RepairCalls.ToArray()})-join'|')-ceq'repair:Android|repair:Harmony') '所选Harmony用环境准备模式承接实际SDK，不要求虚构设备ID'
            & $module {
                $script:Answers=[Collections.Generic.Queue[string]]::new();$script:Answers.Enqueue('');$script:Answers.Enqueue(' ')
                function script:Read-JobsRunnerInput { return $script:Answers.Dequeue() }
                function script:Start-JobsRunnerBackgroundPreparation {param($Flutter,$Project,$Platform)$script:RepairCalls.Add('background:'+$Platform)}
            }
            &$module {Request-JobsRunnerOtherEnvironmentPreparation 'flutter' 'project' 'android' @{android=@{State='failed'};ohos=@{State='failed'}};Request-JobsRunnerOtherEnvironmentPreparation 'flutter' 'project' 'android' @{ohos=@{State='failed'}}}
            Assert-Preflight ((@(&$module {$script:RepairCalls.ToArray()})-join'|')-ceq'repair:Android|repair:Harmony|background:Harmony') '只询问其它缺失平台，回车后台准备，任意非空字符跳过'
            & $module {
                $script:CommonEvents=[Collections.Generic.List[string]]::new()
                $script:CommonStillFails=$false;$script:AndroidStillFails=$false
                function script:Invoke-JobsRunnerTool {param($Flutter,$Arguments)$script:CommonEvents.Add('pub:'+$Flutter+':'+($Arguments-join' '));return ''}
                function script:Get-JobsRunnerPreflight {
                    $script:CommonEvents.Add('recheck')
                    return @{base=(New-JobsRunnerPreflightStatus 'Flutter' $(if($script:CommonStillFails){'failed'}else{'ready'}) '公共依赖');android=(New-JobsRunnerPreflightStatus 'Android' $(if($script:AndroidStillFails){'failed'}else{'ready'}) '平台检查');ohos=(New-JobsRunnerPreflightStatus 'Harmony' 'failed' '不相关平台缺项')}
                }
                function script:Write-JobsRunnerPreflight { }
                function script:Repair-JobsRunnerAndroidEnvironment {$script:CommonEvents.Add('android-sdk')}
                function script:Invoke-JobsPrepareHarmonyPipeline {throw '公共依赖失败不准修复无关Harmony SDK'}
            }
            $result=&$module {Repair-JobsRunnerRequiredEnvironment 'chosen-sdk-flutter' 'project' 'android' @{base=@{State='failed'};android=@{State='failed'};ohos=@{State='failed'}}}
            Assert-Preflight ($result-ceq'chosen-sdk-flutter'-and(@(&$module {$script:CommonEvents.ToArray()})-join'|')-ceq'pub:chosen-sdk-flutter:pub get|recheck') '公共依赖先以所选SDK pub get并复检，平台随之恢复时不安装任何平台SDK'
            &$module {$script:CommonEvents.Clear();$script:AndroidStillFails=$true}
            &$module {Repair-JobsRunnerRequiredEnvironment 'chosen-sdk-flutter' 'project' 'android' @{base=@{State='failed'};android=@{State='failed'}}}|Out-Null
            Assert-Preflight ((@(&$module {$script:CommonEvents.ToArray()})-join'|')-ceq'pub:chosen-sdk-flutter:pub get|recheck|android-sdk') '只有公共依赖复检通过而所选Android仍缺项时才准备AndroidSDK'
            &$module {$script:CommonEvents.Clear();$script:CommonStillFails=$true}
            $blocked=$false
            try{&$module {Repair-JobsRunnerRequiredEnvironment 'chosen-sdk-flutter' 'project' 'android' @{base=@{State='failed'};android=@{State='failed'}}}}catch{$blocked=$_.Exception.Message-match'base'}
            Assert-Preflight ($blocked-and(@(&$module {$script:CommonEvents.ToArray()})-join'|')-ceq'pub:chosen-sdk-flutter:pub get|recheck') '公共依赖修复仍失败则停在公共门禁，不安装平台SDK'
            $original=Join-Path $temporary ('background-'+[guid]::NewGuid().ToString('N'))
            $originalProject=Join-Path $original 'Project';$originalSdk=Join-Path $original 'Sdk';$background=Join-Path $original 'Task'
            [void][IO.Directory]::CreateDirectory($originalProject);[void][IO.Directory]::CreateDirectory((Join-Path $originalSdk 'bin'));[void][IO.Directory]::CreateDirectory($background)
            [IO.File]::WriteAllText((Join-Path $originalProject 'pubspec.yaml'),'original project')
            [IO.File]::WriteAllText((Join-Path $originalSdk 'bin/flutter.exe'),'fixture SDK')
            $variables=@('LOCALAPPDATA','APPDATA','USERPROFILE','PUB_CACHE','GRADLE_USER_HOME','ANDROID_HOME','ANDROID_SDK_ROOT','ANDROID_USER_HOME','ANDROID_AVD_HOME','FVM_CACHE_PATH','FLUTTER_ROOT','TOOL_HOME','DEVECO_STUDIO_HOME','DEVECO_SDK_HOME','OHOS_SDK_HOME','JAVA_HOME','NO_COLOR','PLAIN_OUTPUT','JOBS_FLUTTER_RUNNER_FZF')
            $saved=&$module {param($Names)Get-JobsRunnerTaskEnvironmentSnapshot $Names} $variables
            try {
                &$module {
                    function script:Repair-JobsRunnerAndroidEnvironment {param($Flutter,$Project)$script:BackgroundSeen=@($Flutter,$Project,$env:ANDROID_HOME,$env:PUB_CACHE,$env:FVM_CACHE_PATH);[IO.File]::WriteAllText((Join-Path $Project 'pubspec.yaml'),'private preparation')}
                }
                &$module {param($Flutter,$Project,$Task)Invoke-JobsRunnerBackgroundPreparation $Flutter $Project Android $Task} (Join-Path $originalSdk 'bin/flutter.exe') $originalProject $background
                $seen=@(&$module {$script:BackgroundSeen})
                Assert-Preflight ($seen.Count-eq5-and@($seen|Where-Object{-not$_.StartsWith($background,[StringComparison]::Ordinal)}).Count-eq0) '后台Flutter入口、工程与Android/Pub/FVM缓存均位于本任务私有目录'
                Assert-Preflight ([IO.File]::ReadAllText((Join-Path $originalProject 'pubspec.yaml'))-ceq'original project'-and[IO.File]::ReadAllText((Join-Path $originalSdk 'bin/flutter.exe'))-ceq'fixture SDK') '后台准备不修改原工程和原SDK'
                Assert-Preflight ([IO.File]::Exists((Join-Path $background 'prepared.txt'))-and[IO.File]::ReadAllText((Join-Path $background 'state.txt')).Contains('待当前运行结束')) '后台成功只留下位置及待应用说明，不发布工程变更'
                $held=[IO.File]::Open((Join-Path $background 'task.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
                try {
                    [IO.File]::WriteAllText((Join-Path $background 'state.txt'),'active writer')
                    &$module {param($Flutter,$Project,$Task)Invoke-JobsRunnerBackgroundPreparation $Flutter $Project Android $Task} (Join-Path $originalSdk 'bin/flutter.exe') $originalProject $background
                    Assert-Preflight ([IO.File]::ReadAllText((Join-Path $background 'state.txt'))-ceq'active writer') '重复后台任务拿不到锁时不改写有效写者状态'
                }finally{$held.Dispose()}
            }finally{&$module {param($Snapshot)Restore-JobsRunnerTaskEnvironment $Snapshot} $saved}
            Remove-Module $module
        }
        # 使用真实独立PowerShell及其真实子进程，核验停止子树、锁释放与PID复用保护。
        $closure=Join-Path $temporary '后台进程 闭包'
        $scripts=Join-Path $closure 'Scripts'
        $helper=Join-Path $scripts 'RunPreflight.ps1/RepairRunEnvironment.ps1/RepairRunEnvironment.ps1'
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $helper))
        [IO.File]::Copy((Join-Path $root '【WindowsOS】从终端运行 Flutter 项目/Scripts/RunPreflight.ps1/RepairRunEnvironment.ps1/RepairRunEnvironment.ps1'),$helper)
        $hostPath=(Get-Process -Id $PID).Path
        $fake=@'
. (Join-Path $PSScriptRoot 'RunPreflight.ps1/RepairRunEnvironment.ps1/RepairRunEnvironment.ps1')
function Get-JobsRunnerProjectRoot { return Join-Path (Split-Path -Parent $PSScriptRoot) 'Runs' }
function Get-JobsRunnerCreatorPowerShell { return '__HOST__' }
function Write-JobsRunnerDisplayText {param($Object)Write-Host $Object}
function Repair-JobsRunnerAndroidEnvironment {
    param($Flutter,$Project)
    $start=New-Object Diagnostics.ProcessStartInfo
    $start.FileName=Get-JobsRunnerCreatorPowerShell;$start.Arguments='-NoProfile -Command "Start-Sleep -Seconds 120"';$start.UseShellExecute=$false;$start.CreateNoWindow=$true
    $child=[Diagnostics.Process]::Start($start)
    [IO.File]::WriteAllText((Join-Path (Get-JobsRunnerProjectRoot '') 'child.json'),(@{Pid=$child.Id;StartTicks=[string]$child.StartTime.ToUniversalTime().Ticks}|ConvertTo-Json))
    try{Start-Sleep -Seconds 120}finally{$child.Dispose()}
}
'@
        $fake=$fake.Replace('__HOST__',$hostPath.Replace("'","''"))
        $fakeModule=Join-Path $scripts 'Action.psm1'
        [IO.File]::WriteAllText($fakeModule,$fake,(New-Object Text.UTF8Encoding($false)))
        $module=Import-Module $fakeModule -PassThru -Force -DisableNameChecking
        $source=Join-Path $closure 'OriginalProject';$sdk=Join-Path $closure 'OriginalSdk'
        [void][IO.Directory]::CreateDirectory($source);[void][IO.Directory]::CreateDirectory((Join-Path $sdk 'bin'))
        [IO.File]::WriteAllText((Join-Path $source 'pubspec.yaml'),'original project')
        [IO.File]::WriteAllText((Join-Path $sdk 'bin/flutter.exe'),'fixture SDK')
        $runs=&$module {Get-JobsRunnerProjectRoot ''}
        $childRecord=Join-Path $runs 'child.json'
        try {
            $clock=[Diagnostics.Stopwatch]::StartNew()
            &$module {param($Flutter,$Project)Start-JobsRunnerBackgroundPreparation $Flutter $Project Android} (Join-Path $sdk 'bin/flutter.exe') $source
            Assert-Preflight ($clock.Elapsed.TotalSeconds-lt5) '实际后台启动立即返回，未等待环境准备完成'
            $deadline=[DateTime]::UtcNow.AddSeconds(45)
            while(-not[IO.File]::Exists($childRecord)-and[DateTime]::UtcNow-lt$deadline){Start-Sleep -Milliseconds 100}
            Assert-Preflight ([IO.File]::Exists($childRecord)) '真实独立worker进入私有准备并创建真实下载子进程夹具'
            $childIdentity=[IO.File]::ReadAllText($childRecord)|ConvertFrom-Json
            $childProcess=[Diagnostics.Process]::GetProcessById([int]$childIdentity.Pid)
            &$module {param($Runs)Stop-JobsRunnerEnvironmentPreparations $Runs} $runs
            $deadline=[DateTime]::UtcNow.AddSeconds(5)
            while(-not$childProcess.HasExited-and[DateTime]::UtcNow-lt$deadline){Start-Sleep -Milliseconds 50;$childProcess.Refresh()}
            Assert-Preflight ($childProcess.HasExited) '停止本工程后台任务时真实子进程同时退出'
            $childProcess.Dispose()
            $task=Join-Path $runs 'EnvironmentPreparation/Android'
            $released=[IO.File]::Open((Join-Path $task 'task.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None);$released.Dispose()
            Assert-Preflight ([IO.File]::ReadAllText((Join-Path $task 'state.txt')).StartsWith('已停止后台准备')) 'worker结束释放文件锁并明确记录停止状态'
            Assert-Preflight ([IO.File]::ReadAllText((Join-Path $source 'pubspec.yaml'))-ceq'original project') '进程级后台与停止均保留原工程'
            [IO.File]::WriteAllText((Join-Path $task 'worker.json'),(@{Pid=$PID;StartTicks='0'}|ConvertTo-Json))
            &$module {param($Runs)Stop-JobsRunnerEnvironmentPreparations $Runs} $runs
            Assert-Preflight ([IO.File]::ReadAllText((Join-Path $task 'state.txt')).StartsWith('已停止后台准备')) 'PID相同而启动时间不符时不停止当前进程或覆盖原停止状态'
        }finally{&$module {param($Runs)Stop-JobsRunnerEnvironmentPreparations $Runs} $runs;Remove-Module $module}
        Write-Host ('PASS: ' + $script:checks + ' preflight assertions')
    } finally {
        $env:TOOL_HOME = $oldToolHome
        $env:DEVECO_STUDIO_HOME = $oldStudioHome
        $env:ANDROID_HOME = $oldAndroidHome
        $env:ANDROID_SDK_ROOT = $oldAndroidRoot
        if ([IO.Directory]::Exists($temporary)) { [IO.Directory]::Delete($temporary, $true) }
    }
}

Invoke-PreflightTests
