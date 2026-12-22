#requires -Version 5.1
# LanguageManagement.Tests.ps1 | JobsLanguageTools
# Created by Jobs on 2026年12月21日，星期一.
# 在临时目录验证清单、动作状态、发布和传参。禁用实际安装与系统注册。
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$catalog = Import-Module (Join-Path $root '管理面板/Scripts/Catalog.psm1') -PassThru -DisableNameChecking
$packages = @(& $catalog { param($Root) Get-JobsFeaturePackages -Root $Root } $root)
$package = @($packages | Where-Object Id -ceq 'language-tools')[0]
$panel = Import-Module (Join-Path $root '管理面板/Scripts/Installer.psm1') -PassThru -DisableNameChecking
$installer = Import-Module (Join-Path $package.PackagePath 'Scripts/PackageInstaller.psm1') -PassThru -DisableNameChecking
$actions = Import-Module (Join-Path $package.PackagePath 'Scripts/FeatureActions.psm1') -PassThru -DisableNameChecking
$script:count = 0

function Assert-Language {
    param([bool]$Value, [string]$Title)
    if (-not $Value) { throw "FAIL: $Title" }
    $script:count++
}

$features = @(& $catalog { param($P) Get-JobsSelectableFeatures @($P) } $package)
$expected = @{rust=11; java=6; go=8; cpp=7; c=7; ruby=6; python=7}
Assert-Language (@($features | Group-Object Group).Count -eq 7) '七个独立分组'
Assert-Language (@($features.Id | Select-Object -Unique).Count -eq 52) '动作 ID 唯一'
foreach ($key in $expected.Keys) {
    Assert-Language (@($features | Where-Object Id -clike "language-$key-*").Count -eq $expected[$key]) "按语言拆分 $key"
    Assert-Language ("language-$key-doctor" -cin $features.Id) "体检 $key"
}
foreach ($locale in @('bo','ja','fr','es','de','ru','ko','en','zh-Hant')) {
    foreach ($text in @($features.Label + $features.Group + $package.Description + $package.Label | Select-Object -Unique)) {
        $value = & $panel { param($T,$L) Get-JobsPanelText $T $L } $text $locale
        Assert-Language (![string]::IsNullOrWhiteSpace($value) -and ($locale -eq 'zh-Hant' -or $value -cne $text)) "$locale $text"
    }
}

