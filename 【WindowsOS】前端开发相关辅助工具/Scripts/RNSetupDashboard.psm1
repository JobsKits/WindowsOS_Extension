# RNSetupDashboard.psm1 | JobsFrontendTools RN 配置窗口
# Created by Jobs on 2026年12月17日，星期四.
Set-StrictMode -Version 2.0
Import-Module (Join-Path $PSScriptRoot 'SetupConnector.psm1') -DisableNameChecking
Import-Module (Join-Path $PSScriptRoot 'SelectionPanel.psm1') -DisableNameChecking

$script:rnLanguages = @('zh-Hans','zh-Hant','bo','en','ja','fr','es','de','ru','ko')
$script:rnStrings = @{
    title = @('RN 项目配置','RN 專案設定','RN ལས་གཞི་སྒྲིག་འགོད།','RN project setup','RN プロジェクト設定','Configuration du projet RN','Configurar proyecto RN','RN-Projekt einrichten','Настройка проекта RN','RN 프로젝트 설정')
    ready = @('空选仅配置公共依赖。iOS 和 macOS 请在 Mac 上配置。','空選僅設定共用相依套件。iOS 和 macOS 請在 Mac 上設定。','འདེམས་མེད་ན་སྤྱིའི་བརྟེན་ཆས་ཙམ། iOS དང་ macOS ལ་ Mac དགོས།','No selection sets up shared dependencies only. Use a Mac for iOS and macOS.','未選択なら共通依存関係のみ。iOS と macOS は Mac で設定します。','Sans sélection, seules les dépendances communes sont installées. Mac requis pour iOS et macOS.','Sin selección, solo dependencias comunes. Usa un Mac para iOS y macOS.','Ohne Auswahl nur gemeinsame Abhängigkeiten. iOS und macOS benötigen einen Mac.','Без выбора — только общие зависимости. Для iOS и macOS нужен Mac.','미선택 시 공통 의존성만 설치합니다. iOS와 macOS는 Mac에서 설정하세요.')
    platforms = @('选择需要配置的平台（多选）','選擇需要設定的平台（多選）','སྟེགས་བུ་འདེམས། (མང་པོ་)','Choose platforms (multiple)','設定する対象を選択（複数可）','Choisir les plateformes','Elegir plataformas (varias)','Plattformen auswählen','Выберите платформы','플랫폼 선택 (복수 선택)')
    common = @('公共','共用','སྤྱི་','Shared','共通','Commun','Común','Gemeinsam','Общее','공통')
    partial = @('部分完成','部分完成','ཆ་ཤས་གྲུབ།','Partly done','一部完了','Partiel','Parcial','Teilerfolg','Частично','부분 완료')
    attention = @('待处理','待處理','སྒུག་བཞིན།','Needs action','要対応','À traiter','Pendiente','Aktion nötig','Нужно действие','조치 필요')
    start = @('开始配置','開始設定','སྒྲིག་འགོད་འགོ་འཛུགས།','Start setup','設定を開始','Configurer','Configurar','Einrichten','Настроить','설정 시작')
    logs = @('打开日志','開啟記錄','ཟིན་ཐོ་ཁ་ཕྱེ།','Open logs','ログを開く','Ouvrir les journaux','Abrir registros','Protokolle öffnen','Журнал','로그 열기')
    sdk = @('Android SDK 组件','Android SDK 元件','Android SDK ཆ་ཤས།','Android SDK packages','Android SDK コンポーネント','Composants SDK Android','Paquetes SDK Android','Android SDK-Pakete','Пакеты Android SDK','Android SDK 구성요소')
    packages = @('项目依赖','專案相依套件','ལས་གཞིའི་བརྟེན་ཆས།','Project dependencies','プロジェクトの依存関係','Dépendances','Dependencias','Abhängigkeiten','Зависимости','프로젝트 의존성')
    starting = @('正在打开终端','正在開啟終端','མཐའ་སྣེ་འབྱེད་བཞིན།','Opening terminal','ターミナルを開いています','Ouverture du terminal','Abriendo la terminal','Terminal wird geöffnet','Открытие терминала','터미널 여는 중')
    waiting = @('等待终端输入','等待終端輸入','མཐའ་སྣེར་ནང་འཇུག་ལ་སྒུག་བཞིན།','Waiting for terminal input','ターミナルでの入力待ち','En attente de saisie dans le terminal','Esperando entrada en la terminal','Warten auf Eingabe im Terminal','Ожидание ввода в терминале','터미널 입력 대기 중')
    running = @('进行中','進行中','སྒྲུབ་བཞིན།','In progress','実行中','En cours','En curso','In Arbeit','Выполняется','진행 중')
    done = @('全部完成','全部完成','ཚང་མ་གྲུབ་ཟིན།','All complete','すべて完了','Tout terminé','Todo listo','Alles erledigt','Всё готово','모두 완료')
    failed = @('未完成','未完成','གྲུབ་མེད།','Incomplete','未完了','Inachevé','Sin completar','Unvollständig','Не завершено','미완료')
    cancelled = @('已取消','已取消','ཕྱིར་འཐེན་བྱས་ཟིན།','Cancelled','キャンセル済み','Annulé','Cancelado','Abgebrochen','Отменено','취소됨')
}

