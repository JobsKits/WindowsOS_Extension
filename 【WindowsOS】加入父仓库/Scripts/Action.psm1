# Action.psm1
# JobsGitParent
# Created by Jobs on 2026年12月24日，星期四.
# 把选中的工作树登记为最近父仓的子模块。新建父仓必须另获明确同意。

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'Common.psm1') -DisableNameChecking
Import-Module (Join-Path $PSScriptRoot 'GitHealth.psm1') -DisableNameChecking -ErrorAction Stop

function Write-JobsActionLine {
    param([string]$Text, [ValidateSet('Red','Green','Url')][string]$Style = 'Green', [switch]$Prompt)
    $environment = [Environment]::GetEnvironmentVariables('Process')
    $plain = $Host.Name -ne 'ConsoleHost' -or [Console]::IsInputRedirected -or [Console]::IsOutputRedirected -or
        [Console]::IsErrorRedirected -or $environment.Contains('NO_COLOR') -or $env:TERM -ieq 'dumb' -or
        $env:PLAIN_OUTPUT -eq '1' -or $env:IS_SOURCETREE_RUNTIME -eq '1' -or @($environment.Keys -match '^SOURCE_?TREE').Count -gt 0
    $vt = $Host.UI.PSObject.Properties['SupportsVirtualTerminal']
    if ($plain) {
        Write-Host $Text -NoNewline:$Prompt
    } elseif ($null -ne $vt -and $vt.Value) {
        $code = @{ Green = '1;32'; Red = '1;31'; Url = '32;4' }[$Style]
        $escape = [string][char]27
        [Console]::Write($escape + '[' + $code + 'm' + $Text + $escape + '[0m')
        if (-not $Prompt) { [Console]::WriteLine() }
    } else {
        $color = if ($Style -eq 'Red') { 'Red' } else { 'Green' }
        Write-Host $Text -ForegroundColor $color -NoNewline:$Prompt
    }
}

function Read-JobsGitLine {
    param([string]$Prompt)
    Write-JobsActionLine $Prompt Red -Prompt
    $answer = [Console]::ReadLine()
    if ($null -eq $answer) { throw [OperationCanceledException]::new('输入结束，已取消。') }
    return $answer
}

# Git 诊断可能含凭据，错误只报告受控操作名和退出码。
function Invoke-ParentGit {
    param([string]$Root, [string[]]$Arguments, [string]$Failure = 'Git 检查失败。', [switch]$Probe)
    # 用本包内的普通文件阻止本轮 Git 操作触发项目钩子，不改写用户配置。
    $options = @('-c','core.fsmonitor=false','-c',"core.hooksPath=$PSCommandPath",'-c','submodule.recurse=false','-c','core.quotepath=false')
    $result = Invoke-JobsProcess -FilePath $script:Git -WorkingDirectory $Root -Arguments ($options + $Arguments) -TimeoutSeconds 180
    if ($Probe) { return $result }
    if ($result.ExitCode -ne 0) { throw "$Failure（Git 退出码 $($result.ExitCode)）" }
    return $result.StdOut.TrimEnd([char]13, [char]10)
}

function Get-PlainEntry {
    param([string]$Path)
    try { $attributes = [IO.File]::GetAttributes($Path) }
    catch [IO.FileNotFoundException] { return }
    catch [IO.DirectoryNotFoundException] { return }
    if ($attributes -band [IO.FileAttributes]::ReparsePoint) { throw "不处理链接或重解析点 $Path" }
    return Get-Item -LiteralPath $Path -Force
}

