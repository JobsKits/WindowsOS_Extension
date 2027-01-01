# Action.psm1 | JobsProjectWebsite
# Created by Jobs on 2026年12月28日，星期一.
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'Common.psm1') -DisableNameChecking
Import-Module (Join-Path $PSScriptRoot 'GitHealth.psm1') -DisableNameChecking -ErrorAction Stop

# 仅读取选中目录的 README，并以所属 GitHub 仓库限定可接受的站点。
function Resolve-JobsPagesUrl {
    param([object[]]$Addresses, [string]$Readme, [string]$RelativePath = '')
    $published = $RelativePath -replace '@Pods$', ''
    $leaf = ($RelativePath -split '/')[-1]
    $pattern = '(?<!!)\[(?:\*\*)?([^\[\]*\r\n]{1,120})(?:\*\*)?\]\(<?(https://[A-Za-z0-9-]+\.github\.io/[^\s()<>]*)>?\)'
    $links = [regex]::Matches($Readme, $pattern, 'IgnoreCase')
    $declared = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    $explicit = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    $origin = @{}
    $github = @{}
    $all = @{}
    $remote = '^(?:(?:https?://(?:[^/\s@]+@)?github\.com(?::(?:80|443))?|ssh://(?:git@)?(?:github\.com(?::22)?|ssh\.github\.com:443)|git://github\.com(?::9418)?)/|(?:git@)?github\.com:)([a-z0-9][a-z0-9-]{0,38})/([a-z0-9_.-]+)/?$'
    foreach ($address in $Addresses) {
        if ($address.Url -match '[^\x21-\x7e]' -or $address.Url -notmatch $remote) { continue }
        $owner = $Matches[1].ToLowerInvariant()
        $repo = $Matches[2] -replace '\.git$', ''
        if ($owner.EndsWith('-') -or -not $repo -or $repo -in @('.', '..')) { continue }
        $site = "https://$owner.github.io/"
        $url = if ($repo -eq "$owner.github.io") { $site } else { "$site$repo/" }
        $all[$url] = $true
        if ($address.Labels -match '^origin/') { $origin[$url] = $true }
        if ($address.Labels -match '^github/') { $github[$url] = $true }

        # 子目录只接受自己的明示地址。保留组件的部署层级，剥离本地 @Pods 后缀。
        $named = if ($RelativePath) { $leaf } else { $repo }
        $namedTitle = '^' + [regex]::Escape($named) + '\s*官网$'
        foreach ($link in $links) {
            $title = $link.Groups[1].Value.Trim()
            $isNamed = $title -match $namedTitle
            $general = $title -match '^(?:Pages\s*目标地址|项目官网|浏览官网|官网|GitHub\s*Pages)$'
            $component = $RelativePath -and $title -match '(?:^组件官网|汇总官网)$'
            if (-not ($isNamed -or $general -or $component)) { continue }

            $target = $link.Groups[2].Value
            [void]$declared.Add($target.TrimEnd('/') + '/')
            if (-not $target.StartsWith($site, [StringComparison]::OrdinalIgnoreCase)) { continue }
            $path = $target.Substring($site.Length)
            if ($path -notmatch '^(?:[A-Za-z0-9_.-]+(?:/[A-Za-z0-9_.-]+)*/?)?$' -or
                $path -match '(^|/)\.{1,2}(/|$)' -or $target -match '[^\x21-\x7e]') { continue }
            $path = $path.TrimEnd('/')
            if ($RelativePath) {
                $prefix = if ($url -eq $site) { '' } else { $repo }
                # OS@Extension 等一级目录可明确声明自己部署在仓库站点根路径。
                $direct = $isNamed -and $RelativePath -notmatch '/' -and $path -eq $prefix
                $base = if ($prefix) { [regex]::Escape($prefix) + '/' } else { '' }
                $child = $path -match ('^' + $base + '(?:[^/]+/)?' + [regex]::Escape($published) + '$')
                if (-not $direct -and -not $child) { continue }
            } elseif ($url -eq $site) {
                if ($path) { continue }
            } elseif ($path -ne $repo) {
                $parts = $path -split '/'
                if ($parts.Count -ne 2) { continue }
                $branch = $parts[0] -eq $repo -and ($title -match '^Pages\s*目标地址$' -or $parts[1] -eq 'portal')
                $hosted = $isNamed -and $parts[1] -eq $repo
                if (-not $branch -and -not $hosted) { continue }
            }
            [void]$explicit.Add($target.TrimEnd('/') + '/')
        }
    }
    if ($declared.Count -gt 1) { return }
    if ($explicit.Count -eq 1) { return @($explicit)[0] }
    if ($RelativePath -or $declared.Count) { return }
    foreach ($group in @($origin, $github, $all)) {
        if ($group.Count -eq 1) { return @($group.Keys)[0] }
    }
}
function Get-JobsWebsiteIndex {
    param([string]$Directory)
    foreach ($name in @('.官网', '官网')) {
        $folder = Get-Item -LiteralPath (Join-Path $Directory $name) -Force -ErrorAction SilentlyContinue
        if (-not $folder -or -not $folder.PSIsContainer -or $folder.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        $index = Get-Item -LiteralPath (Join-Path $folder.FullName 'index.html') -Force -ErrorAction SilentlyContinue
        if ($index -and -not $index.PSIsContainer -and -not ($index.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $index }
    }
}

# 选择时不读取 Git 配置，也不触发网络或自动安装。
function Select-JobsWebsite {
    param([string]$Relative)
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { return }
    $rows = @("本地官网（默认）  $Relative", '远程官网          已部署的 GitHub Pages')
    $links = @()
    if ($env:LOCALAPPDATA) { $links += Join-Path $env:LOCALAPPDATA 'Microsoft/WinGet/Links/fzf.exe' }
    $fzf = Find-JobsExecutable 'fzf.exe' $links
    if (-not $fzf) {
        Write-Host "回车打开 $Relative，按 R 选择 GitHub Pages，Esc 取消。"
        while ($true) {
            switch ([Console]::ReadKey($true).Key) {
                'Enter' { return 0 }
                'R' { return 1 }
                'Escape' { return }
                'LeftArrow' { return }
            }
        }
    }
    $keys = @('FZF_DEFAULT_OPTS','FZF_DEFAULT_OPTS_FILE','FZF_DEFAULT_COMMAND','FZF_DEFAULT_COMMAND_FILE')
    $saved = @{}
    $oldEncoding = [Console]::OutputEncoding
    try {
        foreach ($key in $keys) {
            $saved[$key] = [Environment]::GetEnvironmentVariable($key, 'Process')
            Remove-Item -LiteralPath ('Env:' + $key) -ErrorAction SilentlyContinue
        }
        $OutputEncoding = New-Object Text.UTF8Encoding($false)
        [Console]::OutputEncoding = $OutputEncoding
        $choice = @($rows | & $fzf --no-multi --layout=reverse --height=60% --border --prompt '打开项目官网 > ' --bind 'tab:down,shift-tab:up,left:abort' --header '↑/↓ 或 Tab 选择，回车确认，← / Esc / Ctrl+C 取消')
        if ($LASTEXITCODE -in @(1,130)) { return }
        if ($LASTEXITCODE -ne 0 -or $choice.Count -ne 1) { throw '选择失败，未打开官网。' }
        $selected = [Array]::IndexOf([string[]]$rows, [string]$choice[0])
        if ($selected -lt 0) { throw '无法识别所选官网。' }
        return $selected
    } finally {
        [Console]::OutputEncoding = $oldEncoding
        foreach ($key in $saved.Keys) {
            if ($null -ne $saved[$key]) { [Environment]::SetEnvironmentVariable($key, $saved[$key], 'Process') }
        }
    }
}

# 允许选中工作树的子目录，保留真实相对路径供 README 站点归属检查。
function Get-JobsRemoteAddresses {
    param([string]$Directory)
    $locations = @()
    foreach ($base in @($env:LOCALAPPDATA, $env:ProgramFiles)) {
        if ($base) {
            $locations += Join-Path $base 'Programs/Git/cmd/git.exe'
            $locations += Join-Path $base 'Git/cmd/git.exe'
            $locations += Join-Path $base 'Atlassian/SourceTree/git_local/bin/git.exe'
        }
    }
    Invoke-JobsWindowsGitHealth
    $git = Find-JobsExecutable 'git.exe' $locations
    if (-not $git) { return }
    $keys = @('GIT_DIR','GIT_WORK_TREE','GIT_COMMON_DIR','GIT_INDEX_FILE','GIT_OBJECT_DIRECTORY','GIT_ALTERNATE_OBJECT_DIRECTORIES',
              'GIT_PREFIX','GIT_NAMESPACE','GIT_CEILING_DIRECTORIES','GIT_DISCOVERY_ACROSS_FILESYSTEM','GIT_SUPER_PREFIX')
    $saved = @{}
    try {
        foreach ($key in $keys) {
            $saved[$key] = [Environment]::GetEnvironmentVariable($key, 'Process')
            Remove-Item -LiteralPath ('Env:' + $key) -ErrorAction SilentlyContinue
        }
        $root = Invoke-JobsProcess $git @('rev-parse', '--show-toplevel') $Directory
        if ($root.ExitCode -ne 0) { return }
        $top = $root.StdOut.TrimEnd([char[]]@(13,10))
        if (-not [IO.Path]::IsPathRooted($top)) { return }
        $top = [IO.Path]::GetFullPath($top)
        $relative = ''
        if ($top -ne $Directory) {
            $base = $top.TrimEnd([char[]]@('\','/')) + [IO.Path]::DirectorySeparatorChar
            if (-not $Directory.StartsWith($base, [StringComparison]::OrdinalIgnoreCase)) { return }
            $relative = $Directory.Substring($base.Length).Replace('\', '/')
            if (-not $relative) { return }
        }
        $names = Invoke-JobsProcess $git @('remote') $Directory
        if ($names.ExitCode -ne 0) { return }
        $addresses = @()
        foreach ($name in ($names.StdOut -split '\r?\n')) {
            if (-not $name) { continue }
            if ($name -match '^-|[\x00-\x1f\x7f]') { return }
            foreach ($kind in @('fetch','push')) {
                $setting = if ($kind -eq 'fetch') { 'url' } else { 'pushurl' }
                $raw = Invoke-JobsProcess $git @('config', '--null', '--get-all', "remote.$name.$setting") $Directory
                if ($raw.ExitCode -notin @(0,1) -or $raw.StdOut -match '[\x01-\x1f\x7f]') { return }
                $arguments = @('remote','get-url','--all')
                if ($kind -eq 'push') { $arguments += '--push' }
                $result = Invoke-JobsProcess $git ($arguments + $name) $Directory
                if ($result.ExitCode -ne 0) { return }
                foreach ($url in ($result.StdOut -split '\r?\n')) {
                    if ($url) { $addresses += [pscustomobject]@{ Url=$url; Labels=@("$name/$kind"); RelativePath=$relative } }
                }
            }
        }
        return $addresses
    } finally {
        foreach ($key in $saved.Keys) {
            if ($null -ne $saved[$key]) { [Environment]::SetEnvironmentVariable($key, $saved[$key], 'Process') }
        }
    }
}

function Test-JobsPagesHome {
    param([string]$Url, [string]$Directory)
    $curl = Join-Path $env:SystemRoot 'System32/curl.exe'
    if (-not (Test-Path -LiteralPath $curl -PathType Leaf)) { return $false }
    $arguments = @('-q', '--silent', '--head', '--proto', '=https', '--connect-timeout', '4',
                   '--max-time', '8', '-o', 'NUL', '-w', '%{http_code} %{content_type}', '--', $Url)
    $result = Invoke-JobsProcess $curl $arguments $Directory -TimeoutSeconds 10
    return $result.ExitCode -eq 0 -and $result.StdOut -match '^200 text/html\s*(?:;.*)?$'
}

# 使用当前用户的 HTTPS 处理程序，避免 .html 关联到编辑器时打开源码。
function Get-JobsHttpsBrowser {
    if (-not ('Jobs.ProjectWebsite.HttpsHandler' -as [type])) {
        Add-Type -ErrorAction Stop -TypeDefinition @'
using System;
using System.Text;
using System.Runtime.InteropServices;

namespace Jobs.ProjectWebsite {
    public static class HttpsHandler {
        [DllImport("shlwapi.dll", CharSet=CharSet.Unicode, ExactSpelling=true)]
        private static extern int AssocQueryStringW(uint flags, uint kind, string association,
            string verb, StringBuilder output, ref uint length);

        public static string Executable() {
            const uint ASSOCF_IS_PROTOCOL = 0x1000, ASSOCSTR_EXECUTABLE = 2;
            uint length = 32768;
            var output = new StringBuilder((int)length);
            int result = AssocQueryStringW(ASSOCF_IS_PROTOCOL, ASSOCSTR_EXECUTABLE,
                "https", "open", output, ref length);
            return result == 0 ? output.ToString() : null;
        }
    }
}
'@
    }
    return [Jobs.ProjectWebsite.HttpsHandler]::Executable()
}

function Invoke-JobsFeature {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Target)

    $folder = Get-Item -LiteralPath (Resolve-JobsTarget -Target $Target) -Force
    if (-not $folder.PSIsContainer -or ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return }
    $directory = $folder.FullName
    $index = Get-JobsWebsiteIndex $directory
    if (-not $index) { return }
    $choice = Select-JobsWebsite ($index.Directory.Name + '/index.html')
    if ($null -eq $choice -or $choice -notin @(0,1)) { return }
    if ($choice -eq 1) {
        $addresses = @(Get-JobsRemoteAddresses $directory)
        if (-not $addresses.Count) { return }
        $readme = Get-Item -LiteralPath (Join-Path $directory 'README.md') -Force -ErrorAction SilentlyContinue
        $content = ''
        if ($readme -and -not $readme.PSIsContainer -and -not ($readme.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            $content = [IO.File]::ReadAllText($readme.FullName)
        }
        $destination = Resolve-JobsPagesUrl $addresses $content $addresses[0].RelativePath
        if (-not $destination -or -not (Test-JobsPagesHome $destination $directory)) { return }
    } else {
        $browser = Get-JobsHttpsBrowser
        if (-not $browser -or -not [IO.Path]::IsPathRooted($browser) -or
            [IO.Path]::GetExtension($browser) -ine '.exe' -or -not [IO.File]::Exists($browser)) {
            throw '未找到默认 HTTPS 浏览器，未打开本地官网。'
        }
    }
    $current = Get-JobsWebsiteIndex $directory
    if (-not $current -or $current.FullName -cne $index.FullName) { return }
    if ($choice -eq 0) {
        Start-Process -FilePath $browser -ArgumentList (Quote-JobsArgument $current.FullName) -ErrorAction Stop | Out-Null
    } else {
        Start-Process -FilePath $destination -ErrorAction Stop | Out-Null
    }
}

Export-ModuleMember -Function Invoke-JobsFeature
