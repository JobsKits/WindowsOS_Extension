# `JobsAndroidSimulatorCreator`

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、安装与运行前提](#installation)
  - [1.1、兼容性与运行依赖](#%E5%85%BC%E5%AE%B9%E6%80%A7%E4%B8%8E%E8%BF%90%E8%A1%8C%E4%BE%9D%E8%B5%96)
  - [1.2、管理面板与选择操作](#%E7%AE%A1%E7%90%86%E9%9D%A2%E6%9D%BF%E4%B8%8E%E9%80%89%E6%8B%A9%E6%93%8D%E4%BD%9C)
  - [1.3、部署位置与停止安装](#%E9%83%A8%E7%BD%B2%E4%BD%8D%E7%BD%AE%E4%B8%8E%E5%81%9C%E6%AD%A2%E5%AE%89%E8%A3%85)
- [二、创建与启动流程](#workflow)
- [三、安装范围、日志与验证](#boundaries)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：64（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在 [**Windows**](https://www.microsoft.com/windows) 系统桌面空白右键加入“新建 [**Android**](https://developer.android.com/studio/run/managing-avds) 模拟器”。

**最低支持系统：Windows 10 64 位（x64）。** 这是当前最低支持目标；具体最低 build 尚未锁定，完整实机兼容性仍待验证。最低基线不等于所有功能已经实测通过。

## 一、<span id="installation">安装与运行前提</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**SDK 获取策略：** Java、Android Command-Line Tools、SDK 组件和模拟器系统镜像的下载／远程清单获取失败后持续自动重试，直到成功或按 Ctrl+C／停止主动结束，无须确认重试；等待逐步延长且最多 30 秒。实时显示真实输出，重试日志追加到系统临时目录的 `JobsSdkAcquisition-进程号.log`。归档校验失败仅重取本次私有文件；成功后清理本次暂存，失败／取消保留未提交暂存并显示位置，不删除已有健康 SDK。许可证、架构／参数／权限等确定的本地问题单独处理；创建和启动 AVD 不在重试循环中。

**管理操作：** 本目录以 `Manage.cmd` 为轻量启动入口，只唤起 GUI 后结束本次脚本；先在面板选择安装 / 更新或卸载。在面板确认安装 / 更新或卸载后立即执行，无二次终端确认。任务开始前关闭或取消面板不会启动操作；卸载保留日志、备份、运行文件和工具。

使用系统 [**Windows PowerShell**](https://learn.microsoft.com/powershell/scripting/windows-powershell/overview) `5.1` Desktop、x64 Windows 10 / 11 和图形桌面。原生菜单安装需要已经安装 [**Visual Studio Build Tools**](https://visualstudio.microsoft.com/visual-cpp-build-tools/) 的 MSVC、Windows SDK 和对应宿主架构工具；缺失时在注册前停止，不自动安装编译器。`Run.cmd/Run.cmd` 不需要菜单编译器。

Android Emulator 官方目前[不支持 Windows ARM CPU](https://developer.android.com/studio/install#windows)，本包明确停止，避免下载不兼容镜像。x64 使用 `x86_64` 手机 / 平板镜像。BIOS 虚拟化及 [**WHPX**](https://developer.android.com/studio/run/emulator-acceleration) 必须可用；脚本运行 `emulator -accel-check`，失败时给出诊断，不自动改系统功能或安装驱动。

SDK 按 `ANDROID_HOME`、`ANDROID_SDK_ROOT`、当前用户 `LOCALAPPDATA/Android/Sdk` 定位；显式配置必须是本机绝对路径，文件 / 链接碰撞停止，缺失的 SDK 根目录在首屏回车后自动建立。Java 依次检查 `JAVA_HOME`、[**Android Studio**](https://developer.android.com/studio/install) 的 JBR、PATH 及本工具用户缓存，实际执行并解析版本，复用健康 Java 21+。缺失或版本不足时从 [**Adoptium**](https://adoptium.net/installation/archives) 官方 API 获取 Temurin 21 Windows x64 JDK ZIP，核对官方 SHA-256，再下载、解压到当前用户 `LOCALAPPDATA/Jobs/AndroidToolchain/java/` 的同卷私有 stage，体检后安装为独立版本。无 MSI、管理员权限或预先安装 Android Studio 的要求。仅当前进程与子进程统一 SDK 的 `ANDROID_HOME` / `ANDROID_SDK_ROOT` 及 `JAVA_HOME`，结束后恢复，不改系统代理、全局 PATH 或用户配置。

### 1.1、<span id="兼容性与运行依赖">兼容性与运行依赖</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**系统兼容性：** 当前目标为 [**Windows**](https://www.microsoft.com/windows) 10 / 11 图形桌面，要求系统 [**Windows PowerShell**](https://learn.microsoft.com/powershell/scripting/windows-powershell/overview) 5.1 Desktop、.NET 与 STA；各系统版本和架构仍待实机验收，未锁定统一最低 build。XP / Vista / Windows 8 不支持当前入口；Windows 7 SP1 / 8.1 即使安装 [**WMF 5.1**](https://www.microsoft.com/en-us/download/details.aspx?id=54616)（要求 .NET Framework 4.5+），也只满足部分运行时前提；本包及当前原生菜单安装不在这两个旧系统的支持范围。Windows 11 使用“显示更多选项”或 `Shift+F10`；x86 / ARM64 均未获全功能实机兼容保证。

**本包依赖与测试范围：** 安装原生菜单需要已有 [**Visual Studio / Build Tools**](https://visualstudio.microsoft.com/visual-cpp-build-tools/) 的“使用 C++ 的桌面开发”、MSVC、Windows SDK 及与 Explorer 一致的架构工具；缺失即停止。源码中的 x86 / ARM64 分支不等于已支持，纯 32 位宿主还存在 `ProgramFiles(x86)` 工具定位风险。创建 / 启动 Android Emulator 仅面向 AMD64（x64）Windows 10 / 11，Windows ARM / 32 位不支持；需要 BIOS 虚拟化与 WHPX 等加速。菜单可在虚拟机检查，模拟器业务须在符合官方要求的物理机验收；虚拟机 / 嵌套虚拟化中的结果不作为受支持结论。`Run.cmd/Run.cmd` 无须菜单编译器。

### 1.2、<span id="管理面板与选择操作">管理面板与选择操作</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**面板外观与语言：** 总面板和独立功能面板右上角均可选择“黑夜 / 白天 / 跟随系统 / 液态玻璃”以及“简体中文 / 繁體中文 / བོད་ཡིག / English / 日本語 / Français / Español / Deutsch / Русский / 한국어 / 跟随系统”，默认均跟随系统，切换立即生效并保留当前勾选、任务和日志。窄窗或长文案放不下时，工具组移至标题下一行并保持右对齐；极窄窗口将主题、语言分两行，下拉控件右边缘对齐。选择保存在当前用户的 `%LOCALAPPDATA%\Jobs\WindowsExtension\panel-preferences.json`，下次打开自动恢复；保存失败在面板显示原因。跟随系统每秒检查应用主题和当前用户显示语言，繁体中文界面使用繁体、其它中文使用简体，其余已支持语种按系统语言匹配，未支持语言回退英文；Windows 显示语言通常须重新登录才生效。切换涵盖面板正文、功能说明、状态与动态计数、操作提示和辅助名称；藏文优先使用已安装 Microsoft Himalaya / Noto Sans Tibetan，日韩使用对应系统字体，缺失时回退。语言名称始终显示自称，图标、功能名和状态列独立，长文字换行；切换只影响管理面板，已安装右键菜单标题及后台工具的原始日志保持各自语言。共享完整译文以 `管理面板/Scripts/ManagerPanelTranslations.json` 为编辑来源，发布时内嵌到同源面板模块，独立包无需访问兄弟目录或联网翻译。

**管理面板关闭：** 空闲关闭时选择退到系统托盘或完全退出，默认回车为托盘、Esc 保留原窗；安装／卸载／构建清理进行中关闭直接后台，不询问、不终止任务。完工仍驻留，从托盘双击或“显示管理面板”恢复同一窗口；忙碌时不能完全退出。

**整行选择：** 点击复选框、图标、功能文字、普通状态区或该功能行空白，仅切换该项一次，保留原 Tab／Space 复选框操作及勾选事件。任务执行中及不可用项禁止切换；失败日志链接和独立按钮优先执行自身动作，不连带勾选。组标题拖动、分组按钮和组尾空白不算功能行；移动、离开、滚动或触控滑动会取消本次点击候选，不接管原生滚动。选择本身不执行安装、卸载或清理，原默认空选、主题／语言切换保留勾选及持久化规则不变。

### 1.3、<span id="部署位置与停止安装">部署位置与停止安装</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**两种部署路线：** 源码管理面板默认使用“默认程序安装位置”，运行文件仍位于 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\<功能ID>`。也可切换到“本地临时构建目录”，运行文件位于 `<功能包>\work\WindowsExtension\extensions\<功能ID>`；移走或清除该运行目录会使菜单失效。已部署副本的管理入口固定到自身真实路线，切换路线请从源码管理入口操作。菜单命令与 `deployment.json` 按当前路线定位配置，不依赖面板环境变量；提交失败恢复两侧状态。

**构建产物清理：** 安装位置选择、显示中的自动清理复选框与红色“🧹 清除构建产物”按钮排在同一行，垂直居中、间隔统一。英文或窄窗空间不足时，该行可水平滚动，文字保持完整，不拆成两行。仅默认安装位置路线显示默认关闭的“安装成功后清除此轮构建产物”和红底白字的“🧹 清除构建产物”独立按钮。自动清理仅处理本次成功安装产生的编译 GUID 子目录；独立按钮按当前选择清理本包 `work\JobsExtensionBuild` 专用编译工作区，不需要重新安装。临时路线隐藏清理控件。清理验证运行文件、标记与路径边界并持有事务锁，保留已经安装的 `.exe`、`.dll`、`.cmd`、`.ps1`、配置和注册表；自动清理失败明确显示“安装成功，清理失败”，独立清理失败正常报错。

**停止安装：** 安装进行中原按钮变为“停止安装”。点击只写停止请求，等待当前包事务完整结束，再把后续包标记为“未执行”；不强杀安装器、编译进程或资源管理器，未执行项不计失败或完成百分比。完成后可在同一面板继续清理、重试或关闭。

## 二、<span id="workflow">创建与启动流程</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

独立源码目录可以整体复制运行、安装或卸载，并登记到上级组合安装面板。单选 Android 或 Flutter 项目根目录，在主菜单选择「📱 新建Android模拟器」。桌面与项目入口共用本包开关。普通目录、文件夹背景、文件、链接和多选均隐藏项目入口。Windows 11 使用“显示更多选项”。

| 入口 | 行为 |
| --- | --- |
| `Manage.cmd` | 为当前用户构建并注册独立原生菜单。 |
| `Manage.cmd` | 只移除此功能菜单，保留 SDK、AVD、日志及备份。 |
| `Run.cmd/Run.cmd` | 无须先安装右键菜单，直接进入同一创建 / 启动流程。 |
| `Scripts/CreateAndroidSimulator.ps1/CreateAndroidSimulator.ps1 -Check` | 只读检查宿主、Java、SDK 命令行工具及硬件加速，不下载或创建。 |

1、通过桌面或项目右键菜单进入 CMD，也可运行 `Run.cmd/Run.cmd`，首屏说明来源、目标、依赖自动下载 / 修复和数据保留边界。空回车开始，非空输入重新等待；随后自动体检并补齐 SDK 根目录、Java、Command-Line Tools、Emulator 与 ADB，健康工具复用。

2、桌面与项目右键都直接进入新建流程。独立 `Run.cmd/Run.cmd` 可以选择“新建 Android 模拟器”或“启动已有 Android 模拟器”。使用 fzf 选择，缺失时可用 `winget install --id junegunn.fzf` 安装。带返回行的 fzf 菜单默认选中第一项业务。按 `←` 可从确认页依次返回命名、系统和机型，独立入口继续返回自述，重新按回车进入。按 `Esc` 取消菜单，`Ctrl+C` 中止。EOF 会停止，不能被当作默认回车。

3、先选 SDK 自带的设备型号，再选择匹配宿主的稳定系统镜像。镜像按 API 从新到旧，Google APIs 优先；兼容 `36.1` 及 `36-extN` 稳定 API，不把代号预览、TV 或其它 CPU 架构混入手机镜像。

4、Command-Line Tools 优先逐份检查已有版本；全部缺失或损坏时自动读取 Google 官方 `repository2-3.xml`，按归档与校验值下载、解压到 SDK 卷内私有 stage，再同卷重命名为独立新版本，不覆盖旧目录。Emulator / ADB 实际检查版本；缺失或损坏自动由 sdkmanager 修复（获取持续重试），坏的已有工具包先卸载再安装，立即复检，失败停止，AVD / 镜像保留。没有本机镜像时自动查询官方稳定清单，确认创建后才安装所选镜像，`Esc` / EOF 可退出；依赖及镜像不再逐项要求 `YES`。SDK 许可证仍由官方工具交给用户本人确认，不自动发送 `yes`。下载失败时被替换的坏工具可能暂时缺失。

5、输入模拟器名，直接回车使用默认值。清单用绿色显示机型、系统和模拟器名，黄色显示 AVD 目录及提示。回车确认创建并启动，按 `←` 可返回修改名称。调用 `avdmanager create avd`，不使用 `--force`，名称同时检查现有清单与目录。遵循 `ANDROID_AVD_HOME` / `ANDROID_EMULATOR_HOME` / `ANDROID_USER_HOME`，默认当前用户 `.android/avd`。

6、创建后重新读取 AVD 清单再启动。已有同名且完成启动的 AVD 直接复用；新启动为其分配空闲偶数端口，最长等待 180 秒，同时校验设备名与 `sys.boot_completed=1`，之后才报告就绪。进程退出、工具非零退出或等待超时均报错并保留日志 / AVD，不删除既有设备，也不关闭其它模拟器。

官方当前将 [sdkmanager](https://developer.android.com/tools/sdkmanager) 与 [avdmanager](https://developer.android.com/tools/avdmanager) 标记为弃用，Command-Line Tools 仍提供这两个兼容接口。本包逐次体检后调用 Java 主类，保留 SDK 路径中的中文、空格、`&`、`%` 与单引号，避免 `.bat` / CMD 再次解释；未提供兼容接口时停止并报告，不猜测新版 Android CLI 参数。

```mermaid
flowchart TD
    A[右键菜单或 Run.cmd] --> B[首屏回车后体检宿主与完整依赖链]
    B --> C{缺少 SDK 组件?}
    C -->|是| D[从官方源自动补齐 获取重试至成功并复检]
    D -->|获取失败| D
    D -->|本地条件错误| X[报错停止并保留已有数据]
    D -->|安装并复检| E{入口模式}
    C -->|否| E
    E -->|独立入口选择已有 AVD| F[选择已有设备]
    E -->|右键直接新建或独立入口选择新建| G[依次选择机型与镜像]
    G --> H[输入名称、确认清单，创建并复核]
    H --> I[启动并等待 Android 就绪]
    F --> I
    I -->|成功| J[显示设备名称与日志]
    I -->|退出或超时| X
```

## 三、<span id="boundaries">安装范围、日志与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

目录内的脚本、原生桥接与只读运行命令见 [Scripts 说明](./Scripts/README.md)。

安装只写当前用户 `Software/Classes` 下 `DesktopBackground` 与 `Directory` 的 `shellex/ContextMenuHandlers/Jobs.WindowsExtension.android-simulator-create` 及本包 CLSID `{9591D98B-3481-4E05-BE24-470FCDFD0E23}`，不写系统级注册表。原生 `IContextMenu` 在显示与点击时检查桌面背景或单选项目。业务沿用系统桌面路径。SDK / Java 不载入 Explorer 进程。构建完成后才提交注册与状态，失败回滚本包自己的记录。

数据位于当前用户 `LOCALAPPDATA/Jobs/WindowsExtension/extensions/android-simulator-create/`；`logs/` 保存安装记录及每个启动会话的 `.stdout.log` / `.stderr.log`。菜单安装不下载 SDK；进入创建 / 启动流程后，首屏回车即自动补齐缺失组件，SDK 许可仍由官方工具本人确认。卸载保留 SDK、AVD、运行版本、日志和备份，方便排障。

隔离测试位于 [`AndroidSimulatorCreator.Tests.ps1`](../Tests/AndroidSimulatorCreator.Tests.ps1/AndroidSimulatorCreator.Tests.ps1)，覆盖桌面与项目菜单注册、单包 release、架构筛选、镜像 / 型号解析、唯一命名、首屏门禁与自动镜像安装、特殊路径、创建与已有设备分支、失败传播及环境恢复。修复和 SDK 同卷 stage 由 [`AndroidSimulatorRepair.Tests.ps1`](../Tests/AndroidSimulatorRepair.Tests.ps1/AndroidSimulatorRepair.Tests.ps1) 的本地归档及进程夹具覆盖；只读体检共用相同健康检查，并明确禁用安装 / 卸载。Java 官方 ZIP 校验、版本解析、只读禁安装、首屏取消及用户目录同卷安装另见 [`AndroidSimulatorBootstrap.Tests.ps1`](../Tests/AndroidSimulatorBootstrap.Tests.ps1/AndroidSimulatorBootstrap.Tests.ps1)。原生桌面规则另由 [`AndroidDesktopProbe.cpp`](../Tests/AndroidDesktopProbe.cpp) 验证。macOS 上的 PowerShell / C++ 回归不等于 Windows PowerShell 5.1、MSVC 编译、Explorer 加载、真实 SDK 下载与 AVD 启动已经实机通过。

管理安装 / 卸载时双击 `Manage.cmd`，它只通过 WScript 唤起 GUI，随后立即结束本次脚本；不在 CMD 中编译、安装或等待输入。也可直接双击 `Manage.vbs/Manage.vbs` 进入同一面板。每个选项显示等待、执行中、完成或失败，底部实时滚动标准输出和错误，可选中复制或点击“复制全部日志”；无可靠百分比时显示执行中，总体显示完成项数。运行期间等当前事务结束后关闭，完整管理日志位于系统临时目录 `JobsExtensionManager-<运行编号>.log`。


<!-- JOBS_TERMINAL_STYLE_V1:BEGIN -->

> Windows 终端配色保护：支持完整颜色查询的交互控制台会先保存当前会话默认前景、背景与16色色表，再临时使用黑底白字和统一强调色；正常结束、业务失败及可捕获中断后恢复。用户运行中自行改动的颜色保留并提示，不修改用户主题、共享 Profile、注册表或全局策略。快照不包含进入前任意叠加的临时文字样式。非控制台、重定向、`NO_COLOR`、Sourcetree 及无法可靠保存／恢复颜色的环境保持原状态或降级为纯文本。

> `.cmd`／`.bat` 入口内嵌完整会话守护：黑底白字及强调色保护就绪或明确降级后才开始业务，全部退出路径同步等待恢复回执；同时核对父进程身份。原 PowerShell／Python 启动命令和业务参数不经过再次解析，保护初始化后恢复进入时的延迟扩展模式，原业务自己的 `setlocal` 保留；嵌套 PowerShell 复用同一会话保护。守护脚本只写入本轮系统临时目录，成功恢复后清理控制文件。

> 强制结束进程或终端崩溃无法保证自动恢复。恢复失败时保留并提示本轮 `%TEMP%\JobsTerminalStyle-<PID>-*.ps1` 恢复脚本，需在原控制台核对后运行；不要通过重置用户配置恢复。`-ExecutionPolicy Bypass` 如被入口使用，仅作用于本次子进程，不持久修改策略。

> 验证范围：已完成 PowerShell 语法、参数／退出与隔离生命周期核验；Windows 原生控制台的显示、按键与 `Ctrl+C` 实机验证尚未完成。

<!-- JOBS_TERMINAL_STYLE_V1:END -->

<!-- JOBS_SOURCE_SCRIPT_PACKAGES -->
**同名脚本包：** [Manage.vbs](./Manage.vbs/README.md)、[Run.cmd](./Run.cmd/README.md)。源码路径与发布目录的 flat 资源名分开维护。
<!-- /JOBS_SOURCE_SCRIPT_PACKAGES -->

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
