# Flutter 菜单实现

## 🔥 <span id="前言">前言</span>

> 当前总行数：53（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[GitHealth.psm1](./GitHealth.psm1) 随本包部署。依赖 Git 的执行分支调用 `Invoke-JobsWindowsGitHealth` 检查官方版本，按需安装或升级，复检通过后继续。

这里实现资源管理器中的项目菜单，负责把安装选项和右键命令分派给对应的脚本。

完整说明见 [README](../README.md)。

## 一、<span id="命令分派与工程识别">命令分派与工程识别</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[Dart 相对导入修复](./RepairPackageImports.dart/README.md) 先显示逐条 URI 转换，输入 `YES` 后复核并备份。它与中文路径修复共用项目解析，各自独立启用。

「Flutter清理维护」使用 [FlutterToolsMenu.h](./FlutterToolsMenu.h) 中的 16 个命令偏移 55–70。`maint-clean` 由 `clean-build-artifacts` 独立控制，其余 15 个命令归 `maintenance`。旧配置首次兼容原有维护选择，写入 `CleanupSelectionVersion` 后独立增减。项目 FVM 启动 [FlutterProjectTools.dart](./FlutterProjectTools.dart) 后，先用实际的 fzf 路径、版本和两组菜单参数检查管道，再显示项目和 SDK 路径，按空格执行，回车或 Esc 取消。清空全局缓存和刷新依赖先处理锁文件，详见[操作范围](../README.md#清理维护)。

单个 `.dart` 使用 `FlutterRunTarget.h` 定位最近 Flutter 包，只加入已选的 `run` 动作；`Action.psm1` 在工程工具分发前把文件原样交给随包 `Actions/run`。`OpenCmd.ps1` 以文件所在目录作为 CMD 工作目录，运行器再回到 Flutter 工程根；请求和后台状态保留精确目标，`RunnerHost.cs` 用环境变量将目标运输到 `flutter run --machine -t`，不同入口使用不同会话锁。普通文件 handler 与目录 handler 属于同一安装／卸载事务，源码不依赖终端环境仓库或开发机路径。

## 二、<span id="安装面板与日志">安装面板与日志</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**面板外观与语言：** 总面板和独立功能面板右上角均可选择“黑夜 / 白天 / 跟随系统 / 液态玻璃”以及“简体中文 / 繁體中文 / བོད་ཡིག / English / 日本語 / Français / Español / Deutsch / Русский / 한국어 / 跟随系统”，默认均跟随系统，切换立即生效并保留当前勾选、任务和日志。窄窗或长文案放不下时，工具组移至标题下一行并保持右对齐；极窄窗口将主题、语言分两行，下拉控件右边缘对齐。选择保存在当前用户的 `%LOCALAPPDATA%\Jobs\WindowsExtension\panel-preferences.json`，下次打开自动恢复；保存失败在面板显示原因。跟随系统每秒检查应用主题和当前用户显示语言，繁体中文界面使用繁体、其它中文使用简体，其余已支持语种按系统语言匹配，未支持语言回退英文；Windows 显示语言通常须重新登录才生效。切换涵盖面板正文、功能说明、状态与动态计数、操作提示和辅助名称；藏文优先使用已安装 Microsoft Himalaya / Noto Sans Tibetan，日韩使用对应系统字体，缺失时回退。语言名称始终显示自称，图标、功能名和状态列独立，长文字换行；切换只影响管理面板，已安装右键菜单标题及后台工具的原始日志保持各自语言。共享完整译文以 `管理面板/Scripts/ManagerPanelTranslations.json` 为编辑来源，发布时内嵌到同源面板模块，独立包无需访问兄弟目录或联网翻译。

**日志配色与滚动：** 日志使用独立的白天／黑夜背景、正文和错误／警告／成功／信息配色，ANSI 前景色按当前底色提高对比度；跟随系统采用对应一套。切换主题重配已有日志颜色，保留正文、选区和阅读位置。 Windows 高对比度开启、关闭或系统色变化时，已有日志和新输出同步采用对应底色与正文色，现有外观轮询同步面板。鼠标滚轮、触摸板、滚动条、方向／翻页键及选择正文暂停“自动滚动”，重新勾选才恢复追尾；后台继续接收日志。右键复制与 Ctrl+C 仅复制纯文本，可见区超过 100 万字符保留最后 70 万，原“复制全部日志”读取本次完整纯文本文件。追尾开关和阅读位置只保留当前窗口，不另存偏好。

**关闭与系统托盘：** 安装／卸载／构建清理进行中，点击窗口关闭、按 Esc 或使用底部关闭入口都直接退到系统托盘，后台任务和日志继续运行，不弹询问。任务完成后仍驻留，双击通知图标或选择“显示管理面板”恢复同一窗口、勾选与日志；托盘菜单显示当前状态。只有空闲关闭才询问“退到系统托盘／完全退出”，回车默认托盘，Esc 或“保留窗口”取消关闭选择；托盘的“完全退出”在任务中禁用并说明原因，执行出口再次检查任务，不能中途终止工作进程。真正退出才释放通知图标、菜单及计时器；托盘不可用时保留可见窗口。关闭选择不记忆，下次空闲关闭仍询问；托盘和隐藏状态仅属于本次进程。图标复用当前管理窗口的应用图标，无额外下载。

**整行选择：** 点击复选框、图标、功能文字、普通状态区或该功能行空白，仅切换该项一次，保留原 Tab／Space 复选框操作及勾选事件。任务执行中及不可用项禁止切换；失败日志链接和独立按钮优先执行自身动作，不连带勾选。组标题拖动、分组按钮和组尾空白不算功能行；移动、离开、滚动或触控滑动会取消本次点击候选，不接管原生滚动。选择本身不执行安装、卸载或清理，原默认空选、主题／语言切换保留勾选及持久化规则不变。

## 三、<span id="安装清单与模块分工">安装清单与模块分工</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

55 个安装开关包括联网拉取 4 项、依赖升级 8 项、本地提取 8 项、本地导入 8 项、运行环境 3 项、资源与构建依赖 3 项、体检 9 项、日常操作 8 项、修复 4 项。`ContextMenu.cpp` 在开发辅助内直属“拉取Flutter项目工程相关依赖”“升级 Flutter 项目依赖”“提取Flutter项目工程依赖”“导入Flutter项目工程依赖”“安装/切换Flutter运行环境”“Flutter 资源与构建依赖”和体检组，空组隐藏；修复保持一级组。`native-dependencies` 在“Flutter 资源与构建依赖”组内显示“准备原生库与构建依赖（组合操作）”，`sdk-version` 位于体检首项。Pub 源码与平台快照保持各自格式，export / import 分别放进提取 / 导入组。菜单完整树和逐组 ID 见[固定菜单结构](../README.md#固定菜单结构)。`ContextMenu.cpp` / `FlutterToolsMenu.h` 保留菜单层级，按 [PanelRowOrder.h](./PanelRowOrder.h) 读取同层可见项的顺序；`OpenCmd.ps1/OpenCmd.ps1` / `Invoke.ps1/Invoke.ps1` / `Action.psm1` 传递所选工程与固定动作。共享 Dart 引擎处理体检、URI / namespace 修复与维护。`Actions/` 自包含已有功能 worker；常规 worker 的 FVM 校验失败不会回退全局 Flutter；依赖动作在显式确认后允许进入既有 SDK 准备并复检。安装事务仅迁移本仓库固定旧 Flutter 入口。

`FeatureActions.psm1` 列出全部 55 个安装 ID、显示名称及分组，并校验 `ActionIds` 数组。总面板用 `flutter-<动作>` 标识逐项选择，部署时合并为单个包操作，安装状态保存原始动作名。安装器在同一备份 / 回滚事务内原子发布包根 UTF-8 `menu-state.txt`（版本、当前 release、动作白名单，各行 LF，无 BOM），原生菜单每次读取当前指针，仅显示已选动作并隐藏空组，点击派发当前 release；卸载写空动作墓碑。release 根另存 ASCII `menu-actions.txt` 作为兼容文件。`Invoke.ps1/Invoke.ps1` 再复核选择及当前 release。旧设置缺少 `ActionIds` 时兼容全部现有动作，畸形配置停止。管理面板默认空选，安装只增加本次选择，卸载只移除所选叶；部分卸载重新部署剩余动作，最后一项移除时才注销整个包。首次从旧 DLL 升级，或原生动作表增加新动作时，仍需用户重启 Explorer 或注销以载入新 DLL；仅切换当前 DLL 已认识的动作时可通过稳定指针生效。

`HarmonySdk.psm1` 实现独立 `ohos-sdk-manage` 动作：CPF-Flutter tag 单选、commit 锁定、私有缓存、影子 FVM 体检及项目配置/链接发布。复用 `Actions/sdk-manage` 的 Git/FVM/fzf 健康检查和命令参数传递；真实项目仅发布 `.fvmrc` 和 `.fvm/flutter_sdk`，IDE、ignore 与源码保持原样，失败恢复及缓存范围见上级说明。`CheckHarmonySdk.ps1 -Target <项目根>` 只读展示计划，不联网、不运行工具、不写缓存。原生 SDK 选版仍由已有 `sdk-manage` worker 承接。

统一入口的 `sdk-manage` 分支可识别本工具管理的 CPF 绑定，由同一模块在影子项目完成 OpenHarmony → 官方原生 SDK 的切换，明确改用独立 `official` 缓存；其它情况继续调用原生 worker，未知 fork 和非官方有效来源在下载前拒绝。没有新增顶层扩展或跨包运行依赖。

[SelectionPanel.psm1](./SelectionPanel.psm1) 是随包管理面板，与[总面板](../../管理面板/Scripts/Installer.psm1)共享面板实现，独立包可逐项安装或卸载 55 个选项，不依赖父目录。取消、空选、切换操作不写状态；面板安装 / 更新与卸载按钮是本次菜单管理的最终确认，后台不另等终端输入。业务快照导入仍保留自己的精确 `YES` 门禁。

`Actions/import-dependencies/Scripts/` 提供[依赖导入](./Actions/import-dependencies/Scripts/README.md)：CMD 输入或拖入完整导出目录，初筛后由同目录 Dart 核心完整校验，显示计划并要求精确 `YES` 才写入；原源码复制到项目独立 vendor 目录，先备份再增量配置 overrides。release 必须携带 `Action.psm1`、`Common.psm1`、`ImportFlutterDependencies.dart` 和其复用的 `ExtractFlutterDependencies.dart`，不依赖兄弟安装包或外部源码路径。

本目录的 `Manage.ps1/Manage.ps1`、`SelectionPanel.psm1` 和 `ManagementWorker.ps1/ManagementWorker.ps1` 构成本包自包含管理面板；由上级 `Manage.vbs` 无控制台启动。安装 / 卸载在隐藏后台执行，逐项状态与可复制实时日志留在面板中。总进度按已处理项 / 本次所选项显示计数和百分比；成功、未安装无需卸载与失败计入已处理，等待中、执行中和未执行项不计入；“未安装，无需卸载”单独显示且不算成功，最终分别汇总成功、无需卸载、失败与未执行数量。100% 仅表示本轮全部处理完毕。安装 / 更新和卸载分别计时；点击时只清零并启动当前操作计时，后台全部结束或启动失败时只冻结当前耗时。右上角以绿色大号数字显示“安装用时”或“卸载用时”，每秒刷新，结束后显示对应的总用时。用时按秒、分秒或时分秒显示，如 `9`、`31:29`、`25:01:01`，小时持续累计。底部保留进度和结果。两份耗时只在当前面板会话内独立保留。安装成功显示绿色“✅ 安装成功”。不改变右键业务工具自己的交互方式。失败状态可点击，在独立 PowerShell 中只读显示本次完整会话日志；包失败不阻止其它所选包，日志不可用时在面板提示。

## 四、<span id="跨平台配置与工具链">跨平台配置与工具链</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

`build-harmony` 是合法 Flutter 根目录始终可见的已选独立叶动作；`FlutterToolsMenu.h` 与 `FeatureActions.psm1` 同步标识和名称。菜单生成不以 `ohos/` 是否存在过滤入口，原生点击与 PowerShell worker 仍复核普通非链接的 `lib/`、`ohos/` 和两份工程配置；缺少时提示先适配并停止。`Action.psm1` 直接调用同包 `Actions/package` 内的 `Invoke-JobsFlutterHarmonyAction`，固定项目 FVM、release、HAP + APP，不弹二级产物选择。两种构建和产物验证通过才成功；完整依赖、确认、日志与部署步骤见[上级说明](../README.md#鸿蒙-hap--app-打包)。

[**WindowsOS**](https://docs.flutter.dev/platform-integration/windows/setup) 在一键配置中可为应用补齐缺失的 `windows/`。只迁入桌面模板，保留已有目录。随后检查桌面 C++ 工具链，执行 `flutter precache --windows`、`flutter pub get` 和配置检查。

[ProjectSetup.psm1](./ProjectSetup.psm1) 处理 `project-setup`、`gradle-download`、`java-manage`，在常规 FVM 门禁之前分发。流程支持 fzf 的 FVM / 系统 Flutter、Windows 原生 jEnv / 系统 Java，官方 SDK 校验、Wrapper 原版本兼容检查与标准缓存预填、Pub / 构建插件解析和选定平台的配置检查。下载、镜像、备份、取消、环境恢复与部署说明见[上级一键配置说明](../README.md#一键配置与-gradle-插件下载)。仪表盘内 fzf 子菜单首行为返回项时默认聚焦第二行，等待手动确认。根菜单按 ← 后仍可按回车重开当前选择，Esc 或 Ctrl+C 取消。已有业务 worker 仍使用工程 FVM，不能把本机环境 JSON 当成所有旧动作已支持系统模式。

`ProjectSetupDashboard.ps1/ProjectSetupDashboard.ps1` / `ProjectSetupWorker.ps1/ProjectSetupWorker.ps1` 为运行仪表盘与真实控制台承接；`ProjectSetupProgress.psm1` 传递真实阶段事件，并通过本次会话目录中的编号请求和原子发布的答复逐步交接目标。新窗口只预选工程中已有的 Android 和 Web，立即更新已选数量和预览。界面在交接时读取当前勾选，只锁定即将进入专属步骤的平台。空选时只配置公共 SDK 并保存环境。单选鸿蒙走独立流程。`ProjectSetupProcess.cs` 在 CLR 原生线程实时排空 stdout / stderr 并保存原始文本，避免 PowerShell 事件处理器缺少 runspace。`ProjectSetupRun.ps1/ProjectSetupRun.ps1` 与 [ProjectSetupToolchains.ps1](./ProjectSetupToolchains.ps1/ProjectSetupToolchains.ps1) 由同模块加载，复用本包 Android 核心，处理 Android / Windows / Web / OpenHarmony 平台补齐、平台资源和项目依赖检查。发布时上述文件、`ProjectSetupLogTail.psm1` 和版本单源 `SetupVersion.json` 必须与 `ProjectSetup.psm1`、原有 `Actions/` 一同复制；不得依赖外部 JobsGenesis 绝对路径。Windows 的 SetParent / DPI / conhost 交互需要单独原生验证。

`ProjectSetupLogTail.psm1` 为独立终端回退视图提供持久 UTF8 Decoder、字节 offset、128 KiB 单轮读取预算和约 20 万字符显示尾部；只读日志，完整原始文件保留。Dashboard 在 reparent 前拒绝不可见、最小化或零客户区 HWND，不能只凭 SetParent 成功就隐藏回退视图。

`SetupVersion.json` 提供工具语义版本和 build；阶段事件的可选 `version` 保存真实工具版本，实测版本可悬停查看。标题栏只显示功能名。平台列表始终可见。点击「选择需要配置的平台（多选）」全选可选项，再点清空。部分选中时点击补齐全选。单项和批量勾选都会更新标题后的已选数量。已锁定的平台保持勾选并计入总数。长标题按可用宽度换行。列表显示各平台的状态和用时。单击中央蓝色文字切换项目名和绝对路径。调整平台选择时，右侧启动、暂停和继续共用的圆键保持位置与直径不变。阶段标题按未开始、进行中、已完成分别显示灰、绿、蓝，未开始时隐藏等待行。连接到下一站的灰色虚线表示该站尚未开始。进入该站时，整段连线变为实线。[连线绘制](./SetupConnector.psm1)按目标站状态同步两侧半段，灰色虚线每段长 6、间隔 4 个逻辑像素。环境、平台工具链、依赖和配置检查四列的线下明细各自垂直滚动，标题、连线和其它列保持原位。进入各平台专属步骤前可增删该平台。公共 SDK 仅显示一次。从启动前开始，勾选变化即时增减预览行。所有平台共用行首宽度，四个阶段的节点分别上下对齐。平台名放大，整个平台成功后变绿。标题下方显示平台总耗时，复用左侧列表中扣除等待与暂停的计时。各行独立保存状态、版本、诊断及计时，空间不足时整行列表纵向滚动。跳过的子步骤不占行。进行中与完成后的首行只显示耗时，子步骤按“名称@版本”显示实测结果。等待输入期间继续显示圆键外侧的蓝色彗星，暂停、结束或系统关闭动画后停止。任务结束后，圆键保留总耗时，时间下方显示「全部完成」「部分完成」「未完成」或「已取消」。只统计所选平台的实际成功数，待处理和失败均不计为成功。未选平台时按公共 SDK 结果结算。取消优先显示「已取消」。运行中关窗可选择恢复并最小化到任务栏，或结束本轮作业后关闭。按 Esc 保留窗口。悬停「打开完整日志」可查看版本与构建号。左侧「隐藏终端」仅折叠内嵌视口，日志采集及后台工作照常进行。「显示终端」恢复分隔位置与输入焦点。收起终端后，从首次回车确认到后续菜单及文本输入，遇到需要操作的步骤时，进度区顶部都会显示黄色「等待终端输入」。点击提示可展开终端并恢复焦点。排队、手动暂停和任务结束后不显示。等待 fzf 选择或终端输入时，平台和阶段计时同步暂停。手动暂停与等待重叠时仅扣时一次。`ProjectSetupDashboard.ps1/ProjectSetupDashboard.ps1` 以水平 `SplitContainer` 拖动调整里程碑 / 原生终端高度，阶段间以线条连接，第一站靠近平台名，每条耗时和子步骤连同图标居中于本站下方。运行时圆键中央显示扣除等待和暂停的本轮总耗时，省略前导零。点击时间暂停，点击三角图标继续。版本和尺寸协议见 `Tests/FlutterProjectSetupVersion.Tests.ps1`。

## 五、<span id="依赖升级与构建缓存">依赖升级与构建缓存</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

`upgrade-*` 动作经 `OpenCmd.ps1` 进入独立 CMD，由 `Invoke.ps1` 按当前安装选择和 release 校验。`Action.psm1` 再确认 Flutter 根目录，优先复用项目 FVM，项目没有 FVM 声明时复用先前记录的本机系统 Flutter 配置。CMD 将输入输出传给同源 Dart，直接显示每组计划、执行日志和汇总，退出码传回启动器。CMD 支持 ANSI 文本样式时临时启用并在退出时恢复控制台模式，确认提示整行红色加粗，成功步骤整行绿色加粗。禁色、重定向和能力不足时脚本状态显示纯文本。鸿蒙动作按已有 DevEco 路径发现 OHPM，路径只传给本轮子进程。`PackageInstaller.psm1` 随 release 明确携带 [升级入口](./DependencyUpgrade/FlutterDependencyUpgrade.dart)和 [Android 升级实现](./DependencyUpgrade/AndroidDependencyUpgrade.dart)。

[ProjectDependencies.ps1](./ProjectDependencies.ps1/ProjectDependencies.ps1) 由 `ProjectSetup.psm1` 随包加载，统一实现 `pub-get` 与五个独立依赖动作：`android-dependencies`、`ohos-dependencies`、`native-dependencies`、`flutter-precache`、`web-dependencies`。`Action.psm1` 在旧 FVM 门禁之前分发这些动作；`Invoke.ps1 -Check` 仅输出计划，完全不运行 SDK / 选择器或联网写文件。完整参数、锁文件、确认、副作用与平台边界见[分层依赖准备](../README.md#分层依赖准备)。旧 Pub worker 的公开入口也委托同一内核。[Pub 单元计划与执行](./Actions/pub-get/Scripts/Action.psm1)对根、独立子包和示例各运行一次约束内升级与拉取。独立 `pub-get` 终端通过 [ProjectSetupProcess.cs](./ProjectSetupProcess.cs) 给 Flutter 版本 JSON 标绿。Pub 模块在本次执行期间标出 Dart 版本、逐包进度及失败项，结束后恢复两路输出。具体配色见[依赖拉取说明](./ProjectDependencies.ps1/README.md#paths)。

`flutter-precache` / `native-dependencies` 的 CMD 首屏在首次确认前按“一行一个要点 + 子项缩进”展示实际命令、资源例子和组合操作范围，不提前下载；具体内容见 [FAQ](../README.md#dependency-faq)。

通过 npm 准备工程指定的包管理器时，只比较同名、同版本的公开包元数据。默认配置下按地区、速度及完整性摘要选择官方源或 npmmirror。存在显式配置或项目 .npmrc 时保持原样，不把私有源写入日志。

Gradle 自动模式仅在大陆且官方地址标准、ZIP 已锁定 SHA-256 时比较腾讯镜像。手选官方线路和自定义 Wrapper 保留原设置。Node ZIP 沿用官方校验文件，只有大陆出口才比较 [npmmirror](https://developer.aliyun.com/mirror/npm) 同版本分发。两者通过 [Cloudflare](https://www.cloudflare.com/cdn-cgi/trace) 查询出口地区。大陆优先可用镜像。境外或地区未知时仅对官方线路测速并在官方线路间切换，低速、断网时也不会自动探测大陆站点。FVM 和运行工具的 Flutter 版本清单也复用随包选路与显式配置。

Android 临时 Gradle 任务只检查主变体编译与运行类路径及构建脚本的外部 Maven 文件。跳过测试配置及本地项目构建产物，选中的依赖无法解析时会停止。OHOS 在平台阶段提前复检项目 wrapper 的 `--sync` 能力、工程声明、DevEco SDK 与 Node/npm/OHPM/Java；缺失可指定目录或按官方说明完成安装后复检，使用项目匹配的工具，不安装任意全局最新 OHPM / Hvigor。Web 按工程锁文件及 `packageManager` 准备包管理器，缺失时通过明确选择取得精确版本的官方 Node 用户缓存 / npm 独立 prefix，遵守 `engines.node` 与数字版本文件并二次复检，不调用 Flutter。只有独立的 `native-dependencies` 入口使用 `Get-JobsDependencyBuildArguments` 选择入口、flavor 和 dart-define 并执行 debug 构建。

发布目录需同时携带 `ProjectDependencies.ps1/ProjectDependencies.ps1`、`ProjectSetup.psm1`、`ProjectSetupRun.ps1/ProjectSetupRun.ps1`、`ProjectSetupToolchains.ps1/ProjectSetupToolchains.ps1`、`HarmonySdk.psm1` 与已有 `Actions/`；`PackageInstaller.psm1` 按本包直属脚本和 worker 递归清单复制，不借用兄弟安装包。隔离回归见 `Tests/FlutterProjectDependencies.Tests.ps1` 与 `Tests/FlutterProjectToolchains.Tests.ps1`；一键配置回归同时覆盖原始输出、版本事件、无浏览器的 Web 配置和不构建应用的边界，Windows 原生安装 / GUI / 实际下载和构建另验。

[ProjectDependencyArchive.ps1](./ProjectDependencyArchive.ps1/ProjectDependencyArchive.ps1) 与 [NativeDependencyArchive.dart](./NativeDependencyArchive.dart) 为原生层配对归档内核。前者沿 `ProjectSetup` 导出 `Invoke-JobsProjectDependencyArchiveAction`，使用 `export/import-{gradle,ohos,native,precache,web}-dependencies` 动作；动态定位并验证 Dart，选择缓存组件及源 / 目标根，先以引擎 `--check` 完整预检，再按导入大写 `YES` 门禁执行。Dart 用 `--project --kind --platform --tool-version --directory --source-root/--target-root` 接收明确数据，不回读快照开发机路径。`--directory` 在提取时是输出父目录，导入时是完整快照目录；引擎导入另需 `--confirm YES`，执行前再次校验。

Gradle 在 `modules-2` 与项目固定 Wrapper 分发间选择，OHPM / Hvigor 分开；native 仅当前目标 `build` 子目录，precache v2 为 SDK 缓存白名单（artifacts、flutter_web_sdk、缓存引擎包及配对 stamp，标记最后写）；旧 v1 只恢复 artifacts，不补造缺失资源，JS 仅清单旁 node_modules。根目录类型校验、同宿主 / 版本 / 锁指纹、逐文件证据、同名不同内容拒绝及不执行归档脚本的边界见[配对归档说明](../README.md#原生依赖的配对提取与导入)。Pub 源码提取 / 导入保持原独立格式和语义。`PackageInstaller` 必须随直属脚本复制此 wrapper 与 Dart 引擎；`Tests/FlutterDependencyArchiveShell.Tests.ps1` 验证确认、失败传播、源根限制及环境恢复，Dart 引擎另外验证真实归档数据。

## 六、<span id="私库配对和依赖迁移">私库配对和依赖迁移</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

私库配对动作通过 `Action.psm1` 将 `-PrivateOnly` 转给现有 extract/import worker，再传递 Dart 的 `--private-only`。新动作追加在 catalog 末尾，保留旧原生命令 offset；实际菜单把私库项放在 Pub 项之后。

[一键迁移模块](./FlutterDependencyMigration.psm1/README.md) 通过 `export-all-dependencies` / `import-all-dependencies` 接入相同菜单、安装白名单和 CMD 链路。迁移 Dart 引擎位于当前目录，携带同目录 `ExtractFlutterDependencies.dart` / `ImportFlutterDependencies.dart`，由 `PackageInstaller.psm1` 连同模块目录精确复制，独立 release 不依赖源码仓路径。提取默认私库并按用户输入决定全提取、ZIP 与原目录保留；普通 Pub 提取同样默认私库，普通 Pub 导入按 `snapshotKind` 自动采用私库校验。分层原生导出需非空确认完整提取，否则进入一键私库流程。 一键导入先只读计数冲突；有冲突时 fzf 默认推荐导入源覆盖，也可保留本机跳过，缺少 fzf 则回退编号。覆盖默认先备份，任意非空输入跳过备份；备份父目录可输入或拖入，空回车用系统桌面。选择后重新预检并保留最终精确 `YES`；最终确认处空回车继续询问，非空且非 `YES`、输入结束或 Ctrl+C 退出，源或目标在确认期间改变时由计划指纹阻断。备份仅在确认写入时创建本轮唯一子目录；取消不创建备份或改写缓存。

迁移模块用短轮询等待引擎，扫描计划及确认后的校验、备份与导入显示阶段和 `HH:mm:ss` 耗时；交互控制台每秒原位刷新，纯文本或重定向每 10 秒完整心跳。阶段结束汇总总用时，随后再展示引擎结果并进入确认或选择，计时输出不进入计划指纹。超时或可捕获的取消会精确停止本轮引擎进程树。

隔离验证另有[终端与 ZIP 回归](../../Tests/FlutterDependencyMigration.Tests.ps1/README.md)和[真实发布数据链回归](../../Tests/FlutterDependencyMigrationEndToEnd.Tests.ps1/README.md)。后者使用本机已有 Dart、真实发布副本及隔离缓存，只替代平台运行时发现和输入；不能由 MacOS 上的结果推定 Windows 原生菜单已通过。

## 七、<span id="下载进度、重试与缓存">下载进度、重试与缓存</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**SDK 下载展示：** [SdkDownloadOutput.ps1](./SdkDownloadOutput.ps1/SdkDownloadOutput.ps1) 为 SDK 相关命令实时转发 stdout / stderr，并保留独立机器响应；[HarmonySdk.psm1](./HarmonySdk.psm1) 的克隆显式请求 Git 进度，FVM 切换后的首次检查同样展示初始化输出。[ProjectSetup.psm1](./ProjectSetup.psm1) 使用同一下载内核输出实际字节、总量与速度，并持续轮换来源。独立业务包及统一包 Actions 中的同名助手须保持字节一致，发布复制器包含该直属 `.ps1`；不要只拷贝 Action。验证见 [进度回归](../../Tests/FlutterSdkDownloadProgress.Tests.ps1/FlutterSdkDownloadProgress.Tests.ps1)。

隔离验证入口：[SDK 重试与安全续传](../../Tests/SdkAcquisitionRetry.Tests.ps1/README.md)、[共享 Dart 初始化与取消](../../Tests/SdkAcquisitionRetry.Tests.dart/README.md)；均不拉取真实 SDK。

**SDK 平台缓存：** 选定运行设备／打包目标后先执行相应 `flutter precache --android`／`--windows`／`--web`；鸿蒙先核实当前 SDK 帮助支持 `--ohos` 再获取，平台引擎制品准备成功后才启动运行或构建。

**SDK 环境准备：** 已选择的 SDK／版本所需下载、安装及首次 Flutter／Dart 缓存补齐自动执行；网络失败或无进度超时后持续重试，间隔逐步增加并封顶 30 秒，没有次数和总时长上限，直到成功或本人 Ctrl+C／停止。仍在输出下载进度的传输不按总时长截断；成功后才进入后续业务。目标／版本选择、官方许可证与系统权限仍由本人处理；路径、权限、磁盘或明确不存在的版本会报告具体原因。每次尝试和真实进度追加到终端所示日志；同一 URL 有 ETag／Last-Modified 时安全续传，跨来源保留独立临时文件，不拼接不同来源。归档摘要失败时保留坏包并重新获取，FVM 必须确认缓存中的实际 SDK 入口存在；Windows SDK 官方安装器返回成功后复检完整 headers、libraries、rc.exe 与 C++ 工具。失败／取消保留下载现场；业务构建和配置写入不因网络重试而整体重放。

**下载前版本上下文：** 每次 SDK 初始化／平台缓存获取前，先显示项目声明的 Flutter、本地 SDK 的版本标识与实际路径、目标内置 Dart、engine 提交以及宿主系统／架构，并写入同一获取日志。这里只读取本地文件及本地 Git exact tag，不执行 Flutter／Dart 探测或联网查询版本。Dart 只采用明确的源码版本文件、engine 匹配的版本 JSON 或 engine stamp 匹配的当前缓存；旧缓存及 `dart-sdk.old` 不作为目标版本。缺少可信依据时明确显示“未解析”，下载完成后再确认。

**Flutter SDK网络预检：** 下载／首次Dart自举／precache前，随包网络模块以真实小Range验证来源、TLS、字节和吞吐并择优；显式storage、Pub和代理（含空值）保留，仅大陆出口允许自动探测和使用 CFUG。境外、港澳台和地区未知时只用官方源，慢速、断网和旧缓存均不能触发大陆镜像请求。保留当前已配置代理，不猜端口、不改系统代理或 Git。真实获取失败会降权坏路线、轮换其它已验证候选并持续重试。FVM按实际api context来源处理，能力允许时Git与Dart制品分阶段；用户fork不改源。原生BITS按真实WinINET通道衡量，PAC未能有界解析时保留既有通道并明确未测速。详细边界见[随包选路模块](./SdkDownloadRoute.ps1/README.md)。

## 八、<span id="终端配色与恢复">终端配色与恢复</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

<!-- JOBS_TERMINAL_STYLE_V1:BEGIN -->

> Windows 终端配色保护：支持完整颜色查询的交互控制台会先保存当前会话默认前景、背景与16色色表，再临时使用黑底白字和统一强调色；正常结束、业务失败及可捕获中断后恢复。用户运行中自行改动的颜色保留并提示，不修改用户主题、共享 Profile、注册表或全局策略。快照不包含进入前任意叠加的临时文字样式。非控制台、重定向、`NO_COLOR`、Sourcetree 及无法可靠保存／恢复颜色的环境保持原状态或降级为纯文本。

> 强制结束进程或终端崩溃无法保证自动恢复。恢复失败时保留并提示本轮 `%TEMP%\JobsTerminalStyle-<PID>-*.ps1` 恢复脚本，需在原控制台核对后运行；不要通过重置用户配置恢复。`-ExecutionPolicy Bypass` 如被入口使用，仅作用于本次子进程，不持久修改策略。

> 验证范围：已完成 PowerShell 语法、参数／退出与隔离生命周期核验；Windows 原生控制台的显示、按键与 `Ctrl+C` 实机验证尚未完成。

<!-- JOBS_TERMINAL_STYLE_V1:END -->

## 九、<span id="配置任务与发布脚本">配置任务与发布脚本</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**一键配置**在准备依赖、检查所选平台配置后结束。Web 不安装或检测浏览器。设备选择和启动检查归独立运行器的[本地环境体检](./Actions/run/Scripts/RunPreflight.ps1/README.md)。


<!-- JOBS_SOURCE_SCRIPT_PACKAGES -->
**同名脚本包：** [Build.ps1](./Build.ps1/README.md)、[Check.ps1](./Check.ps1/README.md)、[CheckHarmonySdk.ps1](./CheckHarmonySdk.ps1/README.md)、[Invoke.ps1](./Invoke.ps1/README.md)、[Manage.ps1](./Manage.ps1/README.md)、[ManagementWorker.ps1](./ManagementWorker.ps1/README.md)、[OpenCmd.ps1](./OpenCmd.ps1/README.md)、[ProjectDependencies.ps1](./ProjectDependencies.ps1/README.md)、[ProjectDependencyArchive.ps1](./ProjectDependencyArchive.ps1/README.md)、[ProjectSetupDashboard.ps1](./ProjectSetupDashboard.ps1/README.md)、[ProjectSetupRun.ps1](./ProjectSetupRun.ps1/README.md)、[ProjectSetupToolchains.ps1](./ProjectSetupToolchains.ps1/README.md)、[ProjectSetupWorker.ps1](./ProjectSetupWorker.ps1/README.md)、[SdkDownloadOutput.ps1](./SdkDownloadOutput.ps1/README.md)。源码路径与发布目录的 flat 资源名分开维护。
<!-- /JOBS_SOURCE_SCRIPT_PACKAGES -->

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