function Get-JobsRNSetupText {
    param([string]$Key, [string]$Language)
    $index = [Array]::IndexOf($script:rnLanguages, $Language)
    if ($index -lt 0) { $index = 3 }
    return $script:rnStrings[$Key][$index]
}

function New-JobsRNSetupState {
    $run = @{
        State='ready'; Current='common'; Active=-1; Read=0; Worker=$null; Folder=''; Finished=$false
        Targets=[ordered]@{ android=$true; windows=$false; web=$false; ohos=$false }
        Stages=[ordered]@{
            common=@('project','packages'); android=@('tools','sdk'); windows=@('rnw','vs','nuget')
            web=@('web','dom'); ohos=@('harmony','clt','rnoh')
        }
        Starts=@{}; Ends=@{}; Nodes=@{}; Results=@{}; Claimed=@(); Sealed=$false; WaitStart=$null
    }
    foreach ($keys in $run.Stages.Values) {
        foreach ($stage in $keys) { $run.Nodes[$stage]='pending' }
    }
    return $run
}

# 同一个窗口线程处理勾选和平台领取，只有已交付的目标不能撤销。
function Send-JobsRNSetupTarget {
    param([hashtable]$Run, [string]$Sequence)
    if ($Run.Sealed -or $Run.Current -or $Sequence -cne [string]($Run.Claimed.Count+1)) {
        throw 'RN 配置队列请求异常。'
    }
    $target = 'end'
    foreach ($name in $Run.Targets.Keys) {
        if ($Run.Targets[$name] -and $Run.Claimed -notcontains $name) { $target=$name; break }
    }
    $reply = Join-Path $Run.Folder ("target-$Sequence")
    [IO.File]::WriteAllText($reply+'.tmp',$target,[Text.UTF8Encoding]::new($false))
    [IO.File]::Move($reply+'.tmp',$reply)
    if ($target -eq 'end') { $Run.Sealed=$true; return }
    $Run.Claimed += $target
    $Run.Current = $target
}