function Get-WorkTree {
    param([string]$Root)
    $marker = Get-PlainEntry (Join-Path $Root '.git')
    if (-not $marker) { throw "本层缺少 .git，已停止。$Root" }
    $info = (Invoke-ParentGit $Root @('rev-parse','--show-toplevel','--absolute-git-dir','--git-common-dir','--show-object-format') '工作树或 .git 无效。') -split '\r?\n'
    if ($info.Count -ne 4 -or [IO.Path]::GetFullPath($info[0]) -ne $Root -or $info[3] -notin @('sha1','sha256')) {
        throw "无法确认本层工作树根目录 $Root"
    }
    $metadata = [IO.Path]::GetFullPath($info[1])
    $common = $info[2]
    if (-not [IO.Path]::IsPathRooted($common)) { $common = Join-Path $Root $common }
    $common = [IO.Path]::GetFullPath($common)
    foreach ($path in @($metadata,$common) | Select-Object -Unique) {
        if (-not (Get-PlainEntry $path)) { throw 'Git 元数据不存在。' }
    }
    if ($marker.PSIsContainer -and $metadata -ne $marker.FullName) { throw 'Git 目录与工作树不一致。' }
    return @{ Root = $Root; GitDir = $metadata; Common = $common; Format = $info[3]
        IsDirectory = $marker.PSIsContainer; Created = $marker.CreationTimeUtc.Ticks }
}

# 遇到坏标记立即报错，不越过本层向更外的仓库登记。
function Find-OuterTree {
    param([IO.DirectoryInfo]$Directory)
    for ($candidate = $Directory.Parent; $candidate; $candidate = $candidate.Parent) {
        if ($candidate.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw '上级目录为重解析点。' }
        $path = $candidate.FullName
        if (Get-PlainEntry (Join-Path $path '.git')) { return Get-WorkTree $path }
        if ([IO.File]::Exists((Join-Path $path 'HEAD')) -and [IO.Directory]::Exists((Join-Path $path 'objects'))) {
            throw '不能在裸仓或 Git 元数据目录内创建父仓。'
        }
    }
}

function Get-RepositoryUrl {
    param([string]$Root)
    $names = @((Invoke-ParentGit $Root @('remote')) -split '\r?\n' | Where-Object { $_ })
    if ('origin' -cin $names) { $name = 'origin' }
    elseif ($names.Count -eq 1) { $name = $names[0] }
    else { return }
    # 只读取原始克隆 URL，不保存 insteadOf 展开的凭据或推送专用地址。
    $result = Invoke-ParentGit $Root @('config','--local','--null','--get-all',"remote.$name.url") -Probe
    if ($result.ExitCode -eq 0 -and $result.StdOut -cmatch '^([^\x00]+)\x00$') {
        return @{ Url = $Matches[1]; Name = $name; Single = $names.Count -eq 1 }
    }
}

function Test-CloneUrl {
    param([string]$Url)
    if ([string]::IsNullOrWhiteSpace($Url) -or $Url -match '[\p{Cc}\p{Zl}\p{Zp}?#]' -or $Url.Trim() -cne $Url) { return $false }
    if ($Url -match '^(?:[A-Za-z]:[\\/]|/(?!/))') { return $true }
    if ($Url -match '[\s\\]|::|(?:^|/)\.{1,2}(?:/|$)|^-') { return $false }
    return $Url -match '^(?:(?:(?:https?|git)://|ssh://(?:[\w.-]+@)?)[\w.-]+(?::[0-9]+)?/|(?:[\w.-]+@)?[\w.-]+:)[^/@:][^@]*$'
}

function Get-ModuleUrl {
    param($Source, $Parent)
    if (-not $Source -or -not (Test-CloneUrl $Source.Url)) {
        while ($true) {
            $url = Read-JobsGitLine '没有唯一可用的克隆地址。请输入无凭据的 HTTPS、SSH 或本地绝对路径，直接回车取消。'
            if (-not $url.Length) { throw [OperationCanceledException]::new('未提供地址，已取消。') }
            if (Test-CloneUrl $url) { return $url }
            Write-Host '地址不可用，请去掉凭据、查询参数和片段后重试。'
        }
    }
    if ($Parent -and $Source.Single -and $Source.Url -cmatch '^((?:(?:https?|ssh|git)://[^/]+/|(?:[\w.-]+@)?[\w.-]+:).+/)([^/]+?)/?$') {
        $prefix = $Matches[1]
        $name = $Matches[2]
        $remote = Get-RepositoryUrl $Parent.Root
        if ($remote -and $remote.Single -and (Test-CloneUrl $remote.Url) -and
            $remote.Url -cmatch '^(.+/)([^/]+?)/?$' -and $Matches[1] -ceq $prefix -and $Matches[2] -cne $name) {
            # init 按父仓当前分支选择远端。指向本地或失效的远端时，相对地址会被解析为磁盘路径。
            $branch = Invoke-ParentGit $Parent.Root @('symbolic-ref','--quiet','HEAD') -Probe
            $default = 'origin'
            if ($branch.ExitCode -eq 0 -and $branch.StdOut.TrimEnd() -cmatch '^refs/heads/(.+)$') {
                $tracking = Invoke-ParentGit $Parent.Root @('config','--get',"branch.$($Matches[1]).remote") -Probe
                if ($tracking.ExitCode -eq 0) { $default = $tracking.StdOut.TrimEnd() }
                elseif ($tracking.ExitCode -ne 1) { return $Source.Url }
            } elseif ($branch.ExitCode -ne 1) { return $Source.Url }
            if ($default -ceq $remote.Name) { return "../$name" }
        }
    }
    return $Source.Url
}

