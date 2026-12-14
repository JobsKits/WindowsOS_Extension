#requires -Version 5.1
# FrontendManagement.Tests.ps1 | JobsFrontendTools 管理面板、计划与迁移夹具
# Created by Jobs on 2026年11月28日，星期六.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$packagePath = Join-Path $root '【WindowsOS】JobsFrontendTools'
$catalogModule = Import-Module (Join-Path $root 'Scripts/Catalog.psm1') -PassThru -DisableNameChecking
$installerModule = Import-Module (Join-Path $packagePath 'Scripts/PackageInstaller.psm1') -PassThru -DisableNameChecking
$featureModule = Import-Module (Join-Path $packagePath 'Scripts/FeatureActions.psm1') -PassThru -DisableNameChecking
$panelModule = Import-Module (Join-Path $root 'Scripts/Installer.psm1') -PassThru -DisableNameChecking
$assertions = 0
function Assert-Frontend {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw "FAIL: $Message" }
    $script:assertions++
}

$packages = @(& $catalogModule { param($Root) Get-JobsFeaturePackages -Root $Root } $root)
$package = @($packages | Where-Object Id -ceq 'frontend-tools')[0]
$features = @(& $catalogModule { param($p) Get-JobsSelectableFeatures -Packages @($p) } $package)
$groups = @($features | Group-Object Group)
Assert-Frontend ($groups.Count -eq 5 -and @($groups | Where-Object Count -eq 10).Count -eq 4 -and @($groups | Where-Object Count -eq 11).Count -eq 1) 'five independent frontend groups; only Harmony has the extra leaf'
Assert-Frontend (@($features.Id | Select-Object -Unique).Count -eq 51 -and 'frontend-tools' -cnotin $features.Id) 'unique leaf IDs with no grouped checkbox'
Assert-Frontend ('frontend-rn-run' -cin $features.Id -and 'frontend-uniapp-clean' -cin $features.Id) 'stable action IDs'
$deveco = @($features | Where-Object Id -like '*open-deveco')
Assert-Frontend ($deveco.Count -eq 1 -and $deveco[0].Id -ceq 'frontend-harmony-open-deveco' -and $deveco[0].Group -like '*鸿蒙*') 'DevEco is an independently managed Harmony-only leaf'
$oldRoute = $env:LOCALAPPDATA
$fixture = Join-Path ([IO.Path]::GetTempPath()) ('JobsFrontendMenuState-' + [guid]::NewGuid().ToString('N'))
try {
    $env:LOCALAPPDATA = $fixture
    $stateDir = Join-Path $fixture 'Jobs/WindowsExtension/extensions/frontend-tools'
    [void][IO.Directory]::CreateDirectory($stateDir)
    $settingsPath = Join-Path $stateDir 'settings.json'
    $legacy = [ordered]@{ Version = 2; Id = 'frontend-tools'; Enabled = $true; ReleasePath = $packagePath }
    [IO.File]::WriteAllText($settingsPath, (ConvertTo-Json $legacy))
    $old = & $installerModule { param($p) Get-JobsPackageState -PackagePath $p } $packagePath
    Assert-Frontend ($old.Enabled -and $old.FeatureIds.Count -eq 51) 'legacy enabled package is all leaves'
    $panelOld = @(& $panelModule { param($leaf) Get-JobsManagementRouteInstalled -Packages $leaf } $features)
    Assert-Frontend ($panelOld.Count -eq 51) 'legacy appears as all current leaves'
    $plan = @(& $catalogModule { param($p) Get-JobsPackageOperationPlan -Packages @($p) -Mode Uninstall -Selected frontend-rn-run,frontend-android-clean -Installed frontend-tools } $package)
    Assert-Frontend ($plan.Count -eq 1 -and $plan[0].SelectionMode -ceq 'Uninstall' -and ($plan[0].ActionIds -join ',') -ceq 'rn-run,android-clean') 'cross-group uninstalls share a transaction delta'
    $retained = @(& $featureModule { param($Current,$Selected) Get-JobsFrontendNextActionIds -Current $Current -Selected $Selected -Mode Uninstall } $old.ActionIds $plan[0].ActionIds)
    Assert-Frontend ($retained.Count -eq 49 -and 'rn-run' -cnotin $retained -and 'rn-clean' -cin $retained) 'partial migration removes only selected actions'
    $merged = @(& $featureModule { param($Current) Get-JobsFrontendNextActionIds -Current $Current -Selected @('rn-run') -Mode Install } $retained)
    Assert-Frontend ($merged.Count -eq 50 -and 'rn-run' -cin $merged -and 'android-clean' -cnotin $merged) 'install merges into current state'
    $empty = @(& $featureModule { Get-JobsFrontendNextActionIds -Current @('web-run') -Selected @('web-run') -Mode Uninstall })
    Assert-Frontend ($empty.Count -eq 0) 'last leaf removes the shared menu'
    $legacy.ActionIds = @('web-run','rn-build')
    [IO.File]::WriteAllText($settingsPath, (ConvertTo-Json $legacy))
    $current = & $installerModule { param($p) Get-JobsPackageState -PackagePath $p } $packagePath
    $panelNow = @(& $panelModule { param($leaf) Get-JobsManagementRouteInstalled -Packages $leaf } $features)
    Assert-Frontend (($current.ActionIds -join ',') -ceq 'rn-build,web-run' -and ($panelNow -join ',') -ceq 'frontend-rn-build,frontend-web-run') 'persisted partial setup is shown precisely'
    $openPlan = @(& $catalogModule { param($p) Get-JobsPackageOperationPlan -Packages @($p) -Mode Install -Selected frontend-harmony-open-deveco -Installed @() } $package)
    Assert-Frontend ($openPlan.Count -eq 1 -and ($openPlan[0].ActionIds -join ',') -ceq 'harmony-open-deveco') 'DevEco can be installed independently'
    $cleanup = @(& $catalogModule { param($p) Get-JobsPackageOperationPlan -Packages @($p) -Mode Cleanup -Selected frontend-rn-run,frontend-web-build } $package)
    Assert-Frontend ($cleanup.Count -eq 1 -and $cleanup[0].FeatureIds.Count -eq 2) 'cleanup also deduplicates the shared package'
    $duplicateRejected = $false
    try { & $featureModule { Resolve-JobsFrontendActionIds -ActionIds @('web-run','web-run') } }
    catch { $duplicateRejected = $true }
    Assert-Frontend $duplicateRejected 'invalid duplicate selection rejects'
    $release = Join-Path $fixture 'isolated-release'
    & $installerModule { param($Package, $Release) New-JobsPackageRelease -PackagePath $Package -Destination $Release } $packagePath $release | Out-Null
    foreach ($name in @('FrontendMenu.h','FrontendActionCatalog.h','FeatureActions.psm1','ManagementWorker.ps1')) {
        Assert-Frontend ([IO.File]::Exists((Join-Path $release ('Scripts/' + $name)))) "shared leaf metadata and workers deploy: $name"
    }
    foreach ($platform in @('Android', 'Harmony')) {
        $creator = "Support/SimulatorCreators/$platform"
        $files = @('Extension.json', 'Scripts/Action.psm1', 'Scripts/Common.psm1', "Scripts/Create${platform}Simulator.ps1",
            'Scripts/SdkDownloadOutput.ps1', 'Scripts/SdkDownloadRoute.ps1/SdkDownloadRoute.ps1')
        if ($platform -eq 'Harmony') { $files += 'Scripts/HarmonyTools.ps1' }
        foreach ($name in $files) {
            $path = "$creator/$name"
            Assert-Frontend ((Get-FileHash -LiteralPath (Join-Path $release $path)).Hash -ceq (Get-FileHash -LiteralPath (Join-Path $packagePath $path)).Hash) "isolated release carries simulator runtime: $path"
        }
    }
    $stub = Join-Path $fixture 'worker-package'
    $stubScripts = Join-Path $stub 'Scripts'
    [void][IO.Directory]::CreateDirectory($stubScripts)
    [IO.File]::WriteAllText((Join-Path $stub 'Extension.json'), '{"Id":"frontend-tools","Name":"JobsFrontendTools"}')
    [IO.File]::WriteAllText((Join-Path $stubScripts 'PackageInstaller.psm1'), @'
function Invoke-JobsPackageChange {
    param($PackagePath, $Mode, $DeploymentMode, $ActionIds, $SelectionMode)
    'selection=' + $SelectionMode + ';mode=' + $Mode + ';actions=' + ($ActionIds -join ',')
}
'@)
    $plan[0].PackagePath = $stub
    $request = Join-Path $fixture 'request.json'
    [IO.File]::WriteAllText($request, (ConvertTo-Json @{ Plan = $plan; DeploymentMode = 'installed' } -Depth 8))
    $powerShell = (Get-Process -Id $PID).Path
    foreach ($worker in @((Join-Path $root 'Scripts/ManagementWorker.ps1/ManagementWorker.ps1'), (Join-Path $release 'Scripts/ManagementWorker.ps1'))) {
        $output = @(& $powerShell -NoProfile -File $worker -RequestPath $request)
        Assert-Frontend ($LASTEXITCODE -eq 0 -and $output -ccontains 'selection=Uninstall;mode=Uninstall;actions=rn-run,android-clean') 'worker forwards the selection mode and leaf delta'
    }
    Write-Host ("PASS: frontend management ($assertions assertions)")
} finally {
    $env:LOCALAPPDATA = $oldRoute
    Remove-Item -LiteralPath $fixture -Recurse -Force -ErrorAction SilentlyContinue
}