function Update-JobsRNSetupState {
    param([hashtable]$Run, $Record)
    if ($Run.Finished) { return }
    $state = $Record.state
    if ($state -eq 'waiting') {
        if ($Run.Active -ge 0) { $Run.WaitStart=[long]$Record.time }
        $Run.State='waiting'
        return
    }
    if ($null -ne $Run.WaitStart) {
        $activeStage=$Run.Stages[$Run.Current][$Run.Active]
        $Run.Starts[$activeStage] += [Math]::Max([long]0,([long]$Record.time-$Run.WaitStart))
        $Run.WaitStart=$null
    }
    if ($state -eq 'resume') { $Run.State='running'; return }
    if ($state -eq 'request') { Send-JobsRNSetupTarget $Run $Record.stage; return }
    $previous = $Run.Active
    $key = $Run.Current
    $now = [long]$Record.time
    $result = 'done'
    if ($state -eq 'running') {
        if (-not $key -or $Run.Stages[$key][$previous+1] -cne $Record.stage) {
            throw 'RN 配置阶段顺序异常。'
        }
        $Run.Active++
        $Run.Starts[$Record.stage]=$now
        $Run.Nodes[$Record.stage]='running'
        $Run.State='running'
    } elseif ($state -in @('passed','error','attention')) {
        if (-not $key -or $Record.stage -cne $key -or $previous -lt 0 -or
            ($state -eq 'passed' -and $previous -ne $Run.Stages[$key].Count-1)) {
            throw 'RN 配置阶段结果异常。'
        }
        if ($state -eq 'error') { $result='failed' }
        if ($state -eq 'attention') { $result='attention' }
        $Run.Current=''
        $Run.Active=-1
    } elseif ($state -in @('done','failed','cancelled')) {
        $goals = if ($Run.Claimed.Count) { $Run.Claimed } else { 'common' }
        $success = @($goals | Where-Object { $Run.Results[$_] -eq 'done' }).Count
        if ($state -eq 'done' -and (-not $Run.Sealed -or $success -ne @($goals).Count)) { $state='failed' }
        $result=$state
        if ($state -eq 'failed' -and $success -gt 0 -and $Run.Claimed.Count) { $state='partial' }
        $Run.State=$state
        $Run.Finished=$true
    } else { throw 'RN 配置状态异常。' }
    if ($previous -ge 0) {
        $stage = $Run.Stages[$key][$previous]
        $Run.Nodes[$stage]=$result
        $Run.Ends[$stage]=$now
        if ($state -ne 'running') { $Run.Results[$key]=$result }
    }
}

