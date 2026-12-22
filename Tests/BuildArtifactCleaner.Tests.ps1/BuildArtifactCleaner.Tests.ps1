# BuildArtifactCleaner.Tests.ps1 | WindowsOS@Extension
# Created by Jobs on 2026年12月21日，星期一.
# 只在临时工程中运行实际清理逻辑，不安装菜单、不修改注册表。
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
# JOBS_SOURCE_LAYOUT_ROOT_V1：以脚本所在目录区分同名源码包和发布副本。
$script:JobsLayoutBuildArtifactCleanerTestsRoot = $(if ([IO.Path]::GetFileName($PSScriptRoot) -ceq 'BuildArtifactCleaner.Tests.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot })
$repository = Split-Path -Parent $script:JobsLayoutBuildArtifactCleanerTestsRoot
$temporaryBase = [IO.Path]::GetTempPath()
if ($temporaryBase -match '^/(var|tmp)/' -and [IO.Directory]::Exists('/private/tmp')) { $temporaryBase = '/private/tmp' }
$temporary = Join-Path $temporaryBase ('JobsClean [中文] '' & ' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($temporary)
$script:checks = 0
# 记录实际完成的隔离断言。
function Assert-Clean {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw ('FAIL: ' + $Message) }
    $script:checks++
}
# 创建明确归属测试目录的夹具文件。
function New-CleanFile {
    param([string]$Root, [string]$Relative, [string]$Text = 'keep')
    $path = Join-Path $Root $Relative
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $path))
    [IO.File]::WriteAllText($path, $Text)
}
# 不依赖真实 SDK 或工程。
function New-CleanFlutter {
    param([string]$Root)
    New-CleanFile $Root 'pubspec.yaml' "name: demo`ndependencies:`n  flutter:`n    sdk: flutter`n"
    New-CleanFile $Root 'lib/main.dart'
}
# 两种 Gradle DSL 与嵌套模块。
function New-CleanAndroid {
    param([string]$Root)
    New-CleanFile $Root 'settings.gradle.kts' 'include(":app", ":feature:chat")'
    New-CleanFile $Root 'app/build.gradle.kts' 'plugins { id("com.android.application") }'
    New-CleanFile $Root 'feature/chat/build.gradle' "apply plugin: 'com.android.library'"
}
# 根工程、真实模块、依赖与独立子工程同时存在。
function New-CleanHarmony {
    param([string]$Root)
    foreach ($path in @('hvigorfile.ts','build-profile.json5','oh-package.json5','AppScope/app.json5',
                        'entry/build-profile.json5','entry/src/main/module.json5','entry/src/main/ets/main.ets',
                        'oh-package-lock.json5','oh_modules/plugin/build-profile.json5','oh_modules/plugin/src/main/module.json5',
                        'other/AppScope/app.json5','other/build-profile.json5','other/src/main/module.json5')) {
        New-CleanFile $Root $path
    }
}
$action = $null
$outside = Join-Path $temporaryBase ('JobsCleanOutside-' + [guid]::NewGuid().ToString('N'))
try {
    # 验证独立包：只复制本包，不可回退到父仓库。
    $package = Join-Path $temporary 'JobsBuildArtifactCleaner'
    Copy-Item -LiteralPath (Join-Path $repository '【WindowsOS】清理构建产物') -Destination $package -Recurse
    $menu = Get-Content -LiteralPath (Join-Path $package 'Extension.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    Assert-Clean ($menu.Id -ceq 'clean-build-artifacts' -and $menu.Label -ceq '🧯 清理 Android / OpenHarmony 构建产物') '保留独立动作 ID，标题明确两平台'
    $action = Import-Module (Join-Path $package 'Scripts/Action.psm1') -PassThru -DisableNameChecking
    & $action {
        $script:answers = New-Object 'Collections.Generic.Queue[string]'
        function script:Read-JobsActionLine {
            if ($script:answers.Count -eq 0) { return $null }
            return $script:answers.Dequeue()
        }
        function script:Read-Host { throw '首屏未通过时不得要求 CLEAN 授权。' }
    }
    $flutter = Join-Path $temporary 'Flutter project'
    New-CleanFlutter $flutter
    New-CleanAndroid (Join-Path $flutter 'android')
    New-CleanHarmony (Join-Path $flutter 'ohos')
    $outputs = @('build/app', 'build/ohos', 'android/build', 'android/.gradle', 'android/app/build', 'android/feature/chat/build',
                 'ohos/build', 'ohos/.hvigor', 'ohos/entry/build', 'ohos/entry/.hvigor')
    foreach ($path in $outputs) { New-CleanFile $flutter ($path + '/artifact') }
    $preserved = @('build/ios/keep', 'build/macos/keep', 'pubspec.lock', 'ios/build/keep', 'ios/DerivedData/keep', 'ios/Flutter/ephemeral/keep', 'ios/Pods/source', 'ios/Podfile.lock', 'macos/Flutter/ephemeral/keep', 'android/local.properties', 'unknown/build/user.txt')
    $preserved += @('build/windows/keep', 'build/linux/keep', 'build/web/keep', 'build/other/keep', '.dart_tool/package_config.json',
                    'windows/flutter/ephemeral/keep', 'linux/flutter/ephemeral/keep', 'ohos/oh_modules/plugin/build/keep',
                    'ohos/other/build/keep', 'ohos/entry/src/main/ets/main.ets', 'ohos/oh-package-lock.json5', 'ohos/unknown/build/keep')
    foreach ($path in $preserved) { New-CleanFile $flutter $path }
    New-CleanFile $flutter 'ios/Demo.xcodeproj/project.pbxproj' 'SDKROOT = iphoneos;'
    $plan = & $action { param($Path) Get-JobsBuildCleanPlan $Path } $flutter
    Assert-Clean ($plan.Kind -ceq 'Flutter') 'Flutter 优先于其平台子工程'
    Assert-Clean ($plan.Paths.Count -eq $outputs.Count) '仅两平台白名单参与清理'
    $trailing = & $action { param($Path) Get-JobsBuildCleanPlan $Path } ($flutter + [IO.Path]::DirectorySeparatorChar)
    Assert-Clean ($trailing.Root -ceq $plan.Root -and ($trailing.Paths -join ';') -ceq ($plan.Paths -join ';')) '末尾路径分隔符归一化，不扩大或阻止清理'
    foreach ($path in $outputs) { Assert-Clean (Test-Path -LiteralPath (Join-Path $flutter ($path + '/artifact'))) '预览不删除文件' }
    & $action {
        param($Path)
        $script:answers.Enqueue('CLEAN')
        $script:answers.Enqueue(' ')
        Invoke-JobsFeature $Path
    } $flutter
    Assert-Clean (& $action { $script:answers.Count -eq 0 }) '首屏文字与空格重等，输入结束不确认'
    Assert-Clean (Test-Path -LiteralPath (Join-Path $flutter 'build/app/artifact')) '首屏 EOF 保留产物'
    & $action {
        function script:Read-JobsActionLine { return '' }
        function script:Read-Host { return 'CL' + [char]27 + 'EAN' }
        Invoke-JobsFeature $args[0]
    } $flutter
    Assert-Clean (Test-Path -LiteralPath (Join-Path $flutter 'build/app/artifact')) '带控制字符的 CLEAN 不可授权'
    # 模拟用户核对清单期间平台工程发生变化，所有删除必须整体停止。
    $rejected = $false
    try {
        & $action {
            param($Path)
            $script:changedMarker = Join-Path $Path 'ohos/hvigorfile.ts'
            function script:Read-Host { [IO.File]::Delete($script:changedMarker); return 'CLEAN' }
            Invoke-JobsFeature $Path
        } $flutter
    } catch { $rejected = $_.Exception.Message -match '范围已变化' }
    Assert-Clean $rejected '确认后平台标志消失不得继续清理'
    Assert-Clean (Test-Path -LiteralPath (Join-Path $flutter 'android/app/build/artifact')) '范围变更时保留其它已识别平台的产物'
    New-CleanFile $flutter 'ohos/hvigorfile.ts'
    & $action { function script:Read-Host { param($Prompt) 'CLEAN' } }
    & $action { param($Path) Invoke-JobsFeature $Path } $flutter
    foreach ($path in $outputs) { Assert-Clean (-not (Test-Path -LiteralPath (Join-Path $flutter $path))) ('Flutter 产物已清理：' + $path) }
    foreach ($path in $preserved) { Assert-Clean (Test-Path -LiteralPath (Join-Path $flutter $path)) ('保留源码/锁文件及 Apple 平台：' + $path) }
    Assert-Clean (Test-Path -LiteralPath (Join-Path $flutter 'lib/main.dart')) 'Flutter 源码保留'
    & $action { param($Path) Invoke-JobsFeature $Path } $flutter

    $plain = Join-Path $temporary 'Flutter without native projects'
    New-CleanFile $plain 'pubspec.yaml' 'dependencies: {flutter: {sdk: "flutter"}} # flow'
    foreach ($path in 'build/app/keep','build/ohos/keep','android/build/keep','ohos/build/keep','ohos/hvigorfile.ts') {
        New-CleanFile $plain $path
    }
    $plan = & $action { param($Path) Get-JobsBuildCleanPlan $Path } $plain
    Assert-Clean ($plan.Kind -ceq 'Flutter' -and !$plan.Paths.Count) '没有平台标志时保留同名目录，不要求存在 lib'
    New-CleanAndroid (Join-Path $plain 'android')
    & $action { param($Path) Invoke-JobsFeature $Path } $plain
    Assert-Clean (!(Test-Path -LiteralPath (Join-Path $plain 'build/app'))) '仅清理已确认的 Android 平台'
    Assert-Clean (Test-Path -LiteralPath (Join-Path $plain 'build/ohos/keep')) '未确认的 OpenHarmony 产物保留'

    $harmony = Join-Path $temporary 'OpenHarmony native'
    New-CleanHarmony $harmony
    foreach ($path in 'build','entry/build','.hvigor','entry/.hvigor','other/build','oh_modules/plugin/build') {
        New-CleanFile $harmony ($path + '/artifact')
    }
    $plan = & $action { param($Path) Get-JobsBuildCleanPlan $Path } $harmony
    Assert-Clean ($plan.Kind -ceq 'OpenHarmony' -and $plan.Paths.Count -eq 4) '原生 OpenHarmony 工程只涵盖当前根和已识别模块'
    & $action { param($Path) Invoke-JobsFeature $Path } $harmony
    foreach ($path in 'build','entry/build','.hvigor','entry/.hvigor') {
        Assert-Clean (!(Test-Path -LiteralPath (Join-Path $harmony $path))) ('OpenHarmony 产物已清理 ' + $path)
    }
    foreach ($path in 'entry/src/main/ets/main.ets','other/build/artifact','oh_modules/plugin/build/artifact','oh-package-lock.json5') {
        Assert-Clean (Test-Path -LiteralPath (Join-Path $harmony $path)) ('OpenHarmony 工程保留 ' + $path)
    }
    $standalone = Join-Path $temporary 'OpenHarmony module'
    foreach ($path in 'hvigorfile.js','build-profile.json5','oh-package.json5','src/main/module.json5','build/module') {
        New-CleanFile $standalone $path
    }
    $plan = & $action { param($Path) Get-JobsBuildCleanPlan $Path } $standalone
    Assert-Clean ($plan.Kind -ceq 'OpenHarmony' -and $plan.Paths.Count -eq 1) '识别独立 Hvigor JS 模块'

    $dart = Join-Path $temporary 'Dart only'
    New-CleanFile $dart 'lib/main.dart'
    New-CleanFile $dart 'build/app/keep'
    New-CleanAndroid (Join-Path $dart 'android')
    foreach ($text in @("dev_dependencies:`n  flutter_test:`n    sdk: flutter",
                         "dependencies:`n  other:`n    sdk: flutter",
                         "dependencies:`n  flutter: {sdk: flutter}`n  flutter: {sdk: flutter}",
                         'dependencies: {flutter: {sdk: flutter, sdk: other}}',
                         "dependencies:`n  flutter:`n    sdk: flutter`n---`nname: second")) {
        New-CleanFile $dart 'pubspec.yaml' $text
        $rejected = $false
        try { & $action { param($Path) Get-JobsBuildCleanPlan $Path } $dart | Out-Null } catch { $rejected = $true }
        Assert-Clean $rejected ('无效 Flutter 工程不得生成清理计划 ' + $text)
    }

    $android = Join-Path $temporary 'Android project'
    New-CleanAndroid $android
    $outputs = @('build', '.gradle', '.kotlin', 'app/build', 'feature/chat/build', 'feature/chat/.cxx', 'app/.externalNativeBuild')
    foreach ($path in $outputs) { New-CleanFile $android ($path + '/artifact') }
    New-CleanAndroid (Join-Path $android 'independent')
    New-CleanFile $android 'independent/app/build/keep'
    New-CleanHarmony (Join-Path $android 'harmony')
    New-CleanFile $android 'harmony/build.gradle'
    New-CleanFile $android 'harmony/build/keep'
    New-CleanFile $android 'gradle/wrapper/gradle-wrapper.properties'
    $plan = & $action { param($Path) Get-JobsBuildCleanPlan $Path } $android
    Assert-Clean ($plan.Kind -ceq 'Android') '识别 Kotlin DSL Android 多模块'
    & $action { param($Path) Invoke-JobsFeature $Path } $android
    foreach ($path in $outputs) { Assert-Clean (-not (Test-Path -LiteralPath (Join-Path $android $path))) ('Android 产物已清理：' + $path) }
    Assert-Clean (Test-Path -LiteralPath (Join-Path $android 'independent/app/build/keep')) '嵌套独立工程保留'
    Assert-Clean (Test-Path -LiteralPath (Join-Path $android 'harmony/build/keep')) 'Gradle 扫描跳过独立 Hvigor 工程'
    Assert-Clean (Test-Path -LiteralPath (Join-Path $android 'gradle/wrapper/gradle-wrapper.properties')) 'Gradle wrapper 保留'

    $alias = Join-Path $temporary 'Alias Android'
    New-CleanFile $alias 'settings.gradle.kts'
    New-CleanFile $alias 'app/build.gradle.kts' 'plugins { alias(libs.plugins.android.application) }'
    New-CleanFile $alias 'app/src/main/AndroidManifest.xml' '<manifest/>'
    Assert-Clean ((& $action { param($Path) Get-JobsBuildCleanPlan $Path } $alias).Kind -ceq 'Android') '版本目录插件通过 Android Manifest 识别'

    foreach ($kind in @('unknown', 'java', 'ios', 'comment','sample','otherPlugin')) {
        $invalid = Join-Path $temporary $kind
        New-CleanFile $invalid 'build/keep'
        if ($kind -eq 'java') { New-CleanFile $invalid 'build.gradle' 'plugins { id("java") }' }
        if ($kind -eq 'ios') { New-CleanFile $invalid 'Demo.xcodeproj/project.pbxproj' 'SDKROOT = iphoneos;' }
        if ($kind -eq 'comment') { New-CleanFile $invalid 'build.gradle' '/* com.android.application */' }
        if ($kind -eq 'sample') { New-CleanFile $invalid 'build.gradle.kts' 'plugins { java }; println("com.android.application")' }
        if ($kind -eq 'otherPlugin') { New-CleanFile $invalid 'build.gradle.kts' 'plugins { id("com.android.library.example") }' }
        $rejected = $false
        try { & $action { param($Path) Invoke-JobsFeature $Path } $invalid } catch { $rejected = $true }
        Assert-Clean $rejected ('拒绝不支持的工程：' + $kind)
        Assert-Clean (Test-Path -LiteralPath (Join-Path $invalid 'build/keep')) '识别失败零删除'
    }
    foreach ($invalid in @($temporary, (Join-Path $flutter 'lib'))) {
        $rejected = $false
        try { & $action { param($Path) Invoke-JobsFeature $Path } $invalid } catch { $rejected = $true }
        Assert-Clean $rejected '不向上或向下寻找其它工程根目录'
    }

    $flutter = Join-Path $temporary 'Flutter link project'
    New-CleanFlutter $flutter
    New-CleanAndroid (Join-Path $flutter 'android')
    New-CleanFile $flutter 'build/app/keep'
    & $action { function script:Read-Host { param($Prompt) 'no' } }
    & $action { param($Path) Invoke-JobsFeature $Path } $flutter
    Assert-Clean (Test-Path -LiteralPath (Join-Path $flutter 'build/app/keep')) '取消清理保留全部产物'
    & $action { function script:Read-Host { param($Prompt) 'CLEAN' } }
    New-CleanFile $outside 'keep'
    $linkType = 'SymbolicLink'
    if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) { $linkType = 'Junction' }
    $linkTarget = $outside
    if ($PSVersionTable.PSVersion.Major -eq 5) { $linkTarget = [Management.Automation.WildcardPattern]::Escape($outside) }
    [void](New-Item -ItemType $linkType -Path (Join-Path $flutter 'android/.gradle') -Target $linkTarget)
    $rejected = $false
    try { & $action { param($Path) Invoke-JobsFeature $Path } $flutter } catch { $rejected = $true }
    Assert-Clean $rejected '清理目标是符号链接或联接时拒绝'
    Assert-Clean (Test-Path -LiteralPath (Join-Path $flutter 'build/app/keep')) '先验证全部路径再删除'
    [IO.Directory]::Delete((Join-Path $flutter 'android/.gradle'))
    [void](New-Item -ItemType $linkType -Path (Join-Path $flutter 'build/app/link') -Target $linkTarget)
    & $action { param($Path) Invoke-JobsFeature $Path } $flutter
    Assert-Clean (Test-Path -LiteralPath (Join-Path $outside 'keep')) '产物内链接只删除链接，不跟随到外部目录'
    Assert-Clean (-not (Test-Path -LiteralPath (Join-Path $flutter 'build/app'))) '含内部链接的产物正常移除'
    Assert-Clean (Test-Path -LiteralPath (Join-Path $flutter 'build')) '不删除共享 build 目录'
    New-CleanFile $flutter 'build/app' 'user file'
    $rejected = $false
    try { & $action { param($Path) Invoke-JobsFeature $Path } $flutter } catch { $rejected = $true }
    Assert-Clean $rejected 'build 同名普通文件不能删除'
    Assert-Clean ([IO.File]::ReadAllText((Join-Path $flutter 'build/app')) -ceq 'user file') '同名文件内容保留'
    Write-Host ('PASS: BuildArtifactCleaner.Tests.ps1 (' + $script:checks + ' assertions)')
} finally {
    if ($null -ne $action) { Remove-Module $action }
    Remove-Item -LiteralPath $temporary -Recurse -Force
    if (Test-Path -LiteralPath $outside) { Remove-Item -LiteralPath $outside -Recurse -Force }
}
