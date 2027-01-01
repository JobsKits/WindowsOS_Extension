# JobsFlutterRunner · 从终端运行 Flutter 项目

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
- [二、设备与运行行为](#running)
- [三、文件、日志与安全边界](#files)
- [四、验证与实现依据](#verification)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：75（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

执行依赖 Git 的 Flutter 或 SDK 操作前，运行随包的[Git 体检](./Scripts/GitHealth.psm1)。缺失时安装，旧版升级到官方最新稳定版，安装器可能请求授权。无法联网查版时仅警告并复用可运行的 Git。安装或复检失败则停止本项。

在 [**Windows**](https://www.microsoft.com/windows) 资源管理器右键运行 [**Flutter**](https://flutter.dev/) 工程或单个 Dart Demo。

**最低支持系统：Windows 10 64 位（x64）。** 这是当前最低支持目标；具体最低 build 尚未锁定，完整实机兼容性仍待验证。最低基线不等于所有功能已经实测通过。

## 一、<span id="installation">安装与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

> 当前 `Manage.cmd` 转交同级 [JobsFlutterTools](../【WindowsOS】Flutter开发相关辅助工具/README.md) 安装统一菜单，不能只复制本旧目录新装；`Manage.cmd` 保留旧功能卸载。下文的原生 / 静态菜单实现、状态路径与业务命令是保留源码的说明，当前新安装以统一包及项目 FVM 为准。原“Flutter项目体检”在统一菜单称为“原生Flutter项目体检”。

**管理操作：** 本目录以 `Manage.cmd` 为轻量启动入口，只唤起 GUI 后结束本次脚本；先在面板选择安装 / 更新或卸载。在面板确认安装 / 更新或卸载后立即执行，无二次终端确认。任务开始前关闭或取消面板不会启动操作；卸载保留日志、备份、运行文件和工具。

新安装保留同级完整 `JobsFlutterTools`，双击本目录 `Manage.cmd` 转交统一菜单，或在上级组合面板选择统一 Flutter 工具组；也可直接复制统一包独立交付。`Manage.cmd` 只卸载本旧功能与其 COM 注册。以下逐包构建、事务和路径说明对应保留的旧实现。

需要 Windows 10 / 11、系统 [**Windows PowerShell**](https://learn.microsoft.com/powershell/scripting/windows-powershell/overview) 5.1 Desktop，以及已经安装的 [**Visual Studio Build Tools**](https://visualstudio.microsoft.com/visual-cpp-build-tools/) 或 Visual Studio：勾选“使用 C++ 的桌面开发”、MSVC 与 Windows SDK。ARM64 还需要对应 ARM64 编译工具。安装器用 `vswhere` 复用这些组件；缺失时停止并给出说明，不自动下载编译器、不写入半成品菜单。

安装会先复制本包、编译原生菜单 DLL 和系统 .NET Framework 后台宿主，再进入当前用户注册表 / 状态事务；不需要管理员权限，不改变系统执行策略或代理。每次使用独立 release，旧 DLL 不原地覆盖。已打开的 Explorer 可能缓存旧处理器；关闭该文件夹窗口后重开，仍无变化时注销再登录。卸载保留运行文件、日志、备份和已有 Flutter 会话；先在日志按 `s` 可明确停止会话。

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

## 二、<span id="running">设备与运行行为</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**终端启动**　绿色自述后按空回车继续，文字和空格会重新等待，输入结束或中断时停止。确认后才连接现有日志或进入设备选择，按 `s` 可停止运行。



工程目录仍要求自身 `pubspec.yaml` 声明 `dependencies.flutter.sdk: flutter`；单个 `.dart` 文件从所在目录向上定位最近 `pubspec.yaml`，该文件必须声明 Flutter SDK，遇到非 Flutter 或无效嵌套包即停止。多选、链接、普通文件及纯 Dart 包不显示菜单；Windows 11 位于“显示更多选项”。

| 操作 | 结果 |
| --- | --- |
| 右键 Flutter 根目录 → 从终端运行 Flutter 项目 | 打开 CMD，首先突出显示项目名称与路径，再显示工具来源，选择实际设备，或进入“移动端虚拟设备”按 Android／Harmony 复用已有实例或选择清单末尾的新建入口。 |
| 右键含 main 的 `.dart` → 父级直接选择从终端运行 Flutter Demo | 自动定位所属工程，在 CMD 选择设备，以 `flutter run --machine -t "目标文件"` 独立运行该 Demo。 |
| 选定设备 | 独立后台执行 `flutter run --machine`，CMD 持续显示日志。 |
| 按 `r` / `R` | 热重载 / 热重启。 |
| 按 `s` | 请求停止当前应用；10 秒后仍未退出则终止本次 Flutter 专属进程树。 |
| 按 `q` 或直接关闭 CMD | 退出日志，Flutter 继续后台运行。 |
| 再次右键同一工程与同一 Demo | 自动连接对应会话；不同 Demo 与工程默认入口使用不同会话标识，不会错连。 |

Demo 继续使用所属工程的依赖、资源与平台宿主；辅助文件、生成 `part` 文件没有独立入口，点击时会在设备选择前提示。入口检查为轻量预检，完整 Dart 语法由 Flutter 编译器判断。`e` 仍停止本工程的环境准备任务，`s` 只停止当前 Demo 会话。

**两个示例共用主工程入口**　`JobsByPubs/JobsRefreshByPub/example` 请右键运行 `上拉加载&下拉刷新/Refresh.dart` 或 `上拉加载&下拉刷新/JobsRefreshLoad.dart`。`JobsByPubs/JobsRunnersByPub/example` 可运行 `lib/main.dart` 或示例目录。运行器核对示例路径、包名、示例与主工程的 `pubspec.ohos.yaml`，再向主工程脚本传入 `--package`。普通版复用主工程 SDK，仍需有目标平台目录。鸿蒙在对应示例副本内准备和运行，保留所选 Dart 文件。

**双版本工程**　右键运行 `jobs_flutter_base_config` 的工程或 Demo 时，运行器检查包根目录下的 `pubspec.ohos.yaml` 和 `Scripts/Tools/flutter.rb/flutter.rb`。两者齐全时，先用 [**Ruby**](https://www.ruby-lang.org/) 调用 `stable launcher` 发现设备。Android、Windows 和 Web 沿用官方最新 stable。选择鸿蒙真机或虚拟设备时，`ohos launcher` 返回鸿蒙推荐版 SDK 和独立工程副本，Demo 按原相对路径运行。主工程保留 stable 绑定，返回设备列表仍用普通版。鸿蒙副本在启动时复制源码，修改主工程后请按 `s` 停止会话，再次右键运行以刷新副本。此流程需要在 PATH 中提供 Ruby 和 [**FVM**](https://fvm.app/)。版本准备或所选平台体检失败即停止，本轮不在后台补齐其他平台。

其他工程优先使用项目 `.fvm/flutter_sdk/bin/flutter.bat`。存在 `.fvmrc`、`.fvm/fvm_config.json` 或 SDK 链接却缺少项目 SDK 时停止并提示先修复 FVM；只有未绑定 FVM 的工程才使用 PATH 中的 Flutter。先执行 `flutter --version --machine` 检查实际 SDK，先补齐 `flutter precache --universal` 通用缓存，再读取 `flutter devices --machine`。可运行设备按工程已有 `android` / `.android`、`windows`、`web`、`ohos` 平台目录过滤；Windows 不提供 iOS 运行设备。根 fzf 先选择“目前已有的真实移动端设备 / 移动端虚拟设备 / 其他运行目标（桌面 / Web）”，另有刷新；Esc 取消；上下键与输入筛选，Enter 确认、子层 ← 返回、Esc 取消。无设备时仍保留刷新与各系统新建虚拟设备入口；仅明确选择鸿蒙准备流程时可补齐缺失的 `ohos/`。仅在完整交互终端显式设置 `JOBS_FLUTTER_RUNNER_FZF=0` 时使用可返回和取消的文本菜单；非交互、输入／输出重定向或 Sourcetree 不读菜单、不安装依赖。正常键盘选择必需的 fzf 缺失或损坏时在本次流程准备并复检，空选不启动。

Android AVD 通过官方 [**Android Emulator**](https://developer.android.com/studio/run/emulator-commandline) 查询；已有分组只启动现有 AVD，缺失时提示返回新建设备，不自动创建。新建分组始终提供 Android / Harmony（鸿蒙），与当前工程是否已有对应平台目录无关；调用随包桌面原创建入口，沿用 SDK 准备、机型与镜像选择、官方许可、唯一命名及日志，核对绿色清单中的机型、系统和模拟器名，阅读黄色提示后按回车确认创建并启动。创建且启动成功后返回精确设备 ID，等待 Flutter 支持且当前工程能运行的本次目标后自动续行；取消或失败不运行。不替工程自动生成平台文件。

SDK 优先使用 `ANDROID_HOME` / `ANDROID_SDK_ROOT`，再复用当前用户默认位置或 PATH 中 Emulator 所属 SDK。Java、SDK 环境只在当前进程临时调整并恢复，不写全局 PATH、不改代理、不自动启用虚拟化；AVD 目录继承 `ANDROID_AVD_HOME`、`ANDROID_USER_HOME` 和 `ANDROID_EMULATOR_HOME`。新建模拟器目前要求官方支持的 Windows x64 宿主。桌面 Android 创建核心保留最长约 180 秒启动检测；已有 AVD 启动仅发送请求，待设备就绪后在列表选择实际目标。创建目标就绪后自动续行 Flutter；超时或失败保留设备与日志，不重复创建、不改跑其它设备。

`flutter run` 使用项目默认入口和 Debug 模式；Flutter 自己仍可能执行 Pub、Gradle、编译及联网下载。需要 flavor、额外 dart-define 或自定义 target 的工程，请使用项目已有命令。日志快捷键通过 Flutter machine 协议发送 `app.restart` / `app.stop`，构建尚未返回 appId 时提示等待。

后台宿主通过 Win32 `DETACHED_PROCESS` 和独立进程组启动，不继承 CMD 控制台；标准输出 / 错误均由后台宿主持有。Flutter 子树放入本会话专属 Job，启动前用 stdin 门闩确保先归属再运行；关闭日志终端不会触发停止。Windows 关闭、注销、IDE / 浏览器本身退出、设备断开以及 Flutter 自身故障仍会结束运行。

## 三、<span id="files">文件、日志与安全边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```text
【WindowsOS】从终端运行 Flutter 项目/
├── Manage.cmd  转交统一安装 / 卸载本旧功能
├── Extension.json              功能清单和自定义安装器白名单
├── README.md
└── Scripts/
    ├── ContextMenu.cpp / .def   原生 IShellExtInit + IContextMenu
    ├── FlutterProject.h        精确 Flutter YAML 识别
    ├── RunnerHost.cs           独立后台运行、日志和 machine 控制
    ├── Build.ps1               只构建，不注册
    ├── OpenCmd.ps1             启动 CMD 宿主
    ├── Action.psm1             设备选择、重连日志和快捷键
    └── Common / Invoke / Manage / PackageInstaller  本包生命周期
```

安装数据位于当前用户本地应用数据的 `Jobs/WindowsExtension/extensions/flutter-run/`：`settings.json` 为启用状态，`backups/` 为注册表 / 状态快照，`releases/` 为保留的独立版本，`runs/<项目路径摘要>/<时间与随机标识>/` 保存会话。每次 CMD 首屏会打印完整 `run.log` 路径；同目录 `machine.jsonl` 是原始 machine 输出，`state.json` 包含进程身份和状态，`startup-error.log` 只在启动失败时生成。

原生菜单只读取本机根 `pubspec.yaml`（不超过 1 MiB），不执行项目代码、不启动 Flutter、不加载 CLR。链接、junction、UNC / 映射网络盘和非普通文件均排除；多选不显示。支持常见 block、单行 flow 和引号写法；YAML 别名、标签、多行 flow 或重复关键项按无法可靠识别处理。目录内 `pubspec` 内容变化后，下次打开右键即重新判断。

日志包含应用原始输出和本地路径，分享前自行检查。停止只作用于当前会话专属 Job，不按进程名批量结束 Dart、Flutter 或其它项目。

## 四、<span id="verification">验证与实现依据</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

父仓提供 `Tests/FlutterRunner.Tests.ps1`（临时文件、项目识别、设备过滤、会话身份、控制请求与独立注册计划）；Windows 使用 `-Native` 额外编译产物并通过假 Flutter 检查后台运行及 r / R / s 协议。测试不安装扩展、不启动真实设备、不修改真实项目。原生识别夹具由 `Tests/FlutterRunnerProjectProbe.cpp` 共用同一头文件。

实现选用 Microsoft 官方的 [IShellExtInit 初始化接口](https://learn.microsoft.com/en-us/windows/win32/api/shobjidl_core/nn-shobjidl_core-ishellextinit) 与 [IContextMenu::QueryContextMenu](https://learn.microsoft.com/en-us/windows/win32/api/shobjidl_core/nf-shobjidl_core-icontextmenu-querycontextmenu)：无效目录插入零个菜单项。Microsoft 明确[不支持 .NET 进程内 Shell 扩展](<https://learn.microsoft.com/en-us/previous-versions/windows/desktop/legacy/dd758089(v=vs.85)>)，因此使用原生 C++ 桥接；CLR 仅运行于独立宿主。Windows 真实 Explorer 的显示 / 隐藏、原生 DLL 加载、设备运行、关闭 CMD 后存活仍需 Windows 实机验收；跨平台静态 / 夹具验证不代替实机结果。

管理安装 / 卸载时双击 `Manage.cmd`，它只通过 WScript 唤起 GUI，随后立即结束本次脚本；不在 CMD 中编译、安装或等待输入。也可直接双击 `Manage.vbs/Manage.vbs` 进入同一面板。每个选项显示等待、执行中、完成或失败，底部实时滚动标准输出和错误，可选中复制或点击“复制全部日志”；无可靠百分比时显示执行中，总体显示完成项数。运行期间等当前事务结束后关闭，完整管理日志位于系统临时目录 `JobsExtensionManager-<运行编号>.log`。

**SDK 平台缓存：** 选定运行设备／打包目标后先执行相应 `flutter precache --android`／`--windows`／`--web`；鸿蒙先核实当前 SDK 帮助支持 `--ohos` 再获取，平台引擎制品准备成功后才启动运行或构建。

**SDK 环境准备：** 已选择的 SDK／版本所需下载、安装及首次 Flutter／Dart 缓存补齐自动执行；网络失败或无进度超时后持续重试，间隔逐步增加并封顶 30 秒，没有次数和总时长上限，直到成功或本人 Ctrl+C／停止。仍在输出下载进度的传输不按总时长截断；成功后才进入后续业务。目标／版本选择、官方许可证与系统权限仍由本人处理；路径、权限、磁盘或明确不存在的版本会报告具体原因。每次尝试和真实进度追加到终端所示日志；同一 URL 有 ETag／Last-Modified 时安全续传，跨来源保留独立临时文件，不拼接不同来源。失败／取消保留下载现场；业务构建和配置写入不因网络重试而整体重放。

**下载前版本上下文：** 每次 SDK 初始化／平台缓存获取前，先显示项目声明的 Flutter、本地 SDK 的版本标识与实际路径、目标内置 Dart、engine 提交以及宿主系统／架构，并写入同一获取日志。本机版本取自 SDK 文件和本地 Git 精确标签。最新 stable 由运行器另行查询，官方服务超时后可读取 CFUG 镜像并显示来源。Dart 只采用明确的源码版本文件、engine 匹配的版本 JSON 或 engine stamp 匹配的当前缓存；旧缓存及 `dart-sdk.old` 不作为目标版本。缺少可信依据时明确显示“未解析”，下载完成后再确认。

**运行设备分组：** 设备清单只展示一列官方可读名称，名称缺失显示“未命名设备”；内部设备 ID 和选择器行标识不作为可见列，同名设备按所选行保留精确映射，不按名称误连。 根 fzf 提供“目前已有的真实移动端设备 / 移动端虚拟设备 / 其他运行目标（桌面 / Web）/ 刷新设备”。真实设备组排除模拟器，可在详情页刷新，桌面 / Web 独立保留；虚拟设备按 Android / Harmony 分组，各系统先列已有实例，然后提供「刷新设备」，最后显示「新建模拟器…」，不要求工程已有对应目录。没有实例也由本人明确选择新建，不自动替换已有设备。子层用 ← 或统一的“返回上一层”操作行逐层返回，Esc / Ctrl+C 取消。无设备或查询失败时仍可重新加载或进入虚拟设备分组。创建直接运行本包 `SimulatorCreators` 中的桌面原入口，不要求另装模拟器菜单；核对绿色清单中的机型、系统和模拟器名，阅读黄色提示后按回车确认创建并启动，沿用官方许可、唯一命名和日志。创建且启动成功后自动等待 Flutter 识别本次精确目标，再运行当前工程；启动已有实例后自动等待原设备身份并承接当前运行。Windows 不提供 iOS 本地模拟器。

**环境补齐与日志展示：** 体检每条结果单独显示，满足为绿色 ✅，缺项为整条红色 ❌。选定 Android / Harmony 后自动补齐必要环境并复检；选用已有目标时，可按提示为其它缺失移动平台启动可选后台准备。新建设备就绪后直接复检并运行原 Dart 入口。后台准备只在私有工程与 SDK 副本及私有缓存执行，不修改本次运行的FVM、平台或依赖索引，不等待后台下载结束才运行当前平台。日志保留任务位置和待应用说明，官方许可或外部链接无法安全处理时如实记录未完成。SDK 下载上下文的说明为绿色，网址为蓝色下划线。其它阶段标题和错误为红色，其它网址沿用绿色下划线。纯文本输出不添加 ANSI。

**运行前环境体检：** SDK 公共组件准备后，先展示 iOS / Android / 鸿蒙状态（Windows 的 iOS 不适用），并保留桌面 / Web 检查。设备选定或新建就绪后复查，基础 SDK、工程依赖和本次运行平台全部通过才继续目标缓存准备与应用启动；其它平台失败只显示原因。检查不下载、不切换 SDK、不生成平台文件；原有 SDK 自动获取流程保持独立。普通 Flutter 缺少 HAP、HDC / 工具链未就绪、缺少 `ohos/`、插件未声明鸿蒙适配、doctor 警告、超时或无法解析均明确显示，不能当作健康。详细检查与验证边界见[体检说明](./Scripts/RunPreflight.ps1/README.md)。

初次体检若发现公共依赖索引缺失或不属于本轮 SDK，在设备选择前先用同一 Flutter 执行 `pub get` 并复检；仍不通过就停止，不先安装无关 Android 工具。索引恢复后才准备仍缺失的选定平台组件。Android 许可仅采信本轮退出零且末尾官方完整“全部接受”结果，兼容句点有无、CR 和 ANSI，不替本人回答许可。当前源码、隔离结果与 Windows 原生边界见[文件 Demo 资产盘点](../../.项目相关报告/Flutter-Demo独立运行资产盘点.md#verification)。

**鸿蒙 Flutter SDK 标签校验。** 新下载保留上游标签对象，并校验标签指向的实际提交。旧缓存只有提交时，先复用已有且与远端记录一致的标签对象，缺失才补取精确标签。缓存标签冲突会停止。仅备份匹配本次提交的未知版本缓存，由 Flutter 重新生成版本清单。

**已连接设备的诊断展示：** HDC 目标和当前 Windows 原生 USB 调试接口也会独立检查；即使 SDK 尚不支持、工程没有 `ohos/` 或 HDC 工具缺失，已确认连接的设备仍显示“鸿蒙USB设备—已连接，环境未就绪”。未启用双版本配置的工程选中该行后，会在当前运行流程自动准备兼容正式鸿蒙 SDK、项目 FVM 绑定、CLT 工具、缺失的 `ohos/` 及依赖；不需要另找配置入口。官方许可由本人确认，不下载模拟器镜像，不切换全局 SDK，不覆盖已有业务源码。准备后必须通过原有平台体检，并精确确认最初选中的设备才运行；插件缺实现、取消或失败会停止本轮。仅凭华为厂商名、普通 ADB、存储或键盘记录不会判为鸿蒙设备。

**启动虚拟设备：** 顶层选择“移动端虚拟设备”，二级按 Android / Harmony 分组，Windows 不提供 iOS；每个系统先列已有实例，然后提供「刷新设备」，末尾为「新建模拟器…」。选中已有实例直接复用或启动。选择新建后，选定机型和系统后可输入模拟器名称，直接回车采用提示中的默认名。核对绿色清单中的机型、系统和模拟器名，阅读黄色提示后按回车确认创建并启动，重名或格式不符只重问名称。没有实例时仍可刷新或新建。先自动体检、补齐启动工具与必要配置，复检后才列已有实例；仅启动阶段不切业务工程 FVM、不生成 `ohos/` 或检查项目插件，只启动本人选中的一项，不创建替代设备。Android 仅更新当前 SDK 的正式 Emulator / ADB 组件，缺镜像只补原 AVD 的确切包；鸿蒙仅补原实例的确切 Release 镜像，SDK 配置需修复时先保留原字节备份。已运行实例直接复用，不自动停止、重置或清数据。之后按原 AVD serial / 原实例 UUID、路径与 HDC 端口等待 Flutter，项目平台或插件门禁不通过时保留实例，不运行 App，也不改选其它设备。

Android 名称以英文字母或数字开头，可含下划线、点和连字符，最长 80 位，末尾不能是点。鸿蒙名称以英文字母开头，可含英文字母、数字、下划线、加号和空格，最长 64 位，末尾不能是空格。两者均排除 Windows 保留名。命名时按 Ctrl+C 或结束输入均取消新建。原有实例启动和官方许可步骤保持不变。

所有菜单 fzf 明确绑定 ↑ / ↓ 选择，子层 ← 返回，Esc 取消；仅在完整交互终端显式设置 `JOBS_FLUTTER_RUNNER_FZF=0` 时使用可返回和取消的文本菜单；非交互、输入／输出重定向或 Sourcetree 不读菜单、不安装依赖。正常键盘选择必需的 fzf 缺失或损坏时在本次流程准备并复检，空选不启动。官方更新目录或下载授权无法核验时停止启动，可在当前流程打开官方页面并返回本层重试，不读取浏览器 Cookie 或绕过认证。官方许可仍由本人接受，工具 / 镜像获取可取消，只有选定原虚拟设备且真实 HDC 已就绪、准备继续运行 Flutter 时，才按本工程约束核验兼容正式 SDK 并复用既有业务准备和门禁；项目绑定沿用精确备份，不切换全局 Flutter / Java。


<!-- JOBS_SOURCE_SCRIPT_PACKAGES -->
**同名脚本包：** [Manage.vbs](./Manage.vbs/README.md)。源码路径与发布目录的 flat 资源名分开维护。
<!-- /JOBS_SOURCE_SCRIPT_PACKAGES -->

**键盘选择依赖：** 仅实际进入多项选择或最终执行确认时准备 fzf；健康路径、版本和真实选项探针通过就复用。缺失或损坏时沿当前流程调用当前用户 WinGet 安装／修复并刷新本进程 PATH；App Installer 缺失时仅打开一次官方界面并等待本流程复检，许可与系统权限由本人处理。网络失败持续重试至成功或 Ctrl+C；明确权限、磁盘、许可、版本阻塞停止。选择器不继承用户执行选项。↑／↓／Tab 导航，← 返回上一层，Esc／Ctrl+C 取消。未进入选择、单一可复用目标、只读检查和管理 GUI 不因此安装依赖。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
