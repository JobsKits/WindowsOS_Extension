# GitHubCreation.Tests.ps1
# WindowsOS@Extension
# Created by Jobs on 2026年12月21日，星期一.
# 仅在临时仓库内创建提交，限制 Git 只允许本地文件协议，不访问外部仓库。

[CmdletBinding()]
param()
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
# JOBS_SOURCE_LAYOUT_ROOT_V1：支持同名源码包及平铺的测试目录。
$tests = if ((Split-Path -Leaf $PSScriptRoot) -eq 'GitHubCreation.Tests.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot }
$source = Split-Path -Parent $tests
$root = Join-Path ([IO.Path]::GetTempPath()) ('JobsGitHubCreation ' + [guid]::NewGuid().ToString('N'))
$bare = Join-Path $root 'origin.git'
$checks = 0

function Assert-Create {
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
            $script:posts = @()
            $script:namePrompts = @()
            $script:lookups = 0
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
    if ($Failure) { Assert-Create ($reason -match $Failure) "期望 $Failure，实际 $reason" }
    $script:opened = @(& $module { $script:opened })
    $script:posts = @(& $module { $script:posts })
    $script:namePrompts = @(& $module { $script:namePrompts })
    $script:lookups = & $module { $script:lookups }
    if ($sync) {
        $script:pageInput = & $module { $script:pageInput }
        $script:completed = & $module { $script:JobsPushCompleted }
    }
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
            @("url.$bare.insteadOf",'https://github.com/fixture/Repo.git'))) {
        Invoke-FixtureGit $root @('config', '--file', $env:GIT_CONFIG_GLOBAL, '--add', $entry[0], $entry[1])
    }
    $offline = Join-Path $root 'offline.git'
    Invoke-FixtureGit $root @('config','--file',$env:GIT_CONFIG_GLOBAL,'--add',"url.$offline.insteadOf",'https://github.com/fixture/Retry.git')
    Invoke-FixtureGit $root @('init','-q')
    Invoke-FixtureGit $root @('init','--bare','-q',$bare)
    $git = (Get-Command git -CommandType Application | Select-Object -First 1).Source
    foreach ($folder in @('【WindowsOS】仅创建GitHub远程仓库','【WindowsOS】创建GitHub仓库并同步')) {
        $sync = $folder.EndsWith('同步')
        $module = Import-Module (Join-Path $source ($folder + '/Scripts/Action.psm1')) -PassThru -Force -DisableNameChecking
        & $module { function script:Invoke-JobsWindowsGitHealth { } }
        & $module {
            param($GitPath, $Sync)
            $script:gitPath = $GitPath
            $script:syncEnabled = $Sync
            $script:noAuth = $false
            function script:Find-JobsExecutable {
                param($Name, $Candidates)
                if ($Name -eq 'gh.exe') { return 'in-memory-github-fixture' }
                if ($script:syncEnabled -and $Name -eq 'git.exe') { return $script:gitPath }
                if ($script:syncEnabled -and $Name -eq 'node.exe') {
                    return (Get-Command node -CommandType Application | Select-Object -First 1).Source
                }
                throw ('未授权工具 ' + $Name)
            }
            function script:Invoke-JobsProcess {
                param($FilePath, $Arguments, $WorkingDirectory, $TimeoutSeconds = 30)
                if ($script:syncEnabled -and $FilePath -eq (Get-Command node -CommandType Application | Select-Object -First 1).Source) {
                    if ($Arguments[0] -notlike '*PrepareMarkdownToc.mjs' -or $Arguments[1] -notin @('prepare','check')) { throw '未知目录工具。' }
                    return Common\Invoke-JobsProcess $FilePath $Arguments $WorkingDirectory $TimeoutSeconds
                }
                if ($FilePath -eq $script:gitPath -and $script:syncEnabled) {
                    return Common\Invoke-JobsProcess $FilePath $Arguments $WorkingDirectory $TimeoutSeconds
                }
                if ($FilePath -cne 'in-memory-github-fixture') { throw '禁止调用真实远端。' }
                $line = $Arguments -join ' '
                if ($line -ceq 'api --hostname github.com user --jq .login') {
                    $script:lookups++
                    return @{ ExitCode=[int]$script:noAuth; StdOut='fixture'; StdErr='' }
                }
                if ($line -cnotmatch '^api --hostname github\.com --method POST user/repos --raw-field name=([a-zA-Z0-9_.-]+) --field private=false --field auto_init=false$') {
                    throw '请求未使用登录账号、公开空仓库或正确的名称参数。'
                }
                $name = $Matches[1]
                $script:posts += $name
                if ($name -eq 'taken') { return @{ ExitCode=1; StdOut=''; StdErr='name already exists (HTTP 422)' } }
                if ($name -eq 'limited') { return @{ ExitCode=1; StdOut=''; StdErr='rate limit for name (HTTP 422)' } }
                if ($name -eq 'unknown') { return @{ ExitCode=1; StdOut=''; StdErr='Validation Failed (HTTP 422)' } }
                if ($name -eq 'denied') { return @{ ExitCode=1; StdOut=''; StdErr='Access denied (HTTP 403)' } }
                if ($name -eq 'timeout') { throw [TimeoutException]::new('模拟超时') }
                $page = 'https://github.com/fixture/' + $name
                $data = @{ html_url=$page; clone_url=($page + '.git'); private=$false; visibility='public' }
                if ($name -eq 'unexpected') { $data.html_url = 'https://untrusted.invalid/path' }
                if ($name -eq 'other') { $data.clone_url = 'https://github.com/other/example.git' }
                switch ($name) {
                    'private' { $data.private = $true; $data.visibility = 'private' }
                    'mismatch' { $data.private = $true }
                    'internal' { $data.visibility = 'internal' }
                    'noFlag' { $data.Remove('private') }
                    'noVisibility' { $data.Remove('visibility') }
                    'stringFlag' { $data.private = 'false' }
                    'nullFlag' { $data.private = $null }
                    'wrongCase' { $data.visibility = 'Public' }
                    'listVisibility' { $data.visibility = @('public') }
                }
                return @{ ExitCode=0; StdOut=($data | ConvertTo-Json -Compress); StdErr='' }
            }
            function script:Clear-JobsGitPendingKeys {}
            function script:Read-Host { [Console]::ReadLine() }
            function script:Read-JobsGitHubName {
                param([string]$Prompt)
                $script:namePrompts += $Prompt
                $value = Read-JobsGitLine $Prompt
                if ($value -ne '<left>') { return $value }
            }
            function script:Start-Process { param($FilePath) $script:opened += $FilePath }
            if ($Sync) {
                # 仅模拟浏览器确认时的地址。Git 仍然只会推送到临时本地裸仓。
                $script:pageFixture = $null
                $script:convertPage = (Get-Command Get-JobsPushPage).ScriptBlock
                function script:Get-JobsPushPage {
                    param($Address)
                    $script:pageInput = $Address
                    if ($script:pageFixture) { $Address = $script:pageFixture }
                    & $script:convertPage $Address
                }
            }
        } $git $sync

        $leaf = if ($sync) { 'JobsIM.Sync' } else { 'JobsIM' }
        $target = New-WorkTree $leaf
        $doc = Join-Path $target 'README.md'
        [IO.File]::WriteAllText($doc, "# Demo`n`n[toc]`n`n## 前言`n`n> 当前总行数：999`n`n正文`n")
        if ($sync) {
            [void][IO.Directory]::CreateDirectory((Join-Path $target '.github/workflows'))
            [IO.File]::WriteAllText((Join-Path $target '.github/workflows/example.yml'), 'fixture')
            [IO.File]::WriteAllText((Join-Path $target '.github/README.md'), "# Demo`n`n[toc]`n`n## 前言`n")
            [IO.File]::WriteAllText((Join-Path $target '.gitignore'), ".github/ignored.md`n")
            [IO.File]::WriteAllText((Join-Path $target '.github/ignored.md'), '[toc]')
            [IO.File]::WriteAllText((Join-Path $target '.env'), 'private')
        }
        Invoke-FixtureAction $target @('') '输入结束'
        Assert-Create ($posts.Count -eq 0) '仓库名处输入结束不会采用默认名'
        Invoke-FixtureAction $target @('', '<left>')
        Assert-Create ($posts.Count -eq 0) '返回首屏不会采用默认名'
        Invoke-FixtureAction $target @('', ' ', 'denied') '未成功确认'
        Assert-Create (($posts -join ',') -ceq 'denied' -and $namePrompts.Count -eq 2) '空格无效，手填覆盖有效默认名'
        Invoke-FixtureAction $target @('', '', '', '', ' ')
        Assert-Create ($namePrompts.Count -eq 1 -and $namePrompts[0].Contains("默认：$leaf")) '仓库名提示显示所选文件夹名'
        Assert-Create (($posts -join ',') -ceq $leaf) '空回车用目标文件夹名并只提交一次公开建仓请求'
        if ($sync) {
            $special = (Invoke-FixtureGit $target @('ls-files','--','.github','.gitignore','.env')) -join ','
            Assert-Create ($special -ceq '.github/README.md,.github/workflows/example.yml,.gitignore') 'GitHub 入口纳入 .github 和 .gitignore，排除忽略项与其他顶层隐藏文件'
            Assert-Create (-not (Invoke-FixtureGit $target @('status','--porcelain','--untracked-files=no'))) '过滤器清单与首提一致'
            $raw = (Invoke-FixtureGit $target @('cat-file','blob','HEAD:README.md')) -join "`n"
            Assert-Create ($raw.Contains('<details>') -and $raw.Contains('当前总行数：3（')) '默认名同步的首次提交含折叠目录和有效行数'
            Assert-Create ([IO.File]::ReadAllText($doc).Contains('[toc]')) '创建并同步保留本地目录标签'
            Assert-Create ((Invoke-FixtureGit $target @('config','--get','remote.origin.url')) -ceq "https://github.com/fixture/$leaf.git") '同步使用默认名称对应的远端'
        } else {
            Assert-Create (($opened -join ',') -ceq "https://github.com/fixture/$leaf" -and [IO.Directory]::GetFileSystemEntries($target).Length -eq 1) '纯创建默认名对应的仓库且保留本地目录'
        }

        $dir = New-WorkTree ('中文 [测试] ' + $folder)
        Invoke-FixtureAction $dir @('skip', ' ')
        Assert-Create ($lookups -eq 0 -and $posts.Count -eq 0) '首屏输入结束不访问 GitHub'
        Invoke-FixtureAction $dir @('', '<left>', '', '') '输入结束'
        Assert-Create ($lookups -eq 2 -and $posts.Count -eq 0) '返回首屏重新检查账号'
        Assert-Create (-not $namePrompts[-1].Contains('默认：')) '非法文件夹名不提供默认名称，空回车重问'
        & $module { $script:noAuth = $true }
        Invoke-FixtureAction $dir @('', 'Repo') '无法确认 GitHub'
        Assert-Create ($posts.Count -eq 0) '未登录不创建'
        & $module { $script:noAuth = $false }
        foreach ($bad in @('unexpected','other','private','mismatch','internal','noFlag','noVisibility',
                'stringFlag','nullFlag','wrongCase','listVisibility','limited','denied','timeout','unknown')) {
            Invoke-FixtureAction $dir @('', $bad, 'Repo') '未成功确认|无法核实|结果未确认'
            Assert-Create ($posts.Count -eq 1 -and $opened.Count -eq 0) "异常回执 $bad 不重复创建、不打开浏览器"
        }
        Assert-Create (-not (Test-Path -LiteralPath (Join-Path $dir '.git'))) '远端失败不初始化'
        $invalid = @('', '', ' ', 'a b', '.', '..', 'repo.GIT', 'a/b', ('a' * 101), '中文', 'taken')
        if ($sync) {
            Invoke-FixtureAction $dir ($invalid + @('Repo', '', '', ''))
            Assert-Create (($posts -join ',') -ceq 'taken,Repo') '名称校验后仅重试已拒绝名称'
            Assert-Create ((Invoke-FixtureGit $dir @('log','-1','--format=%s')) -ceq 'first commit') '保留默认首次提交'
            Assert-Create ((Invoke-FixtureGit $dir @('config','--get','remote.origin.url')) -ceq 'https://github.com/fixture/Repo.git') '自动配置远端'
            Assert-Create ((Invoke-FixtureGit $dir @('rev-parse','--abbrev-ref','@{upstream}')) -ceq 'origin/main') '确认后设置上游'
            Assert-Create ((Invoke-FixtureGit $bare @('rev-parse','main')) -ceq (Invoke-FixtureGit $dir @('rev-parse','HEAD'))) '临时裸仓收到首次提交'
            Assert-Create ($completed -and $pageInput -ceq $bare -and -not $opened.Count) '真实目标为本地裸仓时不打开创建回执中的 URL'
            & $module { $script:pageFixture = 'https://user:pwd@github.com/fixture/Repo.git?hidden#part' }
            foreach ($branch in @('open', 'space', 'eof')) {
                $answers = @('', 'Repo', '', $branch, '')
                if ($branch -eq 'open') { $answers += '' }
                if ($branch -eq 'space') { $answers += ' ' }
                Invoke-FixtureAction (New-WorkTree $branch) $answers
                Assert-Create ($completed -and $posts.Count -eq 1 -and $pageInput -ceq $bare) '推送成功后才进行网页确认，未重复建仓'
                if ($branch -eq 'open') {
                    Assert-Create (($opened -join ',') -ceq 'https://github.com/fixture/Repo') '再次空回车仅打开仓库主页'
                } else {
                    Assert-Create (-not $opened.Count) '空格或 EOF 跳过网页'
                }
            }
            $skip = New-WorkTree '只保存 origin'
            Invoke-FixtureAction $skip @('', 'skip', 'message', 'dev', ' ')
            Assert-Create (-not $completed -and -not $pageInput) '跳过推送不询问打开远端'
            Assert-Create ($opened.Count -eq 0 -and (Invoke-FixtureGit $skip @('branch','--show-current')) -ceq 'dev') '非空跳过并保留分支'
            Assert-Create ((Invoke-FixtureGit $skip @('config','--get','remote.origin.url')) -ceq 'https://github.com/fixture/skip.git') '不推送时保留 origin'
            $failed = New-WorkTree '远端拒绝'
            Invoke-FixtureAction $failed @('', 'Repo', '', '', '') '已停止重试推送'
            Assert-Create (-not $completed -and -not $pageInput) '推送失败后输入结束，不询问打开远端'
            Assert-Create ($posts.Count -eq 1 -and $opened.Count -eq 0) '推送失败不重新创建'

            # 真实 Git 连续两次连接失败，第二次确认后恢复临时裸仓。
            & $module {
                param($Path)
                $script:offline = $Path
                $script:retries = @()
                $script:retryHandler = (Get-Command Request-JobsGitRetry).ScriptBlock
                function script:Request-JobsGitRetry {
                    param($Action, $Failure)
                    $script:retries += $Failure
                    & $script:retryHandler $Action $Failure
                    if ($script:retries.Count -eq 2) { & git init --bare -q $script:offline }
                }
            } $offline
            $again = New-WorkTree '断线恢复'
            Invoke-FixtureAction $again @('', 'Retry', '', '', '', '', '', '')
            $attempts = @(& $module { $script:retries })
            Assert-Create ($attempts.Count -eq 2 -and $attempts[0] -match '推送失败' -and $attempts[1] -match 'fatal:') '保留实际失败原因，连续两次回车重试'
            Assert-Create ($completed -and $posts.Count -eq 1 -and $opened.Count -eq 1) '恢复后只创建一次远端，只打开一次网页'
            Assert-Create ((Invoke-FixtureGit $again @('rev-list','--count','HEAD')) -eq '1') '重试推送不重复提交'
            Assert-Create ((Invoke-FixtureGit $offline @('rev-parse','main')) -ceq (Invoke-FixtureGit $again @('rev-parse','HEAD'))) '原始提交推送到正确的临时裸仓'
            Assert-Create ((Invoke-FixtureGit $again @('rev-parse','--abbrev-ref','@{upstream}')) -ceq 'origin/main') '重试成功设置上游'
        } else {
            Invoke-FixtureAction $dir ($invalid + @('.github', ''))
            Assert-Create (($posts -join ',') -ceq 'taken,.github') '允许特殊仓库名 .github'
            Assert-Create (($opened -join ',') -ceq 'https://github.com/fixture/.github') '确认后打开仓库网页'
            Invoke-FixtureAction $dir @('', 'Repo', ' ')
            Assert-Create ($opened.Count -eq 0) '非空不打开网页'
            Assert-Create ([IO.Directory]::GetFileSystemEntries($dir).Length -eq 1 -and [IO.File]::ReadAllText((Join-Path $dir 'README.md')) -ceq (Split-Path -Leaf $dir)) '纯创建不修改所选文件夹'
        }
        Invoke-FixtureAction $root @('', 'Repo') '已包含 .git'
        Assert-Create ($posts.Count -eq 0) '已有 .git 不发送请求'
        Remove-Module $module
        $module = $null
    }
    Write-Host "PASS GitHubCreation.Tests.ps1 ($checks assertions)"
} finally {
    if ($module) { Remove-Module $module }
    foreach ($name in $environment.Keys) {
        if ($null -eq $environment[$name]) { Remove-Item -LiteralPath ('Env:' + $name) -ErrorAction SilentlyContinue }
        else { [Environment]::SetEnvironmentVariable($name, $environment[$name], 'Process') }
    }
    Remove-Item -LiteralPath $root -Recurse -Force
}