function Assert-NotIgnored {
    param([string]$Root, [string]$Relative, [string[]]$Options = @())
    foreach ($path in @('.gitmodules',$Relative)) {
        $ignored = Invoke-ParentGit $Root ($Options + @('check-ignore','-q','--',$path)) -Probe
        if ($ignored.ExitCode -eq 0) { throw "父仓忽略了 $path，未强制添加。" }
        if ($ignored.ExitCode -ne 1) { throw "无法核对 $path 的忽略规则。" }
    }
}

# 候选仓先在同一卷初始化并核对上级目录的忽略规则，移动 .git 时不覆盖并发新仓。
function New-OuterTree {
    param($Child, [string]$Root, [string]$Relative)
    if (-not [IO.Directory]::GetParent($Root) -or $Root -eq $HOME) { throw '不能在盘根或用户主目录初始化父仓。' }
    if ((Get-PlainEntry (Join-Path $Root '.gitmodules')) -or (Get-PlainEntry (Join-Path $Root '.gitmodules.lock'))) {
        throw '上级目录已有 .gitmodules 或锁文件，请先处理。'
    }
    $temporary = Join-Path $Root ('.jobs-parent-' + [guid]::NewGuid().ToString('N'))
    $gitDir = Join-Path $temporary '.git'
    [void][IO.Directory]::CreateDirectory($temporary)
    try {
        [void](Invoke-ParentGit $temporary @('init','-q','--template=',"--object-format=$($Child.Format)") '无法初始化父仓。')
        Assert-NotIgnored $Root $Relative @("--git-dir=$gitDir","--work-tree=$Root")
        if (Find-OuterTree ([IO.DirectoryInfo]$Child.Root)) { throw '上层仓库已变化，请重新运行。' }
        [IO.Directory]::Move($gitDir, (Join-Path $Root '.git'))
        Write-JobsActionLine "已初始化父仓 $Root"
    } finally {
        if ([IO.Directory]::Exists($gitDir)) { [IO.Directory]::Delete($gitDir, $true) }
        [IO.Directory]::Delete($temporary)
    }
    return Get-WorkTree $Root
}

function Test-Registration {
    param($Parent, [string]$Relative)
    $root = $Parent.Root
    $file = Get-PlainEntry (Join-Path $root '.gitmodules')
    $entries = Invoke-ParentGit $root @('--literal-pathspecs','ls-files','--stage','-z','--',$Relative)
    $paths = @()
    $names = @{}
    if ($file) {
        if ($file.PSIsContainer) { throw '.gitmodules 必须是普通文件。' }
        $config = Invoke-ParentGit $root @('config','--no-includes','--null','--file','.gitmodules','--list') '.gitmodules 无法解析。'
        foreach ($line in $config.Split([char]0)) {
            if ($line -match '^submodule\.(.+)\.([^.\n]+)\n(.*)$') {
                $name = $Matches[1]
                $key = $Matches[2]
                $value = $Matches[3]
                if (-not $names.ContainsKey($name)) { $names[$name] = @{} }
                $names[$name][$key] = $value
                if ($key -eq 'path' -and $value.TrimEnd('/') -eq $Relative) { $paths += $name }
            }
        }
    }
    if ($entries -or $paths.Count) {
        if ($entries -cmatch '^160000 [0-9a-f]+ 0\t([^\x00]+)\x00$' -and $Matches[1] -ceq $Relative -and
            $paths.Count -eq 1 -and $names[$paths[0]].url) { return $true }
        throw '父仓已经跟踪目标路径下的文件，或子模块登记不完整。请先核对 .gitmodules 和索引。'
    }
    if ($names.ContainsKey($Relative)) { throw '同名子模块已存在，请核对 .gitmodules。' }
    return $false
}

