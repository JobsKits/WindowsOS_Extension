#requires -Version 5.1
# FrontendManagement.Tests.ps1 | JobsFrontendTools 管理面板、计划与迁移夹具
# Created by Jobs on 2026年11月28日，星期六.
$ErrorActionPreference = 'Stop'
# JOBS_SOURCE_LAYOUT_ROOT_V1：以脚本所在目录区分同名源码包和发布副本。
$script:JobsLayoutFrontendManagementTestsRoot = $(if ([IO.Path]::GetFileName($PSScriptRoot) -ceq 'FrontendManagement.Tests.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot })
$root = Split-Path -Parent $script:JobsLayoutFrontendManagementTestsRoot
$packagePath = Join-Path $root '【WindowsOS】前端开发相关辅助工具'
$catalogModule = Import-Module (Join-Path $root '管理面板/Scripts/Catalog.psm1') -PassThru -DisableNameChecking
$installerModule = Import-Module (Join-Path $packagePath 'Scripts/PackageInstaller.psm1') -PassThru -DisableNameChecking
$featureModule = Import-Module (Join-Path $packagePath 'Scripts/FeatureActions.psm1') -PassThru -DisableNameChecking
$panelModule = Import-Module (Join-Path $root '管理面板/Scripts/Installer.psm1') -PassThru -DisableNameChecking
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
Assert-Frontend ($groups.Count -eq 5 -and @($groups | Where-Object Count -eq 10).Count -eq 3 -and @($groups | Where-Object Count -eq 11).Count -eq 2) 'five independent frontend groups; RN and Harmony have one extra leaf each'
Assert-Frontend (@($features.Id | Select-Object -Unique).Count -eq 52 -and 'frontend-tools' -cnotin $features.Id) 'unique leaf IDs with no grouped checkbox'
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
    Assert-Frontend ($old.Enabled -and $old.FeatureIds.Count -eq 52) 'legacy enabled package is all leaves'
    $panelOld = @(& $panelModule { param($leaf) Get-JobsManagementRouteInstalled -Packages $leaf } $features)
    Assert-Frontend ($panelOld.Count -eq 52) 'legacy appears as all current leaves'
    $plan = @(& $catalogModule { param($p) Get-JobsPackageOperationPlan -Packages @($p) -Mode Uninstall -Selected frontend-rn-run,frontend-android-clean -Installed frontend-tools } $package)
    Assert-Frontend ($plan.Count -eq 1 -and $plan[0].SelectionMode -ceq 'Uninstall' -and ($plan[0].ActionIds -join ',') -ceq 'rn-run,android-clean') 'cross-group uninstalls share a transaction delta'
    $retained = @(& $featureModule { param($Current,$Selected) Get-JobsFrontendNextActionIds -Current $Current -Selected $Selected -Mode Uninstall } $old.ActionIds $plan[0].ActionIds)
    Assert-Frontend ($retained.Count -eq 50 -and 'rn-run' -cnotin $retained -and 'rn-clean' -cin $retained) 'partial migration removes only selected actions'
    $merged = @(& $featureModule { param($Current) Get-JobsFrontendNextActionIds -Current $Current -Selected @('rn-run') -Mode Install } $retained)
    Assert-Frontend ($merged.Count -eq 51 -and 'rn-run' -cin $merged -and 'android-clean' -cnotin $merged) 'install merges into current state'
    $empty = @(& $featureModule { Get-JobsFrontendNextActionIds -Current @('web-run') -Selected @('web-run') -Mode Uninstall })
    Assert-Frontend ($empty.Count -eq 0) 'last leaf removes the shared menu'
    $legacy.ActionIds = @('web-run','rn-build')
    [IO.File]::WriteAllText($settingsPath, (ConvertTo-Json $legacy))
    $current = & $installerModule { param($p) Get-JobsPackageState -PackagePath $p } $packagePath
    $panelNow = @(& $panelModule { param($leaf) Get-JobsManagementRouteInstalled -Packages $leaf } $features)
    Assert-Frontend (($current.ActionIds -join ',') -ceq 'rn-build,web-run' -and ($panelNow -join ',') -ceq 'frontend-rn-build,frontend-web-run') 'persisted partial setup is shown precisely'
    $openPlan = @(& $catalogModule { param($p) Get-JobsPackageOperationPlan -Packages @($p) -Mode Install -Selected frontend-harmony-open-deveco -Installed @() } $package)
    Assert-Frontend ($openPlan.Count -eq 1 -and ($openPlan[0].ActionIds -join ',') -ceq 'harmony-open-deveco') 'DevEco can be installed independently'
    $rnPlan = @(& $catalogModule { param($p) Get-JobsPackageOperationPlan -Packages @($p) -Mode Install -Selected frontend-rn-project-setup -Installed @() } $package)
    Assert-Frontend ($rnPlan.Count -eq 1 -and ($rnPlan[0].ActionIds -join ',') -ceq 'rn-project-setup') 'RN setup can be installed independently'
    Assert-Frontend ('frontend-rn-configure' -cin $features.Id -and 'frontend-rn-pull' -cin $features.Id -and 'frontend-web-project-setup' -cnotin $features.Id) 'RN setup keeps CLI leaves separate'
    $cleanup = @(& $catalogModule { param($p) Get-JobsPackageOperationPlan -Packages @($p) -Mode Cleanup -Selected frontend-rn-run,frontend-web-build } $package)
    Assert-Frontend ($cleanup.Count -eq 1 -and $cleanup[0].FeatureIds.Count -eq 2) 'cleanup also deduplicates the shared package'
    $duplicateRejected = $false
    try { & $featureModule { Resolve-JobsFrontendActionIds -ActionIds @('web-run','web-run') } }
    catch { $duplicateRejected = $true }
    Assert-Frontend $duplicateRejected 'invalid duplicate selection rejects'
    $release = Join-Path $fixture 'isolated-release'
    & $installerModule { param($Package, $Release) New-JobsPackageRelease -PackagePath $Package -Destination $Release } $packagePath $release | Out-Null
    foreach ($name in @('FrontendMenu.h','PanelRowOrder.h','FrontendActionCatalog.h','FeatureActions.psm1','ManagementWorker.ps1','RNSetupDashboard.psm1','SetupConnector.psm1')) {
        Assert-Frontend ([IO.File]::Exists((Join-Path $release ('Scripts/' + $name)))) "shared leaf metadata and workers deploy: $name"
    }
    $rnPanel = Import-Module (Join-Path $release 'Scripts/RNSetupDashboard.psm1') -PassThru -DisableNameChecking
    $startInfo = & $rnPanel { param($p) New-JobsRNSetupConsoleInfo $p ('a'*32) } 'D:\RN demo 100%! & 中文'
    Assert-Frontend ($startInfo.Arguments.Contains('-Kind rn -Action configure -SetupId ') -and $startInfo.Arguments.Contains('D:\RN demo 100%! & 中文') -and $startInfo.Arguments.Contains((Join-Path $release 'Support/JobsFrontendTools.ps1'))) 'standalone setup dispatches only to local RN configure'
    $dispatch = [IO.File]::ReadAllText((Join-Path $release 'Scripts/Invoke.ps1'))
    Assert-Frontend ($dispatch.Contains('Show-JobsRNSetupDashboard -Project $path') -and $dispatch.IndexOf('Show-JobsRNSetupDashboard') -gt $dispatch.IndexOf('$requestedAction -cnotin $enabledActions')) 'dashboard dispatch follows release and leaf authorization'
    $shared = Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts/SetupConnector.psm1'
    Assert-Frontend ((Get-FileHash -LiteralPath $shared).Hash -eq (Get-FileHash -LiteralPath (Join-Path $release 'Scripts/SetupConnector.psm1')).Hash) 'Flutter and RN deliver identical connector logic independently'
    $missing = @(& $rnPanel {
        foreach ($locale in $script:rnLanguages) {
            foreach ($key in $script:rnStrings.Keys) {
                if ([string]::IsNullOrWhiteSpace((Get-JobsRNSetupText $key $locale))) { $locale+' '+$key }
            }
        }
    })
    Assert-Frontend ($missing.Count -eq 0) 'RN panel locale table complete'
    $reader = & $rnPanel { New-JobsRNSetupState }
    $reader.Folder=$fixture
    $reader.Worker=@{HasExited=$false;ExitCode=130}
    $eventFile=Join-Path $fixture 'events.jsonl'
    [IO.File]::WriteAllText($eventFile,'{"state":"wait')
    & $rnPanel { param($run) Read-JobsRNSetupEvents $run } $reader
    Assert-Frontend ($reader.Read -eq 0 -and -not $reader.Finished) 'partial event remains pending'
    [IO.File]::AppendAllText($eventFile,'ing","time":300}')
    & $rnPanel { param($run) Read-JobsRNSetupEvents $run } $reader
    Assert-Frontend ($reader.Read -eq 1 -and $reader.State -ceq 'waiting') 'complete terminal prompt event becomes visible'
    $reader.Worker.HasExited=$true
    & $rnPanel { param($run) Read-JobsRNSetupEvents $run } $reader
    Assert-Frontend ($reader.Finished -and $reader.State -ceq 'cancelled' -and $reader.Active -eq -1) 'Ctrl+C before confirmation leaves all stages untouched'
    $rnoh = 'Support/ResolveRNOH.cjs/ResolveRNOH.cjs'
    Assert-Frontend ((Get-FileHash -LiteralPath (Join-Path $release $rnoh)).Hash -ceq (Get-FileHash -LiteralPath (Join-Path $packagePath $rnoh)).Hash) 'independent release includes the same RNOH resolver'
    $rnRun = & $rnPanel { New-JobsRNSetupState }
    $rnRun.Folder = $fixture
    $send = { param($state,$stage,$time) & $rnPanel { param($run,$evt) Update-JobsRNSetupState $run $evt } $rnRun @{state=$state;stage=$stage;time=$time} }
    & $send waiting '' 300
    Assert-Frontend ($rnRun.Active -eq -1 -and $rnRun.Starts.Count -eq 0) 'no node or clock starts before terminal confirmation'
    Assert-Frontend ($rnRun.Targets.android -and @($rnRun.Targets.Values | Where-Object { $_ }).Count -eq 1) 'default selection retains Android'
    $rnRun.Targets.android=$false
    $rnRun.Targets.windows=$true
    & $send running project 2000
    & $send running packages 3000
    & $send passed common 3500
    & $send request 1 3500
    Assert-Frontend ([IO.File]::ReadAllText((Join-Path $fixture 'target-1')) -ceq 'windows' -and $rnRun.Claimed.Count -eq 1) 'RN platform choice is live until dispatch'
    & $send running rnw 4000
    & $send running vs 4200
    $segments = @(& $rnPanel {
        param($run)
        $states=@{0=$run.Nodes.rnw;1=$run.Nodes.vs;2=$run.Nodes.nuget}
        Get-JobsSetupConnectorParts @(101,113,150) 1 $states
    } $rnRun)
    Assert-Frontend (-not $segments[0].Dashed -and $segments[1].Dashed -and $rnRun.Nodes.rnw -ceq 'done') 'only the traversed connector is solid'
    $rnRun.Targets.web=$true
    $rnRun.Targets.ohos=$true
    & $send running nuget 5200
    & $send passed windows 6000
    & $send request 2 6100
    & $send running web 6200
    & $send running dom 6300
    & $send passed web 6400
    & $send request 3 6500
    & $send running harmony 6600
    & $send running clt 6700
    & $send running rnoh 6800
    & $send waiting '' 6900
    & $send resume '' 7100
    Assert-Frontend ($rnRun.Starts.rnoh -eq 7000) 'RNOH version confirmation does not count as work time'
    & $send passed ohos 8000
    & $send request 4 8100
    Assert-Frontend (($rnRun.Claimed -join ',') -ceq 'windows,web,ohos' -and [IO.File]::ReadAllText((Join-Path $fixture 'target-4')) -ceq 'end') 'queued platforms start once; cancelled Android stays inactive'
    & $send done '' 8200
    & $send failed '' 10000
    Assert-Frontend ($rnRun.Finished -and $rnRun.State -ceq 'done' -and $rnRun.Ends.rnoh -eq 8000 -and $rnRun.Nodes.tools -eq 'pending') 'real completion freezes final stage and status'
    $rnRun = & $rnPanel { New-JobsRNSetupState }
    & $send running project 1900
    & $send failed '' 2300
    Assert-Frontend ($rnRun.Finished -and $rnRun.Nodes.project -eq 'failed' -and $rnRun.Nodes.packages -eq 'pending') 'failure cannot advance later nodes'
    $rnRun = & $rnPanel { New-JobsRNSetupState }
    $rnRun.Folder=[IO.Directory]::CreateDirectory((Join-Path $fixture 'rn-mixed')).FullName
    $rnRun.Targets.ohos=$true
    & $send running project 100
    & $send running packages 200
    & $send passed common 300
    & $send request 1 310
    & $send running tools 400
    & $send running sdk 500
    & $send passed android 600
    & $send request 2 610
    & $send running harmony 700
    & $send attention ohos 800
    & $send request 3 810
    & $send failed '' 900
    Assert-Frontend ($rnRun.Nodes.harmony -eq 'attention' -and $rnRun.Nodes.clt -eq 'pending' -and $rnRun.State -eq 'partial') 'missing Harmony project remains pending after a successful target'
    $rnRun = & $rnPanel { New-JobsRNSetupState }
    $rnRun.Folder=[IO.Directory]::CreateDirectory((Join-Path $fixture 'rn-none')).FullName
    $rnRun.Targets.android=$false
    & $send running project 100
    & $send running packages 200
    & $send passed common 300
    & $send request 1 310
    & $send done '' 400
    Assert-Frontend ($rnRun.State -eq 'done' -and -not $rnRun.Claimed.Count -and $rnRun.Starts.Count -eq 2) 'no platforms installs common dependencies only'
    foreach ($platform in @('Android', 'Harmony')) {
        $creator = "Support/SimulatorCreators/$platform"
        $files = @('Extension.json', 'Scripts/Action.psm1', 'Scripts/Common.psm1', "Scripts/Create${platform}Simulator.ps1",
            'Scripts/SdkDownloadOutput.ps1', 'Scripts/SdkDownloadRoute.ps1/SdkDownloadRoute.ps1')
        if ($platform -eq 'Harmony') { $files += 'Scripts/HarmonyTools.ps1' }
        foreach ($name in $files) {
            $path = "$creator/$name"
            $source = & $installerModule { param($Path) Resolve-JobsScriptLayoutPath $Path } (Join-Path $packagePath $path)
            Assert-Frontend ((Get-FileHash -LiteralPath (Join-Path $release $path)).Hash -ceq (Get-FileHash -LiteralPath $source).Hash) "isolated release carries simulator runtime: $path"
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
    foreach ($worker in @((Join-Path $root '管理面板/Scripts/ManagementWorker.ps1/ManagementWorker.ps1'), (Join-Path $release 'Scripts/ManagementWorker.ps1'))) {
        $output = @(& $powerShell -NoProfile -File $worker -RequestPath $request)
        Assert-Frontend ($LASTEXITCODE -eq 0 -and $output -ccontains 'selection=Uninstall;mode=Uninstall;actions=rn-run,android-clean') 'worker forwards the selection mode and leaf delta'
    }
    Write-Host ("PASS: frontend management ($assertions assertions)")
} finally {
    $env:LOCALAPPDATA = $oldRoute
    Remove-Item -LiteralPath $fixture -Recurse -Force -ErrorAction SilentlyContinue
}
