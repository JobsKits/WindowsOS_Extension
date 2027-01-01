# GitParent.Tests.ps1
# WindowsOS@Extension
# Created by Jobs on 2026年12月24日，星期四.
# 仅在临时工作树内操作，以预设回答验证登记、取消和冲突保护。不访问外部远端。
[CmdletBinding()]
param()
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
# JOBS_SOURCE_LAYOUT_ROOT_V1：支持同名源码包及平铺的测试目录。
$tests = if ((Split-Path -Leaf $PSScriptRoot) -eq 'GitParent.Tests.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot }
$modulePath = Join-Path (Split-Path -Parent $tests) '【WindowsOS】加入父仓库/Scripts/Action.psm1'
$root = Join-Path ([IO.Path]::GetTempPath()) ('JobsGitParent ' + [guid]::NewGuid().ToString('N'))
$createdRoot = $root
$checks = 0

function Assert-Parent {
    param([bool]$Ok, [string]$Reason)
    if (-not $Ok) { throw "FAIL $Reason" }
    $script:checks++
}

function Invoke-FixtureGit {
    param([string]$Path, [string[]]$Arguments)
    $result = & git -C $Path @Arguments
    if ($LASTEXITCODE -ne 0) { throw ('Fixture Git failed ' + $Arguments[0]) }
    return $result
}

function New-Fixture {
    param([string]$Relative, [string]$Url = '', [switch]$Empty)
    $path = Join-Path $root $Relative
    [void][IO.Directory]::CreateDirectory($path)
    Invoke-FixtureGit $path @('init','--quiet','--template=')
    if (-not $Empty) { Invoke-FixtureGit $path @('commit','--allow-empty','--quiet','-m','fixture') }
    if ($Url) { Invoke-FixtureGit $path @('remote','add','origin',$Url) }
    return $path
}

function Invoke-FixtureAction {
    param([string]$Directory, [string[]]$Answers = @(), [string]$Failure = '')
    $original = [Console]::In
    $lines = if ($Answers.Count) { ($Answers -join [Environment]::NewLine) + [Environment]::NewLine } else { '' }
    $reader = [IO.StringReader]::new($lines)
    $reason = ''
    try {
        [Console]::SetIn($reader)
        & $module { param($Path) Invoke-JobsFeature -Target ($Path + '|JobsPathEnd') } $Directory
    } catch {
        $reason = $_.Exception.Message
        if (-not $Failure) { throw }
    } finally {
        [Console]::SetIn($original)
        $reader.Dispose()
    }
    if ($Failure) { Assert-Parent ($reason -match $Failure) "期望 $Failure，实际 $reason" }
}

[void][IO.Directory]::CreateDirectory($root)
$before = @{}
$module = $null
try {
    $keys = @(Get-ChildItem Env: | Where-Object Name -like 'GIT_*' | ForEach-Object { $_.Name })
    foreach ($key in $keys + @('LOCALAPPDATA','GIT_CONFIG_GLOBAL','GIT_CONFIG_NOSYSTEM','GIT_ALLOW_PROTOCOL','GIT_INDEX_FILE')) {
        if ($before.ContainsKey($key)) { continue }
        $before[$key] = [Environment]::GetEnvironmentVariable($key)
        Remove-Item -LiteralPath ('Env:' + $key) -ErrorAction SilentlyContinue
    }
    $env:LOCALAPPDATA = $root
    $env:GIT_ALLOW_PROTOCOL = 'file'
    $env:GIT_CONFIG_GLOBAL = Join-Path $root 'fixture.config'
    $env:GIT_CONFIG_NOSYSTEM = '1'
    foreach ($setting in @(@('user.name','Fixture'), @('user.email','fixture@example.invalid'), @('init.defaultBranch','main'))) {
        Invoke-FixtureGit $root @('config','--global',$setting[0],$setting[1])
    }
    # MacOS 的 /var 可能是链接。按 Git 解析出的物理目录检查工作树。
    $canonical = New-Fixture 'canonical'
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) {
        $root = Split-Path -Parent (Invoke-FixtureGit $canonical @('rev-parse','--show-toplevel'))
    }
    $module = Import-Module $modulePath -PassThru -Force -DisableNameChecking
    & $module { function script:Invoke-JobsWindowsGitHealth { } }
    $url = 'https://example.invalid/team/package.git'
    $child = New-Fixture '单仓 [1]/子组件 & !' $url
    $parent = Split-Path -Parent $child
    foreach ($answer in @('','n','Y ',' yes',' ')) { Invoke-FixtureAction $child @($answer) '取消' }
    Invoke-FixtureAction $child @() '输入结束'
    Assert-Parent (-not [IO.Directory]::Exists((Join-Path $parent '.git'))) '拒绝或 EOF 不建父仓'
    $env:GIT_INDEX_FILE = Join-Path $root 'unexpected.index'
    Invoke-FixtureAction $child @('YeS')
    Assert-Parent ($env:GIT_INDEX_FILE -eq (Join-Path $root 'unexpected.index') -and -not [IO.File]::Exists($env:GIT_INDEX_FILE)) '恢复原索引环境'
    Assert-Parent (-not (Test-Path Env:GIT_DIR) -and $env:GIT_ALLOW_PROTOCOL -ceq 'file') '不残留定位变量或协议限制'
    Remove-Item Env:GIT_INDEX_FILE
    Assert-Parent ([IO.Directory]::Exists((Join-Path $parent '.git')) -and -not [IO.Directory]::Exists((Join-Path $root '.git'))) '只初始化直属上级'
    Assert-Parent ([IO.File]::Exists((Join-Path $child '.git'))) '标准子仓归集 Git 元数据'
    Assert-Parent ((Invoke-FixtureGit $parent @('config','--file','.gitmodules','submodule.子组件 & !.url')) -ceq $url) '无父仓远端保留完整地址'
    $pointer = Invoke-FixtureGit $parent @('rev-parse',':子组件 & !')
    Assert-Parent ($pointer -ceq (Invoke-FixtureGit $child @('rev-parse','HEAD'))) '父仓暂存当前子仓提交'
    Invoke-FixtureGit $child @('commit','--allow-empty','--quiet','-m','after')
    Invoke-FixtureAction $child
    Assert-Parent ((Invoke-FixtureGit $parent @('rev-parse',':子组件 & !')) -ceq $pointer) '二次点击不刷新原 gitlink'

    $outer = New-Fixture 'outer'
    $parent = New-Fixture 'outer/near' 'https://example.invalid/team/parent.git'
    $child = New-Fixture 'outer/near/deep/组件 [B]' $url
    $base = Invoke-FixtureGit $parent @('rev-parse','HEAD')
    [IO.File]::WriteAllText((Join-Path $parent 'staged'), '先暂存')
    Invoke-FixtureGit $parent @('add','staged')
    [IO.File]::AppendAllText((Join-Path $parent 'staged'), '未暂存')
    [IO.File]::WriteAllText((Join-Path $child 'draft'), '保留')
    Invoke-FixtureGit $child @('add','draft')
    [IO.File]::AppendAllText((Join-Path $child 'draft'), '未暂存')
    $staged = Invoke-FixtureGit $parent @('rev-parse',':staged')
    $draft = Invoke-FixtureGit $child @('rev-parse',':draft')
    Invoke-FixtureAction $child @('x',' ') '输入结束'
    Invoke-FixtureAction $child @('x',' ','')
    Assert-Parent (-not [IO.File]::Exists((Join-Path $outer '.gitmodules'))) '只登记最近父仓'
    Assert-Parent ((Invoke-FixtureGit $parent @('config','--file','.gitmodules','submodule.deep/组件 [B].url')) -ceq '../package.git') '同组织按真实仓名相对化'
    Assert-Parent ((Invoke-FixtureGit $child @('config','remote.origin.url')) -ceq $url) '不改子仓远端'
    Assert-Parent ((Invoke-FixtureGit $parent @('rev-parse','HEAD')) -ceq $base) '不自动提交'
    Assert-Parent ((Invoke-FixtureGit $parent @('rev-parse',':staged')) -ceq $staged) '保留父仓其它暂存项'
    Assert-Parent ((Invoke-FixtureGit $child @('rev-parse',':draft')) -ceq $draft -and [IO.File]::ReadAllText((Join-Path $child 'draft')) -ceq '保留未暂存') '保留子仓暂存及工作区内容'
    $modulesHash = (Get-FileHash -LiteralPath (Join-Path $parent '.gitmodules')).Hash
    $indexHash = (Get-FileHash -LiteralPath (Join-Path $parent '.git/index')).Hash
    $other = New-Fixture 'outer/near/other' 'ssh://git@other.invalid:2222/other.git'
    Invoke-FixtureAction $other @('')
    Assert-Parent ((Invoke-FixtureGit $parent @('config','--file','.gitmodules','submodule.other.url')) -ceq 'ssh://git@other.invalid:2222/other.git') '跨站保留 SSH 端口'
    Assert-Parent ((Invoke-FixtureGit $parent @('config','--file','.gitmodules','submodule.deep/组件 [B].url')) -ceq '../package.git') '连续登记保留已有暂存清单'
    $backups = @(Get-ChildItem -LiteralPath (Join-Path $parent '.git') -Directory -Filter 'JobsGitParent.*' | Where-Object { [IO.File]::Exists((Join-Path $_.FullName '.gitmodules')) })
    Assert-Parent ($backups.Count -eq 1 -and (Get-FileHash -LiteralPath (Join-Path $backups[0].FullName '.gitmodules')).Hash -ceq $modulesHash) '原清单备份'
    Assert-Parent ((Get-FileHash -LiteralPath (Join-Path $backups[0].FullName 'index')).Hash -ceq $indexHash) '原索引备份'
    [IO.File]::AppendAllText((Join-Path $parent '.gitmodules'), "# draft")
    Invoke-FixtureAction (New-Fixture 'outer/near/next' $url) @('') '未暂存修改'

    $bad = New-Fixture '坏标记/inside/leaf' $url
    [IO.File]::WriteAllText((Join-Path (Split-Path -Parent $bad) '.git'), 'gitdir: missing')
    Invoke-FixtureAction $bad @('y') '无效'
    $empty = New-Fixture 'empty/leaf' $url -Empty
    Invoke-FixtureAction $empty @('') '取消'
    Invoke-FixtureAction $empty @('是') '首次提交'
    $child = New-Fixture 'missing/leaf'
    Invoke-FixtureAction $child @('y','') '取消'
    Assert-Parent (-not [IO.Directory]::Exists((Join-Path $root 'missing/.git'))) '未提供 URL 不建仓'
    Invoke-FixtureAction $child @('是','https://token@example.invalid/repo.git','git@example.invalid:team/r.git')
    Assert-Parent ((Invoke-FixtureGit (Split-Path -Parent $child) @('config','--file','.gitmodules','submodule.leaf.url')) -ceq 'git@example.invalid:team/r.git') '拒绝含凭据的 URL'
    $child = New-Fixture 'ignored/leaf' $url
    $parent = Split-Path -Parent $child
    [IO.File]::WriteAllText((Join-Path $parent '.gitignore'), 'leaf/')
    Invoke-FixtureAction $child @('y') '忽略'
    Assert-Parent (-not [IO.Directory]::Exists((Join-Path $parent '.git'))) '不为被忽略目录初始化父仓'
    $parent = New-Fixture 'tracked'
    $directory = Join-Path $parent 'file'
    [void][IO.Directory]::CreateDirectory($directory)
    Invoke-FixtureAction $directory @('') '本层缺少'
    [IO.File]::WriteAllText((Join-Path $directory 'old'), '旧文件')
    Invoke-FixtureGit $parent @('add','file/old')
    Invoke-FixtureGit $parent @('commit','-qm','file')
    $child = New-Fixture 'tracked/file' $url
    Invoke-FixtureAction $child @('') '已经跟踪'
    Invoke-FixtureGit $parent @('rm','--quiet','--cached','file/old')
    Invoke-FixtureAction $child @('') '暂存变动'
    Assert-Parent (-not [IO.File]::Exists((Join-Path $parent '.gitmodules'))) '冲突路径不创建清单'
    $child = New-Fixture 'tracked/safe' $url
    [IO.File]::WriteAllText((Join-Path $parent '.git/index.lock'), 'fixture')
    Invoke-FixtureAction $child @('') 'index.lock'
    [IO.File]::Delete((Join-Path $parent '.git/index.lock'))
    [IO.File]::WriteAllText((Join-Path $parent '.gitmodules'), '# untouched')
    Invoke-FixtureAction $child @('') '未被跟踪'
    Assert-Parent ([IO.File]::ReadAllText((Join-Path $parent '.gitmodules')) -ceq '# untouched') '不覆盖未跟踪清单'
    $parent = New-Fixture 'worktrees'
    $same = Join-Path $parent 'same'
    Invoke-FixtureGit $parent @('worktree','add','--detach','-q',$same)
    Invoke-FixtureAction $same @('') '同一仓库'
    Assert-Parent (-not [IO.File]::Exists((Join-Path $parent '.gitmodules'))) '拒绝把自身工作树登记为子模块'
    $alt = New-Fixture 'worktrees/alt'
    Invoke-FixtureGit $alt @('remote','add','only','ssh://git@example.invalid:2222/ns/alt.git')
    $alternateFile = Join-Path $alt '.git/objects/info/alternates'
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $alternateFile))
    [IO.File]::WriteAllText($alternateFile, (Join-Path $same '../.git/objects'))
    Invoke-FixtureAction $alt @('')
    Assert-Parent ([IO.File]::Exists($alternateFile)) '共享对象目录不迁移'
    Assert-Parent ((Invoke-FixtureGit $parent @('config','--file','.gitmodules','submodule.alt.url')) -ceq 'ssh://git@example.invalid:2222/ns/alt.git') '缺少 origin 时使用唯一远端'
    $local = New-Fixture 'worktrees/local' $canonical
    [IO.File]::WriteAllText((Join-Path $parent '.gitmodules.lock'), 'busy')
    Invoke-FixtureAction $local @('') 'gitmodules.lock'
    Assert-Parent ([IO.File]::ReadAllText((Join-Path $parent '.gitmodules.lock')) -ceq 'busy' -and -not [IO.File]::Exists((Join-Path $parent '.git/index.lock'))) '不删除他人的清单锁并释放自己的索引锁'
    [IO.File]::Delete((Join-Path $parent '.gitmodules.lock'))
    Invoke-FixtureAction $local @('')
    Assert-Parent ((Invoke-FixtureGit $parent @('config','--file','.gitmodules','submodule.local.url')) -ceq $canonical) '绝对本地地址保留原值'
    $parent = New-Fixture 'routing' 'https://example.invalid/team/parent.git'
    Invoke-FixtureGit $parent @('remote','rename','origin','GitHub')
    foreach ($route in @('unset','origin','.','GitHub')) {
        $name = if ($route -eq '.') { 'self' } else { $route }
        if ($route -ne 'unset') { Invoke-FixtureGit $parent @('config','branch.main.remote',$route) }
        $child = New-Fixture "routing/$name" $url
        Invoke-FixtureAction $child @('')
        $expected = if ($route -ceq 'GitHub') { '../package.git' } else { $url }
        Assert-Parent ((Invoke-FixtureGit $parent @('config','--file','.gitmodules',"submodule.$name.url")) -ceq $expected) "上游 $route 登记地址"
        Assert-Parent ((Invoke-FixtureGit $parent @('config','--local',"submodule.$name.url")) -ceq $url) "上游 $route 实际解析地址"
    }
    Write-Host "PASS GitParent $checks"
} finally {
    if ($module) { Remove-Module $module }
    foreach ($key in $before.Keys) {
        if ($null -eq $before[$key]) { Remove-Item -LiteralPath ('Env:' + $key) -ErrorAction SilentlyContinue }
        else { [Environment]::SetEnvironmentVariable($key, $before[$key], 'Process') }
    }
    Remove-Item -LiteralPath $createdRoot -Recurse -Force
}
