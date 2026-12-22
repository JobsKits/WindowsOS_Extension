# Action.psm1 | JobsFileHasher
# Created by Jobs on 2026年10月27日，星期二.


# 源包装与已发布 flat 布局共用路径，兼容旧收据且不跟随包装目录链接。
function Resolve-JobsScriptLayoutPath {
    param([Parameter(Mandatory=$true)][string]$Path)
    if ([IO.Path]::GetExtension($Path) -notin @('.ps1','.cmd','.vbs')) { return $Path }
    if (Test-Path -LiteralPath $Path -PathType Container) {
        $directory = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
        if (($directory.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw ('脚本包装不能是链接：' + $Path) }
        return Join-Path $Path $directory.Name
    }
    return $Path
}
# 仅新源码包装压平到原发布名称；原有 SDK 资源包与 README 布局保持原意。
function Convert-JobsReleaseLayoutRelativePath {
    param([string]$Package, [string]$Relative)
    $parts = @($Relative -split '[\\/]')
    if ($parts.Count -lt 2) { return $Relative }
    $last = $parts[$parts.Count - 1]
    $parent = $parts[$parts.Count - 2]
    if ($last -ceq 'README.md' -and [IO.Path]::GetExtension($parent) -in @('.ps1','.cmd','.vbs')) {
        $sibling = Join-Path (Join-Path $Package (($parts[0..($parts.Count-2)]) -join '/')) $parent
        if ((Test-Path -LiteralPath $sibling -PathType Leaf) -and ([IO.File]::ReadAllText($sibling) -match '(?m)^(?:#|rem|\x27) JOBS_SOURCE_LAYOUT_ROOT_V1')) { return $null }
    }
    if ($last -ceq $parent -and [IO.Path]::GetExtension($last) -in @('.ps1','.cmd','.vbs')) {
        $source = Join-Path $Package $Relative
        if ((Test-Path -LiteralPath $source -PathType Leaf) -and ([IO.File]::ReadAllText($source) -match '(?m)^(?:#|rem|\x27) JOBS_SOURCE_LAYOUT_ROOT_V1')) {
            return (($parts[0..($parts.Count-2)]) -join '/')
        }
    }
    return $Relative
}
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'Common.psm1') -DisableNameChecking
. (Resolve-JobsScriptLayoutPath (Join-Path $PSScriptRoot 'FileHash.ps1'))

# 仅交互入口确认一次，后台任务和业务选择不重复等待。
function Confirm-JobsScriptStart {
    param([string[]]$Lines)
    $style = @{}
    $environment = [Environment]::GetEnvironmentVariables('Process')
    $sourceTree = $env:IS_SOURCETREE_RUNTIME -eq '1' -or @($environment.Keys -match '^(?i:SOURCE_?TREE)').Count -gt 0
    if ($Host.Name -eq 'ConsoleHost' -and -not [Console]::IsInputRedirected -and
        -not [Console]::IsOutputRedirected -and -not [Console]::IsErrorRedirected -and
        -not $environment.Contains('NO_COLOR') -and $env:TERM -ine 'dumb' -and
        $env:PLAIN_OUTPUT -ne '1' -and -not $sourceTree) { $style.ForegroundColor = 'Green' }
    foreach ($line in $Lines) { Write-Host @style $line }
    if ($style.Count) { $style.ForegroundColor = 'Red' }
    $virtualTerminal = $Host.UI.PSObject.Properties['SupportsVirtualTerminal']
    $prompt = '按回车继续，Ctrl+C 取消。'
    do {
        if ($style.Count -and $null -ne $virtualTerminal -and $virtualTerminal.Value) {
            [Console]::Write([string][char]27 + '[1;31m' + $prompt + [char]27 + '[0m')
        } else { Write-Host @style $prompt -NoNewline }
        $answer = [Console]::ReadLine()
        if ($null -eq $answer) { return $false }
    } until ($answer.Length -eq 0)
    return $true
}

function Invoke-JobsFeature {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Target)

    $previousEncoding = [Console]::OutputEncoding
    try {
        # Windows PowerShell 5.1 的默认控制台代码页可能无法表示中文。
        [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
        $title = $env:JOBS_CONTEXT_MENU_TITLE
        if ([string]::IsNullOrWhiteSpace($title) -or $title -match '[\p{Cc}\p{Zl}\p{Zp}]') { $title = '查看文件指纹 Hash（SHA-256）' }
        if (-not (Confirm-JobsScriptStart @($title, '读取所选文件并将 SHA-256 复制到剪贴板，不修改文件。'))) { return }
        Invoke-JobsFileHash -Target (Resolve-JobsTarget -Target $Target)
    } finally {
        [Console]::OutputEncoding = $previousEncoding
    }
}

Export-ModuleMember -Function Invoke-JobsFeature
