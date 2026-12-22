# Action.psm1 | JobsFrontendTools
# Created by Jobs on 2026年11月28日，星期六.

function Invoke-JobsFeature {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Target,
        [Parameter(Mandatory = $true)][ValidateSet('rn', 'android', 'harmony', 'web', 'uniapp')][string]$Kind,
        [Parameter(Mandatory = $true)][ValidateSet('run', 'configure', 'build', 'pull', 'export', 'import', 'upgrade', 'automation', 'doctor', 'clean', 'open-deveco')][string]$Action,
        [string]$ContextMenuTitle
    )
    $script = Join-Path (Split-Path -Parent $PSScriptRoot) 'Support/JobsFrontendTools.ps1'
    if ([IO.Directory]::Exists($script)) {
        if ([IO.File]::GetAttributes($script) -band [IO.FileAttributes]::ReparsePoint) { throw '前端工具脚本目录不能是链接。' }
        $script = Join-Path $script 'JobsFrontendTools.ps1'
    }
    if (-not [IO.File]::Exists($script)) { throw '缺少本包的前端工具脚本。' }
    & $script -Project $Target -Kind $Kind -Action $Action -ContextMenuTitle $ContextMenuTitle
    $code = $global:LASTEXITCODE
    if ($code -ne 0) {
        $failure = [InvalidOperationException]::new('前端工具退出码：' + $code)
        $failure.Data['JobsFrontendExitCode'] = $code
        throw $failure
    }
}
Export-ModuleMember -Function Invoke-JobsFeature
