# Catalog.psm1 | WindowsOS@Extension 组合安装清单
# Created by Jobs on 2026年10月18日，星期日.
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

function Get-JobsFeaturePackages {
    param([string]$Root = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)))
    # Windows PowerShell 5.1 会把 JSON 顶层数组作为单一管道对象返回，先赋值再枚举。
    $parsed = Get-Content -LiteralPath (Join-Path $Root 'Extensions.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    $entries = @($parsed)
    $seen = @{}
    foreach ($entry in $entries) {
        if ($entry.Id -isnot [string] -or $entry.Id -cnotmatch '^[a-z][a-z0-9-]+\z' -or $entry.Name -isnot [string] -or $entry.Name -cnotmatch '^Jobs[A-Za-z0-9]+\z') { throw '组合清单包含不合法的包名或标识。' }
        if ($entry.Folder -isnot [string] -or $entry.Folder -cnotmatch '^【WindowsOS】[\p{L}\p{N} （）／.…+-]+(?<![ .])\z') { throw '源码目录必须是带平台前缀的单个目录名。' }
        if ($seen.ContainsKey($entry.Folder) -or $seen.ContainsKey($entry.Id) -or $seen.ContainsKey($entry.Name)) { throw '组合清单中的源码目录、包名和标识必须唯一。' }
        $seen[$entry.Id] = $true
        $seen[$entry.Name] = $true
        $seen[$entry.Folder] = $true
        # Folder 仅定位检出目录，Name 和 Id 保持安装身份。
        $packagePath = Join-Path $Root $entry.Folder
        # 枚举只读显示元数据；坏包仍可见，只有选中执行时才校验其源码与安装器。
        try {
            $manifest = Get-Content -LiteralPath (Join-Path $packagePath 'Extension.json') -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
            if ($manifest.Id -cne $entry.Id -or $manifest.Name -cne $entry.Name) { throw ('功能清单与包身份不一致：' + $entry.Name) }
            foreach ($field in @('Label', 'Description')) {
                if ($null -eq $manifest.PSObject.Properties[$field] -or $manifest.$field -isnot [string] -or [string]::IsNullOrWhiteSpace($manifest.$field)) { throw ('功能清单文本缺失：' + $field) }
            }
        } catch {
            $manifest = [pscustomobject]@{
                Id = $entry.Id; Name = $entry.Name; Label = $entry.Name
                Description = '本包清单不可用，执行时会报告具体失败：' + $_.Exception.Message
                CatalogError = $_.Exception.Message
            }
        }
        $manifest | Add-Member -NotePropertyName PackagePath -NotePropertyValue $packagePath -PassThru -Force
    }
}

# 面板来源：普通 Id 来自 Extensions.json/包清单；Flutter 叶子来自唯一 FeatureActions，勿在此复制动作表。
function Get-JobsSelectableFeatures {
    param([object[]]$Packages)
    foreach ($package in $Packages) {
        if ($package.Id -cin @('frontend-tools','language-tools')) {
            $prefix = $package.Id.Substring(0, $package.Id.IndexOf('-') + 1)
            try {
                $actions = Import-Module (Join-Path $package.PackagePath 'Scripts/FeatureActions.psm1') -PassThru -DisableNameChecking -ErrorAction Stop
                if ($package.Id -ceq 'language-tools') { $catalog = @(& $actions { Get-JobsLanguageActionCatalog }) }
                else { $catalog = @(& $actions { Get-JobsFrontendActionCatalog }) }
            } catch {
                $package
                continue
            }
            foreach ($entry in $catalog) {
                [pscustomobject]@{
                    Id = $prefix + $entry.Id; Label = $entry.Label; Description = $package.Description
                    PackageId = $package.Id; ActionId = $entry.Id; Group = $entry.Group; PackagePath = $package.PackagePath
                }
            }
            continue
        }
        if ($package.Id -cne 'flutter-tools') { $package; continue }
        try {
            $actionRoot = Join-Path $PSScriptRoot '../../【WindowsOS】Flutter开发相关辅助工具'
            if ($null -ne $package.PSObject.Properties['PackagePath']) { $actionRoot = $package.PackagePath }
            $actions = Import-Module (Join-Path $actionRoot 'Scripts/FeatureActions.psm1') -PassThru -DisableNameChecking -ErrorAction Stop
            $catalog = @(& $actions { Get-JobsFlutterActionCatalog })
        } catch {
            $package.Description += "`r`nFlutter 动作清单不可用，执行时报告失败：" + $_.Exception.Message
            $package
            continue
        }
        foreach ($entry in $catalog) {
            [pscustomobject]@{
                Id = 'flutter-' + $entry.Id; Label = $entry.Label; Description = $package.Description
                PackageId = $package.Id; ActionId = $entry.Id; Group = $entry.Group; PackagePath = $actionRoot
            }
        }
    }
}

