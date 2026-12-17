# SetupConnector.psm1 | Jobs Flutter / RN 配置进度连线
# Created by Jobs on 2026年12月17日，星期四.
# 两端分别随独立包发货，左右两个半段都读取右端节点。偏移延续前一列的虚线相位。
function Get-JobsSetupConnectorParts {
    param([int[]]$Widths, [int]$Index, [Collections.IDictionary]$States)
    $center = $Widths[$Index] / 2.0
    if ($Index -gt 0) {
        [pscustomobject]@{
            Left = 0; Right = $center; Target = $Index
            Dashed = $States[$Index] -eq 'pending'; Offset = $Widths[$Index-1] / 2.0
        }
    }
    if ($Index + 1 -lt $Widths.Count) {
        [pscustomobject]@{
            Left = $center; Right = $Widths[$Index]; Target = $Index+1
            Dashed = $States[$Index+1] -eq 'pending'; Offset = 0
        }
    }
}

function Write-JobsSetupConnector {
    param($Graphics, $Part, [single]$Y, [single]$Width, $Color, $Pending)
    $ink = if ($Part.Dashed) { $Pending } else { $Color }
    $pen = [Drawing.Pen]::new($ink, $Width)
    try {
        if ($Part.Dashed) {
            # GDI+ 的 DashPattern 和 DashOffset 均以笔宽为单位。
            $unit = $Graphics.DpiX / 96.0 / $Width
            $pen.DashPattern = [single[]]@((6*$unit), (4*$unit))
            $pen.DashOffset = $Part.Offset / $Width
        }
        $Graphics.DrawLine($pen, [single]$Part.Left, $Y, [single]$Part.Right, $Y)
    } finally { $pen.Dispose() }
}

Export-ModuleMember -Function Get-JobsSetupConnectorParts, Write-JobsSetupConnector