function Assert-RepositoryReady {
    param($Repository)
    foreach ($name in @('index.lock','HEAD.lock','MERGE_HEAD','CHERRY_PICK_HEAD','REVERT_HEAD','rebase-apply','rebase-merge','sequencer')) {
        if (Get-PlainEntry (Join-Path $Repository.GitDir $name)) { throw "仓库操作尚未结束，请检查 $name。" }
    }
    if (Get-PlainEntry (Join-Path $Repository.Common 'config.lock')) { throw '仓库配置已锁定。' }
    if (Invoke-ParentGit $Repository.Root @('ls-files','--unmerged')) { throw '仓库索引有未解决的冲突。' }
}

function Assert-CanRegister {
    param($Child, $Parent, [string]$Relative)
    if ($Parent.Format -ne $Child.Format -or $Parent.Common -eq $Child.Common) { throw '父子仓共用元数据或对象格式不同，不能登记。' }
    $root = $Parent.Root
    $manifest = Join-Path $root '.gitmodules'
    $index = Invoke-ParentGit $root @('ls-files','--stage','--','.gitmodules')
    if ($index) {
        if ($index -notmatch '^100644 ([a-f0-9]+) 0\t\.gitmodules$' -or -not [IO.File]::Exists($manifest)) {
            throw '.gitmodules 已删除或索引异常。'
        }
        $blob = $Matches[1]
        if ((Invoke-ParentGit $root @('ls-files','-v','--','.gitmodules')) -cne 'H .gitmodules' -or
            (Invoke-ParentGit $root @('hash-object','--path=.gitmodules','--','.gitmodules')) -cne $blob) {
            throw '.gitmodules 存在未暂存修改或特殊索引标志，已保留。'
        }
    } elseif ([IO.File]::Exists($manifest) -or (Invoke-ParentGit $root @('diff','--cached','--name-only','--','.gitmodules'))) {
        throw '.gitmodules 未被跟踪或已暂存删除。'
    }
    if (Invoke-ParentGit $root @('--literal-pathspecs','diff','--cached','--name-only','--',$Relative)) {
        throw '目标路径有暂存变动，请先处理。'
    }
    Assert-NotIgnored $root $Relative
    $existing = Invoke-ParentGit $root @('config','--local','--get',"submodule.$Relative.url") -Probe
    if ($existing.ExitCode -ne 1) { throw '本地子模块配置有冲突，请先核对父仓配置。' }
    $path = $Parent.Common
    foreach ($component in @('modules') + $Relative.Split('/')) {
        $path = Join-Path $path $component
        if ((Get-PlainEntry $path) -and -not [IO.Directory]::Exists($path)) { throw '子模块元数据位置异常。' }
    }
    if ([IO.Directory]::Exists($path)) { throw '子模块元数据目标已存在，未覆盖。' }
}

# 在同目录的 Git 锁中准备完整文件，替换时原件保留到本次备份中。
function Publish-RegistrationFile {
    param($Stream, [string]$Source, [string]$Target, [string]$Backup, [bool]$Exists)
    $file = [IO.File]::OpenRead($Source)
    try { $file.CopyTo($Stream) }
    finally { $file.Dispose() }
    $Stream.Dispose()
    if ($Exists) { [IO.File]::Replace($Stream.Name, $Target, $Backup) }
    else { [IO.File]::Move($Stream.Name, $Target) }
}