# 每次编排只读一次动作表，用实际隶属关系匹配，不凭功能名前缀推断清理目标。
function Get-JobsFeatureIndex {
    param([object[]]$Packages)
    $owners = [hashtable]::new([StringComparer]::Ordinal)
    $members = [hashtable]::new([StringComparer]::Ordinal)
    foreach ($package in $Packages) { $members.Add($package.Id, (New-Object 'Collections.Generic.List[string]')) }
    foreach ($feature in Get-JobsSelectableFeatures -Packages $Packages) {
        $owner = $feature.Id
        if ($feature.PSObject.Properties['PackageId']) { $owner = $feature.PackageId }
        $owners.Add($feature.Id, $owner)
        $members[$owner].Add($feature.Id)
    }
    [pscustomobject]@{ Owners = $owners; Members = $members }
}

function Resolve-JobsFeatureIds {
    param($Index, [string[]]$Selected)
    $seen = [hashtable]::new([StringComparer]::Ordinal)
    foreach ($id in $Selected) {
        if ($Index.Owners.ContainsKey($id)) { $ids = @($id) }
        elseif ($Index.Members.ContainsKey($id)) { $ids = $Index.Members[$id] }
        else { throw ('未知功能标识：' + $id) }
        foreach ($item in $ids) {
            if (-not $seen.ContainsKey($item)) {
                $seen[$item] = $true
                $item
            }
        }
    }
}

function Expand-JobsFeatureSelection {
    param([object[]]$Packages, [string[]]$Selected)
    Resolve-JobsFeatureIds -Index (Get-JobsFeatureIndex -Packages $Packages) -Selected $Selected
}

# 普通选项一包一事务。三类多动作包的勾选项由各自生命周期合并。
function Get-JobsPackageOperationPlan {
    param([object[]]$Packages, [string[]]$Selected, [string[]]$Installed, [ValidateSet('Install', 'Configure', 'Uninstall', 'Cleanup')][string]$Mode)
    $index = Get-JobsFeatureIndex -Packages $Packages
    $selectedFeatures = @(Resolve-JobsFeatureIds -Index $index -Selected $Selected)
    if ($Mode -eq 'Cleanup') {
        foreach ($package in $Packages) {
            $ids = @($selectedFeatures | Where-Object { $index.Owners[$_] -ceq $package.Id })
            if ($ids.Count -gt 0) { [pscustomobject]@{ Id = $package.Id; Name = $package.Name; Label = $package.Label; PackagePath = $package.PackagePath; Mode = 'Cleanup'; DisplayMode = 'Cleanup'; FeatureIds = $ids } }
        }
        return
    }
    $installedFeatures = @(Resolve-JobsFeatureIds -Index $index -Selected $Installed)
    foreach ($package in $Packages) {
        if ($package.Id -cin @('frontend-tools','language-tools')) {
            $prefix = $package.Id.Substring(0, $package.Id.IndexOf('-') + 1)
            $chosen = @($selectedFeatures | Where-Object { $index.Owners[$_] -ceq $package.Id } | ForEach-Object { $_.Substring($prefix.Length) } | Select-Object -Unique)
            $existing = @($installedFeatures | Where-Object { $index.Owners[$_] -ceq $package.Id } | ForEach-Object { $_.Substring($prefix.Length) } | Select-Object -Unique)
            if ($chosen.Count -eq 0 -and ($Mode -ne 'Configure' -or $existing.Count -eq 0)) { continue }
            $actions = Import-Module (Join-Path $package.PackagePath 'Scripts/FeatureActions.psm1') -PassThru -DisableNameChecking
            & $actions {
                param($Package, $Current, $Selected, $Mode)
                if ($Package.Id -ceq 'language-tools') {
                    Get-JobsLanguagePackageOperation -Package $Package -Current $Current -Selected $Selected -Mode $Mode
                } else {
                    Get-JobsFrontendPackageOperation -Package $Package -Current $Current -Selected $Selected -Mode $Mode
                }
            } $package $existing $chosen $Mode
            continue
        }
        if ($package.Id -ceq 'flutter-tools') {
            $prefix = 'flutter-'
            $chosen = @($selectedFeatures | Where-Object { $index.Owners[$_] -ceq $package.Id })
            $existing = @($installedFeatures | Where-Object { $index.Owners[$_] -ceq $package.Id })
            $remaining = $chosen
            if ($Mode -eq 'Uninstall') { $remaining = @($existing | Where-Object { $_ -cnotin $chosen }) }
            elseif ($Mode -eq 'Install') {
                # 管理面板默认空选；安装所选动作时保留本包已启用的兄弟动作。
                $enabled = @($existing) + @($chosen)
                $remaining = @($index.Members[$package.Id] | Where-Object { $_ -cin $enabled })
            }
            $change = ($Mode -eq 'Configure' -and ($chosen.Count -gt 0 -or $existing.Count -gt 0)) -or
                ($Mode -eq 'Install' -and $chosen.Count -gt 0) -or
                ($Mode -eq 'Uninstall' -and @($existing | Where-Object { $_ -cin $chosen }).Count -gt 0)
            if ($change) {
                $operation = 'Install'
                if ($remaining.Count -eq 0) { $operation = 'Uninstall' }
                [pscustomobject]@{ Id = $package.Id; Name = $(if ($null -ne $package.PSObject.Properties['Name']) { $package.Name } else { '' }); Label = $package.Label; PackagePath = $package.PackagePath
                    Mode = $operation; DisplayMode = $Mode; FeatureIds = @($(if ($Mode -eq 'Configure') { @($existing + $chosen | Select-Object -Unique) } else { $chosen })); ActionIds = @($remaining | ForEach-Object { $_.Substring($prefix.Length) }) }
            }
            continue
        }
        $operation = $null
        if ($Mode -eq 'Uninstall') {
            if ($package.Id -in $selectedFeatures -and $package.Id -in $installedFeatures) { $operation = 'Uninstall' }
        } elseif ($package.Id -in $selectedFeatures) { $operation = 'Install' }
        elseif ($Mode -eq 'Configure' -and $package.Id -in $installedFeatures) { $operation = 'Uninstall' }
        if ($operation) {
            [pscustomobject]@{ Id = $package.Id; Name = $(if ($null -ne $package.PSObject.Properties['Name']) { $package.Name } else { '' }); Label = $package.Label; PackagePath = $package.PackagePath; Mode = $operation; DisplayMode = $Mode; FeatureIds = @($package.Id) }
        }
    }
}

