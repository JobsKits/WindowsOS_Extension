# ProjectSetupPresentation.psm1 | 一键配置仪表盘文字和耗时。
# Created by Jobs on 2026年12月12日，星期六.
$script:languages = @('zh-Hans','zh-Hant','bo','en','ja','fr','es','de','ru','ko')
$script:strings = @{
    'harmonyReadyHelp' = @('已缓存推荐版。等鸿蒙正式版满足工程要求后，再运行一键配置。', '已快取推薦版。待鴻蒙正式版符合專案需求後，再執行一鍵設定。', 'འོས་སྦྱོར་པར་གཞི་ཉར་ཟིན། HarmonyOS པར་གཞི་དངོས་ལས་གཞིའི་དགོས་མཁོ་དང་མཐུན་དུས་ཡང་བསྐྱར་སྒྲིག་འགོད་བྱོས།', 'The recommended SDK is cached. Run setup again when a stable HarmonyOS release meets the project requirements.', '推奨 SDK を保存しました。プロジェクトの要件を満たす HarmonyOS 安定版の公開後、再度セットアップしてください。', 'Le SDK recommandé est en cache. Relancez la configuration dès la sortie de la version stable HarmonyOS compatible avec le projet.', 'El SDK recomendado está en caché. Repite la configuración cuando una versión estable de HarmonyOS cumpla los requisitos del proyecto.', 'Das empfohlene SDK ist gespeichert. Starte die Einrichtung erneut, sobald eine stabile HarmonyOS-Version die Projektanforderungen erfüllt.', 'Рекомендуемый SDK сохранён. Повторите настройку, когда стабильная версия HarmonyOS будет соответствовать требованиям проекта.', '권장 SDK를 저장했습니다. 프로젝트 요구 사항을 충족하는 HarmonyOS 안정 버전이 나오면 설정을 다시 실행하세요.')
    'title' = @('一键配置 Flutter 项目', '一鍵設定 Flutter 專案', 'Flutter ལས་གཞི་སྒྲིག་འགོད།', 'Flutter project setup', 'Flutter プロジェクト設定', 'Configuration du projet Flutter', 'Configurar proyecto Flutter', 'Flutter-Projekt einrichten', 'Настройка проекта Flutter', 'Flutter 프로젝트 설정')
    'start' = @('开始配置', '開始設定', 'སྒྲིག་འགོད་འགོ་འཛུགས།', 'Start setup', '設定を開始', 'Configurer', 'Configurar', 'Einrichtung starten', 'Начать настройку', '설정 시작')
    'pause' = @('暂停', '暫停', 'གནས་སྐབས་མཚམས་འཇོག', 'Pause', '一時停止', 'Suspendre', 'Pausar', 'Pausieren', 'Приостановить', '일시 중지')
    'resume' = @('继续执行', '繼續執行', 'མུ་མཐུད།', 'Resume', '再開', 'Reprendre', 'Reanudar', 'Fortsetzen', 'Продолжить', '다시 시작')
    'paused' = @('已暂停', '已暫停', 'གནས་སྐབས་བཞག', 'Paused', '一時停止中', 'En pause', 'En pausa', 'Pausiert', 'Пауза', '일시 중지됨')
    'showPath' = @('显示绝对路径', '顯示絕對路徑', 'ལམ་བུ་ཆ་ཚང་སྟོན།', 'Show absolute path', '絶対パスを表示', 'Afficher le chemin absolu', 'Mostrar ruta absoluta', 'Absoluten Pfad anzeigen', 'Показать полный путь', '절대 경로 표시')
    'showName' = @('显示项目名', '顯示專案名稱', 'ལས་གཞིའི་མིང་སྟོན།', 'Show project name', 'プロジェクト名を表示', 'Afficher le nom du projet', 'Mostrar nombre del proyecto', 'Projektnamen anzeigen', 'Показать имя проекта', '프로젝트 이름 표시')
    'platforms' = @('选择需要配置的平台（多选）', '選擇需要設定的平台（多選）', 'སྒྲིག་དགོས་པའི་མ་ལག་འདེམས། (མང་འདེམས།)', 'Platforms to configure (select multiple)', '設定するプラットフォームを選択（複数可）', 'Plateformes à configurer (choix multiple)', 'Plataformas que configurar (selección múltiple)', 'Plattformen einrichten (Mehrfachauswahl)', 'Платформы для настройки (можно несколько)', '설정할 플랫폼 선택(복수 선택 가능)')
    'selectAllPlatforms' = @('全选可选平台', '全選可選平台', 'འདེམས་ཆོག་པའི་མ་ལག་ཚང་མ་འདེམས།', 'Select all available platforms', '選択可能なプラットフォームをすべて選択', 'Sélectionner toutes les plateformes disponibles', 'Seleccionar todas las plataformas disponibles', 'Alle verfügbaren Plattformen auswählen', 'Выбрать все доступные платформы', '선택 가능한 플랫폼 모두 선택')
    'deselectAllPlatforms' = @('取消所有可选平台的勾选', '取消勾選所有可選平台', 'འདེམས་ཆོག་པའི་མ་ལག་ཚང་མའི་འདེམས་རྟགས་སུབ།', 'Deselect all available platforms', '選択可能なプラットフォームの選択をすべて解除', 'Désélectionner toutes les plateformes disponibles', 'Deseleccionar todas las plataformas disponibles', 'Alle verfügbaren Plattformen abwählen', 'Снять выделение со всех доступных платформ', '선택 가능한 플랫폼 모두 선택 해제')
    'terminalWait' = @('等待终端输入', '等待終端輸入', 'མཐའ་སྣེར་ནང་འཇུག་ལ་སྒུག་བཞིན།', 'Waiting for terminal input', 'ターミナルでの入力待ち', 'En attente de saisie dans le terminal', 'Esperando entrada en la terminal', 'Warten auf Eingabe im Terminal', 'Ожидание ввода в терминале', '터미널 입력 대기 중')
    'runAll' = @('全部完成', '全部完成', 'ཚང་མ་གྲུབ་ཟིན།', 'All complete', 'すべて完了', 'Tout terminé', 'Todo listo', 'Alles erledigt', 'Всё готово', '모두 완료')
    'runPartial' = @('部分完成', '部分完成', 'ཆ་ཤས་གྲུབ་ཟིན།', 'Partly complete', '一部完了', 'En partie terminé', 'Parcialmente listo', 'Teils erledigt', 'Частично готово', '일부 완료')
    'runIncomplete' = @('未完成', '未完成', 'གྲུབ་མེད།', 'Incomplete', '未完了', 'Inachevé', 'Sin completar', 'Unvollständig', 'Не завершено', '미완료')
    'runCancelled' = @('已取消', '已取消', 'ཕྱིར་འཐེན་བྱས་ཟིན།', 'Cancelled', 'キャンセル済み', 'Annulé', 'Cancelado', 'Abgebrochen', 'Отменено', '취소됨')
    'unavailable' = @('此主机或工程不支持', '此主機或專案不支援', 'འཕྲུལ་ཆས་སམ་ལས་གཞིས་རྒྱབ་སྐྱོར་མི་བྱེད།', 'Unavailable on this host or project', 'このホストまたはプロジェクトでは利用不可', 'Indisponible pour cet hôte ou ce projet', 'No disponible para este equipo o proyecto', 'Für diesen Host oder dieses Projekt nicht verfügbar', 'Недоступно на этом компьютере или в проекте', '이 호스트 또는 프로젝트에서 사용할 수 없음')
    'choose' = @('不选平台只配置公共 SDK。各平台开始前均可增删。', '不選平台只設定共用 SDK。各平台開始前均可增刪。', 'མ་ལག་མ་བདམས་ན་སྤྱི་སྤྱོད་ SDK ཁོ་ན་སྒྲིག འགོ་མ་བཙུགས་གོང་མ་ལག་སྣོན་འཕྲི་བྱེད་ཆོག', 'Leave all unchecked for just the shared SDK. Change platforms until their own steps start.', '未選択なら共通 SDK のみ設定します。各プラットフォームの処理開始までは選択を変更できます。', 'Sans sélection, seul le SDK commun est configuré. Chaque plateforme reste modifiable avant son démarrage.', 'Sin selección se configura solo el SDK común. Puedes cambiar cada plataforma antes de que empiece.', 'Ohne Auswahl wird nur das gemeinsame SDK eingerichtet. Die Auswahl ist bis zum jeweiligen Plattformstart änderbar.', 'Без выбора настраивается только общий SDK. Каждую платформу можно изменить до начала её настройки.', '선택하지 않으면 공통 SDK만 구성됩니다. 각 플랫폼 설정이 시작되기 전까지 선택을 변경할 수 있습니다.')
    'hideTerminal' = @('隐藏终端','隱藏終端','མཐའ་སྣེ་སྦེད།','Hide terminal','ターミナルを隠す','Masquer le terminal','Ocultar terminal','Terminal ausblenden','Скрыть терминал','터미널 숨기기')
    'showTerminal' = @('显示终端','顯示終端','མཐའ་སྣེ་སྟོན།','Show terminal','ターミナルを表示','Afficher le terminal','Mostrar terminal','Terminal einblenden','Показать терминал','터미널 표시')
    'logs' = @('打开完整日志', '開啟完整記錄', 'ཟིན་ཐོ་ཆ་ཚང་ཁ་ཕྱེ།', 'Open full log', 'ログを開く', 'Ouvrir le journal', 'Abrir registro', 'Protokoll öffnen', 'Открыть журнал', '전체 로그 열기')
    'group0' = @('环境', '環境', 'ཁོར་ཡུག', 'Environment', '環境', 'Environnement', 'Entorno', 'Umgebung', 'Среда', '환경')
    'group1' = @('平台工具链', '平台工具鏈', 'མ་ལག་གི་ལག་ཆ།', 'Toolchain', 'ツールチェーン', 'Outils', 'Herramientas', 'Werkzeuge', 'Инструменты', '도구 모음')
    'group2' = @('依赖', '相依套件', 'བརྟེན་ཆས།', 'Dependencies', '依存関係', 'Dépendances', 'Dependencias', 'Abhängigkeiten', 'Зависимости', '종속성')
    'group3' = @('配置检查', '設定檢查', 'སྒྲིག་འགོད་ཞིབ་བཤེར།', 'Configuration checks', '設定の確認', 'Vérification', 'Comprobación', 'Konfigurationsprüfung', 'Проверка настроек', '설정 확인')
    'platform.select' = @('选择平台', '選擇平台', 'མ་ལག་འདེམས།', 'Platform selection', '対象選択', 'Choix des cibles', 'Selección de plataforma', 'Plattformauswahl', 'Выбор платформы', '플랫폼 선택')
    'platform.tools' = @('工具与平台资源', '工具與平台資源', 'ལག་ཆ་དང་སྟེགས་བུའི་ཐོན་ཁུངས།', 'Tools and resources', 'ツールとリソース', 'Outils et ressources', 'Herramientas y recursos', 'Tools und Ressourcen', 'Инструменты и ресурсы', '도구 및 리소스')
    'platform.licenses' = @('许可 / 私库', '授權 / 私有庫', 'ཆོག་མཆན་དང་མཛོད།', 'Licenses / registries', 'ライセンス / レジストリ', 'Licences et dépôts', 'Licencias y repositorios', 'Lizenzen / Registrys', 'Лицензии и реестры', '라이선스 / 저장소')
    'deps.gradle' = @('Gradle 分发', 'Gradle 發行版', 'Gradle པར་གཞི།', 'Gradle distribution', 'Gradle 配布版', 'Distribution Gradle', 'Distribución Gradle', 'Gradle-Distribution', 'Дистрибутив Gradle', 'Gradle 배포판')
    'deps.pub' = @('Pub 依赖', 'Pub 相依套件', 'Pub བརྟེན་ཆས།', 'Pub dependencies', 'Pub 依存関係', 'Dépendances Pub', 'Dependencias Pub', 'Pub-Abhängigkeiten', 'Зависимости Pub', 'Pub 종속성')
    'deps.harmonyPlugins' = @('鸿蒙业务插件', '鴻蒙業務外掛', 'Harmony ཁ་སྣོན།', 'Harmony app plugins', 'Harmony アプリのプラグイン', 'Plugins applicatifs Harmony', 'Plugins de la aplicación Harmony', 'Harmony-App-Plug-ins', 'Плагины приложения Harmony', 'Harmony 앱 플러그인')
    'deps.plugins' = @('构建插件', '建置外掛', 'བཟོ་སྐྲུན་ཁ་སྣོན།', 'Build plugins', 'ビルドプラグイン', 'Plugins de compilation', 'Plugins de compilación', 'Build-Plug-ins', 'Плагины сборки', '빌드 플러그인')
    'run.doctor' = @('工具与依赖检查', '工具與相依套件檢查', 'ལག་ཆ་དང་རྟེན་གཞི་ཞིབ་བཤེར།', 'Tools and dependencies', 'ツールと依存関係', 'Outils et dépendances', 'Herramientas y dependencias', 'Tools und Abhängigkeiten', 'Инструменты и зависимости', '도구 및 의존성 확인')
    'pending' = @('未开始', '未開始', 'ད་དུང་འགོ་བཙུགས་མེད།', 'Pending', '未開始', 'En attente', 'Pendiente', 'Ausstehend', 'В очереди', '대기')
    'elapsed' = @('耗时：', '耗時：', 'དུས་ཚོད། ', 'Elapsed: ', '経過時間：', 'Durée : ', 'Duración: ', 'Dauer: ', 'Время: ', '경과 시간: ')
    'running' = @('进行中', '進行中', 'འགྲོ་བཞིན་པ།', 'Running', '実行中', 'En cours', 'En curso', 'Läuft', 'Выполняется', '진행 중')
    'waiting' = @('等待中', '等待中', 'ནང་འཇུག་སྒུག་བཞིན།', 'Waiting for input', '入力待ち', 'Saisie attendue', 'Esperando entrada', 'Eingabe erwartet', 'Ожидание ввода', '입력 대기')
    'done' = @('已完成', '已完成', 'ལེགས་གྲུབ།', 'Done', '完了', 'Terminé', 'Completado', 'Fertig', 'Готово', '완료')
    'failed' = @('失败', '失敗', 'ཕམ་པ།', 'Failed', '失敗', 'Échec', 'Falló', 'Fehlgeschlagen', 'Ошибка', '실패')
    'skipped' = @('已跳过', '已略過', 'སྐྱུར་ཟིན།', 'Skipped', 'スキップ', 'Ignoré', 'Omitido', 'Übersprungen', 'Пропущено', '건너뜀')
    'attention' = @('待处理', '待處理', 'ཞིབ་བཤེར་དགོས།', 'Check required', '要確認', 'À vérifier', 'Revisar', 'Prüfen', 'Нужна проверка', '확인 필요')
    'background' = @('最小化到任务栏并后台任务', '最小化到工作列並在背景執行', 'ལས་སྒྲོམ་དུ་ཆུང་དུ་བཏང་ནས་རྒྱབ་ཏུ་མུ་མཐུད།', 'Minimize to taskbar and run in background', 'タスクバーに最小化してバックグラウンドで続行', 'Réduire et continuer en arrière-plan', 'Minimizar y continuar en segundo plano', 'Minimieren und im Hintergrund fortfahren', 'Свернуть и продолжить в фоновом режиме', '작업 표시줄로 최소화하고 백그라운드에서 실행')
    'stopAndClose' = @('完全关闭界面并结束任务', '完全關閉視窗並結束工作', 'སྒེའུ་ཁུང་སྒོ་རྒྱག་ཅིང་ལས་ཀ་མཚམས་འཇོག', 'Close window and stop task', 'ウィンドウを閉じてタスクを終了', 'Fermer la fenêtre et arrêter la tâche', 'Cerrar la ventana y detener la tarea', 'Fenster schließen und Aufgabe beenden', 'Закрыть окно и завершить задачу', '창을 닫고 작업 종료')
    'terminal' = @('下方终端可直接输入；必要时会打开独立 CMD。', '下方終端可直接輸入，必要時會開啟獨立 CMD。', 'གཤམ་གྱི་བཀའ་བརྡའི་སྒེའུ་ཁུང་ནང་བྲིས། དགོས་ན་CMD ཟུར་དུ་ཁ་ཕྱེ།', 'Use the terminal below for input. A separate CMD opens if needed.', '下の端末で入力できます。必要に応じて別の CMD が開きます。', 'Saisissez dans le terminal ci-dessous. Une fenêtre CMD séparée peut s''ouvrir.', 'Usa la terminal inferior. Se abrirá otra ventana CMD si hace falta.', 'Eingabe im Terminal unten. Bei Bedarf öffnet sich ein separates CMD-Fenster.', 'Вводите команды в терминале ниже. При необходимости откроется отдельное окно CMD.', '아래 터미널에 입력하세요. 필요한 경우 별도 CMD 창이 열립니다.')
    'external' = @('在独立 CMD 中输入；此处显示日志。', '在獨立 CMD 輸入，此處顯示記錄。', 'ཟུར་གྱི་CMD ནང་བྲིས། འདིར་ཟིན་ཐོ་སྟོན།', 'Use the separate CMD for input. Logs appear here.', '別の CMD で入力します。ここにはログを表示します。', 'Saisissez dans la fenêtre CMD séparée. Le journal s''affiche ici.', 'Usa la ventana CMD separada. Aquí aparecen los registros.', 'Eingabe im separaten CMD. Hier erscheint das Protokoll.', 'Ввод в отдельном окне CMD. Здесь отображается журнал.', '별도 CMD에서 입력하세요. 로그는 여기에 표시됩니다.')
    'help' = @('查看处理方法', '查看處理方法', 'ཐག་གཅོད་ཐབས་ལ་ལྟ།', 'Show guidance', '対処方法を表示', 'Voir la marche à suivre', 'Ver cómo resolverlo', 'Hilfe anzeigen', 'Показать подсказку', '해결 방법 보기')
    'clockStopped' = @('流程已结束', '流程已結束', 'བྱ་རིམ་རྫོགས།', 'Run ended', '処理終了', 'Exécution terminée', 'Proceso finalizado', 'Ablauf beendet', 'Процесс завершён', '실행 종료')
    'glass' = @('液态玻璃', '液態玻璃', 'ཤེལ་སྒོ།', 'Liquid Glass', 'リキッドガラス', 'Verre liquide', 'Vidrio líquido', 'Flüssigglas', 'Жидкое стекло', '리퀴드 글래스')
    'reason' = @('原因', '原因', 'རྒྱུ་མཚན།', 'Reason', '原因', 'Cause', 'Motivo', 'Ursache', 'Причина', '원인')
    'nextStep' = @('下一步', '下一步', 'གོམ་པ་རྗེས་མ།', 'Next step', '次の手順', 'Prochaine étape', 'Siguiente paso', 'Nächster Schritt', 'Следующий шаг', '다음 단계')
    'noReason' = @('该步骤没有提供更多详情，请查看终端记录。', '此步驟未提供更多詳情，請查看終端記錄。', 'ཞིབ་ཕྲ་མེད། ཟིན་ཐོར་གཟིགས།', 'See the terminal log for the details of this step.', '詳細は端末ログを確認してください。', 'Consultez le journal du terminal pour ce détail.', 'Consulte el registro de la terminal para ver los detalles.', 'Weitere Einzelheiten stehen im Terminalprotokoll.', 'Подробности доступны в журнале терминала.', '자세한 내용은 터미널 로그를 확인하세요.')
    'hdcHelp' = @('在 DevEco 终端运行 hdc list targets，连接设备并在设备上允许调试，再重新检测。', '在 DevEco 終端執行 hdc list targets，連接裝置並允許偵錯，再重新偵測。', 'DevEco ནང་ hdc list targets སྤྱོད། སྒྲིག་ཆས་སྦྲེལ་ནས་ཚོད་ལྟར་ཆོག་མཆན་སྤྲོད།', 'Run hdc list targets in the DevEco terminal. Connect the device, allow debugging on it, then rescan.', 'DevEco 端末で hdc list targets を実行し、端末を接続してデバッグを許可してから再検出してください。', 'Dans DevEco, lancez hdc list targets. Connectez l''appareil, autorisez le débogage et relancez la détection.', 'Ejecute hdc list targets en DevEco. Conecte el dispositivo, autorice la depuración y vuelva a detectarlo.', 'In DevEco hdc list targets ausführen, Gerät verbinden, Debugging erlauben und erneut suchen.', 'Выполните hdc list targets в DevEco. Подключите устройство, разрешите отладку и повторите поиск.', 'DevEco 터미널에서 hdc list targets를 실행하고 기기를 연결해 디버깅을 허용한 뒤 다시 검색하세요.')
    'devHelp' = @('在 DevEco Studio 的 SDK Manager 核对工程的 API 版本、工具与安装目录，再用该工具链重试。', '在 DevEco Studio 的 SDK Manager 核對工程 API、工具及安裝目錄，再用該工具鏈重試。', 'DevEco SDK Manager ནང་ API དང་ལག་ཆའི་ལམ་ཞིབ་བཤེར་བྱས་ནས་བསྐྱར་ཚོད་བྱེད།', 'In DevEco Studio SDK Manager, check the project API, tools and installation path. Retry with that toolchain.', 'DevEco Studio の SDK Manager で API、ツールとパスを確認して再実行してください。', 'Vérifiez API, outils et chemin dans SDK Manager de DevEco Studio, puis réessayez.', 'Revise la API, las herramientas y su ruta en SDK Manager de DevEco Studio y reintente.', 'API, Werkzeuge und Pfad im SDK Manager von DevEco Studio prüfen und erneut versuchen.', 'Проверьте API, инструменты и путь в SDK Manager DevEco Studio и повторите попытку.', 'DevEco Studio SDK Manager에서 API, 도구 및 경로를 확인한 뒤 다시 시도하세요.')
    'sdkHelp' = @('核对出错的 SDK 路径与工程要求的版本，再为该平台选择兼容的 SDK 重试。', '核對出錯的 SDK 路徑與工程要求版本，選擇相容 SDK 後重試。', 'SDK ལམ་དང་པར་གཞི་ཞིབ་བཤེར་བྱས་ནས་མཐུན་པའི་ SDK འདེམས།', 'Compare the reported SDK path and version with the project requirements, then retry with a compatible SDK.', 'SDK パスと要求バージョンを確認し、互換 SDK を選んで再実行してください。', 'Comparez le chemin et la version du SDK aux exigences du projet puis réessayez avec un SDK compatible.', 'Compruebe la ruta y la versión del SDK frente al proyecto y reintente con uno compatible.', 'SDK-Pfad und Version mit den Projektvorgaben vergleichen, dann mit passendem SDK wiederholen.', 'Сверьте путь и версию SDK с требованиями проекта и повторите с совместимым SDK.', 'SDK 경로와 버전을 프로젝트 요구 사항과 비교한 뒤 호환 SDK로 다시 시도하세요.')
    'pluginHelp' = @('查看日志列出的插件及其原生实现；确认支持当前平台的实现或替代包后再构建。', '查看日誌中的外掛及其原生實作，確認支援的平台實作或替代套件後再建置。', 'ཟིན་ཐོའི་ཁ་སྣོན་དང་མ་ལག་གི་རྒྱབ་སྐྱོར་ཞིབ་བཤེར་བྱེད།', 'Check the listed plug-ins and native implementations. Confirm a supported implementation or replacement before building.', 'ログのプラグインを確認し、対応実装または代替パッケージを選んでからビルドしてください。', 'Vérifiez les extensions citées et choisissez une implémentation compatible avant la compilation.', 'Revise los complementos indicados y elija una implementación compatible antes de compilar.', 'Genannte Plugins prüfen und vor dem Build eine unterstützte Implementierung auswählen.', 'Проверьте перечисленные плагины и выберите поддерживаемую реализацию перед сборкой.', '로그의 플러그인을 확인하고 지원되는 구현이나 대체 패키지를 선택한 후 빌드하세요.')
    'licenseHelp' = @('阅读终端中的许可或授权提示，按提示完成确认后继续。', '閱讀終端中的授權提示，依指示確認後繼續。', 'བཀའ་བརྡའི་སྒེའུ་ཁུང་ནང་གི་ཆོག་མཆན་ཀློག་ནས་ངོས་ལེན་བྱེད།', 'Read the terminal''s license or authorization prompt and respond there to continue.', '端末のライセンスまたは許可内容を確認して応答してください。', 'Lisez la demande de licence ou d''autorisation dans le terminal et répondez pour continuer.', 'Lea la licencia o solicitud de autorización en la terminal y responda para continuar.', 'Lizenz- oder Freigabeaufforderung im Terminal lesen und dort bestätigen.', 'Прочтите запрос лицензии или разрешения в терминале и ответьте на него.', '터미널에서 라이선스 또는 권한 요청을 확인하고 응답하세요.')
    'networkHelp' = @('检查日志中的下载地址与访问权限，恢复连接后重试当前步骤。', '檢查日誌中的下載位址與存取權限，恢復連線後重試。', 'ཕབ་ལེན་ལམ་དང་ཆོག་མཆན་ཞིབ་བཤེར་བྱས་ནས་བསྐྱར་ཚོད་བྱེད།', 'Check the download URL and access permissions in the log. Retry when connectivity is restored.', 'ログの URL とアクセス権限を確認し、接続が戻ってから再試行してください。', 'Vérifiez l''URL de téléchargement et les droits d''accès, puis réessayez après reconnexion.', 'Revise la URL y los permisos de acceso del registro y reintente tras reconectar.', 'Download-Adresse und Zugriffsrechte im Protokoll prüfen, nach Wiederherstellung der Verbindung erneut versuchen.', 'Проверьте адрес загрузки и права доступа. Повторите после восстановления связи.', '로그의 다운로드 주소와 권한을 확인하고 연결이 복구되면 다시 시도하세요.')
    'terminalHelp' = @('查看下方终端的最近一条提示，按提示完成操作；如该阶段已结束，处理原因后重试所选平台。', '查看下方終端的最新提示並完成操作；階段若已結束，處理原因後重試。', 'བཀའ་བརྡའི་སྒེའུ་ཁུང་གི་མཇུག་མཐའི་བརྡ་ལ་ལྟོས་ནས་བསྐྱར་ཚོད་བྱེད།', 'Follow the latest terminal prompt. If the stage ended, address the reported cause and retry the selected platform.', '端末の最新の指示に従い、終了済みなら原因を解決して再試行してください。', 'Suivez la dernière invite du terminal. Si l''étape est terminée, corrigez la cause puis réessayez.', 'Siga la última indicación de la terminal. Si la etapa terminó, corrija la causa y reintente.', 'Der letzten Terminalmeldung folgen. Bei beendeter Phase die Ursache beheben und erneut versuchen.', 'Следуйте последнему сообщению терминала. Если этап завершён, устраните причину и повторите.', '최근 터미널 안내를 따르고 단계가 끝났으면 원인을 해결한 뒤 다시 시도하세요.')
}
function Get-JobsSetupText {
    param([string]$Key, [string]$Language)
    if ($Key -ceq 'platform.windowsProject') { return 'windows/CMakeLists.txt' }
    if ($Key -ceq 'platform.windowsCache') { return 'flutter precache --windows' }
    if ($Key -ceq 'sdk.java') { return 'Java SDK' }
    if ($Key -ceq 'sdk.flutter') { return 'Dart/Flutter SDK' }
    $index = [Array]::IndexOf($script:languages, $Language)
    if ($index -lt 0) { $index = 3 }
    return $script:strings[$Key][$index]
}
# 平台和阶段共用同一条扣除人工输入的时间轴，日志仍保留原始时间。
function Get-JobsSetupClockTime {
    param([hashtable]$Clock, [DateTimeOffset]$Stamp, [string]$Signal='')
    # 手动暂停和等待终端输入可能重叠，两者都结束后再恢复时钟。
    switch ($Signal) {
        'waiting' { $Clock.InputWait=$true }
        'running' { $Clock.InputWait=$false }
        'pause' { $Clock.ManualPause=$true }
        'resume' { $Clock.ManualPause=$false }
    }
    if ($Clock['InputWait'] -or $Clock['ManualPause']) {
        if ($null -eq $Clock.PausedAt) { $Clock.PausedAt=$Stamp }
        if ($Stamp -gt $Clock.PausedAt) { $Stamp=$Clock.PausedAt }
    } elseif ($null -ne $Clock.PausedAt) {
        if ($Stamp -gt $Clock.PausedAt) { $Clock.Excluded += $Stamp - $Clock.PausedAt }
        $Clock.PausedAt=$null
    }
    return $Stamp - $Clock.Excluded
}
function Format-JobsSetupDuration {
    param([DateTimeOffset]$Start, [DateTimeOffset]$End)
    $span = $End - $Start
    if ($span.Ticks -lt 0) { $span = [TimeSpan]::Zero }
    return ('{0:00}:{1:00}:{2:00}' -f [int][Math]::Floor($span.TotalHours), $span.Minutes, $span.Seconds)
}
Export-ModuleMember -Function Get-JobsSetupText,Get-JobsSetupClockTime,Format-JobsSetupDuration
