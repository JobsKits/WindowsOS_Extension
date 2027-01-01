# GitInitializer.Tests.ps1
# WindowsOS@Extension
# Created by Jobs on 2026年12月21日，星期一.
# 仅在临时仓库内创建提交，限制 Git 只允许本地文件协议，捕获浏览器启动请求。

[CmdletBinding()]
param()
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
# JOBS_SOURCE_LAYOUT_ROOT_V1：支持同名源码包及平铺的测试目录。
$tests = if ((Split-Path -Leaf $PSScriptRoot) -eq 'GitInitializer.Tests.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot }
$modulePath = Join-Path (Split-Path -Parent $tests) '【WindowsOS】新建Git本地仓并同步/Scripts/Action.psm1'
$root = Join-Path ([IO.Path]::GetTempPath()) ('JobsGitInit ' + [guid]::NewGuid().ToString('N'))
$bare = Join-Path $root 'origin.git'
$remote = 'https://example.invalid/team/repo.git'
$github = 'https://github.com/JobsKits/JobsRelayKits'
$ssh = 'git@example.invalid:other/project.git'
$checks = 0

function Assert-Init {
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

function New-WorkTree {
    param([string]$Name, [switch]$Empty)
    $directory = Join-Path $root $Name
    [void][IO.Directory]::CreateDirectory($directory)
    if (-not $Empty) { [IO.File]::WriteAllText((Join-Path $directory 'README.md'), $Name) }
    return $directory
}

function Invoke-FixtureAction {
    param([string]$Directory, [string[]]$Answers, [string]$Failure = '')
    $original = [Console]::In
    $lines = if ($Answers.Count) { ($Answers -join [Environment]::NewLine) + [Environment]::NewLine } else { '' }
    $reader = New-Object IO.StringReader($lines)
    $reason = ''
    try {
        [Console]::SetIn($reader)
        & $module {
            param($Path)
            $script:opened = @()
            $script:pageInput = $null
            Invoke-JobsFeature -Target ($Path + '|JobsPathEnd')
        } $Directory
    } catch {
        $reason = $_.Exception.Message
    } finally {
        [Console]::SetIn($original)
        $reader.Dispose()
    }
    if (-not $Failure -and $reason) { throw $reason }
    if ($Failure) { Assert-Init ($reason -match $Failure) "期望 $Failure，实际 $reason" }
    $script:opened = @(& $module { $script:opened })
    $script:pageInput = & $module { $script:pageInput }
    $script:completed = & $module { $script:JobsPushCompleted }
}

[void][IO.Directory]::CreateDirectory($root)
$environment = @{}
$module = $null
try {
    # 保存并隔离当前进程中的 Git 定位、远端、配置和凭据相关环境。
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
    foreach ($entry in @(@('user.name','Fixture'), @('user.email','fixture@example.invalid'), @('init.defaultBranch','main'),
            @("url.$bare.insteadOf",$remote), @("url.$bare.insteadOf",$ssh), @("url.$bare.insteadOf","$github.git"))) {
        Invoke-FixtureGit $root @('config', '--file', $env:GIT_CONFIG_GLOBAL, '--add', $entry[0], $entry[1])
    }
    Invoke-FixtureGit $root @('init','-q')
    Invoke-FixtureGit $root @('init','--bare','-q',$bare)
    $module = Import-Module $modulePath -PassThru -Force -DisableNameChecking
    & $module { function script:Invoke-JobsWindowsGitHealth { } }
    & $module {
        function script:Start-Process { param($FilePath) $script:opened += $FilePath }
        function script:Clear-JobsGitPendingKeys {}
        function script:Read-Host { [Console]::ReadLine() }
        # 真实 Git 只写临时裸仓。仅网页转换阶段可注入模拟网络地址。
        $script:pageFixture = $null
        $script:convertPage = (Get-Command Get-JobsPushPage).ScriptBlock
        function script:Get-JobsPushPage {
            param($Address)
            $script:pageInput = $Address
            if ($script:pageFixture) { $Address = $script:pageFixture }
            & $script:convertPage $Address
        }
        function script:Read-JobsPushChoice {
            $answer = Read-JobsGitLine '模拟控制台选择'
            if ($answer -eq '<left>') { return 'back' }
            if ($answer.Length) { return 'skip' }
            return 'push'
        }
    }

    foreach ($invalid in @('', ' ', 'file:///tmp/a', '-u', 'ext::bad', 'https://secret@host/repo', 'https://host/', 'https://host/a?token=x', 'bad path')) {
        Assert-Init (-not (& $module { param($Address) Get-JobsRepositoryPage $Address } $invalid)) '拒绝无效或带凭据的地址'
    }
    Assert-Init ((& $module { Get-JobsRepositoryPage 'ssh://git@host:2222/a/b/c.git' }) -ceq 'https://host/a/b/c') '网页不携带 SSH 端口'
    Assert-Init ((& $module { Get-JobsRepositoryPage 'http://host:8080/a/b.git' }) -ceq 'http://host:8080/a/b') '网页保留 HTTP 端口'

    $cancel = New-WorkTree '取消'
    Invoke-FixtureAction $cancel @(' ', 'no')
    Assert-Init (-not (Test-Path -LiteralPath (Join-Path $cancel '.git'))) '首屏 EOF 无副作用'
    $marker = Join-Path $cancel '.git'
    [IO.File]::WriteAllText($marker, 'gitdir: ../elsewhere')
    Invoke-FixtureAction $cancel @('') '已包含 .git'
    Assert-Init ([IO.File]::ReadAllText($marker).Equals('gitdir: ../elsewhere')) '保留工作树指针文件'
    Invoke-FixtureAction $root @('') '已包含 .git'
    Invoke-FixtureAction (Join-Path $root '.git') @('') '元数据目录'
    Invoke-FixtureAction (Join-Path $root '.git/objects') @('') '元数据目录'
    Invoke-FixtureAction (New-WorkTree 'outer/.GIT/inner') @('') '元数据目录'

    $work = New-WorkTree '带空格 [示例] & !'
    foreach ($file in @('-option', '.env', 'ignored', '.hidden/key', 'source/.valid', '.github/workflows/ci.yml', '.github/ignored')) {
        $path = Join-Path $work $file
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $path))
        [IO.File]::WriteAllText($path, 'fixture')
    }
    [IO.File]::WriteAllText((Join-Path $work '.gitignore'), 'ignored')
    $index = Join-Path $root 'sentinel'
    $env:GIT_INDEX_FILE = $index
    Invoke-FixtureAction $work @('skip', ' ', '', ' ', '', 'bad name', 'HEAD', '', '', 'xxx', 'https://unavailable.invalid/a', $remote, '')
    Assert-Init ($env:GIT_INDEX_FILE -ceq $index -and -not [IO.File]::Exists($index)) '隔离并恢复外部索引'
    Remove-Item Env:GIT_INDEX_FILE
    Assert-Init ((Invoke-FixtureGit $work @('log','-1','--format=%s')) -ceq 'first commit') '默认提交信息'
    Assert-Init ((Invoke-FixtureGit $work @('rev-parse','--abbrev-ref','@{upstream}')) -ceq 'origin/main') '默认分支建立上游'
    Assert-Init ((Invoke-FixtureGit $bare @('rev-parse','main')) -eq (Invoke-FixtureGit $work @('rev-parse','HEAD'))) '本地和远端提交一致'
    Assert-Init (((Invoke-FixtureGit $work @('ls-files')) -join ',') -ceq '-option,.github/workflows/ci.yml,.gitignore,README.md,source/.valid') '忽略规则和顶层点文件边界'
    Assert-Init ($completed -and $opened.Count -eq 0 -and $pageInput -ceq $bare) '改写为本地推送地址时不打开原始网页'
    Assert-Init (-not (Test-Path -LiteralPath (Join-Path $root '.git/index'))) '不操作上层仓库'

    $docs = New-WorkTree '目录 [测试] & 首次提交'
    [IO.File]::WriteAllText((Join-Path $docs 'README.md'), "# Demo`n[toc]`n## 前言`n正文`n")
    [IO.File]::WriteAllText((Join-Path $docs 'Count.MD'), "## 前言`n> 当前总行数：999`n正文`n")
    [IO.File]::WriteAllText((Join-Path $docs '.env'), 'excluded')
    [IO.File]::WriteAllText((Join-Path $docs '.ignore.md'), '[toc]')
    [IO.File]::WriteAllText((Join-Path $docs '.gitignore'), "private.md`n")
    [IO.File]::WriteAllText((Join-Path $docs 'private.md'), '[toc]')
    [void][IO.Directory]::CreateDirectory((Join-Path $docs '.jobs-markdown-toc'))
    [void][IO.Directory]::CreateDirectory((Join-Path $docs '.github/Distribution'))
    [IO.File]::WriteAllText((Join-Path $docs '.github/Distribution/README.md'), "# Hidden`n[toc]`n## Heading`n")
    $manifest = '.jobs-markdown-toc/manifest.json'
    [IO.File]::WriteAllText((Join-Path $docs $manifest), '{"version":1,"files":[".ignore.md","private.md",".github/Distribution/README.md"]}')
    Invoke-FixtureAction $docs @('', '', 'toc', $remote, '')
    $published = (Invoke-FixtureGit $bare @('cat-file','blob','toc:README.md')) -join "`n"
    Assert-Init ($published.Contains('<details>') -and $published -notmatch '(?m)^\[toc\]$') '首次提交在临时裸仓中生成折叠目录'
    Assert-Init ([IO.File]::ReadAllText((Join-Path $docs 'README.md')).Contains('[toc]')) '工作区保留本地目录'
    $countOnly = (Invoke-FixtureGit $docs @('cat-file','blob','HEAD:Count.MD')) -join "`n"
    Assert-Init ($countOnly.Contains('当前总行数：2（') -and -not $countOnly.Contains('<details>')) '仅有行数统计的文档不插入目录'
    $hidden = @(Invoke-FixtureGit $docs @('ls-files') | Where-Object { $_.StartsWith('.') })
    Assert-Init (($hidden -join ',') -ceq '.gitattributes,.github/Distribution/README.md,.gitignore,.jobs-markdown-toc/MarkdownToc.mjs,.jobs-markdown-toc/README.md,.jobs-markdown-toc/manifest.json') '额外纳入四份过滤器文件、.github 和 .gitignore'
    $hiddenToc = (Invoke-FixtureGit $bare @('cat-file','blob','toc:.github/Distribution/README.md')) -join "`n"
    Assert-Init ($hiddenToc.Contains('<details>') -and $hiddenToc -notmatch '(?m)^\[toc\]$') '.github 子目录的折叠目录随首次提交生效'
    Assert-Init (-not (Invoke-FixtureGit $docs @('status','--porcelain','--untracked-files=no'))) '首次提交后过滤器配置没有未暂存差异'
    foreach ($file in @($manifest,'.gitattributes')) {
        $local = [IO.File]::ReadAllText((Join-Path $docs $file))
        $remoteConfig = (Invoke-FixtureGit $bare @('cat-file','blob',('toc:' + $file))) -join "`n"
        Assert-Init (($local -replace '\r?\n',"`n").TrimEnd() -ceq $remoteConfig.TrimEnd()) ('工作区和首次提交使用同一份清单 ' + $file)
        Assert-Init (-not $remoteConfig.Contains('private.md') -and -not $remoteConfig.Contains('.ignore.md')) ('首次提交排除本地路径 ' + $file)
        Assert-Init ($remoteConfig.Contains('Count.MD') -and $remoteConfig.Contains('README.md')) ('首次提交登记可见文档 ' + $file)
    }
    Assert-Init (-not (Test-Path -LiteralPath (Join-Path $work '.jobs-markdown-toc'))) '无标记工程不新增过滤器文件'

    foreach ($kind in @('ignored', 'nested')) {
        $case = New-WorkTree ('单独的 .github ' + $kind)
        $dot = Join-Path $case '.github'
        [void][IO.Directory]::CreateDirectory($dot)
        [IO.File]::WriteAllText((Join-Path $dot 'README.md'), '[toc]')
        if ($kind -eq 'ignored') {
            [IO.File]::WriteAllText((Join-Path $case '.gitignore'), ".github/`n.gitignore`n")
        } else {
            Invoke-FixtureGit $dot @('init','-q')
        }
        Invoke-FixtureAction $case @('', '', $kind, $remote, 'skip')
        Assert-Init (((Invoke-FixtureGit $case @('ls-files')) -join ',') -ceq 'README.md') ('未暂存忽略项或嵌套仓库 ' + $kind)
    }

    $custom = New-WorkTree '自定义'

    & $module { param($Url) $script:pageFixture = $Url } $ssh
    Invoke-FixtureAction $custom @('', ' ', 'custom & literal', ' ', 'feature/new', $remote, '<left>', " $ssh ", '', '')
    Assert-Init ((Invoke-FixtureGit $custom @('rev-list','--count','HEAD')) -eq '1') '返回不重复提交'
    Assert-Init ((Invoke-FixtureGit $custom @('config','--get','remote.origin.url')) -ceq $ssh) '退回修改远端'
    Assert-Init ((Invoke-FixtureGit $bare @('log','-1','--format=%s','feature/new')) -ceq 'custom & literal') '推送自定义分支和提交'
    Assert-Init ($opened.Count -eq 1 -and $opened[0] -ceq 'https://example.invalid/other/project') 'SSH 转换为网页'

    $skip = New-WorkTree '跳过'
    Invoke-FixtureAction $skip @('', '', 'skip', $remote, ' ')
    Assert-Init (-not $completed -and -not $pageInput) '跳过推送不询问网页'
    Assert-Init ((Invoke-FixtureGit $skip @('config','--get','remote.origin.url')) -ceq $remote) '跳过推送仍保留 origin'
    Assert-Init ($opened.Count -eq 0 -and -not (Invoke-FixtureGit $bare @('branch','--list','skip'))) '空格跳过推送和网页'

    foreach ($suffix in @('', '.git', '/', '.git/')) {
        $branch = 'github-' + $script:checks
        $sample = New-WorkTree $branch
        & $module { param($Url) $script:pageFixture = $Url } ($github + $suffix)
        $answers = @('', '', $branch, ($github + $suffix), '')
        if ($suffix -eq '') { $answers += '' }
        elseif ($suffix -eq '.git') { $answers += ' ' }
        elseif ($suffix -eq '/') { $answers += 'skip' }
        Invoke-FixtureAction $sample $answers
        Assert-Init ((Invoke-FixtureGit $sample @('config','--get','remote.origin.url')) -ceq "$github.git") 'GitHub 首页和克隆地址保存同一个 origin'
        Assert-Init ($completed -and $pageInput -ceq $bare) '推送成功后按真实推送地址询问'
        if ($suffix -eq '') {
            Assert-Init ($opened.Count -eq 1 -and $opened[0] -ceq $github) '空回车打开 GitHub 主页'
        } else {
            Assert-Init ($opened.Count -eq 0) '空格、其他字符或 EOF 均不打开网页'
        }
    }
    $aborted = New-WorkTree '输入结束'
    Invoke-FixtureAction $aborted @('', '', 'cancelled', $remote) '输入结束'
    Assert-Init ($opened.Count -eq 0 -and -not (Invoke-FixtureGit $aborted @('remote'))) '确认时 EOF 不推送、不配置远端'
    $empty = New-WorkTree '空目录' -Empty
    Invoke-FixtureAction $empty @('') '没有可暂存'
    Assert-Init (-not (Invoke-FixtureGit $empty @('branch','--list'))) '不创建空提交'

    $before = Invoke-FixtureGit $bare @('rev-parse','main')
    $conflict = New-WorkTree '已有远端提交'
    Invoke-FixtureAction $conflict @('', '', '', $remote, '', '', ' ') '已停止重试推送'
    Assert-Init (-not $completed -and -not $pageInput) '失败重试后空格取消，不询问网页'
    Assert-Init ($opened.Count -eq 0 -and (Invoke-FixtureGit $bare @('rev-parse','main')) -ceq $before) '拒绝非快进推送且不打开网页'
    Assert-Init ((Invoke-FixtureGit $conflict @('rev-parse','HEAD')) -cne $before) '失败保留本地提交'
    & $module {
        function script:Find-JobsExecutable {
            param($Name,$Candidates)
            if ($Name -eq 'git.exe') { return (Get-Command git -CommandType Application | Select-Object -First 1).Source }
        }
    }
    $dotOnly = New-WorkTree '没有 Node 但 .github 有目录'
    [void][IO.Directory]::CreateDirectory((Join-Path $dotOnly '.github'))
    [IO.File]::WriteAllText((Join-Path $dotOnly '.github/README.md'), '[toc]')
    Invoke-FixtureAction $dotOnly @('') 'Node.js'
    Assert-Init (-not (Invoke-FixtureGit $dotOnly @('ls-files'))) '无 Node 时不漏检 .github 内的 Markdown 标记'
    $plain = New-WorkTree '没有 Node'
    Invoke-FixtureAction $plain @('', '', 'plain', $remote, ' ')
    Assert-Init ((Invoke-FixtureGit $plain @('rev-list','--count','HEAD')) -eq '1') '无 Node 时普通项目可以首次提交'
    $blocked = New-WorkTree '没有 Node 但有目录'
    [IO.File]::WriteAllText((Join-Path $blocked 'README.md'), '[TOC]')
    Invoke-FixtureAction $blocked @('') 'Node.js'
    Assert-Init (-not (Invoke-FixtureGit $blocked @('ls-files'))) '无 Node 时受控文档不暂存'
    Write-Host "PASS GitInitializer.Tests.ps1 ($checks assertions)"
} finally {
    if ($module) { Remove-Module $module }
    foreach ($name in $environment.Keys) {
        if ($null -eq $environment[$name]) { Remove-Item -LiteralPath ('Env:' + $name) -ErrorAction SilentlyContinue }
        else { [Environment]::SetEnvironmentVariable($name, $environment[$name], 'Process') }
    }
    Remove-Item -LiteralPath $root -Recurse -Force
}