function Read-JobsRNSetupEvents {
    param([hashtable]$Run)
    $exited = $Run.Worker.HasExited
    $file = Join-Path $Run.Folder 'events.jsonl'
    if ([IO.File]::Exists($file)) {
        $lines = [IO.File]::ReadAllLines($file)
        while ($Run.Read -lt $lines.Length) {
            try { $record = $lines[$Run.Read] | ConvertFrom-Json -ErrorAction Stop }
            catch { if ($exited) { throw }; return }
            Update-JobsRNSetupState $Run $record
            $Run.Read++
        }
    }
    if ($exited -and -not $Run.Finished) {
        $state = if ($Run.Worker.ExitCode -in @(130,1223,-1073741510)) { 'cancelled' } else { 'failed' }
        Update-JobsRNSetupState $Run @{state=$state;time=[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()}
    }
}

function New-JobsRNSetupConsoleInfo {
    param([string]$Project, [string]$Id)
    $worker = Join-Path (Split-Path -Parent $PSScriptRoot) 'Support/JobsFrontendTools.ps1'
    if ([IO.Directory]::Exists($worker)) {
        if ([IO.File]::GetAttributes($worker) -band [IO.FileAttributes]::ReparsePoint) { throw '前端工具脚本目录不能是链接。' }
        $worker = Join-Path $worker 'JobsFrontendTools.ps1'
    }
    if (-not [IO.File]::Exists($worker)) { throw '缺少本包的前端工具脚本。' }
    # 真实控制台负责原有自述、回车确认及所有后续输入，工程路径不经过 cmd.exe。
    $start = New-Object Diagnostics.ProcessStartInfo
    $start.FileName = Join-Path $PSHOME 'powershell.exe'
    $start.UseShellExecute = $true
    $start.WorkingDirectory = $PSScriptRoot
    $start.Arguments = '-NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File "' + $worker +
        '" -Kind rn -Action configure -SetupId ' + $id + ' -Project "' + [IO.Path]::Combine($Project,'.') +
        '" -ContextMenuTitle "🚀 一键配置 RN 项目"'
    return $start
}

function Start-JobsRNSetupConsole {
    param([hashtable]$Run, [string]$Project)
    $id = [guid]::NewGuid().ToString('N')
    $start = New-JobsRNSetupConsoleInfo $Project $id
    $Run.Folder = Join-Path ([IO.Path]::GetTempPath()) ('JobsRNSetup-' + $id)
    [void][IO.Directory]::CreateDirectory($Run.Folder)
    $Run.Worker = [Diagnostics.Process]::Start($start)
    $Run.State = 'starting'
}

function Show-JobsRNSetupDashboard {
    param([Parameter(Mandatory)][string]$Project)
    Add-Type -AssemblyName System.Windows.Forms
    [Windows.Forms.Application]::EnableVisualStyles()
    $run = New-JobsRNSetupState
    $form = New-Object Windows.Forms.Form
    $form.StartPosition='CenterScreen'
    $form.ClientSize=[Drawing.Size]::new(920,730)
    $form.MinimumSize=[Drawing.Size]::new(800,470)
    $form.Font=[Drawing.Font]::new('Segoe UI',10)
    $form.AutoScaleMode='Dpi'
    $heading = New-Object Windows.Forms.Label
    $heading.Font=[Drawing.Font]::new($form.Font.FontFamily,19,[Drawing.FontStyle]::Bold)
    $heading.TextAlign='MiddleLeft'
    $heading.SetBounds(24,16,860,46)
    $projectName = New-Object Windows.Forms.Label
    $projectName.AutoEllipsis=$true
    $projectName.Text=$Project
    $projectName.SetBounds(26,68,858,32)
    $projectName.Anchor=$heading.Anchor='Top,Left,Right'
    $platforms = New-Object Windows.Forms.FlowLayoutPanel
    $platforms.SetBounds(24,92,872,36)
    $platforms.Anchor='Top,Left,Right'
    $selection = New-Object Windows.Forms.Label
    $selection.AutoSize=$true
    $selection.Margin=[Windows.Forms.Padding]::new(2,6,14,0)
    $platforms.Controls.Add($selection)
    $labels = @{ android='Android'; windows='WindowsOS'; web='Web'; ohos='HarmonyOS' }
    $checks = @{}
    foreach ($target in $run.Targets.Keys) {
        $check = New-Object Windows.Forms.CheckBox
        $check.Tag=$target
        $check.Text=$labels[$target]
        $check.AutoSize=$true
        $check.Checked=$run.Targets[$target]
        $check.Add_CheckedChanged({
            param($option,$event)
            $run.Targets[$option.Tag]=$option.Checked
            & $setStyle
        })
        $checks[$target]=$check
        $platforms.Controls.Add($check)
    }
    $body = New-Object Windows.Forms.Panel
    $body.SetBounds(16,132,888,500)
    $body.Anchor='Top,Left,Bottom,Right'
    $body.AutoScroll=$true
    $rows=@{}
    foreach ($target in $run.Stages.Keys) {
        $row = New-Object Windows.Forms.TableLayoutPanel
        $row.Dock='Top'
        $row.Height=100
        $row.ColumnCount=4
        $row.RowCount=1
        [void]$row.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('Absolute',152))
        for ($i=0;$i -lt 3;$i++) {
            [void]$row.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('Percent',100/3))
        }
        $label = New-Object Windows.Forms.Label
        $label.Dock='Fill'
        $label.Font=[Drawing.Font]::new($form.Font.FontFamily,12,[Drawing.FontStyle]::Bold)
        $label.TextAlign='MiddleLeft'
        $label.Padding=[Windows.Forms.Padding]::new(10,0,0,0)
        $row.Controls.Add($label,0,0)
        $group=@{Panel=$row; Label=$label; Steps=@(); Nodes=@{}}
        $rows[$target]=$group
        foreach ($key in $run.Stages[$target]) {
            $tile = New-Object Windows.Forms.Panel
            $tile.Margin=[Windows.Forms.Padding]::new(0)
            $tile.Dock='Fill'
            $tile.Tag=@{Target=$target; Index=$group.Steps.Count}
            $tile.Add_Paint({
                param($cell,$event)
                $g=$event.Graphics
                $g.SmoothingMode='AntiAlias'
                $lineGroup=$rows[$cell.Tag.Target]
                $widths=@(foreach ($step in $lineGroup.Steps) { $step.Cell.ClientSize.Width })
                $height=$cell.ClientSize.Height
                $y=[single]($height*0.53)
                $x=[single]($cell.ClientSize.Width/2.0)
                foreach ($line in (Get-JobsSetupConnectorParts $widths $cell.Tag.Index $lineGroup.Nodes)) {
                    Write-JobsSetupConnector $g $line $y ($height/55.0) $palette[$lineGroup.Nodes[$line.Target]] $palette.pending
                }
                $radius=[single]($height*0.056)
                $dot=[Drawing.SolidBrush]::new($cell.ForeColor)
                try { $g.FillEllipse($dot,($x-$radius),($y-$radius),(2*$radius),(2*$radius)) }
                finally { $dot.Dispose() }
            })
            $name = New-Object Windows.Forms.Label
            $name.Font=[Drawing.Font]::new($form.Font,[Drawing.FontStyle]::Bold)
            $name.TextAlign='MiddleCenter'
            $name.Height=41
            $name.Dock='Top'
            $duration = New-Object Windows.Forms.Label
            $duration.Height=32
            $duration.TextAlign='MiddleCenter'
            $duration.Dock='Bottom'
            $tile.Controls.AddRange(@($name,$duration))
            $row.Controls.Add($tile,($group.Steps.Count+1),0)
            $group.Steps+=@{Cell=$tile;Title=$name;Duration=$duration;Key=$key}
        }
        $body.Controls.Add($row)
        $row.BringToFront()
    }
    $palette=@{}
    $status = New-Object Windows.Forms.Label
    $status.SetBounds(24,636,860,38)
    $status.Anchor='Bottom,Left,Right'
    $status.TextAlign='MiddleCenter'
    $footer=New-Object Windows.Forms.FlowLayoutPanel
    $footer.Dock='Bottom'
    $footer.Height=56
    $footer.FlowDirection='RightToLeft'
    $footer.Padding=[Windows.Forms.Padding]::new(0,3,20,0)
    $startButton=New-Object Windows.Forms.Button
    $logButton=New-Object Windows.Forms.Button
    foreach ($button in @($logButton,$startButton)) {
        $button.AutoSize=$true
        $button.MinimumSize=[Drawing.Size]::new(122,36)
        $button.FlatStyle='Flat'
        $footer.Controls.Add($button)
    }
    $form.Controls.AddRange(@($heading,$projectName,$platforms,$body,$status,$footer))
    $setStyle={
        $settings=Read-JobsPanelPreferences
        $language=Resolve-JobsPanelLanguage $settings.Language
        $dark=(Resolve-JobsPanelTheme $settings.Theme) -eq 'dark'
        $high=[Windows.Forms.SystemInformation]::HighContrast
        $palette.pending=if ($dark) { [Drawing.Color]::Silver } else { [Drawing.Color]::DimGray }
        $palette.running=if ($dark) { [Drawing.Color]::LightGreen } else { [Drawing.Color]::FromArgb(19,111,59) }
        $palette.done=if ($dark) { [Drawing.Color]::SkyBlue } else { [Drawing.Color]::FromArgb(19,86,170) }
        $palette.failed=if ($dark) { [Drawing.Color]::Salmon } else { [Drawing.Color]::Firebrick }
        $palette.partial=$palette.attention=$palette.cancelled=$palette.waiting=if ($dark) { [Drawing.Color]::Gold } else { [Drawing.Color]::SaddleBrown }
        $form.ForeColor=if ($dark) { [Drawing.Color]::WhiteSmoke } else { [Drawing.Color]::FromArgb(28,33,40) }
        $form.BackColor=if ($dark) { [Drawing.Color]::FromArgb(34,37,42) } else { [Drawing.Color]::WhiteSmoke }
        if ($high) {
            $form.ForeColor=[Drawing.SystemColors]::WindowText
            $form.BackColor=[Drawing.SystemColors]::Window
            foreach ($key in @($palette.Keys)) { $palette[$key]=$form.ForeColor }
        }
        $form.Text=$heading.Text=Get-JobsRNSetupText title $language
        $projectName.ForeColor=$palette.done
        $status.Text=Get-JobsRNSetupText $run.State $language
        $status.ForeColor=if ($palette.ContainsKey($run.State)) { $palette[$run.State] } else { $form.ForeColor }
        $startButton.Text=Get-JobsRNSetupText start $language
        $logButton.Text=Get-JobsRNSetupText logs $language
        $logButton.Enabled=[IO.Directory]::Exists($run.Folder)
        $selection.Text=Get-JobsRNSetupText platforms $language
        $labels.common=Get-JobsRNSetupText common $language
        $names=@{
            project='Node.js · package.json'; packages=(Get-JobsRNSetupText packages $language)
            tools='JDK / Android SDK'; sdk=(Get-JobsRNSetupText sdk $language)
            rnw='React Native for Windows'; vs='Visual Studio · SDK'; nuget='NuGet'
            dom='React DOM'; web='React Native Web'
            harmony='RNOH'; clt='DevEco / CLT'; rnoh='RNOH / OHPM'
        }
        $now=if ($null -ne $run.WaitStart) { $run.WaitStart } else { [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() }
        foreach ($target in $run.Stages.Keys) {
            $group=$rows[$target]
            if ($target -ne 'common') {
                $checks[$target].Enabled= -not ($run.Sealed -or $run.Finished -or $run.Claimed -contains $target)
                $group.Panel.Visible=$run.Targets[$target]
                if (-not $run.Targets[$target]) { continue }
            }
            $group.Label.Text=$labels[$target]
            $group.Label.ForeColor=if ($run.Results[$target] -eq 'done') { $palette.running } else { $form.ForeColor }
            foreach ($step in $group.Steps) {
                $key=$step.Key
                $state=$run.Nodes[$key]
                $group.Nodes[$step.Cell.Tag.Index]=$state
                $step.Title.Text=$names[$key]
                $step.Cell.ForeColor=$palette[$state]
                if ($run.Starts.ContainsKey($key)) {
                    $end=if ($run.Ends.ContainsKey($key)) { $run.Ends[$key] } else { $now }
                    $time=[TimeSpan]::FromMilliseconds([Math]::Max([long]0,($end-$run.Starts[$key])))
                    $elapsed=('{0:00}:{1:00}' -f [Math]::Floor($time.TotalMinutes),$time.Seconds)
                    $step.Cell.AccessibleDescription=Get-JobsRNSetupText $state $language
                    $step.Duration.Text=if ($state -in 'failed','attention') { $step.Cell.AccessibleDescription+' · '+$elapsed } else { $elapsed }
                }
                $step.Cell.Invalidate()
            }
        }
    }
    $timer = New-Object Windows.Forms.Timer
    $timer.Interval=450
    $timer.Add_Tick({
        if ($run.Worker -and -not $run.Finished) {
            try { Read-JobsRNSetupEvents $run }
            catch [IO.IOException] { return }
            catch {
                Update-JobsRNSetupState $run @{state='failed';time=[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()}
                [void][Windows.Forms.MessageBox]::Show($form,$_.Exception.Message,$form.Text)
            }
        }
        & $setStyle
    })
    $startButton.Add_Click({
        $startButton.Enabled=$false
        try { Start-JobsRNSetupConsole $run $Project }
        catch {
            Update-JobsRNSetupState $run @{state='failed';time=[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()}
            [void][Windows.Forms.MessageBox]::Show($form,$_.Exception.Message,$form.Text)
        }
        & $setStyle
    })
    $logButton.Add_Click({ Start-Process explorer.exe -ArgumentList ('"'+$run.Folder+'"') })
    $form.Add_Shown({
        $screen=[Windows.Forms.Screen]::FromControl($form).WorkingArea
        if ($form.Height -gt $screen.Height) {
            $form.Height=$screen.Height
            $form.Top=$screen.Top
        }
    })
    $form.Add_FormClosing({
        param($window,$event)
        if ($run.Worker -and -not $run.Finished -and $event.CloseReason -eq 'UserClosing') {
            $event.Cancel=$true
            $window.WindowState='Minimized'
        }
    })
    try {
        & $setStyle
        $timer.Start()
        [void]$form.ShowDialog()
    } finally {
        $timer.Dispose()
        $form.Dispose()
        if ($run.Worker) { $run.Worker.Dispose() }
    }
}

Export-ModuleMember -Function Show-JobsRNSetupDashboard
