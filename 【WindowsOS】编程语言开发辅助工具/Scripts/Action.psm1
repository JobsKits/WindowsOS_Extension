# Action.psm1 | JobsLanguageTools
# Created by Jobs on 2026年12月21日，星期一.

function Invoke-JobsFeature {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Target,
        [Parameter(Mandatory = $true)][ValidatePattern('^[a-z]+-[a-z]+$')][string]$Action,
        [string]$ContextMenuTitle
    )
    $script = Join-Path (Split-Path -Parent $PSScriptRoot) 'Support/JobsLanguageTools.ps1/JobsLanguageTools.ps1'
    if (-not [IO.File]::Exists($script)) { throw '缺少本包的编程语言工具脚本。' }
    & $script -ProjectPath $Target -Action $Action -ContextMenuTitle $ContextMenuTitle
    $code = $global:LASTEXITCODE
    if ($code -ne 0) {
        $failure = [InvalidOperationException]::new('编程语言工具退出码：' + $code)
        $failure.Data['JobsLanguageExitCode'] = $code
        throw $failure
    }
}
Export-ModuleMember -Function Invoke-JobsFeature
