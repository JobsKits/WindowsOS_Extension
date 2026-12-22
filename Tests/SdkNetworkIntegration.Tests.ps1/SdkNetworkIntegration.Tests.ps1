# Windows网络选路分发、独立包、CLI及精确版本安装隔离回归。
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
$root=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$genesis=Split-Path -Parent (Split-Path -Parent $root)
$script:checks=0
function Assert-Integration([bool]$Ok,[string]$Text){$script:checks++;if(-not$Ok){throw $Text}}
$temporary = Join-Path ([IO.Path]::GetTempPath()) ([IO.Path]::GetRandomFileName())
if (Test-Path -LiteralPath $temporary) { throw '临时夹具目录已存在。' }
[void][IO.Directory]::CreateDirectory($temporary)
try {
    $canonical=Join-Path $root '【WindowsOS】Flutter开发相关辅助工具/Scripts'
    # SourceTree 两个独立模拟器复用扩展适配，其余包按各自仓库校验。
    function Get-SdkRouteBody([string]$Directory) {
        $file = Join-Path $Directory 'SdkDownloadRoute.ps1/SdkDownloadRoute.ps1'
        $text = [IO.File]::ReadAllText($file)
        $begin = $text.IndexOf('function script:Get-JobsSdkRoutePolicy')
        $end = $text.IndexOf('function script:Get-JobsSdkNativeWindowsProxy')
        if ($begin -lt 0 -or $end -le $begin) { throw ('缺少路由主体：' + $file) }
        return $text.Substring($begin,$end-$begin)
    }
    $body = Get-SdkRouteBody $canonical
    function Get-AdapterHashes([string]$Directory) {
        return @{
            Output = (Get-FileHash -LiteralPath (Join-Path $Directory 'SdkDownloadOutput.ps1/SdkDownloadOutput.ps1')).Hash
            Route = (Get-FileHash -LiteralPath (Join-Path $Directory 'SdkDownloadRoute.ps1/SdkDownloadRoute.ps1')).Hash
        }
    }
    $sourceTree = Join-Path $genesis 'JobsCommand@SourceTree/SourceTree@WindowsOS'
    $simulators = @('Android','Harmony' | ForEach-Object {
        Join-Path $sourceTree ('Scripts/Features/Jobs' + $_ + 'SimulatorCreator/Scripts')
    })
    $extensionHashes = Get-AdapterHashes $canonical
    $readmePath = Join-Path $canonical 'SdkDownloadRoute.ps1/README.md'
    $readme = (Get-FileHash -LiteralPath $readmePath).Hash
    # 两个独立包的说明多出目录和小标题，正文仍须与公共说明一致。
    $manual = [IO.File]::ReadAllText($readmePath)
    $manual = $manual.Replace('## 🔥', "[toc]`n`n## 🔥").Replace('该模块由同目录', "## 下载选路与重试`n`n该模块由同目录")
    $lines = [regex]::Match($manual, '当前总行数：(\d+)').Groups[1].Value
    $manual = $manual.Replace(('当前总行数：' + $lines), ('当前总行数：' + ([int]$lines + 1)))
    $checkedSimulators = 0
    $count = 0
    $areas = @(
        @{ Root=$root; Source=$canonical },
        @{ Root=(Join-Path $genesis 'JobsCommand@Flutter/Flutter@WindowsOS'); Source=(Join-Path $genesis 'JobsCommand@Flutter/Flutter@WindowsOS/Scripts') },
        @{ Root=$sourceTree; Source=(Join-Path $sourceTree 'Scripts') }
    )
    foreach ($area in $areas) {
        $files = @(Get-ChildItem -LiteralPath $area.Root -Filter SdkDownloadOutput.ps1 -File -Recurse)
        Assert-Integration ($files.Count -gt 0) ('未发现 SDK 源文件：' + $area.Root)
        $areaHashes = Get-AdapterHashes $area.Source
        foreach ($file in $files) {
            $count++
            $directory = if ($file.Directory.Name -ceq $file.Name) { $file.Directory.Parent.FullName } else { $file.Directory.FullName }
            $simulator = $directory -cin $simulators
            $expected = if ($simulator) { $extensionHashes } else { $areaHashes }
            Assert-Integration ((Get-FileHash -LiteralPath $file.FullName).Hash -ceq $expected.Output) ('输出适配副本不一致：'+$directory)
            Assert-Integration ((Get-FileHash -LiteralPath (Join-Path $directory 'SdkDownloadRoute.ps1/SdkDownloadRoute.ps1')).Hash -ceq $expected.Route) ('路由副本不一致：'+$directory)
            Assert-Integration ((Get-SdkRouteBody $directory) -ceq $body) ('跨仓路由实现不一致：'+$directory)
            $doc = Join-Path $directory 'SdkDownloadRoute.ps1/README.md'
            if ($simulator) {
                $checkedSimulators++
                Assert-Integration ([IO.File]::ReadAllText($doc) -ceq $manual) ('模拟器网络说明不一致：'+$directory)
            } else {
                Assert-Integration ((Get-FileHash -LiteralPath $doc).Hash -ceq $readme) ('网络说明不一致：'+$directory)
            }
        }
    }
    Assert-Integration ($checkedSimulators -eq 2) '两个 SourceTree 独立模拟器缺少网络资源'
    Assert-Integration ($count -ge 46) '三个仓的独立随包 SDK 网络资源全部纳入'
    foreach($name in @('JobsFlutterRunner','JobsFlutterTools')){
        $folder = @{JobsFlutterRunner='【WindowsOS】从终端运行 Flutter 项目'; JobsFlutterTools='【WindowsOS】Flutter开发相关辅助工具'}[$name]
        $module=Import-Module (Join-Path $root ($folder+'/Scripts/PackageInstaller.psm1')) -Force -PassThru -DisableNameChecking
        $release=New-JobsPackageRelease -PackagePath (Join-Path $root ($folder)) -Destination (Join-Path $temporary $name)
        Assert-Integration ([IO.File]::Exists((Join-Path $release 'Scripts/SdkDownloadRoute.ps1/SdkDownloadRoute.ps1'))-and[IO.File]::Exists((Join-Path $release 'Scripts/SdkDownloadRoute.ps1/README.md'))) 'release必须携带网络核心和同名说明'
        if($name-ceq'JobsFlutterTools'){Assert-Integration ([IO.File]::Exists((Join-Path $release 'Scripts/Actions/run/Scripts/SdkDownloadRoute.ps1/SdkDownloadRoute.ps1'))) '聚合子菜单运行资源也可独立解析'}
        Remove-Module $module
    }
    $libraryPath=Join-Path $genesis 'JobsCommand@Flutter/Flutter@WindowsOS/Scripts/FlutterTools.psm1'
    $library=Import-Module $libraryPath -Force -PassThru -DisableNameChecking
    $installed=& $library {
        param($Destination)
        Import-JobsSdkDownloadRoute
        $script:FixtureArchitecture=if($env:PROCESSOR_ARCHITECTURE-ceq'ARM64'){'arm64'}else{'x64'}
        $script:FixtureArchive='new-'+$script:FixtureArchitecture+'.zip'
        $script:FixtureSha256=if($script:FixtureArchitecture-ceq'arm64'){'c'*64}else{'b'*64}
        $script:FixtureArchiveRequests=New-Object 'Collections.Generic.List[string]'
        function script:Receive-JobsSdkWebFile {
            param($Uri,$Destination,$TimeoutSeconds,$ExpectedSha256)
            if($Uri.EndsWith('releases_windows.json')){
                $releases=@()
                foreach($architecture in @('x64','arm64')){
                    $releases+=[ordered]@{hash='old';channel='stable';version='3.20.0';dart_sdk_arch=$architecture;archive=('stable/windows/old-'+$architecture+'.zip');sha256=('a'*64)}
                    $releases+=[ordered]@{hash='new';channel='stable';version='3.99.0';dart_sdk_arch=$architecture;archive=('stable/windows/new-'+$architecture+'.zip');sha256=$(if($architecture-ceq'arm64'){'c'*64}else{'b'*64})}
                }
                $metadata=[ordered]@{base_url='https://storage.googleapis.com/flutter_infra_release/releases';current_release=@{stable='new'};releases=$releases}
                [IO.File]::WriteAllText($Destination,($metadata|ConvertTo-Json -Depth 6))
            }else{
                if(-not$Uri.EndsWith('/'+$script:FixtureArchive)-or$ExpectedSha256-cne$script:FixtureSha256){throw 'requested stable并未使用当前架构的current_release归档和对应SHA'}
                $script:FixtureArchiveRequests.Add($Uri)
                [IO.File]::WriteAllText($Destination,'fake archive')
            }
        }
        function script:Expand-Archive {param($LiteralPath,$DestinationPath)$path=Join-Path $DestinationPath 'flutter/bin/flutter.bat';[void][IO.Directory]::CreateDirectory((Split-Path -Parent $path));[IO.File]::WriteAllText($path,'fixture')}
        $result=Install-JobsFlutterSdk $Destination stable
        if($script:FixtureArchiveRequests.Count-ne1){throw 'SDK安装必须只获取一次当前架构的精确归档'}
        return $result
    } (Join-Path $temporary 'install')
    Assert-Integration ([IO.File]::Exists((Join-Path $installed 'bin/flutter.bat'))) 'JobsCommand@SourceTree稳定版获取使用精确新归档且只在完整后发布'
    Remove-Module $library
    if([Environment]::OSVersion.Platform-ne[PlatformID]::Win32NT){
        $fake=Join-Path $temporary 'flutter.exe'
        [IO.File]::WriteAllText($fake,"#!/bin/sh`nprintf '{`"sdk`":`"fixture`"}'`n",(New-Object Text.UTF8Encoding($false)))
        & /bin/chmod u+x $fake
        $argv=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('["--version","--machine"]'))
        $start=New-Object Diagnostics.ProcessStartInfo;$start.FileName=Join-Path $PSHOME 'pwsh'
        $start.ArgumentList.Add('-NoLogo');$start.ArgumentList.Add('-NoProfile');$start.ArgumentList.Add('-File');$start.ArgumentList.Add((Join-Path $canonical 'SdkDownloadRoute.ps1/SdkDownloadRoute.ps1'));$start.ArgumentList.Add('-RunTool');$start.ArgumentList.Add($fake);$start.ArgumentList.Add('-RunDirectory');$start.ArgumentList.Add($temporary);$start.ArgumentList.Add('-RunArgumentsBase64');$start.ArgumentList.Add($argv)
        $start.UseShellExecute=$false;$start.RedirectStandardOutput=$true;$start.RedirectStandardError=$true
        $process=New-Object Diagnostics.Process;$process.StartInfo=$start;[void]$process.Start();$output=$process.StandardOutput.ReadToEndAsync();$errors=$process.StandardError.ReadToEndAsync()
        if(-not$process.WaitForExit(15000)){$process.Kill();throw 'CLI隔离夹具超时'}
        $stdout=$output.GetAwaiter().GetResult();$stderr=$errors.GetAwaiter().GetResult()
        Assert-Integration ($process.ExitCode-eq0-and$stdout-ceq'{"sdk":"fixture"}') ('CLI不得污染machine stdout：'+$stdout+' / '+$stderr)
        Assert-Integration ($stderr.Contains('第 1 次')-and$stderr.Contains('获取成功')) 'CLI选路/重试诊断单独写stderr'
        $process.Dispose()
        [IO.File]::WriteAllText($fake,"#!/bin/sh`nexit 130`n",(New-Object Text.UTF8Encoding($false)))
        $cancel=New-Object Diagnostics.Process;$cancel.StartInfo=$start;[void]$cancel.Start()
        $cancelOut=$cancel.StandardOutput.ReadToEndAsync();$cancelError=$cancel.StandardError.ReadToEndAsync()
        if(-not$cancel.WaitForExit(15000)){$cancel.Kill();throw '取消CLI夹具超时'}
        Assert-Integration ($cancel.ExitCode-eq130-and$cancelOut.GetAwaiter().GetResult()-ceq''-and$cancelError.GetAwaiter().GetResult().Contains('已取消')) '原生130终止CLI，不能重新开始或污染machine stdout'
        $cancel.Dispose()
    }
    Write-Host ('PASS: SdkNetworkIntegration.Tests.ps1 ('+$script:checks+' assertions; no SDK/network/registry)')
} finally {if([IO.Directory]::Exists($temporary)){Remove-Item -LiteralPath $temporary -Recurse -Force}}
