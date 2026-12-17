# Action.psm1 | JobsMermaidExporter
# Created by Jobs on 2026年12月13日，星期日.
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'Common.psm1') -DisableNameChecking

function Invoke-JobsFeature {
    [CmdletBinding()]
    param([string]$Target)

    # 桌面不传来源。文件菜单只接受仍存在的 Markdown 文档，路径不拼接进命令字符串。
    $sources = @()
    if ($PSBoundParameters.ContainsKey('Target')) {
        $path = Resolve-JobsTarget -Target $Target
        if ([IO.Path]::GetExtension($path) -ine '.md' -or -not [IO.File]::Exists($path)) {
            throw '请选择 .md 文档。要导出整个文件夹，请从桌面空白处启动。'
        }
        $sources += $path
    }

    $entry = Join-Path $PSScriptRoot '【WindowsOS】导出Mermaid图.ps1/【WindowsOS】导出Mermaid图.ps1'
    if (-not [IO.File]::Exists($entry)) { throw '缺少 Mermaid 导出器，请重新安装此功能。' }
    & $entry @sources
    if (-not $?) {
        if ($LASTEXITCODE -eq 130) { return }
        throw ('Mermaid 导出未完成，退出码 ' + $LASTEXITCODE)
    }
}

Export-ModuleMember -Function Invoke-JobsFeature
