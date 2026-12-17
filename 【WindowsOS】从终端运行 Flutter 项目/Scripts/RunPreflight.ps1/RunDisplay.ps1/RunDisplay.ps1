# RunDisplay.ps1 | Flutter 运行链的终端展示。
# Created by Jobs on 2026年11月15日，星期日.
# 只格式化终端副本；返回数据、SDK原始日志与调用参数保持原文。

# 仅可靠交互控制台启用颜色；VT 不可用时不发送下划线控制序列。
function Test-JobsRunnerDisplayColor {
    $envVars = [Environment]::GetEnvironmentVariables('Process')
    if ($envVars.Contains('NO_COLOR') -or $env:PLAIN_OUTPUT -eq '1' -or $env:TERM -ieq 'dumb' -or $env:IS_SOURCETREE_RUNTIME -eq '1') { return $false }
    if ([string]::IsNullOrEmpty($env:TERM) -and [Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { return $false }
    foreach ($key in $envVars.Keys) { if ([string]$key -match '^SOURCE_?TREE') { return $false } }
    return (Test-JobsRunnerInteractiveMenu)
}
# 编译本进程的展示过滤器，不安装组件、不修改宿主或持久配置。
function Initialize-JobsRunnerDisplay {
    if('Jobs.RunnerDisplayV1.Formatter'-as[type]){return}
    Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Collections.Generic;
using System.Text;
using System.Text.RegularExpressions;
namespace Jobs.RunnerDisplayV1 {
    public static class Formatter {
        static readonly Regex Url = new Regex(@"\b[a-z][a-z0-9+.-]*://[^\s\x00-\x1f<>""'，。；：！？、（）【】《》「」『』“”‘’]+", RegexOptions.IgnoreCase);
        static readonly Regex Control = new Regex(@"\x1b(?:\[[0-?]*[ -/]*[@-~]|\][^\x07\x1b]*(?:\x07|\x1b\\))");
        static readonly Regex Sgr = new Regex(@"^\x1b\[[0-9;:]*m$");
        static bool UnmatchedClose(string text, int start, int end, char opening, char closing) {
            if (text[end - 1] != closing) return false;
            int balance = 0;
            for (int i = start; i < end; i++) {
                if (text[i] == opening) balance++;
                else if (text[i] == closing) balance--;
            }
            return balance < 0;
        }
        public static List<int[]> UrlRanges(string text) {
            var ranges = new List<int[]>();
            foreach (Match match in Url.Matches(text)) {
                int end = match.Index + match.Length;
                while (end > match.Index && (".,;:!?".IndexOf(text[end - 1]) >= 0 ||
                    UnmatchedClose(text, match.Index, end, '(', ')') ||
                    UnmatchedClose(text, match.Index, end, '[', ']') ||
                    UnmatchedClose(text, match.Index, end, '{', '}'))) end--;
                ranges.Add(new[] { match.Index, end });
            }
            return ranges;
        }
        static string FormatUrls(string text, bool underline, string tone, bool sdkComparison) {
            var styles = new Dictionary<int, string>();
            var visible = new StringBuilder();
            int offset = 0;
            foreach (Match match in Control.Matches(text)) {
                visible.Append(text, offset, match.Index - offset);
                if (Sgr.IsMatch(match.Value)) {
                    string previous;
                    styles.TryGetValue(visible.Length, out previous);
                    styles[visible.Length] = previous + match.Value;
                }
                offset = match.Index + match.Length;
            }
            visible.Append(text, offset, text.Length - offset);
            string plain = visible.ToString();
            var ranges = UrlRanges(plain);
            string linkStyle = "\x1b[" + (sdkComparison ? "94" : "32") + (underline ? ";4m" : "m");
            var active = new StringBuilder();
            var output = new StringBuilder();
            int nextRange = 0;
            bool inUrl = false;
            for (int i = 0; i <= plain.Length; i++) {
                string style;
                if (styles.TryGetValue(i, out style)) {
                    active.Append(style);
                    output.Append(style);
                    if (inUrl) output.Append(linkStyle);
                }
                if (i == plain.Length) break;
                if (nextRange < ranges.Count && ranges[nextRange][0] == i) {
                    inUrl = true;
                    output.Append(linkStyle);
                }
                output.Append(plain[i]);
                if (inUrl && ranges[nextRange][1] == i + 1) {
                    if (active.Length == 0) {
                        output.Append(underline ? "\x1b[24;" : "\x1b[").Append(tone).Append('m');
                    } else {
                        output.Append("\x1b[0m\x1b[").Append(tone).Append('m').Append(active);
                    }
                    inUrl = false;
                    nextRange++;
                }
            }
            return output.ToString();
        }
        static readonly Regex Label = new Regex(@"\[(会话|依赖|警告|错误|构建|运行|下载|SDK|日志)\]");
        static string Emoji(string label) {
            switch(label) { case "会话": return "💬"; case "依赖": return "📦"; case "警告": return "⚠️"; case "错误": return "❌"; case "构建": return "🔨"; case "运行": return "▶️"; case "下载": return "⬇️"; case "SDK": return "🧰"; default: return "📝"; }
        }
        public static string Format(string text, bool color, bool underline, string foreground) {
            return Format(text, color, underline, foreground, false);
        }
        public static string Format(string text, bool color, bool underline, string foreground, bool sdkComparison) {
            if(text == null) return "";
            if(text.IndexOf('\n')>=0 || text.IndexOf('\r')>=0) return Regex.Replace(text,@"[^\r\n]+",delegate(Match line){return Format(line.Value,color,underline,foreground,sdkComparison);});
            string labelled=Label.Replace(text, delegate(Match match) {
                string emoji=Emoji(match.Groups[1].Value);
                return text.Substring(0,match.Index).TrimEnd().EndsWith(emoji,StringComparison.Ordinal) ? match.Value : emoji+" "+match.Value;
            });
            string plain = Control.Replace(labelled, "");
            if (!color) return plain;
            bool error=Regex.IsMatch(plain,@"(?im)\[错误\]|\[ERROR\]|^\s*(?:❌|error\b|fail(?:ed)?\b)|Exception:");
            string tone=error ? "31" : foreground;
            string result=FormatUrls(labelled, underline, tone, sdkComparison && !error);
            return error ? "\x1b[31m"+result+"\x1b["+foreground+"m" : result;
        }
    }
    public sealed class Writer : TextWriter {
        readonly TextWriter target; readonly bool color, underline; readonly object gate=new object(); readonly StringBuilder pending=new StringBuilder();
        public Writer(TextWriter writer,bool useColor,bool useUnderline) {target=writer;color=useColor;underline=useUnderline;}
        public override Encoding Encoding {get{return target.Encoding;}}
        string Tone() {int n=(int)Console.ForegroundColor;int[] map={30,34,32,36,31,35,33,37,90,94,92,96,91,95,93,97};return n>=0&&n<map.Length?map[n].ToString():"39";}
        public override void Write(char value) {Write(value.ToString());}
        public override void Write(string value) {
            if(value==null)return;
            lock(gate){foreach(char ch in value){if(ch=='\r'||ch=='\n'){target.Write(Formatter.Format(pending.ToString(),color,underline,Tone()));pending.Length=0;target.Write(ch);}else{pending.Append(ch);if(pending.Length>=16384){target.Write(Formatter.Format(pending.ToString(),color,underline,Tone()));pending.Length=0;}}}}
        }
        public override void Flush() {lock(gate){if(pending.Length>0){target.Write(Formatter.Format(pending.ToString(),color,underline,Tone()));pending.Length=0;}target.Flush();}}
    }
}
'@
}
# 渲染脚本的结构化行，错误整行标红，URL单独绿色下划线。
function Write-JobsRunnerDisplayText {
    [CmdletBinding()]
    param([Parameter(Position=0)][AllowNull()][object]$Object,[switch]$NoNewline,[ConsoleColor]$ForegroundColor,[ConsoleColor]$BackgroundColor,[object]$Separator=' ')
    Initialize-JobsRunnerDisplay
    $text=if($Object-is[array]){$Object-join[string]$Separator}else{[string]$Object}
    $color=Test-JobsRunnerDisplayColor
    $property=$Host.UI.PSObject.Properties['SupportsVirtualTerminal']
    $underline=$color-and$null-ne$property-and[bool]$property.Value
    $comparison = (Get-Variable jobsRunnerSdkComparison -ValueOnly -ErrorAction SilentlyContinue) -eq $true
    if ($comparison) {
        $ForegroundColor = [ConsoleColor]::Green
        $PSBoundParameters['ForegroundColor'] = $ForegroundColor
    }
    $tone=if($PSBoundParameters.ContainsKey('ForegroundColor')){[int]$ForegroundColor}else{[int][Console]::ForegroundColor}
    $codes=@(30,34,32,36,31,35,33,37,90,94,92,96,91,95,93,97)
    $foreground=if($tone-ge0-and$tone-lt$codes.Count){[string]$codes[$tone]}else{'39'}
    $display=[Jobs.RunnerDisplayV1.Formatter]::Format($text,($color-and$underline),$underline,$foreground,$comparison)
    if($color-and-not$underline){
        $native=@{}
        if($PSBoundParameters.ContainsKey('BackgroundColor')){$native.BackgroundColor=$BackgroundColor}
        $normal=if($PSBoundParameters.ContainsKey('ForegroundColor')){$ForegroundColor}else{[Console]::ForegroundColor}
        if($display-match'(?im)\[错误\]|\[ERROR\]|^\s*(?:❌|error\b|fail(?:ed)?\b)|Exception:'){$normal=[ConsoleColor]::Red}
        $linkColor=if($comparison){[ConsoleColor]::Blue}else{[ConsoleColor]::Green}
        $offset=0
        foreach ($range in [Jobs.RunnerDisplayV1.Formatter]::UrlRanges($display)) {
            if ($range[0] -gt $offset) { Microsoft.PowerShell.Utility\Write-Host $display.Substring($offset, $range[0] - $offset) -ForegroundColor $normal -NoNewline @native }
            Microsoft.PowerShell.Utility\Write-Host $display.Substring($range[0], $range[1] - $range[0]) -ForegroundColor $linkColor -NoNewline @native
            $offset = $range[1]
        }
        if($offset-lt$display.Length){Microsoft.PowerShell.Utility\Write-Host $display.Substring($offset) -ForegroundColor $normal -NoNewline @native}
        if(-not$NoNewline){Microsoft.PowerShell.Utility\Write-Host}
        return
    }
    $options=@{NoNewline=[bool]$NoNewline}
    if($color-and$PSBoundParameters.ContainsKey('ForegroundColor')){$options.ForegroundColor=$ForegroundColor}
    if($color-and$PSBoundParameters.ContainsKey('BackgroundColor')){$options.BackgroundColor=$BackgroundColor}
    Microsoft.PowerShell.Utility\Write-Host $display @options
}
# SDK双流输出也经过展示过滤器，退出时精确还原原TextWriter。
function Start-JobsRunnerConsoleDisplay {
    Initialize-JobsRunnerDisplay
    $color=Test-JobsRunnerDisplayColor
    $property=$Host.UI.PSObject.Properties['SupportsVirtualTerminal'];$underline=$color-and$null-ne$property-and[bool]$property.Value
    $snapshot=[pscustomobject]@{Out=[Console]::Out;Error=[Console]::Error}
    [Console]::SetOut((New-Object Jobs.RunnerDisplayV1.Writer ([Console]::Out),($color-and$underline),$underline))
    [Console]::SetError((New-Object Jobs.RunnerDisplayV1.Writer ([Console]::Error),($color-and$underline),$underline))
    return $snapshot
}
# 正常、失败和可捕获中断均恢复本次接管的输出对象。
function Restore-JobsRunnerConsoleDisplay {
    param($Snapshot)
    if($null-eq$Snapshot){return}
    try { [Console]::Out.Flush();[Console]::Error.Flush() }
    finally { [Console]::SetOut($Snapshot.Out);[Console]::SetError($Snapshot.Error) }
}
