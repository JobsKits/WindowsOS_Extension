# ProjectSetupProgress.psm1 | 真实阶段事件，与原始终端日志分开。
# Created by Jobs on 2026年10月28日，星期三.

# Jobs enter-choice emphasis is display-only; input and business decisions stay with callers.
function Test-JobsEnterChoiceColor {
    param([Collections.IDictionary]$Capabilities = $null)
    if ($null -eq $Capabilities) {
        try {
            $environment = [Environment]::GetEnvironmentVariables('Process')
            $Capabilities = @{ HostName = $Host.Name; InputRedirected = [Console]::IsInputRedirected; OutputRedirected = [Console]::IsOutputRedirected;
                               ErrorRedirected = [Console]::IsErrorRedirected; NoColorPresent = $environment.Contains('NO_COLOR');
                               PlainOutput = $env:PLAIN_OUTPUT; Term = $env:TERM; Windows = ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT); VirtualTerminal = $false; SourceTree = ($env:IS_SOURCETREE_RUNTIME -eq '1') }
            if ($null -ne $Host.UI.PSObject.Properties['SupportsVirtualTerminal']) { $Capabilities.VirtualTerminal = $Host.UI.SupportsVirtualTerminal }
            foreach ($key in $environment.Keys) { if ([string]$key -match '^(?i:SOURCE_?TREE)') { $Capabilities.SourceTree = $true; break } }
        } catch { return $false }
    }
    return ($Capabilities.HostName -eq 'ConsoleHost' -and -not $Capabilities.InputRedirected -and -not $Capabilities.OutputRedirected -and
            -not $Capabilities.ErrorRedirected -and -not $Capabilities.NoColorPresent -and $Capabilities.PlainOutput -ne '1' -and
            $Capabilities.Term -ine 'dumb' -and (-not [string]::IsNullOrEmpty($Capabilities.Term) -or ($Capabilities.Contains('Windows') -and $Capabilities.Windows)) -and -not $Capabilities.SourceTree -and $Capabilities.VirtualTerminal)
}
# Older hosts keep native colors without sending unsupported bold escape sequences.
function Test-JobsEnterChoiceBold {
    $property = $Host.UI.PSObject.Properties['SupportsVirtualTerminal']
    return ($null -ne $property -and [bool]$property.Value)
}
# 识别展示地址边界，保留查询、编码与配对括号。
function Get-JobsUrlRanges {
    param([string]$Text)
    $pattern = '[A-Za-z][A-Za-z0-9+.-]*://[^\s<>"''\x1b]+'
    $punctuation = '，。；：！？、（）【】《》「」『』“”‘’'
    $offset = 0
    while ($offset -lt $Text.Length) {
        $match = [regex]::Match($Text.Substring($offset), $pattern)
        if (-not $match.Success) { break }
        $start = $offset + $match.Index
        $url = $match.Value
        foreach ($mark in $punctuation.ToCharArray()) {
            $at = $url.IndexOf($mark)
            if ($at -ge 0) { $url = $url.Substring(0, $at) }
        }
        while ($url.Length) {
            $last = $url.Substring($url.Length - 1, 1)
            $unmatched = $false
            foreach ($pair in @(@('(', ')'), @('[', ']'), @('{', '}'))) {
                if ($last -eq $pair[1] -and ([regex]::Matches($url, [regex]::Escape($pair[1]))).Count -gt ([regex]::Matches($url, [regex]::Escape($pair[0]))).Count) { $unmatched = $true }
            }
            if ('. , ; : ! ?'.Split(' ') -contains $last -or $unmatched) { $url = $url.Substring(0, $url.Length - 1) }
            else { break }
        }
        [pscustomobject]@{ Start = $start; End = $start + $url.Length }
        $offset = $start + $url.Length
    }
}
# 给可见地址标绿下划线，并恢复原SGR上下文。
function Format-JobsUrlText {
    param([AllowEmptyString()][string]$Text, [switch]$Color)
    $control = '\x1b\][^\x1b\x07]*(?:\x07|\x1b\\)|\x1b\[[0-?]*[ -/]*[@-~]'
    $sgr = '\x1b\[[0-9;:]*m'
    $value = [regex]::Replace($Text, $control, {
        param($match)
        if ($Color -and $match.Value -match ('^' + $sgr + '$')) { return $match.Value }
        return ''
    })
    if (-not $Color) { return $value }
    $styles = @{}; $visible = New-Object Text.StringBuilder; $offset = 0
    foreach ($match in [regex]::Matches($value, $sgr)) {
        [void]$visible.Append($value.Substring($offset, $match.Index - $offset))
        $index = $visible.Length
        if (-not $styles.ContainsKey($index)) { $styles[$index] = '' }
        $styles[$index] += $match.Value
        $offset = $match.Index + $match.Length
    }
    [void]$visible.Append($value.Substring($offset))
    $plain = $visible.ToString(); $starts = @{}; $ends = @{}
    foreach ($range in @(Get-JobsUrlRanges $plain)) { $starts[$range.Start] = $true; $ends[$range.End - 1] = $true }
    $escape = [string][char]27; $active = ''; $inUrl = $false; $output = New-Object Text.StringBuilder
    for ($index = 0; $index -le $plain.Length; $index++) {
        if ($styles.ContainsKey($index)) {
            $tokens = $styles[$index]; [void]$output.Append($tokens)
            foreach ($match in [regex]::Matches($tokens, $sgr)) {
                $token = $match.Value; $code = $token.Substring(2, $token.Length - 3)
                $fields = $code.Split(';'); $reset = $code -eq ''
                for ($item = 0; $item -lt $fields.Count; $item++) {
                    if ($fields[$item] -eq '0') { $reset = $true }
                    if (@('38', '48', '58') -contains $fields[$item] -and $item + 1 -lt $fields.Count) {
                        if ($fields[$item + 1] -eq '2') { $item += 4 }
                        elseif ($fields[$item + 1] -eq '5') { $item += 2 }
                    }
                }
                if ($reset) { $active = '' }
                $active += $token
            }
            if ($inUrl) { [void]$output.Append($escape + '[32;4m') }
        }
        if ($index -eq $plain.Length) { break }
        if ($starts.ContainsKey($index)) { [void]$output.Append($escape + '[32;4m'); $inUrl = $true }
        [void]$output.Append($plain[$index])
        if ($ends.ContainsKey($index)) { [void]$output.Append($escape + '[0m' + $active); $inUrl = $false }
    }
    return $output.ToString()
}
# 按现行询问规则合成展示字符串，保持输入原文。
function Format-JobsDisplayText {
    param([AllowEmptyString()][string]$Text, [switch]$Question, [switch]$Color, [string]$BaseStyle = '')
    if (-not $Color) { return (Format-JobsUrlText $Text) }

    $escape = [string][char]27
    if ($Question) {
        $plain = Format-JobsUrlText $Text
        if ($plain.Length -eq 0) { return $plain }
        return ($escape + '[1;31m' + $plain + $escape + '[0m')
    }

    $rendered = Format-JobsUrlText ($BaseStyle + $Text) -Color
    if ($BaseStyle) { $rendered += $escape + '[0m' }
    return $rendered
}
# 按调用者明确指定的ConsoleColor计算临时展示色。
function Get-JobsDisplayBaseStyle {
    param([Collections.IDictionary]$Parameters)
    $codes = @{ Black=30; DarkBlue=34; DarkGreen=32; DarkCyan=36; DarkRed=31; DarkMagenta=35; DarkYellow=33; Gray=37; DarkGray=90; Blue=94; Green=92; Cyan=96; Red=91; Magenta=95; Yellow=93; White=97 }
    $style = ''; $escape = [string][char]27
    if ($Parameters.ContainsKey('ForegroundColor')) { $style += $escape + '[' + $codes[[string]$Parameters.ForegroundColor] + 'm' }
    if ($Parameters.ContainsKey('BackgroundColor')) { $style += $escape + '[' + ($codes[[string]$Parameters.BackgroundColor] + 10) + 'm' }
    return $style
}
function Write-JobsEnterChoiceText {
    [CmdletBinding()]
    param([Parameter(Position=0)][AllowNull()][object]$Object, [switch]$NoNewline, [ConsoleColor]$ForegroundColor, [ConsoleColor]$BackgroundColor, [object]$Separator = ' ', [switch]$Question)
    $text = if ($Object -is [array]) { $Object -join [string]$Separator } else { [string]$Object }
    $plain = Format-JobsUrlText $text
    if (-not (Test-JobsEnterChoiceColor)) { Write-Host $plain -NoNewline:$NoNewline; return }
    $baseStyle = Get-JobsDisplayBaseStyle $PSBoundParameters
    $rendered = Format-JobsDisplayText $text -Question:$Question -Color -BaseStyle $baseStyle
    $message = New-Object Management.Automation.HostInformationMessage
    $message.Message = $plain
    $message.NoNewLine = [bool]$NoNewline
    if ($PSBoundParameters.ContainsKey('ForegroundColor')) { $message.ForegroundColor = $ForegroundColor }
    if ($PSBoundParameters.ContainsKey('BackgroundColor')) { $message.BackgroundColor = $BackgroundColor }
    Write-Information -MessageData $message -Tags 'JobsDisplay' -InformationAction SilentlyContinue
    [Console]::Write($rendered)
    if (-not $NoNewline) { [Console]::WriteLine() }
}
# Delegate the original reader, including secure input and EOF behavior, after prompt display.
function Read-JobsEnterChoiceHost {
    [CmdletBinding()]
    param([Parameter(Position=0)][string]$Prompt, [switch]$AsSecureString, [switch]$MaskInput)
    if (-not (Test-JobsEnterChoiceColor)) {
        $plainArguments = @{}
        foreach ($key in $PSBoundParameters.Keys) { $plainArguments[$key] = $PSBoundParameters[$key] }
        if ($plainArguments.ContainsKey('Prompt')) { $plainArguments.Prompt = Format-JobsUrlText $Prompt }
        return (Read-Host @plainArguments)
    }
    Write-JobsEnterChoiceText ($Prompt + ': ') -NoNewline -Question
    $readerArguments = @{}
    foreach ($key in $PSBoundParameters.Keys) {
        if ($key -ne 'Prompt') { $readerArguments[$key] = $PSBoundParameters[$key] }
    }
    return (Read-Host @readerArguments)
}

