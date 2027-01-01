# GitFilter.Tests.ps1
# WindowsOS@Extension
# Created by Jobs on 2026年12月21日，星期一.
# 只在临时目录运行发布副本，不安装菜单，不访问网络。

[CmdletBinding()]
param([string]$LegacyTool)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
# JOBS_SOURCE_LAYOUT_ROOT_V1：支持同名源码包及平铺的测试目录。
$tests = if ((Split-Path -Leaf $PSScriptRoot) -eq 'GitFilter.Tests.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot }
$package = Join-Path (Split-Path -Parent $tests) '【WindowsOS】配置 Git 过滤器'
$root = Join-Path ([IO.Path]::GetTempPath()) ('JobsGitFilter ' + [guid]::NewGuid().ToString('N'))
$checks = 0

function Assert-Filter {
    param([bool]$Ok, [string]$Reason)
    if (-not $Ok) { throw ('FAIL ' + $Reason) }
    $script:checks++
}

function Invoke-FixtureGit {
    param([string]$Path, [string[]]$Arguments)
    $result = & git -C $Path @Arguments
    if ($LASTEXITCODE -ne 0) { throw ('Fixture Git failed ' + $Arguments[0]) }
    return $result
}

function Invoke-Configure {
    param([string]$Directory, [string]$InputLine = "`n", [string]$Failure)
    $original = [Console]::In
    $reader = New-Object IO.StringReader($InputLine)
    $reason = ''
    try {
        [Console]::SetIn($reader)
        & $module { param($Path) Invoke-JobsFeature -Target ($Path + '|JobsPathEnd') } $Directory
    } catch {
        $reason = $_.Exception.Message
    } finally {
        [Console]::SetIn($original)
        $reader.Dispose()
    }
    if ($Failure) { Assert-Filter ($reason -match $Failure) "期望 $Failure，实际 $reason" }
    elseif ($reason) { throw $reason }
}

[void][IO.Directory]::CreateDirectory($root)
$environment = @{}
$module = $null
$installer = $null
try {
    $keys = @(Get-ChildItem Env: | Where-Object { $_.Name -like 'GIT_*' } | ForEach-Object { $_.Name })
    foreach ($name in $keys + @('LOCALAPPDATA','GIT_CONFIG_NOSYSTEM','GIT_CONFIG_GLOBAL','GIT_ALLOW_PROTOCOL','GIT_INDEX_FILE')) {
        if ($environment.ContainsKey($name)) { continue }
        $environment[$name] = [Environment]::GetEnvironmentVariable($name)
        Remove-Item -LiteralPath ('Env:' + $name) -ErrorAction SilentlyContinue
    }
    $env:LOCALAPPDATA = $root
    $env:GIT_CONFIG_NOSYSTEM = '1'
    $env:GIT_CONFIG_GLOBAL = Join-Path $root 'fixture.config'
    $env:GIT_ALLOW_PROTOCOL = 'file'
    $installer = Import-Module (Join-Path $package 'Scripts/PackageInstaller.psm1') -PassThru -Force -DisableNameChecking
    $release = Join-Path $root '发布 [过滤器]'
    New-JobsPackageRelease -PackagePath $package -Destination $release | Out-Null
    $module = Import-Module (Join-Path $release 'Scripts/Action.psm1') -PassThru -Force -DisableNameChecking
    & $module { function script:Invoke-JobsWindowsGitHealth { } }
    & $module { function script:Read-Host { [Console]::ReadLine() } }
    Invoke-FixtureGit $root @('init','-q')
    $parentConfig = (Get-FileHash -LiteralPath (Join-Path $root '.git/config')).Hash
    $target = Join-Path $root '工程 [JobsIM] & 文档'
    [void][IO.Directory]::CreateDirectory($target)
    $doc = Join-Path $target 'README.md'
    $attr = Join-Path $target '.gitattributes'
    [IO.File]::WriteAllText($doc, "# Demo`n[toc]`n## 前言`n> 当前总行数：999`n正文`n")
    Invoke-Configure $target -InputLine ''
    Assert-Filter (-not (Test-Path -LiteralPath $attr)) '首屏输入结束不写文件'
    Invoke-Configure (Join-Path $root '.git') -Failure '元数据'
    Invoke-Configure $doc -Failure '普通文件夹'
    [IO.File]::WriteAllText($attr, "/README.md filter=jobs-markdown-toc`n")
    Invoke-Configure $target -InputLine "`n`n"
    Assert-Filter (-not (Test-Path -LiteralPath (Join-Path $target '.jobs-markdown-toc'))) '仅存在受控属性也会先询问覆盖'
    $configOnly = Join-Path $root '已有本仓驱动'
    Invoke-FixtureGit $root @('init','-q',$configOnly)
    [IO.File]::WriteAllText((Join-Path $configOnly 'README.md'), '[toc]')
    Invoke-FixtureGit $configOnly @('config','--local','filter.jobs-markdown-toc.required','true')
    Invoke-Configure $configOnly -InputLine "`n`n"
    Assert-Filter (-not (Test-Path -LiteralPath (Join-Path $configOnly '.gitattributes'))) '仅存在本仓过滤器配置也会先询问覆盖'
    [IO.File]::WriteAllText($attr, "*.txt text`n")
    Invoke-Configure $target
    Assert-Filter (-not (Test-Path -LiteralPath (Join-Path $target '.git'))) '无仓库时不执行初始化'
    Assert-Filter ([IO.File]::ReadAllText($attr).StartsWith('*.txt text')) '保留原文件属性'
    Assert-Filter (Test-Path -LiteralPath (Join-Path $target '.jobs-markdown-toc/manifest.json')) '普通目录预置清单'
    Assert-Filter ((Get-FileHash -LiteralPath (Join-Path $root '.git/config')).Hash -ceq $parentConfig) '不借用父仓'
    $manifest = Join-Path $target '.jobs-markdown-toc/manifest.json'
    $before = (Get-FileHash -LiteralPath $manifest).Hash
    [IO.File]::WriteAllText((Join-Path $target 'Extra.md'), '[toc]')
    Invoke-Configure $target -InputLine "`n`n"
    Assert-Filter ((Get-FileHash -LiteralPath $manifest).Hash -ceq $before) '已有预置时直接回车保留原清单'
    Invoke-FixtureGit $target @('init','-q')
    [IO.File]::WriteAllText((Join-Path $target 'existing.txt'), "index`n")
    Invoke-FixtureGit $target @('add','--','existing.txt')
    $index = @(Invoke-FixtureGit $target @('ls-files','--stage')) -join "`n"
    $files = @($manifest, $attr, $doc, (Join-Path $target '.git/config'), (Join-Path $target '.git/index'))
    $original = (Get-FileHash -LiteralPath $files).Hash -join ','
    foreach ($answer in @("`n", "`n`n", "`nyes`n", "`nYes`n", "`nYES `n", "`n YES`n", "`nNO`n")) {
        Invoke-Configure $target -InputLine $answer
        Assert-Filter (((Get-FileHash -LiteralPath $files).Hash -join ',') -ceq $original) 'EOF、直接回车、大小写错误和多余字符均保留原文件、配置和索引'
    }
    $env:GIT_INDEX_FILE = Join-Path $root 'sentinel'
    Invoke-Configure $target -InputLine "`nYES`n"
    Assert-Filter ([IO.File]::ReadAllText($manifest).Contains('Extra.md')) '大写 YES 后增量更新清单'
    Assert-Filter (-not [IO.File]::Exists($env:GIT_INDEX_FILE)) '配置跳过外部索引'
    Remove-Item Env:GIT_INDEX_FILE
    Invoke-Configure $target -InputLine "`nYES`n"

    Assert-Filter (((Invoke-FixtureGit $target @('ls-files','--stage')) -join "`n") -ceq $index) '重复配置不改变已有暂存内容'
    Assert-Filter (-not (Invoke-FixtureGit $target @('branch','--list'))) '不创建提交'
    Assert-Filter ((Invoke-FixtureGit $target @('config','--local','--get','filter.jobs-markdown-toc.required')) -ceq 'true') '仅本仓启用过滤器'
    Invoke-FixtureGit $target @('add','--','README.md')
    $raw = (Invoke-FixtureGit $target @('cat-file','blob',':README.md')) -join "`n"
    Assert-Filter ($raw.Contains('<details>') -and $raw.Contains('当前总行数：3（')) '整文件暂存产生折叠目录并统计有效行数'
    [IO.File]::Delete($doc)
    Invoke-FixtureGit $target @('checkout-index','--','README.md')
    $local = [IO.File]::ReadAllText($doc)
    Assert-Filter ($local.Contains('[toc]') -and -not $local.Contains('<details>')) '检出还原本地目录'
    $tool = Join-Path $target '.jobs-markdown-toc/MarkdownToc.mjs'
    $bundled = Join-Path $release 'Scripts/MarkdownToc/MarkdownToc.mjs'
    $expected = (Get-FileHash -LiteralPath $bundled).Hash
    $samples = @($bundled)
    if ($LegacyTool) {
        $legacy = (Get-Item -LiteralPath $LegacyTool).FullName
        Assert-Filter ([IO.File]::ReadAllText($legacy).Replace("`r`n", "`n") -cne [IO.File]::ReadAllText($bundled).Replace("`r`n", "`n")) '请传入与随包版不同的已知旧版样本'
        $samples += $legacy
    }
    $staged = @(Invoke-FixtureGit $target @('ls-files','--stage')) -join "`n"
    foreach ($sample in $samples) {
        $lf = [IO.File]::ReadAllText($sample).Replace("`r`n", "`n")
        foreach ($eol in @("`n", "`r`n")) {
            [IO.File]::WriteAllText($tool, $lf.Replace("`n", $eol))
            Invoke-Configure $target -InputLine "`nYES`n"
            Assert-Filter ((Get-FileHash -LiteralPath $tool).Hash -ceq $expected) 'LF 和 CRLF 的已知工具均更新为随包版本'
            Assert-Filter (((Invoke-FixtureGit $target @('ls-files','--stage')) -join "`n") -ceq $staged) '升级不改变已暂存的 Markdown 及无关文件'
        }
    }
    # 给已知脚本附加可观测的副作用，验证版本检查发生在执行之前。
    $unknown = "import { writeFileSync } from 'node:fs'`nwriteFileSync('executed', 'yes')`n" + $lf
    [IO.File]::WriteAllText($tool, $unknown)
    $protected = $files + @($tool)
    $snapshot = (Get-FileHash -LiteralPath $protected).Hash -join ','
    Invoke-Configure $target -InputLine "`nYES`n" -Failure '无法识别现有转换工具.*SHA-256.*[0-9a-f]{64}'
    Assert-Filter (-not [IO.File]::Exists((Join-Path $target 'executed'))) '不执行未知工具'
    Assert-Filter (((Get-FileHash -LiteralPath $protected).Hash -join ',') -ceq $snapshot) '拒绝未知版本时保留工具、配置、清单、文档和索引'
    Write-Host "PASS GitFilter.Tests.ps1 ($checks assertions)"
} finally {
    if ($module) { Remove-Module $module }
    if ($installer) { Remove-Module $installer }
    foreach ($name in $environment.Keys) {
        if ($null -eq $environment[$name]) { Remove-Item -LiteralPath ('Env:' + $name) -ErrorAction SilentlyContinue }
        else { [Environment]::SetEnvironmentVariable($name, $environment[$name], 'Process') }
    }
    Remove-Item -LiteralPath $root -Recurse -Force
}