function Invoke-JobsPackageOperations {
    param([object[]]$Plan, [scriptblock]$Executor)
    $completed = @()
    $failures = @()
    foreach ($operation in $Plan) {
        try {
            if ($Executor) { & $Executor $operation | Out-Null }
            else {
                # 使用包自己的安装模块；不加载 Action，也不复制未选择功能的运行代码。
                if ($operation.Mode -eq 'Cleanup') {
                    $manifest = Get-Content -LiteralPath (Join-Path $operation.PackagePath 'Extension.json') -Raw -Encoding UTF8 | ConvertFrom-Json
                    if ($manifest.Id -cne $operation.Id -or ($operation.PSObject.Properties['Name'] -and $manifest.Name -cne $operation.Name)) {
                        throw ('功能清单与清理目标不一致：' + $operation.PackagePath)
                    }
                }
                $installer = Import-Module (Join-Path $operation.PackagePath 'Scripts/PackageInstaller.psm1') -PassThru -DisableNameChecking
                if ($operation.Mode -eq 'Cleanup') {
                    & $installer { param($Path) Clear-JobsPackageBuildArtifacts -PackagePath $Path } $operation.PackagePath | Out-Null
                } else {
                    $parameters = @{ PackagePath = $operation.PackagePath; Mode = $operation.Mode }
                    if ($operation.PSObject.Properties['ActionIds']) { $parameters.ActionIds = @($operation.ActionIds) }
                    if ($operation.PSObject.Properties['SelectionMode']) { $parameters.SelectionMode = $operation.SelectionMode }
                    & $installer { param($Arguments) Invoke-JobsPackageChange @Arguments } $parameters | Out-Null
                }
            }
            $completed += ($operation.Mode + ':' + $operation.Id)
        } catch {
            $failures += [pscustomobject]@{ Id = $operation.Id; Message = $_.Exception.Message }
        }
    }
    $firstFailed = $null
    if ($failures.Count -gt 0) { $firstFailed = $failures[0].Id }
    return [pscustomobject]@{ Success = ($failures.Count -eq 0); Completed = $completed; Failed = $firstFailed; Failures = @($failures); Message = (@($failures | ForEach-Object { $_.Message }) -join '; ') }
}

Export-ModuleMember -Function Get-JobsFeaturePackages, Get-JobsSelectableFeatures, Expand-JobsFeatureSelection, Get-JobsPackageOperationPlan, Invoke-JobsPackageOperations
