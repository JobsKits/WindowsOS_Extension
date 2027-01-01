# GitPusher.Tests.ps1
# WindowsOS@Extension
# Created by Jobs on 2026年12月21日，星期一.
# 仅在临时仓库内创建提交，限制 Git 只允许本地文件协议，不访问外部仓库。

[CmdletBinding()]
param()
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
# JOBS_SOURCE_LAYOUT_ROOT_V1：支持同名源码包及平铺的测试目录。
$tests = if ((Split-Path -Leaf $PSScriptRoot) -eq 'GitPusher.Tests.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot }
$modulePath = Join-Path (Split-Path -Parent $tests) '【WindowsOS】仅push/Scripts/Action.psm1'
$root = Join-Path ([IO.Path]::GetTempPath()) ('JobsGitPush ' + [guid]::NewGuid().ToString('N'))
$bare = Join-Path $root 'origin.git'
$checks = 0

function Assert-Push {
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
            $script:shown = @()
            $script:opened = @()
            Invoke-JobsFeature -Target ($Path + '|JobsPathEnd')
        } $Directory
    } catch {
        $reason = $_.Exception.Message
    } finally {
        [Console]::SetIn($original)
        $reader.Dispose()
    }
    if (-not $Failure -and $reason) { throw $reason }
    if ($Failure) { Assert-Push ($reason -match $Failure) "期望 $Failure，实际 $reason" }
    $script:shown = @(& $module { $script:shown })
    $script:opened = @(& $module { $script:opened })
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
    foreach ($entry in @(@('user.name','Fixture'), @('user.email','fixture@example.invalid'), @('init.defaultBranch','main'))) {
        Invoke-FixtureGit $root @('config', '--file', $env:GIT_CONFIG_GLOBAL, '--add', $entry[0], $entry[1])
    }
    $work = New-WorkTree '工程 [A] & !'
    $mirror = Join-Path $root 'mirror.git'
    Invoke-FixtureGit $root @('init','--bare','-q',$bare)
    Invoke-FixtureGit $root @('init','--bare','-q',$mirror)
    Invoke-FixtureGit $work @('init','-q')
    Invoke-FixtureGit $work @('add','README.md')
    Invoke-FixtureGit $work @('commit','-q','-m','fixture')
    $module = Import-Module $modulePath -PassThru -Force -DisableNameChecking
    & $module { function script:Invoke-JobsWindowsGitHealth { } }
    Assert-Push ([bool](& $module { Ensure-JobsFzf -CheckOnly })) '真实 fzf 版本和单选兼容性'
    & $module {
        function script:Start-Process { param($FilePath) $script:opened += $FilePath }
        function script:Clear-JobsGitPendingKeys {}
        function script:Read-Host { [Console]::ReadLine() }
        function script:Read-JobsEmptyOriginBranch { Read-JobsGitLine '模拟空远端输入' }
        function script:Select-JobsFzfItems {
            param($Title,$Items,[switch]$Child,[switch]$RequireConfirmation,$State)
            if (-not $RequireConfirmation -or -not $Child -or $State.Position -ne 2) { throw '不能跳过单选或默认选择返回' }
            $script:shown += ($Items -join ',')
            $answer = Read-JobsGitLine '模拟选择'
            if ($answer -in @('cancel','back')) { return @{Action=$answer; Items=@()} }
            return @{Action='selected'; Items=@($answer)}
        }
    }
    Invoke-FixtureAction $work @('', '') '先配置远端'
    Invoke-FixtureAction (New-WorkTree '工程 [A] & !/子目录') @('') '缺少 .git'
    Invoke-FixtureGit $work @('remote','add','origin',(Join-Path $root 'missing.git'))
    Invoke-FixtureAction $work @('', ' ') '已停止重试查询'
    Assert-Push ($shown.Count -eq 0) '查询失败不能进入分支选择'
    Assert-Push (-not $completed -and -not $opened.Count) '查询失败后空格停止，不打开网页'
    # 只恢复本地裸仓，重试时不让真实 Git 访问外网。
    & $module {
        param($Missing)
        $script:missing = $Missing
        $script:failures = @()
        $script:retryHandler = (Get-Command Request-JobsGitRetry).ScriptBlock
        function script:Request-JobsGitRetry {
            param($Action, $Failure)
            $script:failures += $Failure
            & $script:retryHandler $Action $Failure
            if ($script:failures.Count -eq 2) { & git init --bare -q $script:missing }
        }
    } (Join-Path $root 'missing.git')
    Invoke-FixtureAction $work @('', '', '', '')
    $attempts = @(& $module { $script:failures })
    Assert-Push ($attempts.Count -eq 2 -and $attempts[0] -match '查询 origin 失败' -and $attempts[1] -match 'fatal:') '查询失败连续重试，保留 Git 诊断'
    Assert-Push ($completed -and $shown.Count -eq 0) '查询成功确认确实为空后才提示新分支'
    Invoke-FixtureGit $work @('remote','set-url','origin',$bare)
    Invoke-FixtureAction $work @('') '输入结束'
    Invoke-FixtureAction $work @('', 'unknown') '同名本地分支'
    Assert-Push (-not (Invoke-FixtureGit $bare @('branch','--list'))) '输入结束和本地缺少分支时不推送'
    Invoke-FixtureAction $work @(' ', '', 'bad name', 'HEAD', '')
    Assert-Push ($shown.Count -eq 0) '空远端直接询问'
    Assert-Push ($completed -and -not $opened.Count) '本地裸仓推送成功不用再次回车且不打开网页'
    $first = Invoke-FixtureGit $work @('rev-parse','HEAD')
    Assert-Push ((Invoke-FixtureGit $bare @('rev-parse','main')) -ceq $first) '真实空远端默认 main'
    Assert-Push ((Invoke-FixtureGit $work @('rev-parse','--abbrev-ref','@{upstream}')) -ceq 'origin/main') '设置上游'

    Invoke-FixtureGit $work @('update-ref','refs/remotes/origin/stale',$first)
    Invoke-FixtureAction $work @('', 'back', '', 'cancel')
    Assert-Push (-not $completed -and -not $opened.Count) '取消不沿用上次推送的成功状态'
    Assert-Push (($shown -join ';') -ceq 'main;main') '单分支也需单选，返回重新查询且不使用过期缓存'
    Invoke-FixtureAction $work @('', 'stale') '选择结果无效'
    Invoke-FixtureGit $bare @('branch','remote-only','main')
    Invoke-FixtureAction $work @('', 'remote-only') '同名本地分支'
    Assert-Push ($shown[0] -ceq 'main,remote-only') '实时查询多个远端分支'
    Assert-Push (-not (Invoke-FixtureGit $work @('branch','--list','remote-only'))) '不创建缺少的本地分支'

    # 在另一个工作树推送非检出分支，保留未提交内容及当前分支。
    $linked = Join-Path $root '关联工作树'
    Invoke-FixtureGit $work @('worktree','add','-q','-b','other',$linked)
    [IO.File]::WriteAllText((Join-Path $work 'README.md'),'new')
    Invoke-FixtureGit $work @('add','README.md')
    Invoke-FixtureGit $work @('update-index','--add','--cacheinfo',("160000,$first,child"))
    Invoke-FixtureGit $work @('commit','-qm','second')
    [IO.File]::WriteAllText((Join-Path $linked 'README.md'),'dirty')
    Invoke-FixtureGit $linked @('add','README.md')
    $index = Invoke-FixtureGit $linked @('write-tree')
    Invoke-FixtureGit $work @('remote','set-url','--add','--push','origin',$bare)
    Invoke-FixtureGit $work @('remote','set-url','--add','--push','origin',$mirror)
    Invoke-FixtureAction $linked @('', 'main')
    Assert-Push ($completed -and -not $opened.Count) '多目标推送不猜测仓库网页'
    $second = Invoke-FixtureGit $work @('rev-parse','main')
    Assert-Push ((Invoke-FixtureGit $bare @('rev-parse','main')) -ceq $second) '工作树指针支持推送同名非当前分支'
    Assert-Push ((Invoke-FixtureGit $mirror @('rev-parse','main')) -ceq $second) '尊重多推送地址'
    Assert-Push ((Invoke-FixtureGit $linked @('branch','--show-current')) -ceq 'other') '保留当前分支'
    Assert-Push ((Invoke-FixtureGit $linked @('write-tree')) -ceq $index) '保留暂存区'
    Assert-Push ((Invoke-FixtureGit $linked @('rev-parse','HEAD')) -ceq $first) '不创建提交'
    Assert-Push ([IO.File]::ReadAllText((Join-Path $linked 'README.md')) -ceq 'dirty') '保留工作区内容'

    # 仅改变临时仓库的推送地址，模拟失败后用户修改目标。
    $missingPush = Join-Path $root 'offline-push.git'
    Invoke-FixtureGit $work @('config','--replace-all','remote.origin.pushurl',$missingPush)
    & $module {
        param($Restore)
        $script:missing = $Restore
        $script:failures = @()
    } $missingPush
    Invoke-FixtureAction $work @('', 'main', '', '')
    Assert-Push ($completed -and $shown.Count -eq 1) '推送失败两次，成功前不重选分支'
    Assert-Push ((Invoke-FixtureGit $missingPush @('rev-parse','main')) -ceq $second) '恢复后推送原分支的同一提交'
    Invoke-FixtureGit $work @('config','remote.origin.pushurl',(Join-Path $root 'unavailable.git'))
    & $module {
        param($Directory,$Destination)
        $script:retryRepo = $Directory
        $script:redirect = $Destination
        function script:Request-JobsGitRetry {
            param($Action,$Failure)
            & $script:retryHandler $Action $Failure
            & git -C $script:retryRepo config remote.origin.pushurl $script:redirect
        }
    } $work $mirror
    Invoke-FixtureAction $work @('', 'main', '') '仓库或 origin 地址有变化'
    Assert-Push (-not $completed -and -not $opened.Count) '重试前目标变化立即停止'

    # 只把示例地址传给网页转换和确认函数。真实 Git 推送始终限制为本地文件。
    foreach ($sample in @(
            @('https://user:pwd@host.example:8443/team/repo.git/?key=hidden#part', 'https://host.example:8443/team/repo'),
            @('ssh://git@host.example:2222/team/repo.git', 'https://host.example/team/repo'),
            @('git@host.example:org/repo.git#part', 'https://host.example/org/repo'),
            @('http://user@host.example/team/repo', 'http://host.example/team/repo'))) {
        Assert-Push ((& $module { param($Url) Get-JobsPushPage $Url } $sample[0]) -ceq $sample[1]) '去凭据、查询、片段和 SSH 端口'
    }
    foreach ($bad in @('file:///repo.git','ext::bad','D:/repo.git','\\server\share\repo','https://host/../repo','https://host/.git','https://host/%2e%2e/repo')) {
        Assert-Push (-not (& $module { param($Url) Get-JobsPushPage $Url } $bad)) '不将本地或不安全地址转换为网页'
    }
    $decisions = & $module {
        $address = 'git@example.invalid:group/test.git'
        $original = [Console]::In
        $reader = [IO.StringReader]::new((' ', 'skip', '', '' -join [Environment]::NewLine))
        try {
            [Console]::SetIn($reader)
            Confirm-JobsOpenRemote ($address + [Environment]::NewLine + 'https://other.invalid/group/test.git')
            Confirm-JobsOpenRemote $address
            Confirm-JobsOpenRemote $address
            $script:opened.Count
            Confirm-JobsOpenRemote $address
            $script:opened.Count
            Confirm-JobsOpenRemote $address
            $script:opened.Count
            $script:opened -join ','
        } finally {
            [Console]::SetIn($original)
            $reader.Dispose()
        }
    }
    Assert-Push ($decisions[0] -eq 0) '多个网址不询问，空格和非空输入均跳过'
    Assert-Push ($decisions[1] -eq 1 -and $decisions[2] -eq 1) '仅全新空回车打开，EOF 不打开'
    Assert-Push ($decisions[3] -ceq 'https://example.invalid/group/test') '浏览器仅收到脱敏的仓库网页'

    $samples = & $module {
        $state = @{
            Files='10/10'; Interactive=$false; Pending=''; Last=''; Size='等待采样'; Speed='等待采样'; Objects=''
            Diagnostics=New-Object 'Collections.Generic.List[string]'
        }
        Update-JobsPushProgress $state ('Writing objects: 20% (2/10)' + [char]13 + 'Writing ob')
        $first = $state.Last
        Update-JobsPushProgress $state ('jects: 100% (10/10), 5.50 MiB | 2.75 MiB/s, done.' + [char]10)
        $safe = Get-JobsGitDiagnostic ('Empty reply from server https://user:Pwd@host/repo?secret=key' + [char]13 + 'Authorization: Bearer private')
        $second = $state.Last
        Update-JobsPushProgress $state ('Enumerating objects: 6, done.' + [char]10 + 'Writing objects: 33% (2/6)' + [char]13)
        $third = $state.Last
        $out = [IO.StringReader]::new('Uploading LFS objects: 50% (1/2), 8.2 MB | 4.1 MB/s' + [char]13)
        $err = [IO.StringReader]::new('remote: message without newline')
        try {
            Read-JobsPushStreams @{ StandardOutput=$out; StandardError=$err } $state
        } finally { $out.Dispose(); $err.Dispose() }
        return @($first,$second,$safe,$third,$state.Last,($state.Diagnostics -join ','))
    }
    Assert-Push ($samples[0] -match '2/10 20%.*等待采样') '缺少速率不虚报'
    Assert-Push ($samples[1] -match '10/10 等待远端确认.*5.50 MiB.*2.75 MiB/s' -and $samples[1] -notmatch '100%') 'CR、LF、半行及服务器确认前进度'
    Assert-Push ($samples[2] -match '请先核查远端分支' -and $samples[2] -notmatch 'Pwd|secret=key|private') '中断诊断隐藏凭据'
    Assert-Push ($samples[3] -match '2/6 33%.*Git 写入速率 等待采样' -and $samples[3] -notmatch 'MiB') '多推送地址重置传输采样'
    Assert-Push ($samples[4] -match 'LFS 对象 1/2 50%.*8.2 MB.*LFS 上传速率 4.1 MB/s') 'LFS 标准输出流单独计量'
    Assert-Push ($samples[5] -match 'message without newline') '另一条输出流保留尾行'
    $log = Get-ChildItem -LiteralPath (Join-Path $root 'Jobs/WindowsExtension/extensions/git-push/logs') -Filter '*.log' | Select-Object -First 1
    $record = [IO.File]::ReadAllText($log.FullName)
    Assert-Push ($record -match '已检查文件 1/1' -and $record -notmatch '已检查文件 2/2') 'gitlink 不计入文件总数'
    Assert-Push ($record -match '请先核查远端分支' -and $record -notmatch 'Pwd|secret=key|private|\x1b') '操作日志脱敏且无终端控制符'
    Write-Host "PASS GitPusher.Tests.ps1 ($checks assertions)"
} finally {
    if ($module) { Remove-Module $module }
    foreach ($name in $environment.Keys) {
        if ($null -eq $environment[$name]) { Remove-Item -LiteralPath ('Env:' + $name) -ErrorAction SilentlyContinue }
        else { [Environment]::SetEnvironmentVariable($name, $environment[$name], 'Process') }
    }
    Remove-Item -LiteralPath $root -Recurse -Force
}
