# FeatureActions.psm1 | JobsFlutterTools 子菜单选择与兼容
# Created by Jobs on 2026年10月24日，星期六.
Set-StrictMode -Version 2.0

function Get-JobsFlutterActionCatalog {
    $groups = @('🦋 Flutter 开发辅助', '🏥 Flutter项目体检', '🔧 Flutter 项目修复', '📥 拉取Flutter项目工程相关依赖', '🧩 提取Flutter项目工程依赖', '📤 导入Flutter项目工程依赖', '🔀 安装/切换Flutter运行环境', '🧱 Flutter 资源与构建依赖', '⬆️ 升级 Flutter 项目依赖')
    $rows = @(
        @('run', '▶️ 从终端运行 Flutter 项目', 0),
        @('pub-get', '📥 拉取 Flutter Pub 依赖', 3),
        @('android-dependencies', '🤖 拉取 Android 原生依赖', 3),
        @('ohos-dependencies', '🕊️ 拉取 OpenHarmony 依赖', 3),
        @('native-dependencies', '🧱 准备原生库与构建依赖（组合操作）', 7),
        @('flutter-precache', '🗃️ 下载Flutter平台资源', 7),
        @('web-dependencies', '🌐 拉取 Web 工程依赖', 3),
        @('extract', '🧩 提取 Flutter Pub 依赖', 4),
        @('import-dependencies', '📤 导入 Flutter Pub 依赖', 5),
        @('export-gradle-dependencies', '🧩 提取 Gradle 分发与依赖缓存', 4),
        @('import-gradle-dependencies', '📤 导入 Gradle 分发与依赖缓存', 5),
        @('export-ohos-dependencies', '🧩 提取 OpenHarmony 依赖', 4),
        @('import-ohos-dependencies', '📤 导入 OpenHarmony 依赖', 5),
        @('export-native-dependencies', '🧩 提取 原生构建缓存', 4),
        @('import-native-dependencies', '📤 导入 原生构建缓存', 5),
        @('export-precache-dependencies', '🧩 提取 Flutter 平台资源', 4),
        @('import-precache-dependencies', '📤 导入 Flutter 平台资源', 5),
        @('export-web-dependencies', '🧩 提取 Web 依赖', 4),
        @('import-web-dependencies', '📤 导入 Web 依赖', 5),
        @('sdk-version', '🔎 查看当前Flutter项目工程的SDK版本', 1),
        @('sdk-manage', '🔀 安装/切换Flutter SDK', 6),
        @('ohos-sdk-manage', '🕊️ 安装/切换Flutter@OpenHarmony SDK', 6),
        @('java-manage', '☕ 安装/切换Java SDK', 6),
        @('gradle-download', '📚 下载Gradled分发与构建插件', 7),
        @('project-setup', '🚀 一键配置 Flutter 项目', 0),
        @('package', '📦 Flutter打包', 0),
        @('build-harmony', '📦 打包鸿蒙（HAP + APP）', 0),
        @('codegen', '⚙️ Flutter自动化生产代码', 0),
        @('native-doctor', '🧑‍⚕️ 原生Flutter项目体检', 1),
        @('harmony-doctor', '💓 OpenHarmony Flutter 环境体检', 1),
        @('maintenance', '🧹 Flutter清理维护', 0),
        @('repair-android', '🩹 修复 Android SDK / platforms 缺失', 2),
        @('repair-imports', '🈶 修复 Flutter 项目中文路径', 2),
        @('repair-namespace', '🏷️ 修复 Flutter 插件 namespace', 2),
        @('export-private-dependencies', '🔐 提取Flutter项目工程私库依赖', 4),
        @('import-private-dependencies', '📥 导入Flutter项目工程私库依赖', 5),
        @('export-all-dependencies', '🚚 一键提取 Flutter 依赖', 4),
        @('import-all-dependencies', '🚚 一键导入 Flutter 依赖', 5),
        @('upgrade-dependencies', '🔄 升级全部适用依赖', 8),
        @('upgrade-pub', '📦 升级 Flutter Pub 依赖', 8),
        @('upgrade-android', '🤖 升级 Android 依赖', 8),
        @('upgrade-harmony', '🕊️ 升级 OpenHarmony 依赖', 8),
        @('upgrade-web', '🌐 升级 Web / JavaScript 依赖', 8),
        @('upgrade-windows', '🪟 升级 Windows 依赖', 8),
        @('upgrade-native', '🧱 升级原生清单依赖', 8),
        @('android-doctor', '🤖 Android Flutter 环境体检', 1),
        @('ios-doctor', '🍏 iOS Flutter 环境体检', 1),
        @('web-doctor', '🌐 Web Flutter 环境体检', 1),
        @('macos-doctor', '💻 macOS Flutter 环境体检', 1),
        @('windows-doctor', '🪟 Windows Flutter 环境体检', 1),
        @('linux-doctor', '🐧 Linux Flutter 环境体检', 1),
        @('repair-package-imports', '🔤 修复 Dart 相对 import 为 package 引用', 2),
        @('clean-build-artifacts', '🗑️ 清理当前 Flutter 项目构建产物', 0),
        @('upgrade-linux', '🐧 升级 Linux 依赖', 8),
        @('package-android', '🤖 打包 Android', 0)
    )
    foreach ($row in $rows) {
        [pscustomobject]@{ Id = [string]$row[0]; Label = [string]$row[1]; Group = $groups[[int]$row[2]] }
    }
}