Set-StrictMode -Version 2.0
# 无会话时保持 CLI 可独立运行，不产生旁路文件。
function Set-JobsSetupProgress {
 param([string]$Node,[ValidateSet('pending','running','waiting','done','succeeded','failed','skipped','attention')][string]$State,[string]$Detail='',[string]$Version='',[switch]$UserInput)
 if($Node-ne'overall'-and$State-in@('running','waiting')){$script:activeNode=$Node}
 if (-not $env:JOBS_SETUP_SESSION) { return }
 $file=Join-Path $env:JOBS_SETUP_SESSION 'events.jsonl'
 $event=[ordered]@{time=(Get-Date).ToString('o');node=$Node;state=$State;detail=$Detail}
 if ($UserInput) { $event['userInput']=$true }
 if(-not[string]::IsNullOrWhiteSpace($Version)){$event['version']=$Version}
 [IO.File]::AppendAllText($file,($event|ConvertTo-Json -Compress)+[Environment]::NewLine,(New-Object Text.UTF8Encoding($false)))
}
# 只标记真实交互区间。自动选项、版本查询、工具下载和故障提示照常计时。
function Invoke-JobsSetupDecision {
    param([string]$Prompt, [scriptblock]$Reader, [string]$Node=(Get-JobsSetupActiveNode))
    if (-not $Node) { $Node='overall' }
    Set-JobsSetupProgress $Node waiting $Prompt -UserInput
    try { return & $Reader }
    finally { Set-JobsSetupProgress $Node running '终端已收回控制' -UserInput }
}

