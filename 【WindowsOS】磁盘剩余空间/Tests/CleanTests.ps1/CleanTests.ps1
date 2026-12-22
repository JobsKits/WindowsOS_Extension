#requires -Version 5.1
# CleanTests.ps1 | JobsDiskSpaceInfo 隔离清理验证
# Created by Jobs on 2026年11月15日，星期日.
# 仅在本轮临时目录创建并清理夹具，不运行真实用户清理、COM菜单或注册。
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$checks = 0
$testTemporaryBase = [IO.Path]::GetTempPath()
if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT -and [IO.Directory]::Exists('/private/tmp')) { $testTemporaryBase = '/private/tmp' }
$temporary = Join-Path $testTemporaryBase ('JobsCleanTests-' + [guid]::NewGuid().ToString('N'))
# 记录可核对的隔离断言。
function Assert-CleanTest {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw ('FAIL: ' + $Message) }
    $script:checks++
}
# 创建当前夹具所需的文件，不接触测试目录以外路径。
function Write-CleanFixture {
    param([string]$Path, [string]$Text = 'fixture')
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Path))
    [IO.File]::WriteAllText($Path, $Text)
}
# 复核受控失败确实阻止业务。
function Assert-CleanThrows {
    param([scriptblock]$Body, [string]$Message)
    $thrown = $false
    try { & $Body | Out-Null } catch { $thrown = $true }
    Assert-CleanTest $thrown $Message
}
try {
    [void][IO.Directory]::CreateDirectory($temporary)
    $scriptPath = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Scripts/Clean.ps1/Clean.ps1'
    . $scriptPath
    Assert-CleanTest ($null -eq $script:CleanLog) '载入函数不初始化日志、不执行Main'
    & {
        $output = New-Object 'Collections.Generic.List[string]'
        $calls = New-Object 'Collections.Generic.List[string]'
        function Write-Host {
            param([string]$Object, [switch]$NoNewline, [ConsoleColor]$ForegroundColor)
            if (-not $NoNewline) { Assert-CleanTest ($ForegroundColor -eq 'Green') '首屏标题与清理范围使用绿色' }
            $output.Add($Object)
        }
        function Test-CleanPromptAnsi { return $true }
        function Get-CleanContext { $calls.Add('context') }
        function Invoke-CleanInteractiveStages { param($Context) $calls.Add('stages') }
        $startPrompt = [string][char]27 + '[1;31m按回车继续，Ctrl+C 取消。 ' + [string][char]27 + '[0m'
        foreach ($last in @($null, '')) {
            $output.Clear()
            $calls.Clear()
            $answers = New-Object Collections.Queue
            $answers.Enqueue('skip')
            $answers.Enqueue(' ')
            $answers.Enqueue([string][char]27)
            $answers.Enqueue($last)
            Invoke-CleanInteractive -ReadAnswer {
                Assert-CleanTest ($output[0] -ceq 'Clean.ps1｜Windows 当前用户清理' -and $output[$output.Count - 1] -ceq $startPrompt -and $calls.Count -eq 0) '自述及回车提示先于任何目录检查或扫描阶段'
                return $answers.Dequeue()
            }
            Assert-CleanTest ($answers.Count -eq 0) '普通文字、空格与 Esc 只重等回车'
            if ($last -ceq '') {
                Assert-CleanTest (($calls -join ',') -ceq 'context,stages') '直接回车后才读取清理目录并进入阶段编排'
            } else {
                Assert-CleanTest ($calls.Count -eq 0 -and $null -eq $script:CleanLog) '启动 EOF 不初始化清理目录或日志'
            }
        }
    }
    # 提示整段着色，所有输入与删除行为继续由原函数决定。
    $promptEsc = [string][char]27
    $promptQuestion = '是否继续清理以上失败项？'
    $promptEnter = '回车 = 继续'
    $promptText = '输入任意字符后回车 = 停止'
    $promptPlain = $promptQuestion + '[' + $promptEnter + ' / ' + $promptText + ']：'
    $promptStyled = Format-CleanPrompt $promptQuestion $promptEnter $promptText -Ansi $true
    $promptExpected = $promptEsc + '[1;31m' + $promptPlain + $promptEsc + '[0m'
    Assert-CleanTest ($promptStyled -ceq $promptExpected) '询问正文、选项和分隔符统一红色加粗，输入前复位'
    Assert-CleanTest ((Format-CleanPrompt $promptQuestion $promptEnter $promptText) -ceq $promptPlain) '纯文本降级保留完整操作说明且没有ANSI'
    Assert-CleanTest ((Format-CleanPrompt '仅有询问？' -Ansi $true) -ceq ($promptEsc + '[1;31m仅有询问？' + $promptEsc + '[0m')) '无回车或非空选项的询问也红色粗体且末尾复位'
    $promptCapabilities = @{ HostName = 'ConsoleHost'; InputRedirected = $false; OutputRedirected = $false; ErrorRedirected = $false; NoColorPresent = $false; PlainOutput = ''; Term = 'xterm-256color'; VirtualTerminal = $true; SourceTree = $false }
    Assert-CleanTest (Test-CleanPromptAnsi $promptCapabilities) '已知交互VT宿主允许ANSI询问'
    foreach ($override in @(@{ HostName = 'UnknownHost' }, @{ InputRedirected = $true }, @{ OutputRedirected = $true }, @{ ErrorRedirected = $true },
                            @{ NoColorPresent = $true; NoColorValue = '' }, @{ PlainOutput = '1' }, @{ Term = 'dumb' }, @{ VirtualTerminal = $false }, @{ VirtualTerminal = $null }, @{ SourceTree = $true })) {
        $capability = $promptCapabilities.Clone()
        foreach ($key in $override.Keys) { $capability[$key] = $override[$key] }
        Assert-CleanTest (-not (Test-CleanPromptAnsi $capability)) 'NO_COLOR含空值、非TTY、未知宿主或VT能力及纯文本入口均不添加ANSI'
    }
    $promptCapabilityOriginal = (Get-Item Function:Test-CleanPromptAnsi).ScriptBlock
    $promptInvokeOriginal = (Get-Item Function:Invoke-CleanPlan).ScriptBlock
    $script:promptWrites = New-Object 'Collections.Generic.List[object]'
    $script:CleanLog = Join-Path $temporary 'prompt-pure-text.log'
    try {
        function Write-Host {
            param([object]$Object, [switch]$NoNewline, [ConsoleColor]$ForegroundColor)
            $script:promptWrites.Add([pscustomobject]@{ Text = [string]$Object; NoNewline = [bool]$NoNewline })
        }
        function Test-CleanPromptAnsi { param($Capabilities) return $true }
        Show-CleanDevelopmentConfirmation
        $developmentPrompt = $script:promptWrites[$script:promptWrites.Count - 1]
        Assert-CleanTest ($developmentPrompt.NoNewline -and $developmentPrompt.Text.StartsWith($promptEsc + '[1;31m确认仅执行以上开发范围：[')) '开发最终确认使用共同样式，原无换行输入位置保留'
        Assert-CleanTest ((Invoke-CleanDevelopmentStage $null -ReadAnswer { 'skip' }) -eq 0) '初始开发询问展示变化不改变非空跳过行为'
        Assert-CleanTest (@($script:promptWrites | Where-Object { $_.Text.StartsWith($promptEsc + '[1;31m是否进入开发分组？[') -and $_.NoNewline }).Count -eq 1) '初始开发询问同样整段红色加粗'
        Assert-CleanTest ((Read-CleanChoice '仅有询问？' @('取消', '执行') -ReadKey { [ConsoleKey]::Escape }) -eq 0) '无选项问句展示变化不改变原菜单取消'
        Assert-CleanTest (@($script:promptWrites | Where-Object { $_.Text -ceq ($promptEsc + '[1;31m仅有询问？' + $promptEsc + '[0m') }).Count -eq 1) '原生菜单标题复用无选项红色粗体询问'
        function Invoke-CleanPlan {
            param($Plan, $Context, $FailedEntries)
            foreach ($entry in $Plan.Entries) { $FailedEntries.Add($entry) }
            return 1
        }
        $promptPlan = [pscustomobject]@{ Kind = 'cache'; Project = ''; Entries = @([pscustomobject]@{ Path = (Join-Path $temporary 'prompt-only-fixture') }) }
        $promptOutcome = Invoke-CleanRegularPlan $promptPlan $null -ReadAnswer { 'stop' }
        Assert-CleanTest ($promptOutcome.Stopped -and $promptOutcome.Failed -eq 1) '失败重试问句展示变化不改变非空停止语义'
        Assert-CleanTest (@($script:promptWrites | Where-Object { $_.Text -ceq $promptExpected -and $_.NoNewline }).Count -eq 1) '真实重试分支使用整段红色提示且不额外换行'
        function Test-CleanPromptAnsi { param($Capabilities) return $false }
        Write-CleanPrompt $promptQuestion $promptEnter $promptText -NoNewline
        Assert-CleanTest ($script:promptWrites[$script:promptWrites.Count - 1].Text -ceq $promptPlain) '能力不足时实际输出路径原地纯文本降级'
        $promptLog = [IO.File]::ReadAllText($script:CleanLog)
        Assert-CleanTest ($promptLog.Contains($promptPlain) -and -not $promptLog.Contains($promptEsc)) '各类询问落盘保留纯文本，不写入终端控制码'
    } finally {
        Remove-Item Function:Write-Host
        Set-Item Function:Test-CleanPromptAnsi $promptCapabilityOriginal
        Set-Item Function:Invoke-CleanPlan $promptInvokeOriginal
        $script:CleanLog = $null
    }
    $profile = Join-Path $temporary 'user'
    $context = [pscustomobject]@{ Profile = $profile; Local = (Join-Path $profile 'Local'); Roaming = (Join-Path $profile 'Roaming'); Now = [DateTime]::UtcNow }
    [void][IO.Directory]::CreateDirectory($context.Local)
    [void][IO.Directory]::CreateDirectory($context.Roaming)
    Assert-CleanThrows { Assert-CleanPath $temporary $profile } '根外路径拒绝'
    Assert-CleanThrows { Get-CleanLocalPath '' } '空路径拒绝'
    $old = Join-Path $context.Local 'Temp/old/item.txt'
    $recent = Join-Path $context.Local 'Temp/recent.txt'
    $devCache = Join-Path $context.Local 'pip/Cache/wheel.bin'
    $protectedTemp = Join-Path $context.Local 'Temp/checkout/build/unselected.aab'
    Write-CleanFixture $old
    Write-CleanFixture $recent
    Write-CleanFixture $devCache
    Write-CleanFixture $protectedTemp
    [IO.Directory]::SetLastWriteTimeUtc((Join-Path $context.Local 'Temp/checkout'), $context.Now.AddDays(-10))
    [IO.Directory]::SetLastWriteTimeUtc([IO.Path]::GetDirectoryName($old), $context.Now.AddDays(-10))
    $plan = Get-CleanPlan $context 'cache'
    Assert-CleanTest ($plan.Entries.Count -eq 1 -and $plan.Entries[0].Path -eq [IO.Path]::GetDirectoryName($old)) '常规只包含7天以上Temp项目'
    Assert-CleanTest ([IO.File]::Exists($old) -and [IO.File]::Exists($recent)) '预览不删除'
    Assert-CleanTest (-not [IO.Directory]::Exists((Join-Path $context.Local 'Jobs'))) '预览不创建状态或日志'
    $dev = Get-CleanPlan $context 'dev-caches'
    Assert-CleanTest ($dev.Entries.Count -eq 1 -and $dev.Entries[0].Path -eq $devCache) '开发缓存独立分组'
    Assert-CleanTest (@($plan.Entries | Where-Object Path -eq $devCache).Count -eq 0) '后续常规不越过跳过分组'
    $changed = Get-CleanPlan $context 'cache'
    Write-CleanFixture $old 'changed content'
    Assert-CleanThrows { Invoke-CleanPlan $changed $context } '确认后内容变化阻止整组执行'
    Assert-CleanTest ([IO.File]::Exists($old)) '变化后原件保留'
    $plan = Get-CleanPlan $context 'cache'
    $failed = Invoke-CleanPlan $plan $context
    Assert-CleanTest ($failed -eq 0 -and -not [IO.File]::Exists($old) -and [IO.File]::Exists($recent)) '隔离缓存仅删除确认候选'
    Assert-CleanTest ([IO.File]::Exists($devCache)) '常规清理后未选开发缓存保留'
    Assert-CleanTest ([IO.File]::Exists($protectedTemp)) 'Temp中的工程build也保留，不能绕过分组未选项'
    # 自定义 Pub 根目录可能处于其他缓存中，且只剩哈希或没有清单。
    & {
        $scope = Join-Path $temporary 'Pub 用户'
        $isolated = [pscustomobject]@{ Profile = $scope; Local = (Join-Path $scope 'Local'); Now = [DateTime]::UtcNow }
        $tempRoot = Join-Path $isolated.Local 'Temp'
        $cache = Join-Path $isolated.Local 'pip/Cache'
        $previous = $env:PUB_CACHE
        try {
            foreach ($child in @('project/.dart_tool/package_config.json', 'sdk/.pub-cache/log.txt', 'relocated/hosted/pub.dev/pkg/lib.dart',
                                'hashes/hosted-hashes/pub.dev/pkg.sha256', 'windows/Pub/Cache/partial', 'user/store/incomplete', 'other/ordinary')) {
                Write-CleanFixture (Join-Path $tempRoot $child)
            }
            foreach ($folder in [IO.Directory]::GetDirectories($tempRoot)) {
                [IO.Directory]::SetLastWriteTimeUtc($folder, $isolated.Now.AddDays(-10))
            }
            $env:PUB_CACHE = Join-Path $tempRoot 'user/store'
            $safePlan = Get-CleanPlan $isolated 'cache'
            Assert-CleanTest ($safePlan.Entries.Count -eq 1 -and $safePlan.Entries[0].Path -eq (Join-Path $tempRoot 'other')) 'Temp 全选不包含依赖树、自定义 Pub 的父目录或仅剩哈希的目录'
            $env:PUB_CACHE = Join-Path $tempRoot 'other'
            Assert-CleanThrows { Invoke-CleanEntry $safePlan.Entries[0] $null } '确认后目标变成 Pub 根目录，单项执行复核必须保留'
            Assert-CleanTest ([IO.File]::Exists((Join-Path $tempRoot 'other/ordinary'))) '复核失败没有移走原目标'
            Write-CleanFixture (Join-Path $cache 'data/file')
            Write-CleanFixture (Join-Path $cache 'data-old/file')
            $env:PUB_CACHE = Join-Path $cache 'data'
            $devPlan = Get-CleanPlan $isolated 'dev-caches'
            Assert-CleanTest ($devPlan.Entries.Count -eq 1 -and $devPlan.Entries[0].Path -eq (Join-Path $cache 'data-old')) '同名缓存保留，近似前缀仍可选'
            $env:PUB_CACHE = $cache
            Assert-CleanTest ((Get-CleanPlan $isolated 'dev-caches').Entries.Count -eq 0) '开发缓存根与 PUB_CACHE 重合时不清理其子项'
            $project = Join-Path $scope '.dart_tool/example'
            Write-CleanFixture (Join-Path $project 'pubspec.yaml') "name: example`nflutter:`n  sdk: flutter"
            Write-CleanFixture (Join-Path $project 'lib/main.dart')
            Write-CleanFixture (Join-Path $project 'build/windows/x64/runner/Release/example.exe')
            Assert-CleanTest ((Get-CleanPlan $isolated 'build-apps' $project).Entries.Count -eq 0) '显式选择的嵌套工程不能绕过 .dart_tool 保护'
        } finally { $env:PUB_CACHE = $previous }
    }
    # Windows 暂存的是 _cacache 的单个子树。模拟删除受阻时 npm 已经重建了同名目录。
    & {
        $scope = Join-Path $temporary 'npm 用户'
        $isolated = [pscustomobject]@{ Profile = $scope; Local = (Join-Path $scope 'Local'); Now = [DateTime]::UtcNow }
        $npm = Join-Path $isolated.Local 'npm-cache/_cacache'
        $content = Join-Path $npm 'content-v2'
        $contentFile = 'sha512/12/ab/' + ('a' * 124)
        $indexFile = 'fe/01/' + ('1' * 60)
        Write-CleanFixture (Join-Path $content $contentFile)
        $plan = Get-CleanPlan $isolated 'dev-caches'
        $original = (Get-Item Function:Remove-CleanTree).ScriptBlock
        # 权限异常后保留新目录，日志中必须能定位旧内容。
        function Remove-CleanTree {
            param($Path)
            Write-CleanFixture (Join-Path $content $contentFile) 'new cache'
            throw [UnauthorizedAccessException]::new('fixture: npm access denied')
        }
        $script:CleanLog = Join-Path $scope 'failure.log'
        try {
            $result = @(Invoke-CleanPlan $plan $isolated 6>&1)
            $display = ($result | ForEach-Object { $_.ToString() }) -join [Environment]::NewLine
            $log = [IO.File]::ReadAllText($script:CleanLog)
        } finally {
            Set-Item Function:Remove-CleanTree $original
            $script:CleanLog = $null
        }
        $stages = @(Get-ChildItem -LiteralPath $npm -Force -Directory -Filter '.JobsClean-*')
        Assert-CleanTest ($result[-1] -eq 1 -and $stages.Count -eq 1 -and $log.Contains($stages[0].FullName) -and $log.Contains('fixture: npm access denied')) '权限失败与重建冲突同时记录原始错误及准确暂存路径'
        $stage = $stages[0].FullName
        Assert-CleanTest ($display.Contains($stage) -and $display.Contains('fixture: npm access denied')) '终端也显示权限失败的真实原因和暂存路径'
        $index = Join-Path $npm ('.JobsClean-' + [guid]::NewGuid().ToString('N'))
        Write-CleanFixture (Join-Path $index $indexFile)
        $rejected = @(
            (Join-Path $npm '.JobsClean-fake'),
            (Join-Path $isolated.Local ('pip/Cache/.JobsClean-' + [guid]::NewGuid().ToString('N'))),
            (Join-Path $npm ('.JobsClean-' + [guid]::NewGuid().ToString('N'))),
            (Join-Path $npm ('.JobsClean-' + [guid]::NewGuid().ToString('N'))),
            (Join-Path $npm ('.JobsClean-' + [guid]::NewGuid().ToString('N')))
        )
        foreach ($path in $rejected) { Write-CleanFixture (Join-Path $path $indexFile) }
        Write-CleanFixture (Join-Path $rejected[2] 'notes.txt')
        Write-CleanFixture (Join-Path $rejected[3] $contentFile)
        [IO.File]::SetAttributes((Join-Path $rejected[4] $indexFile), [IO.FileAttributes]::ReadOnly)
        $empty = Join-Path $npm ('.JobsClean-' + [guid]::NewGuid().ToString('N'))
        [void][IO.Directory]::CreateDirectory($empty)
        $fresh = Get-CleanPlan $isolated 'dev-caches'
        Assert-CleanTest ($fresh.Entries.Count -eq 3 -and $stage -cin $fresh.Entries.Path -and $index -cin $fresh.Entries.Path -and $content -cin $fresh.Entries.Path) '只列出两棵可核实的 npm 暂存目录和当前缓存，拒绝伪名、跨根、混杂、未知和只读内容'
        Assert-CleanTest ((Get-CleanPlan $isolated 'cache').Entries.Count -eq 0) '跳过开发组后常规清理不接管 npm 残留'
        $subset = [pscustomobject]@{ Kind = 'dev-caches'; Project = ''; Entries = @($fresh.Entries | Where-Object Path -ne $content); SelectedOnly = $true }
        Write-CleanFixture (Join-Path $index 'late.txt')
        Assert-CleanThrows { Invoke-CleanPlan $subset $isolated } '暂存目录确认后混入新内容时整组停止'
        Assert-CleanTest ([IO.File]::Exists((Join-Path $stage $contentFile))) '另一个已选暂存目录也未提前删除'
        [IO.File]::Delete((Join-Path $index 'late.txt'))
        $subset.Entries = @((Get-CleanPlan $isolated 'dev-caches').Entries | Where-Object Path -ne $content)
        Assert-CleanTest ((Invoke-CleanPlan $subset $isolated) -eq 0 -and -not [IO.Directory]::Exists($stage) -and -not [IO.Directory]::Exists($index)) '重新选择后只删除已核实的两处暂存'
        Assert-CleanTest ([IO.File]::ReadAllText((Join-Path $content $contentFile)) -ceq 'new cache') '未选中的新缓存原样保留'
        Assert-CleanTest ([IO.Directory]::Exists($empty)) '未能确认来源的空暂存目录不清理'
        foreach ($path in $rejected) { Assert-CleanTest ([IO.File]::Exists((Join-Path $path $indexFile))) '未核实的暂存目录原样保留' }
    }
    # 任意命名目录按内容识别环境，不能依赖本机路径或Jobs前缀。
    $guardProfile = Join-Path $temporary ('random-user-' + [guid]::NewGuid().ToString('N'))
    $guardContext = [pscustomobject]@{ Profile = $guardProfile; Local = (Join-Path $guardProfile 'Local'); Roaming = (Join-Path $guardProfile 'Roaming'); Now = [DateTime]::UtcNow }
    $guardFiles = @()
    foreach ($marker in @('go.mod', 'go.work', 'package.json', 'Cargo.toml', 'pyvenv.cfg', 'pyproject.toml', 'package.xml', 'SDKSettings.plist', 'pubspec.yaml', 'CMakeLists.txt')) {
        $candidateRoot = Join-Path $guardContext.Local ('Temp/' + [guid]::NewGuid().ToString('N'))
        $markerFile = Join-Path $candidateRoot ('nested/' + $marker)
        Write-CleanFixture $markerFile
        [IO.Directory]::SetLastWriteTimeUtc($candidateRoot, $guardContext.Now.AddDays(-10))
        $guardFiles += $markerFile
    }
    $ordinaryCache = Join-Path $guardContext.Local 'Temp/ordinary-cache.tmp'
    Write-CleanFixture $ordinaryCache
    [IO.File]::SetLastWriteTimeUtc($ordinaryCache, $guardContext.Now.AddDays(-10))
    $readOnlyRoot = Join-Path $guardContext.Local ('Temp/' + [guid]::NewGuid().ToString('N'))
    $readOnlyFile = Join-Path $readOnlyRoot 'nested/read-only.dat'
    Write-CleanFixture $readOnlyFile
    [IO.File]::SetAttributes($readOnlyFile, [IO.FileAttributes]::ReadOnly)
    [IO.Directory]::SetLastWriteTimeUtc($readOnlyRoot, $guardContext.Now.AddDays(-10))
    $guardPlan = Get-CleanPlan $guardContext 'cache'
    Assert-CleanTest ($guardPlan.Entries.Count -eq 1 -and $guardPlan.Entries[0].Path -eq $ordinaryCache) '随机目录名的源码、SDK、语言环境及只读候选整项保留，普通过期缓存仍可选'
    Assert-CleanTest (@($guardPlan.Notes | Where-Object { $_ -like '*标记*' }).Count -eq $guardFiles.Count) '通用标记逐项说明保留原因，不按用户或环境目录名称识别'
    Assert-CleanTest (@($guardPlan.Notes | Where-Object { $_ -like '*只读*' }).Count -eq 1) '只读内容在计划阶段排除而非等待删除报错'
    $guardFailed = Invoke-CleanPlan $guardPlan $guardContext
    Assert-CleanTest ($guardFailed -eq 0 -and -not [IO.File]::Exists($ordinaryCache)) '明确确认的普通缓存可执行清理'
    foreach ($guardFile in $guardFiles) { Assert-CleanTest ([IO.File]::Exists($guardFile)) '源码或SDK标记及所在随机环境目录未被清理' }
    Assert-CleanTest ([IO.File]::Exists($readOnlyFile)) '普通缓存清理不改变或删除只读环境内容'
    [IO.File]::SetAttributes($readOnlyFile, [IO.FileAttributes]::Normal)
    $scanOriginal = (Get-Item Function:New-CleanScanBudget).ScriptBlock
    $overBudgetRoot = Join-Path $guardContext.Local ('Temp/' + [guid]::NewGuid().ToString('N'))
    foreach ($index in 1..5) { Write-CleanFixture (Join-Path $overBudgetRoot ('entry-' + $index + '.tmp')) }
    [IO.Directory]::SetLastWriteTimeUtc($overBudgetRoot, $guardContext.Now.AddDays(-10))
    try {
        function New-CleanScanBudget { return @{ Nodes = 0; MaximumNodes = 3; MaximumDepth = 64; Timer = [Diagnostics.Stopwatch]::StartNew(); MaximumMilliseconds = 5000 } }
        $budgetPlan = Get-CleanPlan $guardContext 'cache'
        Assert-CleanTest (@($budgetPlan.Entries | Where-Object Path -eq $overBudgetRoot).Count -eq 0 -and @($budgetPlan.Notes | Where-Object { $_ -like '*扫描超出预算*' }).Count -gt 0) '条目扫描预算超限时不生成不完整候选'
        Assert-CleanThrows { Get-CleanStamp $overBudgetRoot } '独立执行复检同样执行条目预算'
        Assert-CleanTest ([IO.File]::Exists((Join-Path $overBudgetRoot 'entry-5.tmp'))) '超限保留源候选，不修改权限或删除子项'
        function New-CleanScanBudget { return @{ Nodes = 0; MaximumNodes = 10000; MaximumDepth = 1; Timer = [Diagnostics.Stopwatch]::StartNew(); MaximumMilliseconds = 5000 } }
        Assert-CleanThrows { Get-CleanStamp $readOnlyRoot } '深度预算超限整项保留'
        function New-CleanScanBudget { return @{ Nodes = 0; MaximumNodes = 10000; MaximumDepth = 64; Timer = [pscustomobject]@{ ElapsedMilliseconds = 6000 }; MaximumMilliseconds = 5000 } }
        Assert-CleanThrows { Get-CleanStamp $overBudgetRoot } '时间预算超限整项保留'
    } finally { Set-Item Function:New-CleanScanBudget $scanOriginal }
    $lateMarkerRoot = Join-Path $guardContext.Local ('Temp/' + [guid]::NewGuid().ToString('N'))
    Write-CleanFixture (Join-Path $lateMarkerRoot 'cache.bin')
    [IO.Directory]::SetLastWriteTimeUtc($lateMarkerRoot, $guardContext.Now.AddDays(-10))
    $lateMarkerPlan = Get-CleanPlan $guardContext 'cache'
    Write-CleanFixture (Join-Path $lateMarkerRoot 'go.mod')
    Assert-CleanThrows { Invoke-CleanPlan $lateMarkerPlan $guardContext } '确认后新增源码标记时停止整组执行'
    Assert-CleanTest ([IO.File]::Exists((Join-Path $lateMarkerRoot 'cache.bin'))) '并发新增标记后保留原缓存实体'
    $history = Join-Path $context.Roaming 'Microsoft/Windows/PowerShell/PSReadLine/ConsoleHost_history.txt'
    Write-CleanFixture $history 'Get-Example -Value fixture'
    $historyPlan = Get-CleanPlan $context 'history'
    Assert-CleanTest ($historyPlan.Entries.Count -eq 1 -and $historyPlan.Entries[0].Backup) '仅标准PSReadLine文件需要备份'
    $failed = Invoke-CleanPlan $historyPlan $context
    Assert-CleanTest ($failed -eq 0 -and -not [IO.File]::Exists($history)) '隔离历史完成移除'
    $receipts = @(Get-ChildItem -LiteralPath (Join-Path $context.Local 'Jobs/WindowsExtension/extensions/disk-space-info/clean-backups') -Recurse -Filter '*.restore.json')
    Assert-CleanTest ($receipts.Count -eq 1) '备份附恢复映射'
    $receipt = [IO.File]::ReadAllText($receipts[0].FullName) | ConvertFrom-Json
    Assert-CleanTest ($receipt.OriginalPath -eq $history -and [IO.File]::ReadAllText($receipt.BackupPath) -eq 'Get-Example -Value fixture') '备份内容与恢复原路径一致'
    Write-CleanFixture $history 'preserve after failed backup'
    $historyPlan = Get-CleanPlan $context 'history'
    $copyOriginal = (Get-Item Function:Copy-CleanTree).ScriptBlock
    function Copy-CleanTree { param($Source, $Destination) throw 'fixture: backup failed' }
    $failed = Invoke-CleanPlan $historyPlan $context
    Assert-CleanTest ($failed -eq 1 -and [IO.File]::Exists($history)) '备份失败不删除原件且汇总失败'
    Set-Item Function:Copy-CleanTree $copyOriginal
    $avdRoot = Join-Path $profile '.android/avd'
    $orphan = Join-Path $avdRoot 'gone.ini'
    $valid = Join-Path $avdRoot 'valid.ini'
    Write-CleanFixture $orphan ('path=' + (Join-Path $avdRoot 'gone.avd'))
    Write-CleanFixture $valid ('path=' + (Join-Path $avdRoot 'valid.avd'))
    Write-CleanFixture (Join-Path $avdRoot 'valid.avd/config.ini') 'normal device'
    Write-CleanFixture (Join-Path $avdRoot 'external.ini') ('path=' + (Join-Path $temporary 'external.avd'))
    $avdPlan = Get-CleanPlan $context 'avd'
    Assert-CleanTest ($avdPlan.Entries.Count -eq 1 -and $avdPlan.Entries[0].Path -eq $orphan) '仅默认设备集精确实体缺失登记'
    [void][IO.Directory]::CreateDirectory((Join-Path $avdRoot 'gone.avd'))
    Assert-CleanThrows { Invoke-CleanEntry $avdPlan.Entries[0] (Join-Path $context.Local 'backup') } '执行前目标恢复阻止登记移除'
    & {
        $script:fixtureEmulatorRunning = $false
        function Get-Process {
            if ($script:fixtureEmulatorRunning) { [pscustomobject]@{ ProcessName = 'qemu-system-x86_64' } }
        }
        $settings = @{
            ANDROID_AVD_HOME = $avdRoot; ANDROID_USER_HOME = (Join-Path $profile '.android')
            ANDROID_EMULATOR_HOME = (Join-Path $profile '.android'); ANDROID_SDK_HOME = $profile
        }
        $savedSettings = @{}
        foreach ($setting in $settings.GetEnumerator()) {
            $savedSettings[$setting.Key] = [Environment]::GetEnvironmentVariable($setting.Key)
            [Environment]::SetEnvironmentVariable($setting.Key, $setting.Value)
        }
        try {
            $validAvd = Join-Path $avdRoot 'valid.avd'
            $raw = Join-Path $validAvd 'cache.img'
            $overlay = Join-Path $validAvd 'cache.img.qcow2'
            $userData = Join-Path $validAvd 'userdata-qemu.img'
            Write-CleanFixture $raw
            Write-CleanFixture $userData
            Write-CleanFixture (Join-Path $validAvd 'multiinstance.lock') ''
            Write-CleanFixture (Join-Path $validAvd 'hardware-qemu.ini') ('disk.cachePartition.path = ' + (Join-Path $avdRoot '../avd/valid.avd/cache.img'))
            $header = New-Object byte[] 72
            $header[0] = 0x51; $header[1] = 0x46; $header[2] = 0x49; $header[3] = 0xfb; $header[7] = 3
            $header[63] = 1
            [IO.File]::WriteAllBytes($overlay, $header)
            Assert-CleanTest ((Get-CleanPlan $context 'android-cache').Entries.Count -eq 0) 'QCOW2 内部快照保护同一设备两层缓存'
            $header[63] = 0
            [IO.File]::WriteAllBytes($overlay, $header)
            $snapshot = Join-Path $validAvd 'snapshots/default_boot/snapshot.pb'
            Write-CleanFixture $snapshot
            Assert-CleanTest ((Get-CleanPlan $context 'android-cache').Entries.Count -eq 0) '快照目录有保存状态时不清理缓存'
            [IO.File]::Delete($snapshot)
            [IO.Directory]::Delete([IO.Path]::GetDirectoryName($snapshot))
            $androidPlan = Get-CleanPlan $context 'android-cache'
            Assert-CleanTest ($androidPlan.Entries.Count -eq 1 -and $androidPlan.Entries[0].Path -eq $overlay -and -not $androidPlan.Entries[0].Backup) ('覆盖层优先，预览不移除缓存：' + ($androidPlan.Notes -join '; '))
            $script:fixtureEmulatorRunning = $true
            Assert-CleanThrows { Invoke-CleanPlan $androidPlan $context } '确认后 QEMU 启动阻止 Android 缓存删除'
            Assert-CleanTest ([IO.File]::Exists($overlay)) '运行冲突时覆盖层保留'
            $script:fixtureEmulatorRunning = $false
            $lock = Join-Path $validAvd 'hardware-qemu.ini.lock'
            Write-CleanFixture $lock
            Assert-CleanTest ((Get-CleanPlan $context 'android-cache').Entries.Count -eq 0) '真实模拟器锁阻止 Android 缓存删除'
            [IO.File]::Delete($lock)
            Assert-CleanTest ((Invoke-CleanPlan $androidPlan $context) -eq 0 -and -not [IO.File]::Exists($overlay) -and [IO.File]::Exists($raw)) '只删除确认的 Android 覆盖层'
            $rawPlan = Get-CleanPlan $context 'android-cache'
            Assert-CleanTest ($rawPlan.Entries.Count -eq 1 -and $rawPlan.Entries[0].Path -eq $raw) '再次选择可清理底层缓存'
            [Environment]::SetEnvironmentVariable('ANDROID_AVD_HOME', (Join-Path $profile 'custom-avd'))
            Assert-CleanThrows { Invoke-CleanPlan $rawPlan $context } '自定义 AVD 根路径阻止原计划'
            [Environment]::SetEnvironmentVariable('ANDROID_AVD_HOME', $avdRoot)
            Assert-CleanTest ((Invoke-CleanPlan $rawPlan $context) -eq 0 -and -not [IO.File]::Exists($raw) -and [IO.File]::Exists($userData) -and [IO.File]::Exists($valid)) '清 Android 缓存保留 AVD 登记和用户数据'
        } finally {
            foreach ($setting in $savedSettings.GetEnumerator()) { [Environment]::SetEnvironmentVariable($setting.Key, $setting.Value) }
            Remove-Variable fixtureEmulatorRunning -Scope Script
        }
    }
    & {
        $toolHome = Join-Path $profile 'DevEco Studio 中文'
        $firstEmulator = Join-Path $toolHome 'tools/emulator/Emulator.exe'
        $secondEmulator = Join-Path $toolHome 'emulator/Emulator.exe'
        Write-CleanFixture $firstEmulator
        Write-CleanFixture $secondEmulator
        $savedBin = [Environment]::GetEnvironmentVariable('HARMONY_EMULATOR_BIN')
        $savedStudio = [Environment]::GetEnvironmentVariable('DEVECO_STUDIO_HOME')
        $calls = New-Object 'Collections.Generic.List[string]'
        function Invoke-CleanHarmonyQuery {
            param($Emulator, $Arguments)
            $calls.Add($Arguments + ' ' + $Emulator)
            if ($Arguments -ceq '-help') { return '-list -details -imageList' }
            return '[Empty]'
        }
        try {
            $env:HARMONY_EMULATOR_BIN = $null
            $env:DEVECO_STUDIO_HOME = $toolHome
            $preview = Get-CleanPlan $context 'harmony-logs'
            Assert-CleanTest ($preview.Entries.Count -eq 0 -and ($preview.Notes -join ' ') -match '交互选择或用 HARMONY_EMULATOR_BIN') '多个兼容来源时只读预览不随机使用一个来源'
            $calls.Clear()
            $calls.Clear()
            $compatible = @(Get-CleanHarmonyEmulator $context -ListCompatible)
            Assert-CleanTest ($compatible.Count -eq 2 -and $compatible[0] -ceq $firstEmulator -and $compatible[1] -ceq $secondEmulator -and $calls.Count -eq 2) '交互列出所有兼容 DevEco 路径，选定前只查询能力'
            $calls.Clear()
            [void](Get-CleanPlan $context 'harmony-logs' -HarmonyEmulators @($secondEmulator))
            Assert-CleanTest ($calls.Count -eq 1 -and $calls[0] -ceq ('-list -details ' + $secondEmulator)) '只扫描实际选中的 DevEco 来源'
            $calls.Clear()
            [void](Get-CleanPlan $context 'harmony-logs' -HarmonyEmulators $compatible)
            Assert-CleanTest ($calls.Count -eq 2 -and $calls[0] -ceq ('-list -details ' + $firstEmulator) -and $calls[1] -ceq ('-list -details ' + $secondEmulator)) '全选按顺序逐个扫描 DevEco 来源'
            $env:HARMONY_EMULATOR_BIN = $firstEmulator
            $calls.Clear()
            [void](Get-CleanPlan $context 'harmony-logs')
            Assert-CleanTest ($calls.Count -eq 2 -and $calls[0] -ceq ('-help ' + $firstEmulator) -and $calls[1] -ceq ('-list -details ' + $firstEmulator)) '显式 DevEco 来源优先并直接使用'
            $env:HARMONY_EMULATOR_BIN = Join-Path $toolHome 'missing/Emulator.exe'
            $calls.Clear()
            $invalid = Get-CleanPlan $context 'harmony-logs'
            Assert-CleanTest ($invalid.Entries.Count -eq 0 -and $invalid.Notes.Count -eq 1 -and $calls.Count -eq 0) '显式来源失效时保留日志，不回退到其他 DevEco'
        } finally {
            [Environment]::SetEnvironmentVariable('HARMONY_EMULATOR_BIN', $savedBin)
            [Environment]::SetEnvironmentVariable('DEVECO_STUDIO_HOME', $savedStudio)
        }
    }
    & {
        $fixtureHarmonyEmulator = Join-Path $profile 'Huawei tools/Emulator.exe'
        $secondHarmonyEmulator = Join-Path $profile 'DevEco CLI/Emulator.exe'
        Write-CleanFixture $fixtureHarmonyEmulator
        Write-CleanFixture $secondHarmonyEmulator
        $harmonyDevice = Join-Path $context.Local 'Temp/Harmony Phone'
        $harmonyLogs = Join-Path $harmonyDevice 'logs'
        $harmonyLog = Join-Path $harmonyLogs 'emulator.log'
        $rotatedLog = Join-Path $harmonyLogs 'emulator.log.1'
        $harmonyData = Join-Path $harmonyDevice 'userdata.img'
        $harmonyConfig = Join-Path $harmonyDevice 'config.ini'
        Write-CleanFixture $harmonyConfig 'name=Harmony Phone'
        Write-CleanFixture $harmonyLog
        Write-CleanFixture $rotatedLog
        Write-CleanFixture $harmonyData
        Write-CleanFixture (Join-Path $harmonyLogs 'unrelated.txt')
        Write-CleanFixture (Join-Path $harmonyLogs 'nested/keep.log')
        [IO.Directory]::SetLastWriteTimeUtc($harmonyDevice, $context.Now.AddDays(-14))
        $record = [pscustomobject]@{
            name = 'Harmony Phone'; uuid = 'fixture-uuid'; isRunning = $false
            instancePath = $harmonyDevice; logPath = $harmonyLogs
        }
        $records = New-Object 'Collections.Generic.List[object]'
        $records.Add($record)
        $allowDiscovery = $true
        $script:secondHarmonyRecord = $null
        function Get-CleanHarmonyEmulator {
            if (-not $allowDiscovery) { throw '夹具：确认后不应重新选择 DevEco 来源' }
            return $fixtureHarmonyEmulator
        }
        function Invoke-CleanHarmonyQuery {
            param($Emulator, $Arguments)
            Assert-CleanTest ($Emulator -cin @($fixtureHarmonyEmulator, $secondHarmonyEmulator) -and $Arguments -ceq '-list -details') '鸿蒙清理只从原 DevEco 来源查询实例详情'
            if ($Emulator -ceq $secondHarmonyEmulator -and $null -ne $script:secondHarmonyRecord) {
                return ConvertTo-Json -InputObject @($record, $script:secondHarmonyRecord) -Compress
            }
            return ConvertTo-Json -InputObject $records.ToArray() -Compress
        }
        Assert-CleanTest (@((Get-CleanPlan $context 'cache').Entries | Where-Object Path -eq $harmonyDevice).Count -eq 0) '常规 Temp 回合保留带专属日志的鸿蒙实例'
        $plan = Get-CleanPlan $context 'harmony-logs'
        Assert-CleanTest ($plan.Entries.Count -eq 2 -and ($plan.Entries.Path -contains $harmonyLog) -and ($plan.Entries.Path -contains $rotatedLog)) ('鸿蒙预览仅列实际直属日志文件：' + ($plan.Notes -join '; '))
        $record.isRunning = 'true'
        Assert-CleanThrows { Invoke-CleanPlan $plan $context } '确认后启动的鸿蒙实例不清日志'
        $record.isRunning = 'false'
        $records.Add([pscustomobject]@{ name = 'Shared'; uuid = 'shared'; instancePath = (Join-Path $context.Local 'Shared'); logPath = $harmonyLogs; isRunning = $true })
        Assert-CleanTest ((Get-CleanPlan $context 'harmony-logs').Entries.Count -eq 0) '共享日志路径保留，即使另一实例在运行'
        $records.RemoveAt(1)
        $plan = Get-CleanPlan $context 'harmony-logs'
        Write-CleanFixture $harmonyConfig ('name=Harmony Phone' + [Environment]::NewLine + 'settings=changed')
        Assert-CleanThrows { Invoke-CleanPlan $plan $context } '确认后鸿蒙配置变化则保留日志'
        $plan = Get-CleanPlan $context 'harmony-logs'
        $allowDiscovery = $false
        [IO.File]::Move($fixtureHarmonyEmulator, $fixtureHarmonyEmulator + '.disabled')
        Assert-CleanThrows { Invoke-CleanPlan $plan $context } '所选 DevEco 来源失效时不切换到其他来源'
        Assert-CleanTest ([IO.File]::Exists($harmonyLog) -and [IO.File]::Exists($rotatedLog)) 'DevEco 来源失效时日志保留'
        [IO.File]::Move($fixtureHarmonyEmulator + '.disabled', $fixtureHarmonyEmulator)
        Assert-CleanTest ((Invoke-CleanPlan $plan $context) -eq 0 -and -not [IO.File]::Exists($harmonyLog) -and -not [IO.File]::Exists($rotatedLog)) '确认为停止的鸿蒙实例直属日志清理成功'
        Assert-CleanTest ([IO.File]::Exists($harmonyData) -and [IO.File]::Exists($harmonyConfig) -and [IO.File]::Exists((Join-Path $harmonyLogs 'nested/keep.log')) -and [IO.File]::Exists((Join-Path $harmonyLogs 'unrelated.txt'))) '鸿蒙应用数据、登记、递归子树及非日志文件均保留'

        $secondDevice = Join-Path $context.Local 'Temp/Harmony Second'
        $secondLogs = Join-Path $secondDevice 'log'
        $secondLog = Join-Path $secondLogs 'run.log'
        $script:secondHarmonyRecord = [pscustomobject]@{
            name = 'Harmony Second'; uuid = 'second-uuid'; isRunning = $false
            instancePath = $secondDevice; logPath = $secondLogs
        }
        Write-CleanFixture (Join-Path $secondDevice 'config.ini') 'name=Harmony Second'
        Write-CleanFixture $secondLog
        Write-CleanFixture $harmonyLog
        Write-CleanFixture $rotatedLog
        $both = Get-CleanPlan $context 'harmony-logs' -HarmonyEmulators @($fixtureHarmonyEmulator, $secondHarmonyEmulator)
        Assert-CleanTest ($both.Entries.Count -eq 3 -and @($both.Entries | Where-Object { $_.Simulator.Emulator -ceq $fixtureHarmonyEmulator }).Count -eq 2) '两个兼容来源列出同一文件时去重，保留首次核验的来源'
        $subset = [pscustomobject]@{ Kind = $both.Kind; Project = $both.Project; Entries = @($both.Entries | Where-Object { $_.Path -cne $rotatedLog }); SelectedOnly = $true }
        $script:secondHarmonyRecord.isRunning = $true
        Assert-CleanThrows { Invoke-CleanPlan $subset $context } '第二个来源的所选日志失去停机证明时，拒绝整个确认批次'
        Assert-CleanTest ([IO.File]::Exists($harmonyLog) -and [IO.File]::Exists($secondLog)) '任一已确认来源变化后不提前删除另一来源文件'
        $script:secondHarmonyRecord.isRunning = $false
        Assert-CleanTest ((Invoke-CleanPlan $subset $context) -eq 0 -and -not [IO.File]::Exists($harmonyLog) -and -not [IO.File]::Exists($secondLog) -and [IO.File]::Exists($rotatedLog)) '多来源复验采用原 CLI，只删除已确认文件'
        Remove-Variable secondHarmonyRecord -Scope Script
    }
    Assert-CleanTest ([IO.File]::Exists($orphan) -and [IO.File]::Exists($valid)) '恢复设备与正常设备登记保留'
    $project = Join-Path $profile 'project 中文 & space'
    Write-CleanFixture (Join-Path $project 'pubspec.yaml') "name: example`nflutter:`n  sdk: flutter"
    [void][IO.Directory]::CreateDirectory((Join-Path $project 'lib'))
    $release = Join-Path $project 'build/windows/x64/runner/Release/example.exe'
    Write-CleanFixture $release
    Write-CleanFixture (Join-Path $project 'node_modules/preserve.txt')
    Write-CleanFixture (Join-Path $project '.gradle/preserve.txt')
    Write-CleanFixture (Join-Path $project 'build/source.txt')
    $buildPlan = Get-CleanPlan $context 'build-apps' $project
    Assert-CleanTest ($buildPlan.Entries.Count -eq 1 -and $buildPlan.Entries[0].Path -eq [IO.Path]::GetDirectoryName($release) -and $buildPlan.Entries[0].Backup) '构建App只限显式工程标准runner配置输出'
    Assert-CleanTest ([IO.File]::Exists((Join-Path $project 'build/source.txt'))) '不扫任意build、依赖或SDK'
    Assert-CleanThrows { Get-CleanPlan $context 'build-apps' $profile } '非Flutter根工程拒绝'
    $apk = Join-Path $project 'build/app/outputs/apk/release/example.apk'
    $aab = Join-Path $project 'build/app/outputs/bundle/release/example.aab'
    $keep = Join-Path $project 'build/app/outputs/apk/metadata.json'
    Write-CleanFixture $apk
    Write-CleanFixture $aab
    Write-CleanFixture $keep
    $archivePlan = Get-CleanPlan $context 'archives' $project
    Assert-CleanTest ($archivePlan.Entries.Count -eq 2 -and @($archivePlan.Entries | Where-Object { -not $_.Backup }).Count -eq 0) '发行包逐文件列出且要求备份'
    $one = @(ConvertFrom-CleanFzfSelection $archivePlan @("1`tignored display"))
    Assert-CleanTest ($one.Count -eq 1) 'fzf单选准确映射'
    $all = @(ConvertFrom-CleanFzfSelection $archivePlan @("__ALL__`t清理当前组全部"))
    Assert-CleanTest ($all.Count -eq 2) '全组操作行映射当前完整候选'
    Assert-CleanTest (@(ConvertFrom-CleanFzfSelection $archivePlan @()).Count -eq 0) '空选不取当前项或隐式全选'
    Assert-CleanThrows { ConvertFrom-CleanFzfSelection $archivePlan @("999`tinvalid") } '未知ID拒绝'
    Assert-CleanTest (@(ConvertFrom-CleanFzfSelection $archivePlan @("__ALL__`t全选", "__SKIP__`t跳过")).Count -eq 0) '解析到全选与跳过冲突时保留安全兜底，无清理候选'
    Assert-CleanTest (@(ConvertFrom-CleanFzfSelection $archivePlan @('__EMPTY__', "0`t高亮项")).Count -eq 0) '空选标记忽略fzf隐式当前高亮项'
    Assert-CleanThrows { ConvertFrom-CleanFzfSelection $archivePlan @("__ALL__`t全选", "999`tinvalid") } '全选不能掩盖伪造候选ID'
    $pickerStartOriginal = (Get-Item Function:New-CleanFzfStartInfo).ScriptBlock
    $pickerFixture = Join-Path $temporary 'picker-fixture.ps1'
    [IO.File]::WriteAllText($pickerFixture, '[IO.File]::WriteAllText($env:JOBS_TEST_PICKER_ROWS, [Console]::In.ReadToEnd()); [Console]::Out.Write($env:JOBS_TEST_PICKER_OUTPUT); exit ([int]$env:JOBS_TEST_PICKER_EXIT)', (New-Object Text.UTF8Encoding($false)))
    $script:pickerHost = (Get-Process -Id $PID).Path
    $script:pickerRowsPath = Join-Path $temporary 'picker-rows.txt'
    $script:pickerFile = $pickerFixture
    try {
        function New-CleanFzfStartInfo {
            param($Fzf, $Options)
            $script:pickerOptions = @($Options)
            $start = New-Object Diagnostics.ProcessStartInfo
            $start.FileName = $script:pickerHost
            $start.Arguments = '-NoLogo -NoProfile -NonInteractive -File "' + $script:pickerFile + '"'
            $start.UseShellExecute = $false
            $start.RedirectStandardInput = $true
            $start.RedirectStandardOutput = $true
            $start.StandardOutputEncoding = New-Object Text.UTF8Encoding($false)
            $start.EnvironmentVariables['JOBS_TEST_PICKER_ROWS'] = $script:pickerRowsPath
            $start.EnvironmentVariables['JOBS_TEST_PICKER_OUTPUT'] = $script:pickerOutput
            $start.EnvironmentVariables['JOBS_TEST_PICKER_EXIT'] = [string]$script:pickerExit
            return $start
        }
        foreach ($testSelection in @('__ALL__', '__SKIP__', '__EMPTY__', '', "__ALL__`n__SKIP__")) {
            $script:pickerExit = 0; $script:pickerOutput = $testSelection
            $pickerSelected = @(Select-CleanGroupEntries $archivePlan 'fixture-fzf' -UserCache)
            $expected = $(if ($testSelection -ceq '__ALL__') { $archivePlan.Entries.Count } else { 0 })
            Assert-CleanTest ($pickerSelected.Count -eq $expected) '真实子进程选择结果区分全选、跳过、空选与冲突，不执行业务'
            $pickerRows = [IO.File]::ReadAllLines($script:pickerRowsPath)
            Assert-CleanTest ($pickerRows[0].StartsWith("__ALL__`t") -and $pickerRows[1].StartsWith("__SKIP__`t") -and $pickerRows.Count -eq ($archivePlan.Entries.Count + 2)) '首行全选、次行跳过，控制行不占真实候选编号'
            $cacheBinding = $script:pickerOptions | Where-Object { $_.StartsWith('--bind=') }
            Assert-CleanTest ($cacheBinding -cmatch 'enter:transform\[([^\]]+)\],space:transform\[([^\]]+)\]\+accept-non-empty') '回车按原行分派，空格仅在全选行清空旧勾选，随后确认'
        }
        Assert-CleanTest (@($script:pickerOptions | Where-Object { $_ -like '--bind=load:pos(1),*' }).Count -eq 1) '缓存菜单加载后默认聚焦首行全选'
        $script:pickerExit = 0; $script:pickerOutput = "0`t当前候选"
        Assert-CleanTest (@(Select-CleanGroupEntries $archivePlan 'fixture-fzf').Count -eq 1) '开发组选中的当前候选准确映射'
        Assert-CleanTest ($script:pickerOptions -ccontains $cacheBinding) '开发组与缓存组共用同一套按键'
        $actions = [regex]::Match($cacheBinding, 'enter:transform\[([^\]]+)\],space:transform\[([^\]]+)\]\+accept-non-empty')
        $onWindows = [Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT
        $expectedShell = if ($onWindows) { 'cmd.exe /d /s /c' } else { '/bin/sh -c' }
        Assert-CleanTest ($script:pickerOptions -ccontains ('--with-shell=' + $expectedShell)) '显式指定本平台解释器，用户 SHELL 不改变按键语法'
        foreach ($case in @(@(1, 0, 'clear-multi+accept-non-empty'), @(1, 1, 'toggle'), @(1, 13, 'toggle'), @(2, 0, 'clear-multi'), @(2, 2, ''))) {
            $command = $actions.Groups[$case[0]].Value.Replace('{n}', [string]$case[1])
            $action = if ($onWindows) { & cmd.exe /d /s /c $command } else { & /bin/sh -c $command }
            Assert-CleanTest ("$action" -ceq $case[2]) ('原始行号 ' + $case[1] + ' 对应的按键动作 ' + $case[0])
        }
        $script:pickerOutput = "1`t已有勾选`n__ALL__`t全选"
        Assert-CleanTest (@(Select-CleanGroupEntries $archivePlan 'fixture-fzf' -UserCache).Count -eq 2) '已有单项后在全选行提交仍展开完整候选'
        $sourceBack = $false
        $script:pickerOutput = "`n1`t第二个来源`n0`t第一个来源"
        $multiSources = @(Select-CleanGroupEntries $archivePlan 'fixture-fzf' -HarmonySource -Back ([ref]$sourceBack))
        $pickerRows = [IO.File]::ReadAllLines($script:pickerRowsPath)
        Assert-CleanTest ($script:pickerOptions -ccontains ($cacheBinding -replace ',left:abort$', '')) 'DevEco 来源使用相同按键并单独处理左键返回'
        Assert-CleanTest ($multiSources.Count -eq 2 -and $multiSources[0].Path -ceq $archivePlan.Entries[0].Path -and -not $sourceBack) 'DevEco 来源可多选，并按原列表顺序传入扫描'
        Assert-CleanTest ($pickerRows[0] -ceq "__ALL__`t全选兼容的 DevEco Emulator" -and $pickerRows[1] -ceq "__SKIP__`t跳过鸿蒙模拟器日志" -and ($script:pickerOptions -clike '--expect=left*').Count -eq 1) 'DevEco 来源有首行全选、次行跳过和独立返回键'
        foreach ($leftExit in @(0, 1)) {
            $script:pickerExit = $leftExit; $script:pickerOutput = "left`n__ALL__"
            Assert-CleanTest (@(Select-CleanGroupEntries $archivePlan 'fixture-fzf' -HarmonySource -Back ([ref]$sourceBack)).Count -eq 0 -and $sourceBack) '左箭头单独表示返回，忽略附带的全选输出'
        }
        $script:pickerExit = 130; $script:pickerOutput = 'left'
        Assert-CleanTest (@(Select-CleanGroupEntries $archivePlan 'fixture-fzf' -HarmonySource -Back ([ref]$sourceBack)).Count -eq 0 -and -not $sourceBack) 'Esc 或中断不伪装成返回'
        $script:pickerExit = 130; $script:pickerOutput = '__ALL__'
        Assert-CleanTest (@(Select-CleanGroupEntries $archivePlan 'fixture-fzf' -UserCache).Count -eq 0) '中断状态即使带全选输出也不返回候选'
        $script:pickerExit = 2
        Assert-CleanThrows { Select-CleanGroupEntries $archivePlan 'fixture-fzf' -UserCache } '选择器失败不放行全选输出'
    } finally { Set-Item Function:New-CleanFzfStartInfo $pickerStartOriginal }
    $environmentBefore = @{}
    foreach ($key in @('FZF_DEFAULT_OPTS', 'FZF_DEFAULT_OPTS_FILE', 'FZF_DEFAULT_COMMAND')) { $environmentBefore[$key] = [Environment]::GetEnvironmentVariable($key, 'Process') }
    try {
        [Environment]::SetEnvironmentVariable('FZF_DEFAULT_OPTS', '--filter=unexpected --select-1 --query=bad', 'Process')
        [Environment]::SetEnvironmentVariable('FZF_DEFAULT_OPTS_FILE', 'C:\unexpected-options-file', 'Process')
        [Environment]::SetEnvironmentVariable('FZF_DEFAULT_COMMAND', 'echo unexpected', 'Process')
        $info = New-CleanFzfStartInfo 'fixture-fzf' @('--multi', '--no-sort')
        Assert-CleanTest (-not $info.EnvironmentVariables.ContainsKey('FZF_DEFAULT_COMMAND') -and $env:FZF_DEFAULT_COMMAND -ceq 'echo unexpected') '选择器默认命令仅从子环境移除'
        Assert-CleanTest (-not $info.EnvironmentVariables.ContainsKey('FZF_DEFAULT_OPTS') -and -not $info.EnvironmentVariables.ContainsKey('FZF_DEFAULT_OPTS_FILE')) '有害fzf默认参数仅从子进程移除'
        Assert-CleanTest ([Environment]::GetEnvironmentVariable('FZF_DEFAULT_OPTS', 'Process') -ceq '--filter=unexpected --select-1 --query=bad') '父进程有值状态原样保留'
        Remove-Item Env:FZF_DEFAULT_OPTS -ErrorAction SilentlyContinue
        $info = New-CleanFzfStartInfo 'fixture-fzf' @('--multi')
        Assert-CleanTest (-not [Environment]::GetEnvironmentVariables().Contains('FZF_DEFAULT_OPTS')) '父进程未设置状态不被创建'
        [Environment]::SetEnvironmentVariable('FZF_DEFAULT_OPTS', '', 'Process')
        $emptyExists = [Environment]::GetEnvironmentVariables().Contains('FZF_DEFAULT_OPTS')
        $emptyValue = [Environment]::GetEnvironmentVariable('FZF_DEFAULT_OPTS', 'Process')
        $info = New-CleanFzfStartInfo 'fixture-fzf' @('--multi')
        Assert-CleanTest ($emptyExists -eq [Environment]::GetEnvironmentVariables().Contains('FZF_DEFAULT_OPTS') -and $emptyValue -ceq [Environment]::GetEnvironmentVariable('FZF_DEFAULT_OPTS', 'Process')) '宿主实际空值语义原样保留'
    } finally {
        foreach ($key in $environmentBefore.Keys) {
            if ($null -eq $environmentBefore[$key]) { Remove-Item ('Env:' + $key) -ErrorAction SilentlyContinue }
            else { [Environment]::SetEnvironmentVariable($key, $environmentBefore[$key], 'Process') }
        }
    }
    Assert-CleanTest ((Invoke-CleanDevelopmentStage $context -ReadAnswer { $null }) -eq -1) 'EOF取消整轮而非继续legacy'
    Assert-CleanTest ((Invoke-CleanDevelopmentStage $context -ReadAnswer { 'skip' }) -eq 0) '非空输入跳过开发阶段'
    $stageOriginals = @{}
    foreach ($name in @('Read-CleanChoice', 'Get-CleanPlan', 'Select-CleanGroupEntries', 'Initialize-CleanLog', 'Invoke-CleanPlan', 'Test-CleanFzf', 'Invoke-CleanDevelopmentStage', 'Invoke-CleanRegularPlan')) {
        $stageOriginals[$name] = (Get-Item ('Function:' + $name)).ScriptBlock
    }
    try {
        # 全部开发业务均拦截，只验证输入与编排，不依赖已安装 fzf 或真实用户目录。
        function Get-Command {
            param($Name, $CommandType, $ErrorAction)
            if ($Name -contains 'fzf.exe') { return [pscustomobject]@{ Source = 'fixture-fzf' } }
            Microsoft.PowerShell.Core\Get-Command @PSBoundParameters
        }
        function Test-CleanFzf { param($Executable) return $true }
        function Read-CleanChoice {
            param($Title, $Choices, [switch]$Dangerous, [switch]$AllowBack)
            $script:stageChoiceCalls++
            if ($script:stageChoiceCalls -eq 1) { return 1 }
            return 0
        }
        function Get-CleanPlan {
            param($Context, $Kind, $Project)
            return [pscustomobject]@{ Kind = $Kind; Project = ''; Notes = @(); Entries = @([pscustomobject]@{ Path = (Join-Path $temporary 'development-fixture') }) }
        }
        function Select-CleanGroupEntries {
            param($Plan, $Executable, [switch]$UserCache)
            $script:selectionCalls++
            if ($script:selectionCalls -eq 1 -or -not $script:replacementSelection) { return $Plan.Entries }
            return [pscustomobject]@{ Path = (Join-Path $temporary 'replacement-selection') }
        }
        function Initialize-CleanLog { param($Context) $script:stageLogCalls++ }
        function Invoke-CleanPlan {
            param($Plan, $Context)
            $script:stageExecuteCalls++
            $script:developmentExecutionPlan = $Plan
            if ($script:stageCancel) { throw (New-Object OperationCanceledException('fixture: development cancelled')) }
            return $script:stageExecuteResult
        }
        $script:selectionCalls = 0; $script:replacementSelection = $false
        $enterKey = [ConsoleKeyInfo]::new([char]13, [ConsoleKey]::Enter, $false, $false, $false)
        $leftKey = [ConsoleKeyInfo]::new([char]0, [ConsoleKey]::LeftArrow, $false, $false, $false)
        $escapeKey = [ConsoleKeyInfo]::new([char]27, [ConsoleKey]::Escape, $false, $false, $false)
        $spaceKey = [ConsoleKeyInfo]::new([char]32, [ConsoleKey]::Spacebar, $false, $false, $false)
        $tabKey = [ConsoleKeyInfo]::new([char]9, [ConsoleKey]::Tab, $false, $false, $false)
        $eofKey = [ConsoleKeyInfo]::new([char]26, [ConsoleKey]::Z, $false, $false, $true)
        foreach ($finalKey in @($enterKey, $escapeKey, $spaceKey, $tabKey, $eofKey)) {
            $script:stageChoiceCalls = 0; $script:stageLogCalls = 0; $script:stageExecuteCalls = 0
            $script:stageCancel = $false; $script:stageExecuteResult = 0
            $keys = New-Object 'Collections.Generic.Queue[ConsoleKeyInfo]'
            $keys.Enqueue($finalKey)
            if ($finalKey.Key -in @([ConsoleKey]::Spacebar, [ConsoleKey]::Tab)) { $keys.Enqueue($enterKey) }
            $stageResult = Invoke-CleanDevelopmentStage $context -ReadAnswer { '' } -ReadConfirmation {
                Read-CleanDevelopmentConfirmation -ReadKey { $keys.Dequeue() }
            }
            if ($finalKey.KeyChar -eq [char]26) {
                Assert-CleanTest ($stageResult -eq -1 -and $script:stageExecuteCalls -eq 0 -and $script:stageLogCalls -eq 0) '开发最终确认EOF取消整轮，不执行或初始化业务日志'
            } elseif ($finalKey.Key -eq [ConsoleKey]::Enter) {
                Assert-CleanTest ($stageResult -eq 0 -and $script:stageExecuteCalls -eq 1 -and $script:stageLogCalls -eq 1) '开发最终确认只按回车执行所选清单'
            } else {
                Assert-CleanTest ($stageResult -eq 0 -and $script:stageExecuteCalls -eq 0 -and $script:stageChoiceCalls -eq 1) '开发最终确认Esc或非空回车取消阶段并返回常规'
            }
        }
        $script:stageChoiceCalls = 0; $script:stageExecuteCalls = 0; $script:stageLogCalls = 0
        $script:selectionCalls = 0; $script:replacementSelection = $true
        $keys = New-Object 'Collections.Generic.Queue[ConsoleKeyInfo]'
        $keys.Enqueue($leftKey); $keys.Enqueue($enterKey)
        $stageResult = Invoke-CleanDevelopmentStage $context -ReadAnswer { '' } -ReadConfirmation {
            Read-CleanDevelopmentConfirmation -ReadKey { $keys.Dequeue() }
        }
        Assert-CleanTest ($stageResult -eq 0 -and $script:selectionCalls -eq 2 -and $script:stageChoiceCalls -eq 2 -and $script:stageLogCalls -eq 1 -and $script:stageExecuteCalls -eq 1 -and $script:developmentExecutionPlan.Entries[0].Path.EndsWith('replacement-selection')) '开发最终确认左键重开当前组选项，原选中项不执行，新选中项只在回车确认后执行'
        $script:replacementSelection = $false
        $script:stageChoiceCalls = 0; $script:stageExecuteCalls = 0
        $script:stageExecuteResult = 2
        $stageResult = Invoke-CleanDevelopmentStage $context -ReadAnswer { '' } -ReadConfirmation { 'confirm' }
        Assert-CleanTest ($stageResult -eq 2 -and $script:stageExecuteCalls -eq 1 -and $script:stageChoiceCalls -eq 1) '开发执行失败立即结束阶段并返回未完成数量'
        $script:stageChoiceCalls = 0; $script:stageCancel = $true
        Assert-CleanThrows { Invoke-CleanDevelopmentStage $context -ReadAnswer { '' } -ReadConfirmation { 'confirm' } } '开发阶段取消异常不会被组内错误处理吞掉'
        & {
            $trace = New-Object 'Collections.Generic.List[string]'
            $groupChoices = New-Object 'Collections.Generic.Queue[int]'
            foreach ($groupChoice in @(-1, 3, 3, 3, 0)) { $groupChoices.Enqueue($groupChoice) }
            $sourceChoices = New-Object 'Collections.Generic.Queue[string]'
            foreach ($sourceChoice in @('skip', 'back', 'all', 'second')) { $sourceChoices.Enqueue($sourceChoice) }
            $fileChoices = New-Object 'Collections.Generic.Queue[string]'
            foreach ($fileChoice in @('back', 'select', 'select')) { $fileChoices.Enqueue($fileChoice) }
            $confirmations = New-Object 'Collections.Generic.Queue[string]'
            foreach ($decision in @('back', 'confirm')) { $confirmations.Enqueue($decision) }
            function Read-CleanChoice {
                param($Title, $Choices, [switch]$AllowBack)
                Assert-CleanTest $AllowBack '开发组允许返回进入提示'
                $trace.Add('groups')
                return $groupChoices.Dequeue()
            }
            function Get-CleanHarmonyEmulator {
                param($Context, [switch]$ListCompatible)
                Assert-CleanTest $ListCompatible '开发阶段选择前列出兼容来源'
                return @('first.exe', 'second.exe')
            }
            function Get-CleanPlan {
                param($Context, $Kind, $Project, [string[]]$HarmonyEmulators)
                $trace.Add('scan ' + ($HarmonyEmulators -join ','))
                return [pscustomobject]@{ Kind = $Kind; Project = $Project; Notes = @(); Entries = @([pscustomobject]@{ Path = (Join-Path $temporary 'fixture.log') }) }
            }
            function Select-CleanGroupEntries {
                param($Plan, $Executable, [switch]$HarmonySource, [ref]$Back)
                if ($HarmonySource) {
                    $trace.Add('sources')
                    switch ($sourceChoices.Dequeue()) {
                        'skip' { return @() }
                        'back' { $Back.Value = $true; return @() }
                        'all' { return $Plan.Entries }
                        'second' { return $Plan.Entries[1] }
                    }
                }
                $trace.Add('files')
                if ($fileChoices.Dequeue() -ceq 'back') { $Back.Value = $true; return @() }
                return $Plan.Entries
            }
            function Initialize-CleanLog { $trace.Add('log') }
            function Invoke-CleanPlan { $trace.Add('execute'); return 0 }
            $result = Invoke-CleanDevelopmentStage $context -ReadAnswer { $trace.Add('entry'); '' } -ReadConfirmation {
                $trace.Add('confirm')
                $confirmations.Dequeue()
            }
            Assert-CleanTest ($result -eq 0 -and ($trace -join '|') -ceq 'entry|groups|entry|groups|sources|groups|sources|groups|sources|scan first.exe,second.exe|files|sources|scan second.exe|files|confirm|files|confirm|log|execute|groups') '鸿蒙多来源逐层返回，跳过和返回之前不扫描，确认后只执行一次'
        }
        function Invoke-CleanDevelopmentStage {
            param($Context)
            switch ($script:developmentBehavior) {
                'error' { throw 'fixture: development initialization failed' }
                'cancel' { throw (New-Object OperationCanceledException('fixture: cancelled')) }
                'eof' { return -1 }
                'failed' { return 2 }
                default { return 0 }
            }
        }
        function Read-CleanChoice { param($Title, $Choices, [switch]$Dangerous, [switch]$AllowBack) return $script:regularChoices.Dequeue() }
        function Invoke-CleanRegularPlan {
            param($Plan, $Context)
            $script:regularExecuteCalls++
            $script:regularExecutionPlan = $Plan
            return [pscustomobject]@{ Failed = 0; Stopped = $false }
        }
        foreach ($behavior in @('failed', 'error', 'success', 'eof', 'cancel')) {
            $script:developmentBehavior = $behavior
            $script:regularChoices = New-Object 'Collections.Generic.Queue[int]'
            foreach ($choice in @(1, 1, 0)) { $script:regularChoices.Enqueue($choice) }
            $script:regularExecuteCalls = 0
            $script:CleanLog = Join-Path $temporary 'phase-flow.log'
            $errorText = ''
            try { Invoke-CleanInteractiveStages $context } catch { $errorText = $_.Exception.Message }
            if ($behavior -in @('eof', 'cancel')) {
                Assert-CleanTest ($errorText -ne '' -and $script:regularChoices.Count -eq 3 -and $script:regularExecuteCalls -eq 0) '开发EOF或取消立即停止，常规未进入'
            } else {
                Assert-CleanTest ($script:regularChoices.Count -eq 0 -and $script:regularExecuteCalls -eq 1) '开发成功、普通失败或初始化异常后均进入并执行常规确认清单'
                if ($behavior -eq 'success') { Assert-CleanTest ($errorText -eq '') '两个阶段完成后不虚报失败' }
                else { Assert-CleanTest ($errorText.Contains('存在未完成清理')) '常规成功仍保留此前开发未完成结果' }
            }
        }
        foreach ($finalChoice in @(0, 1)) {
            $script:developmentBehavior = 'success'
            $script:regularChoices = New-Object 'Collections.Generic.Queue[int]'
            foreach ($choice in @(1, -1, $finalChoice, 0)) { $script:regularChoices.Enqueue($choice) }
            $script:regularExecuteCalls = 0
            $script:selectionCalls = 0; $script:replacementSelection = $true
            $script:CleanLog = Join-Path $temporary 'phase-flow.log'
            Invoke-CleanInteractiveStages $context
            Assert-CleanTest ($script:selectionCalls -eq 2 -and $script:regularExecuteCalls -eq $finalChoice) '缓存最终确认左键重开同一选择列表，退出或最终确认分别为零次或一次清理'
            if ($finalChoice -eq 1) {
                Assert-CleanTest ($script:regularExecutionPlan.Entries[0].Path.EndsWith('replacement-selection')) '缓存清理只收到重选后的最终确认项'
            }
        }
        $interruptProbe = [PowerShell]::Create()
        $interruptState = [pscustomobject]@{ Regular = $false; Continued = $false }
        try {
            [void]$interruptProbe.AddScript({
                param($Source, $Probe)
                . $Source
                $script:InterruptState = $Probe
                function Invoke-CleanDevelopmentStage { param($Context) throw (New-Object Management.Automation.PipelineStoppedException) }
                function Read-CleanChoice { $script:InterruptState.Regular = $true; return 0 }
                Invoke-CleanInteractiveStages ([pscustomobject]@{})
                $script:InterruptState.Continued = $true
            }).AddArgument($scriptPath).AddArgument($interruptState)
            try { [void]$interruptProbe.Invoke() } catch [Management.Automation.PipelineStoppedException] { }
            Assert-CleanTest (-not $interruptState.Regular -and -not $interruptState.Continued -and $interruptProbe.InvocationStateInfo.State -ne 'Completed') 'Ctrl+C管道取消在独立runspace中传播，不进入常规或吞成成功'
        } finally { $interruptProbe.Dispose() }
    } finally {
        foreach ($name in $stageOriginals.Keys) { Set-Item ('Function:' + $name) $stageOriginals[$name] }
        Remove-Item Function:Get-Command
        $script:CleanLog = $null
    }
    $selected = [pscustomobject]@{ Kind = $archivePlan.Kind; Project = $archivePlan.Project; Entries = $one; SelectedOnly = $true }
    $failed = Invoke-CleanPlan $selected $context
    Assert-CleanTest ($failed -eq 0 -and [IO.File]::Exists($keep)) '分组仅处理选中文件并保留元数据'
    Assert-CleanTest (@($archivePlan.Entries | Where-Object { [IO.File]::Exists($_.Path) }).Count -eq 1) '未选归档保留'
    $keyQueue = New-Object 'Collections.Generic.Queue[ConsoleKey]'
    $keyQueue.Enqueue([ConsoleKey]::DownArrow); $keyQueue.Enqueue([ConsoleKey]::Enter); $keyQueue.Enqueue([ConsoleKey]::Escape)
    $choice = Read-CleanChoice 'fixture danger' @('cancel', 'delete') -Dangerous -ReadKey { $keyQueue.Dequeue() }
    Assert-CleanTest ($choice -eq 0 -and $keyQueue.Count -eq 0) '危险选项普通回车不执行，Esc取消'
    $keyQueue.Enqueue([ConsoleKey]::DownArrow); $keyQueue.Enqueue([ConsoleKey]::Spacebar)
    Assert-CleanTest ((Read-CleanChoice 'fixture danger' @('cancel', 'delete') -Dangerous -AllowBack -ReadKey { $keyQueue.Dequeue() }) -eq 1) '危险操作只在选中后空格确认'
    Assert-CleanTest ((Read-CleanChoice 'fixture danger' @('cancel', 'delete') -Dangerous -AllowBack -ReadKey { [ConsoleKey]::LeftArrow }) -eq -1) '最终确认左键单独返回上一步'
    Assert-CleanTest ((Read-CleanChoice 'fixture danger' @('cancel', 'delete') -Dangerous -AllowBack -ReadKey { [ConsoleKey]::Escape }) -eq 0) '最终确认Esc仍取消当前操作'
    Assert-CleanTest ((Read-CleanChoice 'category' @('cancel', 'cleanup') -ReadKey { [ConsoleKey]::LeftArrow }) -eq 0) '类别菜单的左键仍取消'
    $stageFile = Join-Path $context.Local 'Temp/stage.txt'
    Write-CleanFixture $stageFile
    [IO.File]::SetLastWriteTimeUtc($stageFile, $context.Now.AddDays(-10))
    $stagePlan = Get-CleanPlan $context 'cache'
    $removeOriginal = (Get-Item Function:Remove-CleanTree).ScriptBlock
    function Remove-CleanTree { param($Path) throw 'fixture: delete failed' }
    $script:CleanLog = Join-Path $temporary 'failure-output.log'
    $failureOutput = @(Invoke-CleanPlan $stagePlan $context 6>&1)
    $failed = $failureOutput[-1]
    Assert-CleanTest ($failed -eq 1 -and [IO.File]::Exists($stageFile)) '暂存后失败恢复准确源位置'
    $failureDisplay = ($failureOutput | ForEach-Object { $_.ToString() }) -join [Environment]::NewLine
    $failureLog = [IO.File]::ReadAllText($script:CleanLog)
    Assert-CleanTest ($failureDisplay.Contains('fixture: delete failed') -and $failureDisplay.Contains($stageFile) -and $failureLog.Contains('fixture: delete failed') -and $failureLog.Contains($stageFile)) '删除失败具体原因与目标路径同时输出到终端信息流和日志'
    $script:CleanLog = $null
    Set-Item Function:Remove-CleanTree $removeOriginal
    # 分别在选中后、单项复检前及暂存后注入写入，不把已失效的快照送入重试。
    foreach ($when in @('confirmed', 'entry', 'staged')) {
        & {
            $scope = Join-Path $temporary ('changing-' + $when)
            $isolated = [pscustomobject]@{ Profile = $scope; Local = (Join-Path $scope 'Local'); Now = [DateTime]::UtcNow }
            $active = Join-Path $isolated.Local 'Temp/active.txt'
            $stable = Join-Path $isolated.Local 'Temp/stable.txt'
            foreach ($path in @($active, $stable)) {
                Write-CleanFixture $path
                [IO.File]::SetLastWriteTimeUtc($path, $isolated.Now.AddDays(-10))
            }
            $plan = Get-CleanPlan $isolated 'cache'
            $plan | Add-Member -NotePropertyName SelectedOnly -NotePropertyValue $true
            if ($when -eq 'confirmed') { Write-CleanFixture $active 'changed' }
            $stampOriginal = (Get-Item Function:Get-CleanStamp).ScriptBlock
            $reads = @{ active = 0 }
            # 模拟缓存写入和复检交错。
            function Get-CleanStamp {
                param([string]$Path, [switch]$Content)
                if ($Path -ceq $active) { $reads.active++ }
                if (($when -eq 'entry' -and $Path -ceq $active -and $reads.active -eq 2) -or
                    ($when -eq 'staged' -and [IO.Path]::GetFileName($Path) -like '.JobsClean-*' -and -not [IO.File]::Exists($active))) {
                    Write-CleanFixture $Path 'changed'
                }
                & $stampOriginal $Path -Content:$Content
            }
            $script:CleanLog = Join-Path $scope 'fixture.log'
            $result = Invoke-CleanRegularPlan $plan $isolated -ReadAnswer { throw '变化项不得提示重试' }
            $log = [IO.File]::ReadAllText($script:CleanLog)
            Assert-CleanTest ($result.Failed -eq 1 -and -not $result.Stopped -and $log.Contains('清理结果：成功 1；仍可重试 0；保护保留 1')) ('变化项报告未完成，首轮不重试 ' + $when)
            Assert-CleanTest ([IO.File]::ReadAllText($active) -ceq 'changed' -and -not [IO.File]::Exists($stable)) ('保留变化内容，仍匹配的同组项完成 ' + $when)
            $script:CleanLog = $null
        }
    }
    # 失败重试只处理原确认范围；独立假用户避免已有夹具混入候选。
    $retryProfile = Join-Path $temporary 'retry-user'
    $retryContext = [pscustomobject]@{ Profile = $retryProfile; Local = (Join-Path $retryProfile 'Local'); Roaming = (Join-Path $retryProfile 'Roaming'); Now = [DateTime]::UtcNow }
    [void][IO.Directory]::CreateDirectory($retryContext.Roaming)
    $retryA = Join-Path $retryContext.Local 'Temp/a-success.txt'
    $retryB = Join-Path $retryContext.Local 'Temp/b-fail-once.txt'
    $retryC = Join-Path $retryContext.Local 'Temp/c-fail-twice.txt'
    foreach ($path in @($retryA, $retryB, $retryC)) { Write-CleanFixture $path; [IO.File]::SetLastWriteTimeUtc($path, $retryContext.Now.AddDays(-10)) }
    $retryPlan = Get-CleanPlan $retryContext 'cache'
    $entryOriginal = (Get-Item Function:Invoke-CleanEntry).ScriptBlock
    $script:retryEntryCalls = @{}
    $script:retryFailBudgets = @{ $retryA = 0; $retryB = 1; $retryC = 2 }
    $script:retryCancel = $false
    function Invoke-CleanEntry {
        param($Entry, $BackupRoot)
        $script:retryEntryCalls[$Entry.Path] = 1 + [int]$script:retryEntryCalls[$Entry.Path]
        if ($script:retryCancel) { throw (New-Object OperationCanceledException('fixture: cancelled')) }
        if ($script:retryEntryCalls[$Entry.Path] -le [int]$script:retryFailBudgets[$Entry.Path]) { throw 'fixture: temporarily locked' }
        & $entryOriginal $Entry $BackupRoot
    }
    $script:CleanLog = $null
    Initialize-CleanLog $retryContext
    $script:retryPrompts = 0
    $late = Join-Path $retryContext.Local 'Temp/late-unconfirmed.txt'
    $outcome = Invoke-CleanRegularPlan $retryPlan $retryContext -ReadAnswer {
        $script:retryPrompts++
        if ($script:retryPrompts -eq 1) { Write-CleanFixture $late; [IO.File]::SetLastWriteTimeUtc($late, $retryContext.Now.AddDays(-10)) }
        return ''
    }
    Assert-CleanTest ($outcome.Failed -eq 0 -and -not $outcome.Stopped -and $script:retryPrompts -eq 2) '连续失败后回车继续，最终恢复成功'
    Assert-CleanTest ($script:retryEntryCalls[$retryA] -eq 1 -and $script:retryEntryCalls[$retryB] -eq 2 -and $script:retryEntryCalls[$retryC] -eq 3) '每轮成功立即出队，只重试仍失败项目'
    Assert-CleanTest ([IO.File]::Exists($late) -and -not $script:retryEntryCalls.ContainsKey($late)) '重试期间新候选不加入授权清单'
    $retryLog = [IO.File]::ReadAllText($script:CleanLog)
    Assert-CleanTest ($retryLog.Contains('第 1 轮') -and $retryLog.Contains('第 3 轮') -and $retryLog.Contains('用户临时文件') -and -not $retryLog.Contains([string][char]27)) '轮次、类别和结果追加同一纯文本日志'
    foreach ($stopAnswer in @('n', ' ', $null)) {
        $retryPlan = Get-CleanPlan $retryContext 'cache'
        $script:retryFailBudgets[$late] = 100
        $before = [int]$script:retryEntryCalls[$late]
        $outcome = Invoke-CleanRegularPlan $retryPlan $retryContext -ReadAnswer { return $stopAnswer }
        Assert-CleanTest ($outcome.Failed -eq 1 -and $outcome.Stopped -and [IO.File]::Exists($late) -and $script:retryEntryCalls[$late] -eq $before + 1) '非空、空格或EOF停止，不额外清理'
    }
    $retryPlan = Get-CleanPlan $retryContext 'cache'
    $script:retryPrompts = 0
    $outcome = Invoke-CleanRegularPlan $retryPlan $retryContext -ReadAnswer {
        $script:retryPrompts++
        if ($script:retryPrompts -lt 3) { return '' }
        return 'stop'
    }
    Assert-CleanTest ($outcome.Failed -eq 1 -and $outcome.Stopped -and $script:retryPrompts -eq 3) '永久失败每轮重新询问，停止后保留失败结果'
    $retrySibling = Join-Path $retryContext.Local 'Temp/retry-unchanged.txt'
    Write-CleanFixture $retrySibling
    [IO.File]::SetLastWriteTimeUtc($retrySibling, $retryContext.Now.AddDays(-10))
    $script:retryFailBudgets[$retrySibling] = 1
    $retryPlan = Get-CleanPlan $retryContext 'cache'
    $script:retryPrompts = 0
    $before = [int]$script:retryEntryCalls[$late]
    $outcome = Invoke-CleanRegularPlan $retryPlan $retryContext -ReadAnswer {
        $script:retryPrompts++
        if ($script:retryPrompts -eq 1) {
            Write-CleanFixture $late 'concurrently changed'
            [IO.File]::SetLastWriteTimeUtc($late, $retryContext.Now.AddDays(-10))
            return ''
        }
        throw 'fixture: 已保护的项目不应再次询问'
    }
    Assert-CleanTest ($outcome.Failed -eq 1 -and -not $outcome.Stopped -and $script:retryPrompts -eq 1) '变化的失败项计入未完成，全部可重试项处理后停止询问'
    Assert-CleanTest ($script:retryEntryCalls[$late] -eq $before + 1 -and [IO.File]::ReadAllText($late) -eq 'concurrently changed') '重试保留原快照，变化项目不绕过复检'
    Assert-CleanTest ($script:retryEntryCalls[$retrySibling] -eq 2 -and -not [IO.File]::Exists($retrySibling)) '同轮完成仍与原确认快照一致的失败项'
    $retryLog = [IO.File]::ReadAllText($script:CleanLog)
    Assert-CleanTest ($retryLog.Contains('重试结果：成功 1；仍可重试 0；保护保留 1') -and $retryLog.Contains('保护保留（未完成，需重新选择并确认）：' + $late)) '日志分别报告重试成功和保护未完成'
    $script:retryCancel = $true
    $script:retryPrompts = 0
    [IO.File]::SetLastWriteTimeUtc($late, $retryContext.Now.AddDays(-10))
    $retryPlan = Get-CleanPlan $retryContext 'cache'
    Assert-CleanTest ($retryPlan.Entries.Count -eq 1) '取消夹具存在明确候选'
    Assert-CleanThrows { Invoke-CleanRegularPlan $retryPlan $retryContext -ReadAnswer { $script:retryPrompts++; return '' } } '取消异常立即传播'
    Assert-CleanTest ($script:retryPrompts -eq 0 -and [IO.File]::Exists($late)) '取消不吞掉、不提示重试、不继续清理'
    Set-Item Function:Invoke-CleanEntry $entryOriginal
    $script:CleanLog = $null
    $outside = Join-Path $temporary 'outside/preserve.txt'
    Write-CleanFixture $outside
    $link = Join-Path $context.Local 'pip/Cache/link'
    $linked = $false
    try { [void](New-Item -ItemType SymbolicLink -Path $link -Target ([IO.Path]::GetDirectoryName($outside)) -ErrorAction Stop); $linked = $true } catch { Write-Host 'SKIP: 当前用户不能创建符号链接，链接夹具另验。' }
    if ($linked) {
        $linkPlan = Get-CleanPlan $context 'dev-caches'
        Assert-CleanTest (@($linkPlan.Entries | Where-Object Path -eq $link).Count -eq 0 -and $linkPlan.Notes.Count -gt 0) '重解析候选排除并记录'
        Assert-CleanThrows { Assert-CleanPath (Join-Path $link 'preserve.txt') $profile } '重解析父链拒绝'
        Assert-CleanTest ([IO.File]::ReadAllText($outside) -eq 'fixture') '链接外部目标原样保留'
        if ([IO.Directory]::Exists($link)) { [IO.Directory]::Delete($link) }
        $externalIndex = Join-Path $temporary 'external-index'
        $externalFile = Join-Path $externalIndex ('ab/12/' + ('a' * 60))
        Write-CleanFixture $externalFile
        $stageLink = Join-Path $context.Local ('npm-cache/_cacache/.JobsClean-' + [guid]::NewGuid().ToString('N'))
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($stageLink))
        [void](New-Item -ItemType SymbolicLink -Path $stageLink -Target $externalIndex -ErrorAction Stop)
        try {
            $linkPlan = Get-CleanPlan $context 'dev-caches'
            Assert-CleanTest (@($linkPlan.Entries | Where-Object Path -eq $stageLink).Count -eq 0 -and $linkPlan.Notes.Count -gt 0) '即使目标具有合法索引布局，npm 暂存目录链接也不进入清单'
            Assert-CleanTest ([IO.File]::ReadAllText($externalFile) -ceq 'fixture') 'npm 暂存目录链接指向的外部文件保持原样'
        } finally { [IO.Directory]::Delete($stageLink) }
    }
    $package = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    $installer = Import-Module (Join-Path $package 'Scripts/PackageInstaller.psm1') -PassThru -DisableNameChecking
    $release = Join-Path $temporary 'standalone-release'
    & $installer { param($Source, $Destination) New-JobsPackageRelease $Source $Destination } $package $release | Out-Null
    Assert-CleanTest ([IO.File]::ReadAllText((Join-Path $release 'Scripts/Clean.ps1/Clean.ps1')) -ceq [IO.File]::ReadAllText($scriptPath)) '独立发布携带完整相同Clean无需外仓'
    Assert-CleanTest ([IO.File]::Exists((Join-Path $release 'Scripts/Clean.ps1/README.md'))) '独立发布携带就近说明'
    Remove-Module $installer
    Write-Host ('PASS: CleanTests (' + $checks + ' assertions)')
} finally {
    # 本轮唯一创建的临时根；先移除可能的链接夹具，再清理测试数据。
    if ([IO.Directory]::Exists($temporary)) { Remove-Item -LiteralPath $temporary -Recurse -Force }
}
