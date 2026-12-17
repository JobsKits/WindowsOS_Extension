# Invoke.ps1 | JobsEnvironmentUpdater
# Created by Jobs on 2026年12月14日，星期一.
[CmdletBinding()]
param()
# JOBS_SOURCE_LAYOUT_ROOT_V1：只转交当前已启用的运行副本。
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
try {
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { throw '此菜单只支持 Windows。' }
    $scripts = if ((Split-Path -Leaf $PSScriptRoot) -ceq 'Invoke.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot }
    $release = Split-Path -Parent $scripts
    Import-Module (Join-Path $scripts 'PackageInstaller.psm1') -DisableNameChecking
    $state = Get-JobsPackageState -PackagePath $release
    if ($state.Id -cne 'environment-update' -or -not $state.Enabled -or $state.ReleasePath -ine $release) {
        throw '此更新菜单已卸载或已被新版本替换，请重新打开菜单。'
    }
    Import-Module (Join-Path $scripts 'Action.psm1') -DisableNameChecking
    Invoke-JobsFeature -Target ([Environment]::GetFolderPath('DesktopDirectory'))
    $result = $LASTEXITCODE
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    $result = 1
}
# 右键创建的窗口会随进程退出，给用户留出查看结果和复制日志路径的时间。
if ($result -ne 130 -and $Host.Name -eq 'ConsoleHost' -and -not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected) {
    $prompt = '按回车关闭此窗口。'
    if ($Host.UI.PSObject.Properties['SupportsVirtualTerminal'] -and $Host.UI.SupportsVirtualTerminal -and
        -not (Test-Path Env:NO_COLOR) -and $env:TERM -ne 'dumb' -and $env:PLAIN_OUTPUT -ne '1') {
        $prompt = ([string][char]27) + '[1;31m' + $prompt + [char]27 + '[0m'
    }
    [Console]::Write($prompt)
    [void][Console]::ReadLine()
}
exit $result