$old = $env:LOCALAPPDATA
$temp = Join-Path ([IO.Path]::GetTempPath()) ('Jobs [语言] 100%! & ' + [guid]::NewGuid().ToString('N'))
try {
    $env:LOCALAPPDATA = $temp
    $orderPath = Join-Path $temp 'language-rust-order.txt'
    $order = & $panel {
        param($Path)
        $checks = @('language-rust-doctor','language-rust-run','language-rust-clean','language-rust-check' | ForEach-Object {
            [pscustomobject]@{ Tag=$_; Checked=($_ -ceq 'language-rust-clean'); Top=0; Height=34; Bottom=34 }
        })
        $g = [pscustomobject]@{ Checks=@($checks); Editing=$false }
        Move-JobsLanguageRow $g 'language-rust-run' 0
        $idle = $g.Checks[0].Tag
        $g.Editing = $true
        Move-JobsLanguageRow $g 'language-rust-run' 0
        Move-JobsLanguageRow $g 'language-rust-run' -1
        Move-JobsLanguageRow $g 'language-go-test' 0
        $step = @($g.Checks.Tag) -join ','
        for ($i = 0; $i -lt $g.Checks.Count; $i++) {
            $g.Checks[$i].Top = $i*34
            $g.Checks[$i].Bottom = ($i+1)*34
        }
        $drop = Get-JobsLanguageInsertion $g 'language-rust-check' 45
        Move-JobsLanguageRow $g 'language-rust-check' $drop.Index
        Save-JobsLanguageOrder $Path $g.Checks
        Save-JobsLanguageOrder $Path $g.Checks
        $saved = [IO.File]::ReadAllText($Path)
        $read = @(Read-JobsLanguageOrder $Path $checks)
        [IO.File]::WriteAllText($Path, "JobsLanguageOrder-v1`nrust-check`nrust-check")
        $fallback = @(Read-JobsLanguageOrder $Path $checks)
        [pscustomobject]@{
            Idle=$idle; Step=$step; Ordered=($read.Tag -join ','); Saved=$saved
            Checked=@($read | Where-Object Checked | ForEach-Object Tag)
            Default=($fallback.Tag -join ',')
        }
    } $orderPath
    Assert-Language ($order.Idle -ceq 'language-rust-doctor') '非编辑状态不移动'
    Assert-Language ($order.Step -ceq 'language-rust-run,language-rust-doctor,language-rust-clean,language-rust-check') '箭头移动一格，边界及跨组无效'
    Assert-Language ($order.Ordered -ceq 'language-rust-run,language-rust-check,language-rust-doctor,language-rust-clean') '拖至目标行上半区插入并恢复顺序'
    Assert-Language ($order.Saved -ceq "JobsLanguageOrder-v1`nrust-run`nrust-check`nrust-doctor`nrust-clean") '原生菜单顺序文件协议'
    Assert-Language ($order.Checked.Count -eq 1 -and $order.Checked[0] -ceq 'language-rust-clean') '排序保留勾选状态'
    Assert-Language ($order.Default -ceq 'language-rust-doctor,language-rust-run,language-rust-clean,language-rust-check') '损坏的偏好回退默认顺序'
    if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
        $ui = & $panel {
            param($Items,$Path)
            New-JobsFeatureSelectionForm -Packages $Items -Selected @('language-rust-run') -Installed @() -Mode Manage -PreferencesPath $Path
        } $features (Join-Path $temp 'panel-preferences.json')
        try {
            $ui.Form.Show()
            [Windows.Forms.Application]::DoEvents()
            foreach ($group in $ui.Groups) {
                Assert-Language ($group.Edit.Text.StartsWith('✍️ ')) '编辑前景图'
                $width = $group.Edit.Width
                $group.Edit.PerformClick()
                Assert-Language ($group.Edit.Text.StartsWith('✅ ') -and $group.Edit.Width -eq $width) '完成前景图与等宽切换'
                for ($i = 0; $i -lt $group.Checks.Count; $i++) {
                    $current = $ui.FeatureRows[$group.Checks[$i].Tag]
                    Assert-Language ($current.Up.Enabled -eq ($i -gt 0)) '仅组内首行不能上移'
                    Assert-Language ($current.Down.Enabled -eq ($i -lt $group.Checks.Count - 1)) '仅组内末行不能下移'
                    if (-not [Windows.Forms.SystemInformation]::HighContrast) {
                        Assert-Language ($current.Up.BackColor -eq [Drawing.Color]::FromArgb(213,246,220)) '上移浅绿色'
                        Assert-Language ($current.Down.BackColor -eq [Drawing.Color]::FromArgb(255,244,185)) '下移浅黄色'
                    }
                }
                $group.Edit.PerformClick()
            }
            $rust = @($ui.Groups | Where-Object { $_.Checks[0].Tag -clike 'language-rust-*' })[0]
            $row = $ui.FeatureRows['language-rust-run']
            $index = [array]::IndexOf(@($rust.Checks.Tag),'language-rust-run')
            Assert-Language ($ui.LogToolbar.Controls[1] -eq $ui.FollowLog) '自动滚动在日志标题后'
            $rust.Edit.PerformClick()
            Assert-Language ($rust.Editing -and $row.Up.Visible -and !$row.Check.Visible -and !$ui.FeatureLabels['language-rust-run'].Visible) '进入排序'
            $row.Up.PerformClick()
            $rust.Edit.PerformClick()
            Assert-Language (!$rust.Editing -and !$row.Up.Visible -and $row.Check.Checked -and $row.Check.Visible) '完成后恢复原控件及选择'
            Assert-Language ($rust.Checks[$index-1].Tag -ceq 'language-rust-run') '原生控件移动一格'
        } finally { $ui.Form.Dispose() }
    }
    $dir = Join-Path $temp 'Jobs/WindowsExtension/extensions/language-tools'
    [void][IO.Directory]::CreateDirectory($dir)
    $settings = Join-Path $dir 'settings.json'
    $release = Join-Path $temp '独立 release'
    $config = [ordered]@{ Version=2; Id=$package.Id; Enabled=$true; ReleasePath=$release; ActionIds=@('go-vet','rust-run') }
    [IO.File]::WriteAllText($settings,(ConvertTo-Json $config))
    $state = & $installer { param($Path) Get-JobsPackageState -PackagePath $Path } $package.PackagePath
    Assert-Language (($state.FeatureIds -join ',') -ceq 'language-rust-run,language-go-vet') '独立包仅勾选已安装的两项'
    $installed = @(& $panel { param($Items) Get-JobsManagementRouteInstalled -Packages $Items } $features)
    Assert-Language (($installed -join ',') -ceq ($state.FeatureIds -join ',')) '总面板与独立包一致'
    $plan = @(& $catalog {
        param($Packages,$Installed)
        Get-JobsPackageOperationPlan -Packages $Packages -Selected language-rust-check,language-python-venv,frontend-web-run -Installed $Installed -Mode Install
    } $packages $installed)
    Assert-Language ($plan.Count -eq 2 -and 'frontend-tools' -cin $plan.Id) '跨功能包独立事务'
    $language = @($plan | Where-Object Id -ceq 'language-tools')[0]
    Assert-Language ($language.SelectionMode -ceq 'Install' -and ($language.ActionIds -join ',') -ceq 'rust-check,python-venv') '跨语言合并事务'
    $merged = @(& $actions {param($Current,$Chosen) Get-JobsLanguageNextActionIds $Current $Chosen Install} $state.ActionIds $language.ActionIds)
    Assert-Language (($merged -join ',') -ceq 'rust-check,rust-run,go-vet,python-venv') '保留现有兄弟动作'
    $remaining = @(& $actions {param($Current) Get-JobsLanguageNextActionIds $Current @('rust-run','python-venv') Uninstall} $merged)
    Assert-Language (($remaining -join ',') -ceq 'rust-check,go-vet') '只移除选中动作'
    $none = @(& $actions {param($Current) Get-JobsLanguageNextActionIds $Current $Current Uninstall} $remaining)
    Assert-Language ($none.Count -eq 0) '卸载最后一项'
    foreach ($invalid in @(@('go-vet','go-vet'),@('rust-tidy'),@('RUST-RUN'))) {
        $rejected = $false
        try { & $actions {param($Ids) Resolve-JobsLanguageActionIds $Ids} $invalid | Out-Null } catch { $rejected = $true }
        Assert-Language $rejected '拒绝重复或未知动作'
    }
    & $installer {param($Path,$Destination) New-JobsPackageRelease -PackagePath $Path -Destination $Destination} $package.PackagePath $release | Out-Null
    $body = 'Support/JobsLanguageTools.ps1/JobsLanguageTools.ps1'
    foreach ($file in @('LanguageMenu.h','LanguageLabels.h','LanguageProject.h','LanguageActionCatalog.h','FeatureActions.psm1','ManagementWorker.ps1','Build.ps1','Invoke.ps1')) {
        Assert-Language ([IO.File]::Exists((Join-Path $release "Scripts/$file"))) "独立发布 $file"
    }
    $target = Join-Path $release $body
    Assert-Language ((Get-FileHash -LiteralPath $target).Hash -eq (Get-FileHash -LiteralPath (Join-Path $package.PackagePath $body)).Hash) '随包业务源码校验'
    $stub = @'
param($Action,$ProjectPath,$ContextMenuTitle)
if ($Action -ceq 'rust-run' -and $ProjectPath -ceq $env:LOCALAPPDATA -and $ContextMenuTitle -ceq '▶️ 运行项目') { exit 47 }
exit 51
'@
    [IO.File]::WriteAllText($target,$stub,[Text.UTF8Encoding]::new($true))
    $module = Import-Module (Join-Path $release 'Scripts/Action.psm1') -PassThru -DisableNameChecking
    $status = 0
    try { & $module { Invoke-JobsFeature -Target $env:LOCALAPPDATA -Action rust-run -ContextMenuTitle '▶️ 运行项目' } }
    catch { $status = $_.Exception.Data['JobsLanguageExitCode'] }
    Assert-Language ($status -eq 47) '带空格、中文和符号的真实路径、动作、标题和退出码原样交付'
} finally {
    $env:LOCALAPPDATA = $old
    if ([IO.Directory]::Exists($temp)) { [IO.Directory]::Delete($temp,$true) }
}
Write-Host "PASS: LanguageManagement ($script:count assertions)"
