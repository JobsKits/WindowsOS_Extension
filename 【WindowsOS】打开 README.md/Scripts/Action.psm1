# Action.psm1 | JobsReadmeOpener
# Created by Jobs on 2026年12月15日，星期二.
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'Common.psm1') -DisableNameChecking

# Direct invocation through this package's Invoke.ps1 uses the same scope as the native menu.
function Invoke-JobsFeature {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Target)

    $folder = Get-Item -LiteralPath (Resolve-JobsTarget -Target $Target) -Force
    if (-not $folder.PSIsContainer -or ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw '请选择一个普通文件夹。'
    }
    $path = [IO.Path]::Combine($folder.FullName, 'README.md')
    $file = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
    if ($null -eq $file -or $file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw '当前文件夹没有可打开的 README.md 普通文件。'
    }
    Start-Process -FilePath $file.FullName -Verb Open -ErrorAction Stop
}

Export-ModuleMember -Function Invoke-JobsFeature
