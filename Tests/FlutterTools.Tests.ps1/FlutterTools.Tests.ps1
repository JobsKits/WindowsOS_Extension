
# JOBS_SOURCE_LAYOUT_ROOT_V1：只解析本文件逻辑目录，发布 flat 副本保持原资源基准。
$script:JobsLayoutFlutterToolsTestsRoot = $(if ([IO.Path]::GetFileName($PSScriptRoot) -ceq 'FlutterTools.Tests.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot })
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$source = Split-Path -Parent ${script:JobsLayoutFlutterToolsTestsRoot}
$root = Join-Path $source '【WindowsOS】Flutter开发相关辅助工具'
$count = 0
function Assert($value, $message) { $script:count++; if (-not $value) { throw $message } }
$temp = Join-Path ([IO.Path]::GetTempPath()) ('JobsFlutterToolsTest-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($temp)
try {
 $installer = Import-Module (Join-Path $root 'Scripts/PackageInstaller.psm1') -PassThru -DisableNameChecking
 $manifest = & $installer { param($p) Get-JobsPackageManifest $p } $root
 Assert ($manifest.Id -ceq 'flutter-tools') 'single menu owner'
 $plan = @(& $installer { param($m,$t) Get-JobsPackageRegistryPlan -Manifest $m -ReleasePath $t -PowerShellPath 'powershell.exe' } $manifest $temp)
 Assert (@($plan | Where-Object Enabled).Count -eq 5) 'file plus 3 directory registrations and CLSID'
 $legacyIds = @('flutter-pub-get', 'flutter-version-manager', 'flutter-sdk-inspector', 'flutter-dependency-extract', 'flutter-run', 'flutter-package', 'flutter-doctor', 'flutter-codegen')
 $legacyKeys = foreach ($id in $legacyIds) {
  foreach ($class in @('*', 'Directory', 'Directory\Background', 'Drive', 'lnkfile')) {
   foreach ($branch in @('shell', 'shellex\ContextMenuHandlers')) {
    'Software\Classes\' + $class + '\' + $branch + '\Jobs.WindowsExtension.' + $id
   }
  }
 }
 $retiredKeys = @($plan | Where-Object { -not $_.Enabled } | ForEach-Object Key)
 Assert ((($retiredKeys | Sort-Object) -join '|') -ceq (($legacyKeys | Sort-Object) -join '|')) 'retire exactly 8 legacy owners across 5 scopes and 2 handler types'
 Assert (@($plan | Group-Object Key | Where-Object Count -gt 1).Count -eq 0) 'no duplicate registry mutations'
 foreach ($row in $plan) { Assert ($row.Owner -ceq 'Jobs.WindowsExtension.v1') 'ownership protected'; Assert ($row.Key -notmatch 'open-terminal|android-simulator|harmony-simulator|clean-build-artifacts') 'unrelated registrations untouched' }
 $off = @(& $installer { param($m,$t) Get-JobsPackageRegistryPlan -Manifest $m -ReleasePath $t -PowerShellPath 'powershell.exe' -Enabled $false } $manifest $temp)
 Assert ($off.Count -eq 5 -and @($off | Where-Object Enabled).Count -eq 0) 'uninstall only unified group, including file handler; does not resurrect old menus'
 $release = Join-Path $temp 'release'
 & $installer { param($p,$d) New-JobsPackageRelease -PackagePath $p -Destination $d } $root $release | Out-Null
 foreach ($path in @('Scripts/RepairPackageImports.dart/RepairPackageImports.dart','Scripts/PlatformDoctor.dart','Scripts/FlutterDependencyMigration.psm1/FlutterDependencyMigration.psm1','Scripts/FlutterDependencyMigration.dart','Scripts/DependencyUpgrade/FlutterDependencyUpgrade.dart','Scripts/DependencyUpgrade/AndroidDependencyUpgrade.dart','Scripts/ExtractFlutterDependencies.dart','Scripts/ImportFlutterDependencies.dart','Scripts/SetupVersion.json','Scripts/ProjectSetupLogTail.psm1','Scripts/ProjectSetup.psm1','Scripts/ProjectSetupRun.ps1','Scripts/ProjectSetupProcess.cs','Scripts/ProjectSetupProgress.psm1','Scripts/ProjectSetupWorker.ps1','Scripts/ProjectSetupDashboard.ps1','Scripts/FlutterProjectTools.dart','Scripts/Actions/run/Scripts/RunnerHost.cs','Scripts/Actions/extract/Scripts/ExtractFlutterDependencies.dart','Scripts/Actions/import-dependencies/Scripts/Action.psm1','Scripts/Actions/import-dependencies/Scripts/ImportFlutterDependencies.dart','Scripts/Actions/import-dependencies/Scripts/ExtractFlutterDependencies.dart','Scripts/Actions/import-dependencies/Scripts/Common.psm1','Scripts/Actions/import-dependencies/Extension.json','Scripts/Actions/android-support/Scripts/Action.psm1','Scripts/FlutterToolsMenu.h','Scripts/PanelRowOrder.h','Scripts/HarmonySdk.psm1','Scripts/CheckHarmonySdk.ps1')) {
  Assert ([IO.File]::Exists((Join-Path $release $path))) ('complete self-contained release: '+$path)
  $sourcePath = & $installer { param($relative) Resolve-JobsScriptLayoutPath $relative } (Join-Path $root $path)
  Assert ((Get-FileHash -LiteralPath $sourcePath).Hash -eq (Get-FileHash -LiteralPath (Join-Path $release $path)).Hash) ('copy integrity: '+$path)
 }
 $action = Import-Module (Join-Path $release 'Scripts/Action.psm1') -PassThru -DisableNameChecking
 & $action { function script:Invoke-JobsWindowsGitHealth { } }
 $project = Join-Path $temp 'fixture project'
 [void][IO.Directory]::CreateDirectory((Join-Path $project 'lib'))
 [IO.File]::WriteAllText((Join-Path $project 'pubspec.yaml'), "name: fixture`ndependencies:`n  flutter:`n    sdk: flutter`n")
 $blocked=$false;try { & $action { param($p) Get-JobsToolsFvm $p } $project } catch { $blocked=$true }
 Assert $blocked 'missing FVM blocks before global fallback'
 [IO.File]::WriteAllText((Join-Path $project '.fvmrc'), '{"flutter":"harmony/3.22.0-ohos"}')
 [void][IO.Directory]::CreateDirectory((Join-Path $project '.fvm/flutter_sdk/bin/cache/dart-sdk/bin'))
 foreach ($file in @('.fvm/flutter_sdk/bin/flutter.bat','.fvm/flutter_sdk/bin/cache/dart-sdk/bin/dart.exe')) { [IO.File]::WriteAllText((Join-Path $project $file),'fixture only') }
 $binding = & $action { param($p) Get-JobsToolsFvm $p } $project
 Assert ($binding.Flutter -eq (Join-Path $project '.fvm/flutter_sdk/bin/flutter.bat')) 'same project Flutter'
 Assert ($binding.Dart -eq (Join-Path $project '.fvm/flutter_sdk/bin/cache/dart-sdk/bin/dart.exe')) 'same project Dart'
 [IO.File]::WriteAllText((Join-Path $project '.fvmrc'), '{"flutter":[]}')
 $blocked=$false;try { & $action { param($p) Get-JobsToolsFvm $p } $project } catch { $blocked=$true }
 Assert $blocked 'invalid FVM config cannot be healthy'
 $upgradeActions = @('upgrade-dependencies','upgrade-pub','upgrade-android','upgrade-harmony','upgrade-web','upgrade-windows','upgrade-native','upgrade-linux','package-android','repair-package-imports')
 $maintenanceCommands = @('maint-global','maint-clean','maint-ios','maint-android','maint-ohos','maint-web','maint-macos','maint-windows','maint-linux','maint-clean-get','maint-get','maint-upgrade','maint-repair','maint-pub','maint-gradle','maint-sdk')
 foreach ($relative in @('Scripts/Invoke.ps1','Scripts/OpenCmd.ps1','Scripts/Action.psm1')) {
  $content = [IO.File]::ReadAllText((Join-Path $release $relative))
  foreach ($id in ($upgradeActions + $maintenanceCommands)) { Assert ($content.Contains("'" + $id + "'")) ('action whitelisted in ' + $relative + ': ' + $id) }
 }
 # 只运行已发布的分发层。拦截项目 SDK 和 Dart，验证每条命令的载荷和取消边界。
 & $action {
  $script:allowStart = $false
  $script:intros = @()
  $script:requests = @()
  function script:Confirm-JobsScriptStart([string[]]$Lines) {
   $script:intros += $Lines[0]
   return $script:allowStart
  }
  function script:Get-JobsToolsFvm([string]$Project) {
   if (-not $script:allowStart) { throw 'SDK lookup before confirmation' }
   return [pscustomobject]@{ Dart = 'Invoke-JobsTestDart' }
  }
  function script:Invoke-JobsTestDart([string]$Tool, [string]$Command, [string]$Path) {
   $script:requests += [pscustomobject]@{ Tool = $Tool; Command = $Command; Path = $Path }
   $script:LASTEXITCODE = 0
  }
 }
 & $action { param($p) Invoke-JobsFeature -Target $p -Action 'maint-global' } $project
 Assert ((& $action { $script:requests.Count }) -eq 0) 'cancel before cache clean does not call Dart'
 & $action { $script:allowStart = $true; $script:intros = @() }
 foreach ($id in $maintenanceCommands) {
  & $action { param($p,$a) Invoke-JobsFeature -Target $p -Action $a } $project $id
  $record = & $action { $script:requests[-1] }
  Assert ($record.Command -ceq $id -and $record.Path -ceq $project -and $record.Tool -ceq (Join-Path $release 'Scripts/FlutterProjectTools.dart')) ('dispatch exact command with project: ' + $id)
 }
 Assert ((& $action { $script:intros.Count }) -eq 16 -and (& $action { $script:requests.Count }) -eq 16) 'one intro and one Dart dispatch per command'
 & $action {
  function script:Get-JobsToolsFvm { throw 'static repair must use available Dart first' }
  function script:Find-JobsDoctorRunner { return 'Invoke-JobsTestDart' }
 }
 & $action { param($p) Invoke-JobsFeature -Target $p -Action repair-package-imports } $project
 $record = & $action { $script:requests[-1] }
 Assert ($record.Command -ceq 'repair-package-imports' -and $record.Path -ceq $project -and $record.Tool -ceq (Join-Path $release 'Scripts/RepairPackageImports.dart/RepairPackageImports.dart')) 'relative import repair uses its dedicated worker with an existing Dart executable'
 $entries = @(Get-Content -LiteralPath (Join-Path $source 'Extensions.json') -Raw -Encoding UTF8 | ConvertFrom-Json)
 Assert (@($entries | Where-Object { $_.Id -like 'flutter-*' }).Count -eq 1) 'catalog has one Flutter owner'
 Write-Host "PASS: $count Windows packaging/dispatch assertions (no registry changes)"
} finally { Remove-Item -LiteralPath $temp -Recurse -Force }
