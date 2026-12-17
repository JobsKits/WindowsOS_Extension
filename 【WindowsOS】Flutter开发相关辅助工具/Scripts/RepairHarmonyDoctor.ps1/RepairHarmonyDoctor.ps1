# RepairHarmonyDoctor.ps1 | JobsFlutterTools
# Created by Jobs on 2026年12月12日，星期六.
# 汇总页确认后按类别修复，子进程结束后由调用方读取回执并独立复检。
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$Project,
    [Parameter(Mandatory=$true)][ValidatePattern('^(tools|sdk|platform)(,(tools|sdk|platform))*$')][string]$Categories,
    [Parameter(Mandatory=$true)][string]$Receipt,
    [string]$ToolchainRecord
)
# JOBS_SOURCE_LAYOUT_ROOT_V1
$directory = $PSScriptRoot
if ([IO.Path]::GetFileName($directory) -ceq 'RepairHarmonyDoctor.ps1') { $directory = Split-Path -Parent $directory }
$ErrorActionPreference = 'Stop'
try {
    if (-not [IO.Path]::IsPathRooted($Receipt) -or (Test-Path -LiteralPath $Receipt) -or
        -not [IO.Directory]::Exists([IO.Path]::GetDirectoryName($Receipt))) {
        throw '回执须位于已存在的临时目录，并使用新的文件名。'
    }
    if ($ToolchainRecord) {
        $setup = Import-Module (Join-Path $directory 'ProjectSetup.psm1') -PassThru -DisableNameChecking
        & $setup {
            param($Project, $RecordPath, $Receipt)
            $projectPath = (Get-Item -LiteralPath $Project -ErrorAction Stop).FullName
            $expected = Get-JobsSetupHarmonyRecordPath $projectPath
            if ($expected -ne [IO.Path]::GetFullPath($RecordPath) -or -not [IO.File]::Exists($expected)) {
                throw '请使用本工程已有的独立鸿蒙记录。'
            }
            foreach ($path in @($expected, [IO.Path]::GetDirectoryName($expected))) {
                if ((Get-Item -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint) {
                    throw '独立鸿蒙记录或所在目录是链接，已停止。'
                }
            }
            $signature = (Get-FileHash -LiteralPath $expected -Algorithm SHA256).Hash
            $record = Get-Content -LiteralPath $expected -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($record.Project -ne $projectPath) { throw '独立鸿蒙记录不属于本工程。' }
            foreach ($entry in @(
                @('TOOL_HOME', $record.ToolHome), @('DEVECO_STUDIO_HOME', $record.ToolHome),
                @('DEVECO_SDK_HOME', $record.DevEcoSdkHome), @('OHOS_SDK_HOME', $record.OhosSdkHome),
                @('JAVA_HOME', $record.JavaHome)
            )) {
                if (-not [IO.Path]::IsPathRooted($entry[1])) { throw ('记录中的路径无效：' + $entry[0]) }
                $value = if ([IO.Directory]::Exists($entry[1])) { $entry[1] } else { $null }
                [Environment]::SetEnvironmentVariable($entry[0], $value, 'Process')
            }
            if (-not [IO.Path]::IsPathRooted($record.FlutterSdk)) { throw '记录中的 FlutterSdk 路径无效。' }
            $adapted = Initialize-JobsSetupHarmonyEnvironment $projectPath $null '' -ExpectedRecordHash $signature
            if (-not $adapted) { throw '未取得已准备的独立鸿蒙 SDK。' }
            $environment = @{}
            foreach ($key in @('DEVECO_STUDIO_HOME','TOOL_HOME','DEVECO_SDK_HOME','OHOS_SDK_HOME','JAVA_HOME','PATH')) {
                $value = [Environment]::GetEnvironmentVariable($key, 'Process')
                if ($value) { $environment[$key] = $value }
            }
            $bytes = [Text.Encoding]::UTF8.GetBytes(($environment | ConvertTo-Json -Compress))
            $stream = [IO.File]::Open($Receipt, 'CreateNew', 'Write', 'None')
            try { $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }
        } $Project $ToolchainRecord $Receipt
        return
    }
    $runner = Import-Module (Join-Path $directory 'Actions/run/Scripts/Action.psm1') -PassThru -DisableNameChecking
    & $runner {
        param($Project, $Groups, $Receipt)
        Assert-JobsFlutterProject $Project
        $script:JobsPrepareCore = Import-JobsPrepareCore
        $environment = @{}
        $failed = $false
        if ('tools' -in $Groups) {
            try {
                $roots = @(Get-JobsRunnerHarmonyRoot -ListCandidates)
                if ($roots.Count -gt 1) {
                    $selection = Select-JobsFzfItems '本次体检使用哪一套 DevEco / CLT' $roots
                    if ($selection.Action -cne 'selected') { throw [OperationCanceledException]::new('已取消选择鸿蒙工具链。') }
                    $env:DEVECO_STUDIO_HOME = [string]$selection.Items[0]
                    $env:TOOL_HOME = $env:DEVECO_STUDIO_HOME
                }
                [void](Initialize-JobsPrepareTools $Project)
            } catch [Management.Automation.PipelineStoppedException] { throw }
            catch [OperationCanceledException] { throw }
            catch {
                Write-JobsPrepareDisplay ('✖ 鸿蒙工具修复失败：' + $_.Exception.Message)
                $failed = $true
            }
            foreach ($key in @('DEVECO_STUDIO_HOME','TOOL_HOME','DEVECO_SDK_HOME','OHOS_SDK_HOME','JAVA_HOME','PATH')) {
                $value = [Environment]::GetEnvironmentVariable($key, 'Process')
                if ($value) { $environment[$key] = $value }
            }
        }
        $stream = [IO.File]::Open($Receipt, 'CreateNew', 'Write', 'None')
        try {
            $bytes = [Text.Encoding]::UTF8.GetBytes(($environment | ConvertTo-Json -Compress))
            $stream.Write($bytes, 0, $bytes.Length)
        } finally { $stream.Dispose() }
        if ('sdk' -in $Groups -or 'platform' -in $Groups) {
            $flutter = Get-JobsRunnerFlutter $Project
            if ('sdk' -in $Groups) {
                $prepared = Initialize-JobsPrepareSdk $flutter $Project -RepairBinding
                $flutter = $prepared.Flutter
            }
            if ('platform' -in $Groups) {
                $version = ConvertFrom-JobsSdkMachineOutput (Invoke-JobsRunnerTool $flutter @('--version','--machine') $Project)
                $projectInfo = Test-JobsPrepareCompatibility $flutter $Project $version.frameworkVersion $version.dartSdkVersion
                if (-not $projectInfo.compatible) { throw $projectInfo.reason }
                New-JobsPrepareOhosPlatform $flutter $Project $projectInfo.projectName
                $ohos = Join-Path $Project 'ohos'
                foreach ($name in @('build-profile.json5','oh-package.json5','AppScope/app.json5')) {
                    if (-not [IO.File]::Exists((Join-Path $ohos $name))) { throw ('已有 ohos/ 缺少 '+$name+'，保留已有工程内容。') }
                }
                if (-not [IO.File]::Exists((Join-Path $ohos 'hvigorfile.ts')) -and
                    -not [IO.File]::Exists((Join-Path $ohos 'hvigorfile.js'))) {
                    throw '已有 ohos/ 缺少 Hvigor 工程文件，已保留现有目录。'
                }
            }
        }
        if ($failed) { throw '部分鸿蒙工具仍需处理，请查看复检结果。' }
    } $Project ($Categories -split ',') $Receipt
} catch [Management.Automation.PipelineStoppedException] { exit 130 }
catch [OperationCanceledException] { exit 130 }
catch {
    [Console]::Error.WriteLine('✖ ' + $_.Exception.Message)
    exit 1
}
