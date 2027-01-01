# GitOperations.Tests.ps1 | WindowsOS@Extension
# Created by Jobs on 2026年12月22日，星期二.
# 测试只写临时工作树与本地裸仓。gh、浏览器和剪贴板均为测试替身。
[CmdletBinding()]
param()
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
# JOBS_SOURCE_LAYOUT_ROOT_V1：兼容源码和独立夹具。
$tests = if ((Split-Path -Leaf $PSScriptRoot) -eq 'GitOperations.Tests.ps1') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot }
$base = Split-Path -Parent $tests
$root = Join-Path ([IO.Path]::GetTempPath()) ('Jobs Git Operations ' + [guid]::NewGuid().ToString('N'))
$repo = Join-Path $root 'Sample'
$bare = Join-Path $root 'origin.git'
$checks = 0
$environment = @{}
function Assert-Operation {
    param([bool]$Value,[string]$Reason)
    if (-not $Value) { throw "检验失败 $Reason" }
    $script:checks++
}
function Invoke-Fixture {
    param([string[]]$Arguments,[string]$Directory=$repo)
    $out = & git -C $Directory @Arguments
    if ($LASTEXITCODE) { throw "临时仓库操作失败 $($Arguments[0])" }
    return $out
}
function Start-Operation {
    param([string]$Id,[string]$Message,[switch]$Retry,[switch]$SkipPush)
    $module = Import-Module (Join-Path $packages[$Id].PackagePath 'Scripts/Action.psm1') -DisableNameChecking -Force -PassThru
    & $module { function script:Invoke-JobsWindowsGitHealth { } }
    try {
        & $module {
            param($Target,$Answer,$Fail,$Skip)
            $script:skipPush = $Skip
            $script:answer = $Answer
            $script:attempt = 0
            function Confirm-JobsScriptStart { param($Lines) return $true }
            function Clear-JobsGitPendingKeys {}
            function Read-JobsGitLine {
                param($Prompt)
                if ($Prompt -match '是否推送') { if ($script:skipPush) { return 'n' }; return '' }
                return $script:answer
            }
            function Confirm-JobsOpenRemote { param($Address) }
            if ($Fail) {
                $script:original = (Get-Command Invoke-JobsPushAttempt).ScriptBlock
                function Invoke-JobsPushAttempt {
                    $script:attempt++
                    if ($script:attempt -eq 1) { return '模拟断线' }
                    & $script:original @args
                }
                function Request-JobsGitRetry { param($Action,$Failure) }
            }
            Invoke-JobsFeature $Target
            if ($Fail -and $script:attempt -ne 2) { throw '推送没有按预期重试一次。' }
        } $sub $Message ([bool]$Retry) ([bool]$SkipPush)
    } finally { Remove-Module $module }
}
function Test-Remote {
    param([string]$Id,[string[]]$Lines,[string]$Expected,[switch]$InvalidReceipt)
    $module = Import-Module (Join-Path $packages[$Id].PackagePath 'Scripts/Action.psm1') -DisableNameChecking -Force -PassThru
    & $module { function script:Invoke-JobsWindowsGitHealth { } }
    try {
        $result = & $module {
            param($Target,$Queue,$Bad)
            $script:pending = New-Object Collections.Queue
            foreach ($item in $Queue) { $script:pending.Enqueue($item) }
            $script:result = ''
            $script:badReceipt = $Bad
            $script:launched = $false
            function Read-JobsGitLine { param($Prompt) return $script:pending.Dequeue() }
            function Clear-JobsGitPendingKeys {}
            function Start-JobsGitRemoteSelector { param($Directory) $script:launched = $true }
            function Start-Process { param($FilePath) $script:result = $FilePath }
            function Set-Clipboard { param($Value) $script:result = $Value }
            function Find-JobsExecutable {
                param($Name,$Candidates)
                if ($Name -like 'gh*') { return 'SIMULATED_GITHUB' }
                return (Get-Command git -CommandType Application | Select-Object -First 1).Source
            }
            function Invoke-JobsProcess {
                param($FilePath,$Arguments,$WorkingDirectory,$TimeoutSeconds=30)
                if ($FilePath -ne 'SIMULATED_GITHUB') {
                    return Common\Invoke-JobsProcess $FilePath $Arguments $WorkingDirectory
                }
                if ($Arguments -contains 'user') { return @{ExitCode=0;StdOut='SampleUser'} }
                if ($Arguments -notcontains 'private=false' -or $Arguments -notcontains 'auto_init=false' -or $Arguments -notcontains 'name=Sample') {
                    throw '预期创建以工作树命名的公开空仓库。'
                }
                $url = 'https://github.com/SampleUser/Sample'
                $json = @{private=$script:badReceipt;visibility='public';html_url=$url;clone_url=$url+'.git'} | ConvertTo-Json
                return @{ExitCode=0;StdOut=$json}
            }
            Invoke-JobsFeature $Target
            if (-not $script:launched -or $script:result) { throw '缺少远端时应转交终端。' }
            try { Invoke-JobsFeature $Target -Interactive }
            catch { if (-not $Bad -or $_.Exception.Message -notmatch '公开状态') { throw } }
            return $script:result
        } $sub $Lines ([bool]$InvalidReceipt)
        Assert-Operation ($result -ceq $Expected) "$Id 补齐地址后恢复原动作"
        if ($Expected) {
            $url = Invoke-Fixture @('remote','get-url','origin')
            Assert-Operation ($url -ceq 'git@example.org:team/Demo.git' -or $url -ceq 'https://github.com/SampleUser/Sample.git') "$Id 写回原地址"
            Invoke-Fixture @('remote','remove','origin')
        } else {
            Assert-Operation (-not (Invoke-Fixture @('remote'))) "$Id 取消或无法核实不写入"
        }
    } finally { Remove-Module $module }
}
try {
    [void][IO.Directory]::CreateDirectory($repo)
    $sub = Join-Path $repo 'subfolder'
    [void][IO.Directory]::CreateDirectory($sub)
    $keys = @(Get-ChildItem Env: | Where-Object { $_.Name -like 'GIT_*' } | ForEach-Object { $_.Name })
    foreach ($key in $keys + @('LOCALAPPDATA','GIT_CONFIG_GLOBAL','GIT_CONFIG_NOSYSTEM','GIT_ALLOW_PROTOCOL')) {
        if ($environment.ContainsKey($key)) { continue }
        $environment[$key] = [Environment]::GetEnvironmentVariable($key)
        Remove-Item -LiteralPath ('Env:' + $key) -ErrorAction SilentlyContinue
    }
    $env:LOCALAPPDATA = $root
    $env:GIT_CONFIG_NOSYSTEM = '1'
    $env:GIT_CONFIG_GLOBAL = Join-Path $root 'fixture.config'
    $env:GIT_ALLOW_PROTOCOL = 'file'
    Import-Module (Join-Path $base '管理面板/Scripts/Catalog.psm1') -Force -DisableNameChecking
    $all = @(Get-JobsFeaturePackages -Root $base)
    $packages = @{}
    foreach ($item in $all) { $packages[$item.Id] = $item }
    foreach ($id in @('git-add','git-add-commit','git-add-commit-push','git-empty-commit-push','open-git-remote','copy-git-remote')) {
        Assert-Operation ($packages.ContainsKey($id) -and $packages[$id].Label -notmatch '空白') "$id 面板清单"
        foreach ($mode in @('Install','Uninstall')) {
            $plan = @(Get-JobsPackageOperationPlan -Packages $all -Selected @($id) -Installed @($id) -Mode $mode)
            Assert-Operation ($plan.Count -eq 1 -and $plan[0].Mode -ceq $mode -and $plan[0].Id -ceq $id) "$id 面板 $mode"
        }
    }
    Invoke-Fixture @('init','-q','-b','main')
    Invoke-Fixture @('config','user.name','Jobs Fixture')
    Invoke-Fixture @('config','user.email','test@example.invalid')
    foreach ($id in @('open-git-remote','copy-git-remote')) {
        $copy = $id -eq 'copy-git-remote'
        Test-Remote $id @('','n') ''
        Test-Remote $id @('https://token@example.com/team/Repo.git','git@example.org:team/Demo.git') $(if ($copy) { 'git@example.org:team/Demo.git' } else { 'https://example.org/team/Demo' })
        Test-Remote $id @('','','') '' -InvalidReceipt
        Test-Remote $id @('','','') $(if ($copy) { 'https://github.com/SampleUser/Sample.git' } else { 'https://github.com/SampleUser/Sample' })
    }
    [IO.File]::WriteAllText((Join-Path $repo '.gitignore'),'ignored')
    [IO.File]::WriteAllText((Join-Path $repo 'ignored'),'secret')
    [IO.File]::WriteAllText((Join-Path $repo 'alpha'),'one')
    # 用失败替身确保体检在业务探针、读取索引和 git add 之前。
    $guard = Import-Module (Join-Path $packages['git-add'].PackagePath 'Scripts/Action.psm1') -PassThru -DisableNameChecking -Force
    try {
        $stopped = $false
        try {
            & $guard {
                param($Path)
                function Invoke-JobsWindowsGitHealth { throw 'Git health fixture' }
                function Find-JobsExecutable { throw '早于体检调用了 Git' }
                Invoke-JobsFeature $Path
            } $sub
        } catch { $stopped = $_.Exception.Message -ceq 'Git health fixture' }
        Assert-Operation ($stopped -and -not (Invoke-Fixture @('diff','--cached','--name-only'))) 'Git 体检失败时停止，暂存区保持不变'
    } finally { Remove-Module $guard }
    Start-Operation 'git-add'
    $names = @(Invoke-Fixture @('diff','--cached','--name-only'))
    Assert-Operation ($names.Count -eq 2 -and $names -contains 'alpha' -and $names -contains '.gitignore') '仅 add 从根暂存，遵守忽略'
    Start-Operation 'git-add-commit' 'Git test & "quoted"'
    Assert-Operation ((Invoke-Fixture @('log','-1','--format=%s')) -ceq 'Git test & "quoted"') '提交原文'
    Invoke-Fixture @('init','-q','--bare','-b','main',$bare) $root
    Invoke-Fixture @('remote','add','origin',$bare)
    [IO.File]::WriteAllText((Join-Path $repo 'alpha'),'two')
    Start-Operation 'git-add-commit-push' '' -Retry
    Assert-Operation ((Invoke-Fixture @('rev-list','--count','HEAD') $bare) -eq 2) '重试只推一次提交'
    Assert-Operation (-not (Invoke-Fixture @('log','-1','--format=%s') $bare)) '空说明'
    Assert-Operation ((Invoke-Fixture @('config','branch.main.remote')) -ceq 'origin') '无上游时设置 origin'
    Assert-Operation ((Invoke-Fixture @('config','branch.main.merge')) -ceq 'refs/heads/main') '无上游时设置当前同名分支'
    [IO.File]::WriteAllText((Join-Path $repo 'alpha'),'staged')
    Invoke-Fixture @('add','alpha')
    [IO.File]::WriteAllText((Join-Path $repo 'alpha'),'local')
    Start-Operation 'git-empty-commit-push' 'staged only'
    Assert-Operation ((Invoke-Fixture @('show','HEAD:alpha') $bare) -ceq 'staged') 'commit+push 只提交暂存区'
    Assert-Operation ((Invoke-Fixture @('log','-1','--format=%s') $bare) -ceq 'staged only') 'commit+push 自定义说明'
    Start-Operation 'git-empty-commit-push' ''
    Assert-Operation ((Invoke-Fixture @('rev-list','--count','HEAD') $bare) -eq 4) '允许空提交'
    Assert-Operation (-not (Invoke-Fixture @('log','-1','--format=%s') $bare)) '空提交说明'
    Assert-Operation ((Invoke-Fixture @('show','HEAD:alpha') $bare) -ceq 'staged') '保留未暂存改动'
    Start-Operation 'git-empty-commit-push' 'local only' -SkipPush
    Assert-Operation ((Invoke-Fixture @('rev-list','--count','HEAD') $bare) -eq 4) '跳过推送时不修改远端'
    Assert-Operation ((Invoke-Fixture @('log','-1','--format=%s')) -ceq 'local only') '跳过推送保留本地提交'
    Invoke-Fixture @('config','branch.main.merge','refs/heads/other')
    Start-Operation 'git-add-commit-push' 'other'
    Assert-Operation ((Invoke-Fixture @('log','-1','--format=%s','other') $bare) -ceq 'other') '已有上游按上游分支名推送'
    Write-Host "Git 操作测试通过 $checks 项。"
} finally {
    foreach ($key in $environment.Keys) { [Environment]::SetEnvironmentVariable($key,$environment[$key],'Process') }
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}

