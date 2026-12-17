# Action.psm1 | JobsEnvironmentUpdater
# Created by Jobs on 2026年12月14日，星期一.
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'Common.psm1') -DisableNameChecking

function Invoke-JobsFeature {
    [CmdletBinding()]
    param([Parameter(Mandatory=$true)][string]$Target)

    $desktop = [Environment]::GetFolderPath('DesktopDirectory')
    if (-not $desktop -or $Target -ine $desktop -or -not (Test-Path -LiteralPath $desktop -PathType Container)) {
        throw '仅允许从当前用户桌面背景更新开发环境。'
    }
    $entry = Join-Path $PSScriptRoot 'Update.ps1'
    if (Test-Path -LiteralPath $entry -PathType Container) { $entry = Join-Path $entry 'Update.ps1' }
    if (-not (Test-Path -LiteralPath $entry -PathType Leaf)) { throw '更新脚本缺失，请重新安装此菜单。' }
    # 共用右键启动的可见终端，保留脚本退出状态。
    & $entry
}
Export-ModuleMember -Function Invoke-JobsFeature