# 清理当前项目独立授权，另 15 条维护命令沿用原开关。
function Get-JobsFlutterMaintenanceTitle {
    param([string]$Action)
    switch -CaseSensitive ($Action) {
        'maint-global' { return '🗑️ 清空全局缓存（flutter pub cache clean）' }
        'maint-clean' { return '🧹 清理构建产物（flutter clean）' }
        'maint-ios' { return '🍏 清理 iOS 构建产物' }
        'maint-android' { return '🤖 清理 Android 构建产物' }
        'maint-ohos' { return '🕊️ 清理鸿蒙构建产物' }
        'maint-web' { return '🌐 清理 Web 构建产物' }
        'maint-macos' { return '💻 清理 macOS 构建产物' }
        'maint-windows' { return '🪟 清理 Windows 构建产物' }
        'maint-linux' { return '🐧 清理 Linux 构建产物' }
        'maint-clean-get' { return '♻️ 清理构建产物后拉取依赖（flutter clean → flutter pub get）' }
        'maint-get' { return '📥 刷新依赖（flutter pub get）' }
        'maint-upgrade' { return '⬆️ 升级项目依赖（pub upgrade --major-versions）' }
        'maint-repair' { return '🛠️ 修复全局缓存（flutter pub cache repair）' }
        'maint-pub' { return '📦 清理 Pub 共享下载缓存（多个项目共用的下载包）' }
        'maint-gradle' { return '🧱 清理 Gradle 共享缓存（多个项目共用的构建依赖）' }
        'maint-sdk' { return '🧰 清理 FVM SDK 共享缓存（同版本项目共用的引擎产物，保留 Dart SDK）' }
        default { throw ('未知的 Flutter 维护命令：' + $Action) }
    }
}

function Test-JobsFlutterCommandEnabled {
    param([string]$Action, $Settings)
    $legacyPicker = $Action -ceq 'maintenance'
    if ($Action -clike 'maint-*') {
        [void](Get-JobsFlutterMaintenanceTitle -Action $Action)
        $Action = if ($Action -ceq 'maint-clean') { 'clean-build-artifacts' } else { 'maintenance' }
    }
    $selected = @(Get-JobsFlutterStateActionIds -Settings $Settings)
    # 旧交互式命令列出全部 16 项，只有两个开关同时启用时才能使用。
    if ($legacyPicker) {
        return 'maintenance' -cin $selected -and 'clean-build-artifacts' -cin $selected
    }
    return $Action -cin $selected
}

function Resolve-JobsFlutterActionIds {
    param([AllowEmptyCollection()][object[]]$ActionIds)
    $catalog = @(Get-JobsFlutterActionCatalog)
    $seen = @{}
    foreach ($id in @($ActionIds)) {
        if ($id -isnot [string] -or $id -cnotin @($catalog.Id) -or $seen.ContainsKey($id)) {
            throw ('Flutter 子功能配置无效：' + $id)
        }
        $seen[$id] = $true
    }
    foreach ($entry in $catalog) { if ($seen.ContainsKey($entry.Id)) { $entry.Id } }
}

function Get-JobsFlutterStateActionIds {
    param($Settings)
    if ($null -eq $Settings.PSObject.Properties['ActionIds']) { return @(Get-JobsFlutterActionCatalog | ForEach-Object { $_.Id }) }
    if ($Settings.ActionIds -isnot [Array]) { throw 'Flutter ActionIds 必须是数组。' }
    $selected = @(Resolve-JobsFlutterActionIds -ActionIds @($Settings.ActionIds))
    # 旧设置的 maintenance 含 flutter clean。首次写入新格式后，两项始终独立。
    if (-not $Settings.PSObject.Properties['CleanupSelectionVersion'] -and 'maintenance' -cin $selected -and 'clean-build-artifacts' -cnotin $selected) {
        $selected = @(Resolve-JobsFlutterActionIds -ActionIds ($selected + 'clean-build-artifacts'))
    }
    $platformDoctors = @('android-doctor','ios-doctor','web-doctor','macos-doctor','windows-doctor','linux-doctor')
    if ($null -eq $Settings.PSObject.Properties['PlatformDoctorsVersion'] -and 'native-doctor' -cin $selected -and
        @($selected | Where-Object { $_ -cin $platformDoctors }).Count -eq 0) {
        $selected = @(Resolve-JobsFlutterActionIds -ActionIds ($selected + $platformDoctors))
    }
    return $selected
}

Export-ModuleMember -Function Get-JobsFlutterActionCatalog, Resolve-JobsFlutterActionIds, Get-JobsFlutterStateActionIds, Get-JobsFlutterMaintenanceTitle, Test-JobsFlutterCommandEnabled
