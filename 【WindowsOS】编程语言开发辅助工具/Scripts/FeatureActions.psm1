# FeatureActions.psm1 | JobsLanguageTools 功能清单与选择
# Created by Jobs on 2026年12月21日，星期一.
Set-StrictMode -Version 2.0

function Get-JobsLanguageActionCatalog {
    $groups = @{}
    $items = [ordered]@{}
    foreach ($line in (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'LanguageActionCatalog.h') -Encoding UTF8)) {
        if ($line -cmatch '^JOBS_LANGUAGE_GROUP\(([a-z]+), "([^"]+)"\)$') {
            $groups.Add($Matches[1], $Matches[2])
        } elseif ($line -cmatch '^JOBS_LANGUAGE_ACTION\(([a-z]+), ([a-z]+), "([^"]+)"\)$') {
            if (-not $groups.ContainsKey($Matches[1])) { throw '编程语言分组未声明。' }
            $id = $Matches[1] + '-' + $Matches[2]
            $items.Add($id, [pscustomobject]@{ Id = $id; Label = $Matches[3]; Group = $groups[$Matches[1]] })
        } elseif ($line.StartsWith('JOBS_LANGUAGE_')) { throw '编程语言动作清单格式无效。' }
    }
    if ($groups.Count -ne 7 -or $items.Count -ne 52) { throw '编程语言动作清单不完整。' }
    $items.Values
}

function Resolve-JobsLanguageActionIds {
    param([AllowEmptyCollection()][object[]]$ActionIds)
    $catalog = @(Get-JobsLanguageActionCatalog)
    $seen = @{}
    foreach ($id in @($ActionIds)) {
        if ($id -isnot [string] -or $id -cnotin @($catalog.Id) -or $seen.ContainsKey($id)) {
            throw ('编程语言子功能配置无效：' + $id)
        }
        $seen[$id] = $true
    }
    foreach ($entry in $catalog) { if ($seen.ContainsKey($entry.Id)) { $entry.Id } }
}

function Get-JobsLanguageStateActionIds {
    param($Settings)
    if (-not $Settings.Enabled) { return }
    if ($null -eq $Settings.PSObject.Properties['ActionIds']) { throw '编程语言工具缺少动作白名单。' }
    if ($Settings.ActionIds -isnot [Array]) { throw '编程语言 ActionIds 必须是数组。' }
    Resolve-JobsLanguageActionIds -ActionIds @($Settings.ActionIds)
}

function Get-JobsLanguageNextActionIds {
    param([string[]]$Current, [AllowEmptyCollection()][string[]]$Selected,
          [ValidateSet('Install', 'Configure', 'Uninstall')][string]$Mode)
    $chosen = @(Resolve-JobsLanguageActionIds -ActionIds @($Selected))
    switch ($Mode) {
        'Install' { $remaining = @(@($Current) + $chosen | Select-Object -Unique) }
        'Uninstall' { $remaining = @($Current | Where-Object { $_ -cnotin $chosen }) }
        'Configure' { $remaining = $chosen }
    }
    Resolve-JobsLanguageActionIds -ActionIds @($remaining)
}

function Get-JobsLanguagePackageOperation {
    param($Package, [string[]]$Current, [AllowEmptyCollection()][string[]]$Selected,
          [ValidateSet('Install', 'Configure', 'Uninstall', 'Cleanup')][string]$Mode)
    $chosen = @(Resolve-JobsLanguageActionIds -ActionIds @($Selected))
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
        FeatureIds = @($affected | ForEach-Object { 'language-' + $_ }); ActionIds = $chosen
    }
}

Export-ModuleMember -Function Get-JobsLanguageActionCatalog, Resolve-JobsLanguageActionIds, Get-JobsLanguageStateActionIds, Get-JobsLanguageNextActionIds, Get-JobsLanguagePackageOperation