function Read-JobsSetupInput {
    param([string]$Prompt, [string]$Node='run.arguments', [switch]$HarmonyQuery)
    Invoke-JobsSetupDecision $Prompt {
        if ($HarmonyQuery) {
            Write-JobsEnterChoiceText ($Prompt+'：') -NoNewline -ForegroundColor Green
            return Read-Host
        }
        return Read-JobsEnterChoiceHost $Prompt
    } $Node
}
# 唯一工具版本源；损坏或缺失时明确标未检测，不伪造版本。
function Get-JobsSetupVersion {
 param([string]$Path=(Join-Path $PSScriptRoot 'SetupVersion.json'))
 try {
  $value=Get-Content -LiteralPath $Path -Raw -Encoding UTF8|ConvertFrom-Json
  if($value.version-cnotmatch'^\d+\.\d+\.\d+$'-or$value.build-cnotmatch'^\d{4}\.\d{2}\.\d{2}\.\d+$'){throw '工具版本格式无效'}
  return [pscustomobject]@{Version=$value.version;Build=$value.build;Label=('v'+$value.version+' build '+$value.build)}
 }catch{return [pscustomobject]@{Version=$null;Build=$null;Label='工具版本未检测'}}
}
# 兼容旧事件和未检测组件，版本展示与状态提示分开。
function Get-JobsSetupDetectedVersion {
 param($Value)
 if($null-ne$Value-and$null-ne$Value.PSObject.Properties['VersionText']-and-not[string]::IsNullOrWhiteSpace([string]$Value.VersionText)){return [string]$Value.VersionText}
 return '尚未检测'
}
# 返回当前真实子步骤，供等待/失败显示关联。
function Get-JobsSetupActiveNode { if(Get-Variable activeNode -Scope Script -ErrorAction SilentlyContinue){return $script:activeNode};return $null }
# 每次只交接一个步骤。由界面线程读取实时勾选并锁定，避免勾选变化与后台取队列产生竞态。
function Submit-JobsSetupStage {
    param([string]$Session, [hashtable]$Queue, [Collections.IDictionary]$Checks)
    $request = Join-Path $Session ('stage-' + $Queue.Index)
    if (-not [IO.File]::Exists($request)) { return }
    $next = $Checks.Values | Where-Object { $_.Checked -and $_.Enabled } | Select-Object -First 1
    $stage = if (-not $Queue.Common -and (($null -eq $next -and $Queue.Index -eq 0) -or
        ($null -ne $next -and $next.Tag -cne 'Ohos'))) { 'Common' }
    elseif ($null -ne $next) { $next.Tag }
    else { 'Done' }
    [IO.File]::WriteAllText(($request + '.tmp'), $stage)
    [IO.File]::Move(($request + '.tmp'), ($request + '.reply'))
    $Queue.Index++
    if ($stage -ceq 'Common') { $Queue.Common = $true }
    elseif ($stage -ceq 'Done') { foreach ($check in $Checks.Values) { $check.Enabled = $false } }
    else { $next.Enabled = $false }
}

function Request-JobsSetupStage {
    param([int]$Index)
    $request = Join-Path $env:JOBS_SETUP_SESSION ('stage-' + $Index)
    [IO.File]::WriteAllText($request, '')
    # 按实际轮询次数限时。作业被冻结时不消耗等待次数。
    for ($attempt = 0; $attempt -lt 1200; $attempt++) {
        if ([IO.File]::Exists($request + '.reply')) {
            return [IO.File]::ReadAllText($request + '.reply')
        }
        Start-Sleep -Milliseconds 50
    }
    throw '未收到配置窗口的下一步选择，本轮停止。'
}
Export-ModuleMember -Function Submit-JobsSetupStage,Request-JobsSetupStage,Set-JobsSetupProgress,Invoke-JobsSetupDecision,Read-JobsSetupInput,Get-JobsSetupActiveNode,Get-JobsSetupVersion,Get-JobsSetupDetectedVersion
