# `JobsFlutterPackager`：Flutter打包

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、安装与卸载](#installation)
  - [1.1、兼容性与运行依赖](#%E5%85%BC%E5%AE%B9%E6%80%A7%E4%B8%8E%E8%BF%90%E8%A1%8C%E4%BE%9D%E8%B5%96)
  - [1.2、管理面板与选择操作](#%E7%AE%A1%E7%90%86%E9%9D%A2%E6%9D%BF%E4%B8%8E%E9%80%89%E6%8B%A9%E6%93%8D%E4%BD%9C)
  - [1.3、部署位置与停止安装](#%E9%83%A8%E7%BD%B2%E4%BD%8D%E7%BD%AE%E4%B8%8E%E5%81%9C%E6%AD%A2%E5%AE%89%E8%A3%85)
- [二、运行、参数与产物](#build)
- [三、日志与验证](#logs)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：58（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

执行依赖 Git 的 Flutter 或 SDK 操作前，运行随包的[Git 体检](./Scripts/GitHealth.psm1)。缺失时安装，旧版升级到官方最新稳定版，安装器可能请求授权。无法联网查版时仅警告并复用可运行的 Git。安装或复检失败则停止本项。

从资源管理器右键菜单为所选工程打包。

**最低支持系统：Windows 10 64 位（x64）。** 这是当前最低支持目标；具体最低 build 尚未锁定，完整实机兼容性仍待验证。最低基线不等于所有功能已经实测通过。

## 一、<span id="installation">安装与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

> 当前 `Manage.cmd` 转交同级 [JobsFlutterTools](../【WindowsOS】Flutter开发相关辅助工具/README.md) 安装统一菜单，不能只复制本旧目录新装；`Manage.cmd` 保留旧功能卸载。下文的原生 / 静态菜单实现、状态路径与业务命令是保留源码的说明，当前新安装以统一包及项目 FVM 为准。原“Flutter项目体检”在统一菜单称为“原生Flutter项目体检”。

**管理操作：** 本目录以 `Manage.cmd` 为轻量启动入口，只唤起 GUI 后结束本次脚本；先在面板选择安装 / 更新或卸载。在面板确认安装 / 更新或卸载后立即执行，无二次终端确认。任务开始前关闭或取消面板不会启动操作；卸载保留日志、备份、运行文件和工具。

新安装需保留同级完整 `JobsFlutterTools`，本目录 [Manage.cmd](./Manage.cmd) 转交统一菜单；也可直接复制统一包，或在总面板选择统一 Flutter 工具组。[Manage.cmd](./Manage.cmd) 只移除本旧菜单，保留程序、日志和备份。以下逐包原生 DLL、注册与路径说明对应保留的旧实现；Windows 11 在“显示更多选项”内查看。

安装要求 Windows 10 / 11、系统 Windows PowerShell 5.1 Desktop、现有 Visual Studio / Build Tools 的“使用 C++ 的桌面开发”（MSVC、Windows SDK 与 Explorer 对应架构工具）。缺失时停止，不自动下载或安装。安装只写当前用户注册表，无需管理员；原生 DLL 在 Explorer 内仅检查小于等于 1 MiB 的本地 `pubspec.yaml`，不启动 Flutter、PowerShell 或 CLR。

菜单仅对当前层 `pubspec.yaml` 明确声明 `dependencies.flutter.sdk: flutter` 的本地 Flutter 根目录插入一项。支持选中单个项目目录及其背景；普通目录、父目录、`android/` 子目录、文件、多选、网络目录和链接目录不显示。不扫描子目录、不向上寻找父工程。尚未适配 ohos 的 Flutter 工程仍显示同一“Flutter打包”入口；选 OpenHarmony 后明确报告缺失平台，不自动创建平台。

统一菜单另有“📦 打包鸿蒙（HAP + APP）”快捷入口。点击时检查鸿蒙工程，未适配会提示并停止。确认后使用项目 FVM，依次构建并验证 release 版 HAP 和 APP，两份均通过才报告完成。它与通用平台选择共用本目录保留的打包内核；`BUILD_MODE / OHOS_BUILD_TARGET / FLAVOR / FLUTTER_OHOS_SDK` 不影响快捷动作。安装开关、确认、依赖和日志见[统一包说明](../【WindowsOS】Flutter开发相关辅助工具/README.md#鸿蒙-hap--app-打包)。

### 1.1、<span id="兼容性与运行依赖">兼容性与运行依赖</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**系统兼容性：** 当前目标为 [**Windows**](https://www.microsoft.com/windows) 10 / 11 图形桌面，要求系统 [**Windows PowerShell**](https://learn.microsoft.com/powershell/scripting/windows-powershell/overview) 5.1 Desktop、.NET 与 STA；各系统版本和架构仍待实机验收，未锁定统一最低 build。XP / Vista / Windows 8 不支持当前入口；Windows 7 SP1 / 8.1 即使安装 [**WMF 5.1**](https://www.microsoft.com/en-us/download/details.aspx?id=54616)（要求 .NET Framework 4.5+），也只满足部分运行时前提；本包及当前原生菜单安装不在这两个旧系统的支持范围。Windows 11 使用“显示更多选项”或 `Shift+F10`；x86 / ARM64 均未获全功能实机兼容保证。

**当前入口与依赖：** `Manage.cmd` 转交同级 `JobsFlutterTools` 的统一菜单安装；只复制这个旧目录不能完成新安装，需保留同级完整 `JobsFlutterTools`，或直接复制统一包。`Manage.cmd` 仍用于移除本旧功能。统一包安装需要已有 C++ 桌面工作负载、MSVC / Windows SDK 与系统 .NET Framework C# 编译器；各 SDK / IDE / 生成器的实际系统要求另行满足，旧系统上菜单能显示不能证明业务可运行。

### 1.2、<span id="管理面板与选择操作">管理面板与选择操作</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**面板外观与语言：** 总面板和独立功能面板右上角均可选择“黑夜 / 白天 / 跟随系统 / 液态玻璃”以及“简体中文 / 繁體中文 / བོད་ཡིག / English / 日本語 / Français / Español / Deutsch / Русский / 한국어 / 跟随系统”，默认均跟随系统，切换立即生效并保留当前勾选、任务和日志。窄窗或长文案放不下时，工具组移至标题下一行并保持右对齐；极窄窗口将主题、语言分两行，下拉控件右边缘对齐。选择保存在当前用户的 `%LOCALAPPDATA%\Jobs\WindowsExtension\panel-preferences.json`，下次打开自动恢复；保存失败在面板显示原因。跟随系统每秒检查应用主题和当前用户显示语言，繁体中文界面使用繁体、其它中文使用简体，其余已支持语种按系统语言匹配，未支持语言回退英文；Windows 显示语言通常须重新登录才生效。切换涵盖面板正文、功能说明、状态与动态计数、操作提示和辅助名称；藏文优先使用已安装 Microsoft Himalaya / Noto Sans Tibetan，日韩使用对应系统字体，缺失时回退。语言名称始终显示自称，图标、功能名和状态列独立，长文字换行；切换只影响管理面板，已安装右键菜单标题及后台工具的原始日志保持各自语言。共享完整译文以 `管理面板/Scripts/ManagerPanelTranslations.json` 为编辑来源，发布时内嵌到同源面板模块，独立包无需访问兄弟目录或联网翻译。

**管理面板关闭：** 空闲关闭时选择退到系统托盘或完全退出，默认回车为托盘、Esc 保留原窗；安装／卸载／构建清理进行中关闭直接后台，不询问、不终止任务。完工仍驻留，从托盘双击或“显示管理面板”恢复同一窗口；忙碌时不能完全退出。

**整行选择：** 点击复选框、图标、功能文字、普通状态区或该功能行空白，仅切换该项一次，保留原 Tab／Space 复选框操作及勾选事件。任务执行中及不可用项禁止切换；失败日志链接和独立按钮优先执行自身动作，不连带勾选。组标题拖动、分组按钮和组尾空白不算功能行；移动、离开、滚动或触控滑动会取消本次点击候选，不接管原生滚动。选择本身不执行安装、卸载或清理，原默认空选、主题／语言切换保留勾选及持久化规则不变。

### 1.3、<span id="部署位置与停止安装">部署位置与停止安装</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**两种部署路线：** 源码管理面板默认使用“默认程序安装位置”，运行文件仍位于 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\<功能ID>`。也可切换到“本地临时构建目录”，运行文件位于 `<功能包>\work\WindowsExtension\extensions\<功能ID>`；移走或清除该运行目录会使菜单失效。已部署副本的管理入口固定到自身真实路线，切换路线请从源码管理入口操作。菜单命令与 `deployment.json` 按当前路线定位配置，不依赖面板环境变量；提交失败恢复两侧状态。

**构建产物清理：** 安装位置选择、显示中的自动清理复选框与红色“🧹 清除构建产物”按钮排在同一行，垂直居中、间隔统一。英文或窄窗空间不足时，该行可水平滚动，文字保持完整，不拆成两行。仅默认安装位置路线显示默认关闭的“安装成功后清除此轮构建产物”和红底白字的“🧹 清除构建产物”独立按钮。自动清理仅处理本次成功安装产生的编译 GUID 子目录；独立按钮按当前选择清理本包 `work\JobsExtensionBuild` 专用编译工作区，不需要重新安装。临时路线隐藏清理控件。清理验证运行文件、标记与路径边界并持有事务锁，保留已经安装的 `.exe`、`.dll`、`.cmd`、`.ps1`、配置和注册表；自动清理失败明确显示“安装成功，清理失败”，独立清理失败正常报错。

**停止安装：** 安装进行中原按钮变为“停止安装”。点击只写停止请求，等待当前包事务完整结束，再把后续包标记为“未执行”；不强杀安装器、编译进程或资源管理器，未执行项不计失败或完成百分比。完成后可在同一面板继续清理、重试或关闭。

## 二、<span id="build">运行、参数与产物</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在 [**Windows**](https://www.microsoft.com/windows) 资源管理器右键 [**Flutter**](https://flutter.dev/) 项目文件夹，点击 **Flutter打包**，CMD 打开本包 [**PowerShell**](https://learn.microsoft.com/powershell/) 脚本，用 [**fzf**](https://github.com/junegunn/fzf) 选择 [**Android**](https://developer.android.com/) / [**iOS**](https://developer.apple.com/ios/) / [**OpenHarmony**](https://developer.huawei.com/consumer/cn/harmonyos/)。菜单是一个独立入口；Android 再选 APK、AAB 或两者，OpenHarmony 再选 HAP、APP 或两者。

| 选择 | 执行结果 |
| --- | --- |
| Android → APK | `flutter pub get` 成功后执行 `flutter build apk --release`，验证对应非空 APK。 |
| Android → AAB | 获取依赖后执行 `flutter build appbundle --release`，验证对应非空 AAB。 |
| Android → APK + AAB | 获取一次依赖，依次打 APK、AAB；任一步失败立即停止。 |
| HarmonyOS → HAP | 核对 OpenHarmony 适配 SDK 与现有 ohos 工程，获取依赖后执行 `flutter build hap --release`，验证非空 HAP。 |
| HarmonyOS → APP | 获取依赖后执行 `flutter build app --release`，验证非空 APP；签名沿用工程配置。 |
| HarmonyOS → HAP + APP | 获取一次依赖，依次打 HAP、APP；任一步失败立即停止。 |
| iOS | 明确提示需要 macOS + [**Xcode**](https://developer.apple.com/xcode/) 并停止，尚未执行 `pub get` 或 `build`。 |
| Esc / Ctrl+C | 取消选择，不开始打包。 |

终端首屏以绿色说明打包范围，无法显示颜色时用纯文本。直接按回车继续，输入文字或空格后重新等待，输入结束或按 `Ctrl+C` 停止。通用入口随后选择平台和产物，鸿蒙快捷入口则直接开始双产物构建。

选择器依赖健康的 fzf。Android 需要 [**Flutter**](https://flutter.dev/) SDK、完整 JDK 17、Android SDK 及项目 `android/gradlew.bat`。缺失或损坏的 fzf 在本次流程安装／修复并复检；平台、产物和最终构建确认逐层返回。最终选中构建项后按空格确认，取消时不会运行 pub get 或 build。优先使用 `.fvm/flutter_sdk/bin/flutter.bat`；已有 FVM 绑定但 SDK 不完整就停止，不隐式切换全局版本。

默认 `release`，环境变量 `BUILD_MODE` 支持 `release / debug / profile`，Android 的 `FLAVOR` 指定 flavor；两者只影响本次构建。底层 `Invoke-JobsPackagerBuild` 同时支持 `-Mode` / `-Flavor` 参数，显式参数优先。flavor 以英文字母开头，后续仅允许字母、数字、下划线和连字符。Android 的 Java 17 只设置当前进程和子进程，构建后恢复。使用 Flutter 自身输出持续显示进度并同步写日志。

APK 位于项目 `build/app/outputs/flutter-apk/`，AAB 位于 `build/app/outputs/bundle/`。每次命令成功后仍按 mode、flavor 检查非空文件；Gradle 合法复用既有产物时明确标为“现存产物，请核对”，不会强制清理重建，也不会误用其它 flavor。路径兼容参考 [Flutter 官方 Android 产物查找](https://github.com/flutter/flutter/blob/stable/packages/flutter_tools/lib/src/android/gradle.dart)。不会自动 clean、删除旧产物、提交、推送或操作远程主机。

OpenHarmony 需要当前层已有 `ohos/build-profile.json5`、`ohos/oh-package.json5`，以及能运行 `flutter build hap / app` 的 OpenHarmony 适配版 SDK；普通 Android / iOS Flutter SDK 不具备这些命令。实际执行 SDK 版本与所选包型的帮助检查，确认能力后才运行 `pub get`。不隐式安装 SDK、创建平台、升级工具链或修改签名；源码依据见[适配 SDK 主仓库](https://gitcode.com/CPF-Flutter/flutter_flutter)。

| OpenHarmony 配置 | 含义 |
| --- | --- |
| `FLUTTER_OHOS_SDK` | 可选的 OpenHarmony 适配 SDK 根目录，优先取其 `bin/flutter.bat` / `flutter.exe`；未指定时沿用项目 FVM，再使用 PATH。固定 FVM 缺失仍停止。 |
| `OHOS_BUILD_TARGET` | `hap / app / all`；默认 `hap`，设置后成为 fzf 的首选项，仍可交互改选。 |
| `BUILD_MODE` | `release / debug / profile`；默认 release，profile 需工程已有对应 build mode 配置。 |
| `DEVECO_STUDIO_HOME` / `TOOL_HOME` | DevEco Studio 或 command-line-tools 的安装根目录。按现有目录补齐本进程的工具 PATH，可复用内置 Java。 |
| `DEVECO_SDK_HOME` | HarmonyOS SDK 目录；兼容 `HOS_SDK_HOME`，不将 `OHOS_SDK_HOME` 自动视为同义路径。 |
| `JAVA_HOME` / `NODE_HOME` | 保留显式选择；目录不完整时停止。检查现有 Node、npm、ohpm、hvigorw、Java 的健康状态。 |

OpenHarmony 底层函数 `Invoke-JobsPackagerHarmonyBuild` 支持显式 `-Type / -Mode / -FlutterSdk`，优先于对应环境变量。OpenHarmony 拒绝 `FLAVOR / -Flavor`，避免部分适配 SDK 对未知 flavor 静默退回 default。所有 PATH、Java、SDK 与去色配置仅影响本进程和构建子进程，成功或失败都会恢复调用前环境。

HAP / APP 从 `build/ohos/` 及 `ohos/build`、各模块构建目录的 `outputs/` 收集，兼容工程自定义产物名称，跳过中间目录、依赖目录、模块链接及输出路径祖先链接。两种产物任务在 APP 结束后再次检查已验证的 HAP / APP 路径仍为普通非空文件，不以重新扫描到的其它旧包代替。非空旧产物在构建命令成功后可复用 Hvigor 缓存，并明确标为“现存 OpenHarmony 产物”；未签名文件单独提示。脚本不据此保证上架签名或设备兼容，需结合工程配置验收。

## 三、<span id="logs">日志与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

日志位于当前用户本地应用数据中 `Jobs/WindowsExtension/extensions/flutter-package/logs/`；运行开始显示实际路径。安装事务的配置与注册表备份保存在同一功能根目录。终端失败保留窗口和错误；关闭窗口会结束前台打包，不承诺后台继续。

[隔离回归](../Tests/FlutterPackager.Tests.ps1/FlutterPackager.Tests.ps1) 检查项目识别、FVM 边界、平台选择、iOS 提前停止、参数、失败顺序、APK / AAB / HAP / APP 产物验证、DevEco 工具健康链、普通 SDK 拒绝及成功 / 失败后的环境恢复；使用假命令，不运行真实 Flutter、Gradle 或注册菜单。macOS 可运行便携 PowerShell 7 检查可移植业务逻辑；Windows PowerShell 5.1、MSVC 原生 DLL、资源管理器显示、CMD / fzf 键盘交互及真实 Android / HarmonyOS 签名打包需 Windows 实机验收；macOS 上运行的 `.bat / .cmd` 假工具使用 Unix 夹具，不代表 Windows 批处理执行已验收。

管理安装 / 卸载时双击 `Manage.cmd`，它只通过 WScript 唤起 GUI，随后立即结束本次脚本；不在 CMD 中编译、安装或等待输入。也可直接双击 `Manage.vbs/Manage.vbs` 进入同一面板。每个选项显示等待、执行中、完成或失败，底部实时滚动标准输出和错误，可选中复制或点击“复制全部日志”；无可靠百分比时显示执行中，总体显示完成项数。运行期间等当前事务结束后关闭，完整管理日志位于系统临时目录 `JobsExtensionManager-<运行编号>.log`。

**SDK 平台缓存：** 选定运行设备／打包目标后先执行相应 `flutter precache --android`／`--windows`／`--web`；鸿蒙先核实当前 SDK 帮助支持 `--ohos` 再获取，平台引擎制品准备成功后才启动运行或构建。

**SDK 环境准备：** 已选择的 SDK／版本所需下载、安装及首次 Flutter／Dart 缓存补齐自动执行；网络失败或无进度超时后持续重试，间隔逐步增加并封顶 30 秒，没有次数和总时长上限，直到成功或本人 Ctrl+C／停止。仍在输出下载进度的传输不按总时长截断；成功后才进入后续业务。目标／版本选择、官方许可证与系统权限仍由本人处理；路径、权限、磁盘或明确不存在的版本会报告具体原因。每次尝试和真实进度追加到终端所示日志；同一 URL 有 ETag／Last-Modified 时安全续传，跨来源保留独立临时文件，不拼接不同来源。失败／取消保留下载现场；业务构建和配置写入不因网络重试而整体重放。


<!-- JOBS_SOURCE_SCRIPT_PACKAGES -->
**同名脚本包：** [Manage.vbs](./Manage.vbs/README.md)。源码路径与发布目录的 flat 资源名分开维护。
<!-- /JOBS_SOURCE_SCRIPT_PACKAGES -->

**键盘选择依赖：** 仅实际进入多项选择或最终执行确认时准备 fzf；健康路径、版本和真实选项探针通过就复用。缺失或损坏时沿当前流程调用当前用户 WinGet 安装／修复并刷新本进程 PATH；App Installer 缺失时仅打开一次官方界面并等待本流程复检，许可与系统权限由本人处理。网络失败持续重试至成功或 Ctrl+C；明确权限、磁盘、许可、版本阻塞停止。选择器不继承用户执行选项。↑／↓／Tab 导航，← 返回上一层，Esc／Ctrl+C 取消。未进入选择、单一可复用目标、只读检查和管理 GUI 不因此安装依赖。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
