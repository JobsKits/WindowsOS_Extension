# Manage.ps1 | Jobs 旧入口兼容，面板与后台只维护一份。
# Created by Jobs on 2026年12月21日，星期一.
[CmdletBinding()]
param(
    [ValidateSet('Manage', 'Install', 'Configure', 'Uninstall')][string]$Mode = 'Manage',
    [switch]$Preview
)
$ErrorActionPreference = 'Stop'
# JOBS_SOURCE_LAYOUT_ROOT_V1：同时支持源码包装目录和旧版平铺入口。
$scripts = if ((Split-Path -Leaf $PSScriptRoot) -eq 'Manage.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot }
$entry = Join-Path (Split-Path -Parent $scripts) '管理面板/Scripts/Manage.ps1/Manage.ps1'
& $entry -Mode $Mode -Preview:$Preview