function Add-GitLink {
    param($Child, $Parent, [string]$Relative, [string]$Commit, [string]$Url)
    $root = $Parent.Root
    $manifest = Join-Path $root '.gitmodules'
    $index = Join-Path $Parent.GitDir 'index'
    $indexLock = [IO.File]::Open("$index.lock", [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
    $moduleLock = $null
    try {
        $moduleLock = [IO.File]::Open("$manifest.lock", [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
        if (Test-Registration $Parent $Relative) { throw '子仓已由其他操作登记，请核对父仓。' }
        Assert-CanRegister $Child $Parent $Relative
        $hasIndex = [bool](Get-PlainEntry $index)
        $hasModules = [bool](Get-PlainEntry $manifest)
        $backup = Join-Path $Parent.GitDir ('JobsGitParent.' + [guid]::NewGuid().ToString('N'))
        [void][IO.Directory]::CreateDirectory($backup)
        Write-Host "登记前备份 $backup"
        $next = Join-Path $backup 'next'
        $plan = Join-Path $backup 'plan'
        if ($hasIndex) { [IO.File]::Copy($index, $next) }
        if ($hasModules) {
            [IO.File]::Copy($manifest, $plan)
            $original = (Get-FileHash -LiteralPath $plan -Algorithm SHA256).Hash
        }
        $prefix = "submodule.$Relative"
        [void](Invoke-ParentGit $root @('config','--file',$plan,"$prefix.path",$Relative) '无法写入子模块路径。')
        [void](Invoke-ParentGit $root @('config','--file',$plan,"$prefix.url",$Url) '无法写入子模块地址。')
        $blob = Invoke-ParentGit $root @('hash-object','-w','--path=.gitmodules','--',$plan) '无法保存 .gitmodules 对象。'
        # 在原索引副本中一次写入两项，失败时真实清单及索引均未改变。
        $env:GIT_INDEX_FILE = $next
        try {
            [void](Invoke-ParentGit $root @('update-index','--add','--cacheinfo',"100644,$blob,.gitmodules",
                '--cacheinfo',"160000,$Commit,$Relative") '暂存子模块失败。')
        } finally { Remove-Item Env:GIT_INDEX_FILE }
        if ($hasModules -and (-not (Get-PlainEntry $manifest) -or (Get-FileHash -LiteralPath $manifest -Algorithm SHA256).Hash -cne $original)) {
            throw '.gitmodules 已发生变化，请重新运行。'
        }
        Publish-RegistrationFile $moduleLock $plan $manifest (Join-Path $backup '.gitmodules') $hasModules
        $moduleLock = $null
        try {
            Publish-RegistrationFile $indexLock $next $index (Join-Path $backup 'index') $hasIndex
            $indexLock = $null
        } catch { throw "清单已更新，写入父仓索引失败。请检查备份 $backup" }
        [IO.File]::Delete($next)
        [IO.File]::Delete($plan)
    } finally {
        foreach ($lock in @($indexLock, $moduleLock)) {
            if ($lock) {
                $lock.Dispose()
                [IO.File]::Delete($lock.Name)
            }
        }
    }
}

function Complete-Registration {
    param($Child, $Parent, [string]$Relative, [string]$Commit, [string]$ExpectedUrl)
    $root = $Parent.Root
    if (-not (Test-Registration $Parent $Relative) -or (Invoke-ParentGit $root @('rev-parse','--verify',":$Relative")) -cne $Commit) {
        throw '暂存结果核对失败，请检查父仓索引。'
    }
    [void](Invoke-ParentGit $root @('--literal-pathspecs','submodule','init','--',$Relative) '已经暂存，子模块初始化失败，请检查父仓配置。')
    $actual = Invoke-ParentGit $root @('config','--local','--get',"submodule.$Relative.url")
    if (-not $actual -or $actual.TrimEnd('/') -cne $ExpectedUrl.TrimEnd('/')) {
        throw '已经暂存，父仓解析出的克隆地址与子仓来源不符，请核对父仓远端设置。'
    }
    # absorbgitdirs 会递归处理后代，不替链接工作树、共享元数据或下级仓做迁移。
    if ($Child.IsDirectory -and $Child.GitDir -eq $Child.Common -and $Parent.GitDir -eq $Parent.Common -and
        -not (Get-PlainEntry (Join-Path $Child.Common 'worktrees')) -and
        -not (Get-PlainEntry (Join-Path $Child.Common 'objects/info/alternates')) -and
        -not (Get-PlainEntry (Join-Path $Child.Root '.gitmodules')) -and
        -not (Invoke-ParentGit $Child.Root @('ls-files','--stage','--','.gitmodules'))) {
        [void](Invoke-ParentGit $root @('--literal-pathspecs','submodule','absorbgitdirs','--',$Relative) '已经暂存并初始化，元数据归集失败，请检查父子仓。')
        $after = Get-WorkTree $Child.Root
        if ($after.IsDirectory -or $after.GitDir -ne (Join-Path $Parent.GitDir "modules/$Relative")) {
            throw '已经暂存，请核对子仓元数据位置。'
        }
    } else {
        Write-Host '保留当前 Git 元数据布局，未迁移关联工作树或下级子模块。'
    }
    $super = Invoke-ParentGit $Child.Root @('rev-parse','--show-superproject-working-tree')
    if (-not $super -or [IO.Path]::GetFullPath($super) -ne $root -or
        (Invoke-ParentGit $Child.Root @('rev-parse','--verify','HEAD^{commit}')) -cne $Commit) {
        throw '登记后核验未通过，请检查子仓提交、父仓配置及索引。'
    }
    Write-JobsActionLine "已加入父仓库并暂存 .gitmodules 和 $Relative 的提交 $Commit。"
    Write-JobsLog '加入父仓库完成，已暂存子模块，没有提交或推送。'
}

function Invoke-JobsGitAction {
    param([IO.DirectoryInfo]$Directory)
    $child = Get-WorkTree $Directory.FullName
    $parent = Find-OuterTree $Directory
    $root = if ($parent) { $parent.Root } else { $Directory.Parent.FullName }
    $relative = $child.Root.Substring($root.TrimEnd('\','/').Length + 1).Replace('\','/')
    if (-not $relative -or $relative -match '^[-:]|^\.gitmodules(?:/|$)|[\p{Cc}\p{Zl}\p{Zp}]') { throw '子模块路径无效。' }
    $parentCreated = [IO.Directory]::GetCreationTimeUtc($root)
    if ($parent -and $parent.Common -eq $child.Common) { throw '不能把同一仓库的工作树登记为自己的子模块。' }
    Write-JobsActionLine "子仓路径 $($child.Root)"
    Write-JobsActionLine "父仓目录 $root"
    if ($parent -and (Test-Registration $parent $relative)) {
        Write-JobsActionLine '该仓库已登记，保留父仓中原有的子模块指针。'
        return
    }
    $head = Invoke-ParentGit $child.Root @('rev-parse','--verify','--quiet','HEAD^{commit}') -Probe
    $commit = $head.StdOut.Trim()
    $source = Get-RepositoryUrl $child.Root
    if ($commit) { Write-JobsActionLine "子仓提交 $commit" }
    $url = $null
    if ($source -and (Test-CloneUrl $source.Url)) {
        $url = Get-ModuleUrl $source $parent
        Write-JobsActionLine $source.Url Url
    }
    if ($parent) {
        do { $answer = Read-JobsGitLine '按回车加入父仓库，Ctrl+C 取消。' } until ($answer.Length -eq 0)
    } else {
        $answer = Read-JobsGitLine '未找到父仓库。是否将上述直属上级初始化为父仓并加入？输入 y、yes（不区分大小写）或“是”，默认否。'
        if ($answer -notmatch '^(?:y|yes|是)$') { throw [OperationCanceledException]::new('已取消，未创建父仓。') }
    }
    if ($head.ExitCode -ne 0 -or -not $commit) { throw '子仓需要有效提交，请先完成首次提交。' }
    if (-not $url) { $url = Get-ModuleUrl $source $parent }

    # 复核确认前的两个工作树和读取到的来源，不因等待期间的目录变化改变写入目标。
    $current = Get-WorkTree $child.Root
    $outer = Find-OuterTree $Directory
    $remote = Get-RepositoryUrl $child.Root
    if ([IO.Directory]::GetCreationTimeUtc($root) -ne $parentCreated -or $current.GitDir -ne $child.GitDir -or
        $current.Common -ne $child.Common -or $current.Created -ne $child.Created -or
        (Invoke-ParentGit $child.Root @('rev-parse','--verify','HEAD^{commit}')) -cne $commit -or
        [bool]$source -ne [bool]$remote -or ($source -and ($remote.Url -cne $source.Url -or $remote.Single -ne $source.Single)) -or
        ($source -and (Test-CloneUrl $source.Url) -and (Get-ModuleUrl $remote $outer) -cne $url) -or
        [bool]$parent -ne [bool]$outer -or ($parent -and ($parent.Root -ne $outer.Root -or
        $parent.GitDir -ne $outer.GitDir -or $parent.Common -ne $outer.Common -or $parent.Created -ne $outer.Created))) {
        throw '等待期间仓库或克隆地址发生变化，已停止。'
    }
    Assert-RepositoryReady $child
    if (-not $parent) { $parent = New-OuterTree $child $root $relative }
    Assert-RepositoryReady $parent
    Add-GitLink $child $parent $relative $commit $url
    $expectedUrl = if ($url.StartsWith('../')) { $source.Url } else { $url }
    Complete-Registration $child $parent $relative $commit $expectedUrl
}

function Invoke-JobsFeature {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Target)
    $title = $env:JOBS_CONTEXT_MENU_TITLE
    if ([string]::IsNullOrWhiteSpace($title) -or $title -match '[\p{Cc}\p{Zl}\p{Zp}]') { $title = '🪆 加入父仓库' }
    Write-JobsActionLine $title
    Write-JobsActionLine '将当前仓库作为子模块加入最近的父仓，暂存 .gitmodules 和当前提交。条件允许时归集子仓 Git 元数据。'
    Write-JobsActionLine '先联网检查 Git 版本，按需安装或升级。登记保留未提交内容，不访问仓库远端、不提交、不推送。Ctrl+C 取消。'
    Write-JobsActionLine ('操作日志保存在 ' + (Join-Path (Get-JobsInstallRoot) 'logs'))
    $directory = Get-PlainEntry (Resolve-JobsTarget -Target $Target)
    if (-not $directory.PSIsContainer -or -not $directory.Parent -or $directory.FullName -match '(?:^|[\\/])\.git(?:[\\/]|$)|[\p{Cc}\p{Zl}\p{Zp}]') {
        throw '请选择有效 Git 工作树根文件夹。'
    }
    Invoke-JobsWindowsGitHealth
    $script:Git = Find-JobsExecutable -Name 'git.exe' -Candidates @('git')
    if (-not $script:Git) { throw 'Git 体检后无法定位 git.exe，已停止。' }

    $saved = @{}
    try {
        foreach ($name in @('GIT_DIR','GIT_WORK_TREE','GIT_COMMON_DIR','GIT_INDEX_FILE','GIT_OBJECT_DIRECTORY','GIT_ALTERNATE_OBJECT_DIRECTORIES',
            'GIT_NAMESPACE','GIT_PREFIX','GIT_SHALLOW_FILE','GIT_LITERAL_PATHSPECS','GIT_GLOB_PATHSPECS','GIT_NOGLOB_PATHSPECS','GIT_ICASE_PATHSPECS',
            'GIT_ALLOW_PROTOCOL','GIT_OPTIONAL_LOCKS','GIT_CONFIG','GIT_CONFIG_COUNT','GIT_CONFIG_PARAMETERS','GIT_NO_LAZY_FETCH','GIT_QUARANTINE_PATH')) {
            $saved[$name] = [Environment]::GetEnvironmentVariable($name)
            Remove-Item -LiteralPath ('Env:' + $name) -ErrorAction SilentlyContinue
        }
        $env:GIT_ALLOW_PROTOCOL = 'none'
        $env:GIT_NO_LAZY_FETCH = '1'
        $env:GIT_OPTIONAL_LOCKS = '0'
        Invoke-JobsGitAction $directory
    } finally {
        foreach ($name in $saved.Keys) {
            if ($null -eq $saved[$name]) { Remove-Item -LiteralPath ('Env:' + $name) -ErrorAction SilentlyContinue }
            else { [Environment]::SetEnvironmentVariable($name, $saved[$name], 'Process') }
        }
    }
}

Export-ModuleMember -Function Invoke-JobsFeature
