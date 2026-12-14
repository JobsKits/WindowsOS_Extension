# FeatureActions.psm1 | JobsFrontendTools 功能清单与选择
# Created by Jobs on 2026年11月28日，星期六.
Set-StrictMode -Version 2.0

function Get-JobsFrontendActionCatalog {
    $groups = [ordered]@{}
    $actions = [ordered]@{}
    $overrides = @{}
    $topLevel = [ordered]@{}
    foreach ($line in (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'FrontendActionCatalog.h') -Encoding UTF8)) {
        if ($line -cmatch '^JOBS_FRONTEND_KIND\([A-Za-z]+, ([a-z]+), "([^"]+)"\)$') { $groups.Add($Matches[1], $Matches[2]) }
        elseif ($line -cmatch '^JOBS_FRONTEND_ACTION\(([a-z]+), "([^"]+)"\)$') { $actions.Add($Matches[1], $Matches[2]) }
        elseif ($line -cmatch '^JOBS_FRONTEND_TOP_LEVEL_ACTION\(([a-z]+), ([a-z]+(?:-[a-z]+)*), "([^"]+)"\)$') {
            $topLevel.Add(($Matches[1] + '-' + $Matches[2]), $Matches[3])
        }
        elseif ($line -cmatch '^JOBS_FRONTEND_OVERRIDE\(([a-z]+), ([a-z]+), "([^"]+)"\)$') { $overrides.Add(($Matches[1] + '-' + $Matches[2]), $Matches[3]) }
        elseif ($line.StartsWith('JOBS_FRONTEND_')) { throw '前端动作清单格式无效。' }
    }
    if ($groups.Count -ne 5 -or $actions.Count -ne 10 -or $topLevel.Count -ne 1) { throw '前端动作清单不完整。' }
    foreach ($group in $groups.Keys) {
        foreach ($action in $actions.Keys) {
            $id = $group + '-' + $action
            $label = if ($overrides.ContainsKey($id)) { $overrides[$id] } else { $actions[$action] }
            [pscustomobject]@{ Id = $id; Label = $label; Group = $groups[$group] }
        }
        foreach ($id in $topLevel.Keys) {
            if ($id.StartsWith($group + '-', [StringComparison]::Ordinal)) {
                [pscustomobject]@{ Id = $id; Label = $topLevel[$id]; Group = $groups[$group] }
            }
        }
    }
}

function Resolve-JobsFrontendActionIds {
    param([AllowEmptyCollection()][object[]]$ActionIds)
    $catalog = @(Get-JobsFrontendActionCatalog)
    $seen = @{}
    foreach ($id in @($ActionIds)) {
        if ($id -isnot [string] -or $id -cnotin @($catalog.Id) -or $seen.ContainsKey($id)) {
            throw ('前端子功能配置无效：' + $id)
        }
        $seen[$id] = $true
    }
    foreach ($entry in $catalog) { if ($seen.ContainsKey($entry.Id)) { $entry.Id } }
}

function Get-JobsFrontendStateActionIds {
    param($Settings)
    if (-not $Settings.Enabled) { return }
    if ($null -eq $Settings.PSObject.Properties['ActionIds']) { return @(Get-JobsFrontendActionCatalog | ForEach-Object { $_.Id }) }
    if ($Settings.ActionIds -isnot [Array]) { throw '前端 ActionIds 必须是数组。' }
    Resolve-JobsFrontendActionIds -ActionIds @($Settings.ActionIds)
}

function Get-JobsFrontendNextActionIds {
    param([string[]]$Current, [AllowEmptyCollection()][string[]]$Selected,
          [ValidateSet('Install', 'Configure', 'Uninstall')][string]$Mode)
    $chosen = @(Resolve-JobsFrontendActionIds -ActionIds @($Selected))
    switch ($Mode) {
        'Install' { $remaining = @(@($Current) + $chosen | Select-Object -Unique) }
        'Uninstall' { $remaining = @($Current | Where-Object { $_ -cnotin $chosen }) }
        'Configure' { $remaining = $chosen }
    }
    Resolve-JobsFrontendActionIds -ActionIds @($remaining)
}

function Get-JobsFrontendPackageOperation {
    param($Package, [string[]]$Current, [AllowEmptyCollection()][string[]]$Selected,
          [ValidateSet('Install', 'Configure', 'Uninstall', 'Cleanup')][string]$Mode)
    $chosen = @(Resolve-JobsFrontendActionIds -ActionIds @($Selected))
    if ($Mode -eq 'Configure') {
        $affected = @(@($Current) + $chosen | Select-Object -Unique)
    } elseif ($Mode -eq 'Uninstall') {
        # Leave explicitly selected inactive rows out of the transaction, as for Flutter leaves.
        $affected = @($chosen | Where-Object { $_ -cin $Current })
    } else { $affected = $chosen }
    if ($affected.Count -eq 0) { return }
    $operation = if ($Mode -eq 'Configure') { if ($chosen.Count) { 'Install' } else { 'Uninstall' } } else { $Mode }
    [pscustomobject]@{
        Id = $Package.Id; Name = $Package.Name; Label = $Package.Label; PackagePath = $Package.PackagePath
        Mode = $operation; DisplayMode = $Mode; SelectionMode = $Mode
        FeatureIds = @($affected | ForEach-Object { 'frontend-' + $_ }); ActionIds = $chosen
    }
}

Export-ModuleMember -Function Get-JobsFrontendActionCatalog, Resolve-JobsFrontendActionIds, Get-JobsFrontendStateActionIds, Get-JobsFrontendNextActionIds, Get-JobsFrontendPackageOperation
