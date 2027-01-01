# Flutter 开发、体检、修复与维护

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一键迁移依赖](#jobs-toc-heading-2)
- [一键配置与 Gradle 插件下载](#jobs-toc-heading-3)
  - [平台工具准备](#jobs-toc-heading-4)
  - [原生仪表盘与完整日志](#jobs-toc-heading-5)
- [分层依赖准备](#jobs-toc-heading-6)
- [原生依赖的配对提取与导入](#jobs-toc-heading-7)
- [私库便捷迁移](#jobs-toc-heading-8)
- [固定菜单结构](#jobs-toc-heading-9)
- [鸿蒙 HAP + APP 打包](#jobs-toc-heading-10)
- [依赖导入](#jobs-toc-heading-11)
- [FVM 与体检](#jobs-toc-heading-12)
- [修复范围与备份](#jobs-toc-heading-13)
- [清理维护](#jobs-toc-heading-14)
- [迁移](#jobs-toc-heading-15)
- [Windows 安装与验证](#jobs-toc-heading-16)
- [十四、工程识别与设备运行](#%E5%B7%A5%E7%A8%8B%E8%AF%86%E5%88%AB%E4%B8%8E%E8%AE%BE%E5%A4%87%E8%BF%90%E8%A1%8C)

</details>
<!-- jobs-toc:end -->

## 🔥 <span id="前言">前言</span>

> 当前总行数：284（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

执行依赖 Git 的 Flutter 或 SDK 操作前，运行随包的[Git 体检](./Scripts/GitHealth.psm1)。缺失时安装，旧版升级到官方最新稳定版，安装器可能请求授权。无法联网查版时仅警告并复用可运行的 Git。安装或复检失败则停止本项。

`JobsFlutterTools` 是 Flutter 工程右键菜单的统一入口。

**最低支持系统：Windows 10 64 位（x64）。** 这是当前最低支持目标；具体最低 build 尚未锁定，完整实机兼容性仍待验证。最低基线不等于所有功能已经实测通过。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一键迁移依赖</span><!-- jobs-toc:heading-end -->

一键导入识别已由工具导入且实体有效的 vendor 覆盖，保留当前版本、源码和原路径，计划显示当前与快照版本；只新增未覆盖的快照包及缺失缓存。全部本地包已具备时不新建 vendor 目录、不改覆盖文件。自定义覆盖、失效路径和未完成导入仍停止；缓存普通文件内容冲突按本轮选择处理。保留既有包不代表修复包内损坏文件。

在“提取Flutter项目工程依赖”及“导入Flutter项目工程依赖”子菜单的首项使用“🚚 一键提取 Flutter 依赖”和“🚚 一键导入 Flutter 依赖”；安装面板中分别勾选这两项。源码更新后需安装 / 更新菜单，旧驻留 DLL 还需重新加载 Explorer 或注销再登录，安装器不会关闭现有窗口。

- 提取的重点是私库：直接回车只提取可识别的私库候选；任意字符（含空格）加回车才全提取。Git、path、非公共源按候选处理，原生私库按工程证据选择；来源不能确认时会列出缺口，不能把整个共享缓存当成私库。
- 提取完成后，直接回车打包 ZIP、非空不打包；ZIP 校验通过后，直接回车保留原始提取目录、非空删除本次目录。ZIP 失败或文件变化保留原目录。
- 一键迁移在扫描计划及校验、备份与导入期间显示当前阶段和 `HH:mm:ss` 累计耗时：交互控制台每秒刷新，纯文本或重定向每 10 秒输出心跳，完成或失败后汇总阶段总用时。确认与选择期间停止刷新；可按 Ctrl+C 取消本轮进程。
- 导入可选择完整产物，也可选择直接拷来的 Pub / Gradle 缓存（名称可改），或者同时包含它们的父目录。ZIP 先解压。引擎按结构识别，先只读预检。出现普通文件内容冲突时，用 fzf 二选一：“使用导入源（推荐）”覆盖冲突文件，或“保留本机现有内容”跳过冲突文件；fzf 不可用时回退编号，回车默认推荐导入源。选择覆盖后，回车默认先备份，输入任意非空字符（包括空格）则不备份；备份父目录支持输入或拖入，空回车默认系统桌面。引擎重新生成计划，最后仍须精确大写 `YES` 才写入；最终确认处空回车只继续询问，非空且非 `YES` 或输入结束取消；相同文件复用。取消、输入结束或最终非空且非 `YES` 不写依赖或备份，链接、目录类型及自定义配置冲突继续拒绝。
- Pub 缓存写入当前 `PUB_CACHE` 或 Windows 默认的用户本地缓存目录，Gradle 写入当前 `GRADLE_USER_HOME` 或用户 `.gradle`。排除已知的缓存认证配置，不执行缓存脚本。普通 Pub 提取也默认私库；普通 Pub 导入自动识别私库快照。原生分层提取回车改用一键私库流程，非空才完整提取所选层。
- 工程 + `.gradle` + `.pub-cache` 只覆盖部分依赖材料。完整迁移还要保留锁文件及 FVM/Java 版本声明、本地路径依赖与子模块、各目标平台私库载荷和必要的工具链版本；认证由目标机自行配置。Windows 不安装或运行 CocoaPods / Apple SPM 工具链，跨平台二进制缓存不保证可用。

完整交互、输出与验证边界见[一键迁移脚本说明](./Scripts/FlutterDependencyMigration.psm1/README.md)。当前隔离检查不等于 Windows 原生安装、真实缓存导入或离线构建已经验收。

**系统兼容性：** 当前目标为 [**Windows**](https://www.microsoft.com/windows) 10 / 11 图形桌面，要求系统 [**Windows PowerShell**](https://learn.microsoft.com/powershell/scripting/windows-powershell/overview) 5.1 Desktop、.NET 与 STA；各系统版本和架构仍待实机验收，未锁定统一最低 build。XP / Vista / Windows 8 不支持当前入口；Windows 7 SP1 / 8.1 即使安装 [**WMF 5.1**](https://www.microsoft.com/en-us/download/details.aspx?id=54616)（要求 .NET Framework 4.5+），也只满足部分运行时前提；本包及当前原生菜单安装不在这两个旧系统的支持范围。Windows 11 使用“显示更多选项”或 `Shift+F10`；x86 / ARM64 均未获全功能实机兼容保证。

**本包依赖与测试范围：** 安装原生菜单需要已有 [**Visual Studio / Build Tools**](https://visualstudio.microsoft.com/visual-cpp-build-tools/) 的“使用 C++ 的桌面开发”、MSVC、Windows SDK 及与 Explorer 一致的架构工具；缺失即停止。源码中的 x86 / ARM64 分支不等于已支持，纯 32 位宿主还存在 `ProgramFiles(x86)` 工具定位风险。运行宿主另需系统 .NET Framework 的 `csc.exe`。Flutter / Dart / FVM、Java、Android / DevEco 工具链随实际版本可能提高系统或 build 下限；Android / Harmony 本地模拟器按 AMD64 物理机单独验收，不能由 Windows ARM 虚拟机菜单测试推定可运行。

**管理操作：** 本目录以 `Manage.cmd` 为轻量启动入口，只唤起 GUI 后结束本次脚本；先在面板选择安装 / 更新或卸载。在面板确认安装 / 更新或卸载后立即执行，无二次终端确认。任务开始前关闭或取消面板不会启动操作；卸载保留日志、备份、运行文件和工具。


**面板外观与语言：** 总面板和独立功能面板右上角均可选择“黑夜 / 白天 / 跟随系统 / 液态玻璃”以及“简体中文 / 繁體中文 / བོད་ཡིག / English / 日本語 / Français / Español / Deutsch / Русский / 한국어 / 跟随系统”，默认均跟随系统，切换立即生效并保留当前勾选、任务和日志。窄窗或长文案放不下时，工具组移至标题下一行并保持右对齐；极窄窗口将主题、语言分两行，下拉控件右边缘对齐。选择保存在当前用户的 `%LOCALAPPDATA%\Jobs\WindowsExtension\panel-preferences.json`，下次打开自动恢复；保存失败在面板显示原因。跟随系统每秒检查应用主题和当前用户显示语言，繁体中文界面使用繁体、其它中文使用简体，其余已支持语种按系统语言匹配，未支持语言回退英文；Windows 显示语言通常须重新登录才生效。切换涵盖面板正文、功能说明、状态与动态计数、操作提示和辅助名称；藏文优先使用已安装 Microsoft Himalaya / Noto Sans Tibetan，日韩使用对应系统字体，缺失时回退。语言名称始终显示自称，图标、功能名和状态列独立，长文字换行；切换只影响管理面板，已安装右键菜单标题及后台工具的原始日志保持各自语言。共享完整译文以 `管理面板/Scripts/ManagerPanelTranslations.json` 为编辑来源，发布时内嵌到同源面板模块，独立包无需访问兄弟目录或联网翻译。

**管理面板关闭：** 空闲关闭时选择退到系统托盘或完全退出，默认回车为托盘、Esc 保留原窗；安装／卸载／构建清理进行中关闭直接后台，不询问、不终止任务。完工仍驻留，从托盘双击或“显示管理面板”恢复同一窗口；忙碌时不能完全退出。

**整行选择：** 点击复选框、图标、功能文字、普通状态区或该功能行空白，仅切换该项一次，保留原 Tab／Space 复选框操作及勾选事件。任务执行中及不可用项禁止切换；失败日志链接和独立按钮优先执行自身动作，不连带勾选。组标题拖动、分组按钮和组尾空白不算功能行；移动、离开、滚动或触控滑动会取消本次点击候选，不接管原生滚动。选择本身不执行安装、卸载或清理，原默认空选、主题／语言切换保留勾选及持久化规则不变。

**两种部署路线：** 源码管理面板默认使用“默认程序安装位置”，运行文件仍位于 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\<功能ID>`。也可切换到“本地临时构建目录”，运行文件位于 `<功能包>\work\WindowsExtension\extensions\<功能ID>`；移走或清除该运行目录会使菜单失效。已部署副本的管理入口固定到自身真实路线，切换路线请从源码管理入口操作。菜单命令与 `deployment.json` 按当前路线定位配置，不依赖面板环境变量；提交失败恢复两侧状态。

**构建产物清理：** 安装位置选择、显示中的自动清理复选框与红色“🧹 清除构建产物”按钮排在同一行，垂直居中、间隔统一。英文或窄窗空间不足时，该行可水平滚动，文字保持完整，不拆成两行。仅默认安装位置路线显示默认关闭的“安装成功后清除此轮构建产物”和红底白字的“🧹 清除构建产物”独立按钮。自动清理仅处理本次成功安装产生的编译 GUID 子目录；独立按钮按当前选择清理本包 `work\JobsExtensionBuild` 专用编译工作区，不需要重新安装。临时路线隐藏清理控件。清理验证运行文件、标记与路径边界并持有事务锁，保留已经安装的 `.exe`、`.dll`、`.cmd`、`.ps1`、配置和注册表；自动清理失败明确显示“安装成功，清理失败”，独立清理失败正常报错。

**停止安装：** 安装进行中原按钮变为“停止安装”。点击只写停止请求，等待当前包事务完整结束，再把后续包标记为“未执行”；不强杀安装器、编译进程或资源管理器，未执行项不计失败或完成百分比。完成后可在同一面板继续清理、重试或关闭。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">一键配置与 Gradle 插件下载</span><!-- jobs-toc:heading-end -->

“🚀 一键配置 Flutter 项目”（`project-setup`）、“📚 下载Gradled分发与构建插件”（`gradle-download`）及“☕ 安装/切换Java SDK”（`java-manage`）由 [ProjectSetup.psm1](./Scripts/ProjectSetup.psm1) 实现，都是本包可独立勾选的叶动作。源码更新后通过本包 `Manage.cmd` 或总管理面板安装 / 更新并选中；新增原生动作需要重启 Explorer 或注销后载入新 DLL。只改源码不会更新已安装菜单。

右键 Flutter 工程文件夹，在 Flutter 开发相关辅助工具中打开“🚀 一键配置 Flutter 项目”。每次打开窗口，左侧默认勾选工程中已有的 Android（`android/`）和 Web（`web/`），同时显示已选数量和进度预览。可手动加选 [**WindowsOS**](https://docs.flutter.dev/platform-integration/windows/setup) 和 HarmonyOS。清空选择后仍可启动，只准备公共 Dart/Flutter SDK 并保存工程环境，不执行 `pub get` 或平台检查。Apple 和 Linux 目标在本宿主禁用。勾选 HarmonyOS 可生成缺少的 `ohos/`。启动后，在终端确认及配置期间仍可增删尚未开始的平台。进入某个平台的专属步骤时锁定该项，按界面顺序逐个配置。Android、Web 和 Windows 复用同一次公共 SDK 选择，只有 Android 需要选择 Java 并核验工程固定的 Gradle Wrapper。单选鸿蒙使用独立适配流程，之后追加其他平台时再准备公共 SDK。每个平台单独记录结果，取消时停止余下平台。配置检查完成后直接结束。

- **Flutter 选择**：主线平台首项推荐 [FVM](https://fvm.app/)，复用当前工程 SDK 或进入已有安装 / 切换流程；该流程结束后输入 `CONTINUE` 才继续使用实际项目 SDK，取消不会默默进入下游。系统模式复用 PATH 中的普通 Flutter、手动指定 SDK 根目录，或从 [Flutter 官方归档](https://docs.flutter.dev/install/archive) 选择 Stable 版并校验官方元数据 SHA-256、解压到当前用户缓存。系统模式只绑定本工具本次流程及工程配置，不改计算机全局 PATH、不删除原 `.fvmrc`。两个模式均检查 Flutter 与同源 Dart。
- **Java 选择**：仅 Android / 独立 Gradle 和 Java 管理动作需要该选择。纯 Web / Windows 桌面跳过 JDK；OpenHarmony 使用实际匹配 DevEco 的 Java 并显示检测版本。首项推荐原生 [JEnv-for-Windows](https://github.com/FelixSelter/JEnv-for-Windows)，它与 macOS 的 [jenv.be](https://www.jenv.be/) 为不同实现。也可复用系统 JDK、手动指定目录，或选择 [Temurin](https://adoptium.net/) 主版本 17 / 21 / 25 / 27 / 26 / 11 / 8，按本机 x64 / ARM64 获取官方 API 元数据与 ZIP 并校验 SHA-256。系统中只有 JRE、java/javac 主版本不一致，或选择与工程 Gradle/AGP 不兼容时停止，不擅自升级工程版本。
- **jEnv 安装与绑定**：有健康 Git 时从作者仓库首次克隆到用户缓存，显示并记录提交，后续复用同一缓存；源码改动或 origin 不符时停止。直接调用上游 `add` / `local` 模块写入其原生 `APPDATA` 下 `JEnv/jenv.config.json`，保留 global 和其它项目映射并先备份；避开主脚本会修改全局 PATH 的初始化，不安装全局 shim。首次克隆前自动体检 Git，失败则停止。后续在其它终端使用 jEnv 时仍须按上游说明自行初始化；本工具直接为 Gradle 子进程绑定 JDK。
- **Java 生效范围**：所选完整 JDK 通过本次进程 `JAVA_HOME`、PATH 和 `GRADLE_OPTS` 的 `org.gradle.java.home` 传给 Wrapper 与构建插件，结束后精确恢复未设置 / 空值 / 原值。工程已有 `android/gradle/gradle-daemon-jvm.properties` 时停止要求核对，它优先于常规 Java 环境。不会运行全局 `flutter config --jdk-dir`。

[Gradle](https://docs.gradle.org/current/userguide/gradle_wrapper.html) 版本始终取 `android/gradle/wrapper/gradle-wrapper.properties` 的固定 `distributionUrl`，不依据 Java 自动升级 Gradle 或 AGP。优先使用项目 `distributionSha256Sum`；没有时从官方 `.sha256` 获取可信摘要。默认自动选路，大陆出口优先腾讯分发。可手选仅官方或官方失败后回退到腾讯分发和阿里云插件镜像。镜像 ZIP 仍用项目或官方摘要核验。连接与无数据读取设单次时限，网络失败后持续自动重试并轮换来源；传输有进度时持续进行，没有总时长和次数上限。支持来源校验后的续传，失败或取消保留临时文件；不用 `-k`、不改系统代理或持久镜像。

已验证 ZIP 按 Wrapper 的 URL MD5 / base36 规则预填真正的 `zipStoreBase / zipStorePath` 缓存，遵循 `GRADLE_USER_HOME` 和 `PROJECT`（以 `android/` 为根），同时校验分发目录。支持标准两种 base 与安全相对路径；未知 base、重复键或越界路径停止。发布使用 Wrapper 同名 `.lck` 排他锁和原子替换，不伪造 `.ok`；随后由工程 `gradlew.bat --version` 自行解压、验证并核对实际版本，后续 `flutter build` 复用同一缓存。

自动模式在中国大陆优先为 Google Maven、Maven Central 和 Gradle 插件门户的公共工具链依赖添加临时阿里云镜像。境外或地区未知时沿用工程仓库。公共仓库发生临时断连时只重试 `Gradle help`，保留已下载的缓存。允许镜像时与工程原线路交替尝试，默认从 2 秒开始退避，最长间隔 30 秒，可按 `Ctrl+C` 停止。私库、认证、证书和版本错误直接返回。临时 `--init-script` 保留私库顺序和工程既有依赖校验。

本工具选择保存到工程 `.jobs/flutter-environment.json`（`Platform`、`FlutterMode`、`FlutterPath`、`JavaMode`、`JavaHome`；无需 Java 且无旧记录时 `JavaMode=none`），含本机绝对路径，宜作为本机配置忽略。Java 独立动作保存 `.jobs/java-environment.json`，后续需要 Java 的一键流程可选择复用。Web / Windows 保存 SDK 时保留既有 Android Java 记录，不检查或强制修复无关 JDK。跨平台配置不会直接沿用，原配置有唯一备份。SDK / 下载归档在本包用户数据的 `toolchains/`，日志为 `logs/project-setup-<运行编号>.log`，终端显示实际位置；jEnv 配置、工程环境 JSON 与 `android/local.properties` 更新前各保留就近备份。`local.properties` 增量更新所选 `flutter.sdk` 及所准备的 Android `sdk.dir`，保留其它字段。恢复前应核对文件之后是否已有其它改动，再使用对应备份；不自动卸载已安装 SDK。

fzf 中 Enter 选定、Esc / Ctrl+C 取消；子层 `←` 返回真正上一选择层。返回 / 取消停止后续步骤，已经完成的安装、项目绑定、配置和缓存保留，不能视为全流程回滚。首次自述取消不执行 SDK 安装或配置。未安装 fzf 时经确认使用 WinGet 当前用户安装并复检；选择系统模式不强制安装 FVM。日志脱敏，不记录私库密码或 Token。

**一键配置只处理环境与依赖。** 不选择设备、启动参数或应用入口，不创建或启动模拟器，也不调用 Flutter 构建、安装或启动应用。需实际运行时使用独立运行菜单。需要通过 debug 构建准备延迟下载的原生库时，使用「准备原生库与构建依赖」。

### <span id="jobs-toc-heading-4" data-jobs-toc="v2">平台工具准备</span><!-- jobs-toc:heading-end -->

- Android 复用随包 `Actions/android-support` 的 Google 官方下载、健康检查与修复核心，确定工程 compileSdk、选择或遵循 build-tools，补齐 platform-tools 与所声明的 NDK / CMake，安装后检查关键文件。最新命令行工具需要 Java21+ 时使用独立工具 JDK，Gradle 仍绑定所选项目 JDK。SDK 许可证直接在下方控制台由本人阅读接受，不自动回答 yes。 在受支持的 x64 宿主上，核对 Flutter 可找到的 `avdmanager.bat`、Pixel 设备定义、Emulator 和完整的 Google Play 整数 API 镜像。同架构镜像优先复用，缺项从 Google 稳定目录安装，组件保存在本机 Android SDK。VS Code 可用这些组件创建 AVD。ARM64 宿主继续准备真机工具。
- **WindowsOS** 可在应用缺少 `windows/` 时勾选。该平台开始配置后，用选定的 SDK 在临时目录执行 `flutter create --platforms=windows --no-pub --project-name <包名> .`。检查模板后仅移入 `windows/`，保留原有 `lib/`、`pubspec.yaml` 和其他平台。已有目录直接复用，缺少 `windows/CMakeLists.txt` 时停止并提示手动修复。插件和模块不自动生成应用目录。参见[**Flutter 桌面工程**](https://docs.flutter.dev/platform-integration/desktop)。
- **WindowsOS 工具链**按同一实例核验 [**Visual Studio**](https://visualstudio.microsoft.com/) 或 Build Tools 的桌面 C++ 工作负载、对应架构的 MSVC、VS CMake 组件和实际 `cmake --version`，以及同一 Windows SDK 版本的 headers、libraries、`rc.exe`。缺失时可选择补齐 VC、CMake 与 Windows SDK 26100；已有 VS 实例通过官方 Installer `modify` 修复，否则使用 WinGet 官方源安装 Build Tools 2022。安装器可能请求管理员 UAC；复检通过后执行 `flutter precache --windows` 和 `flutter pub get`，最后检查桌面工具与项目依赖。未授权时停止，需要重启时由本人处理。其它目标不会强装 C++。
- Web 只准备 Flutter 平台缓存和工程依赖，不要求安装或检测浏览器。存在 `package.json` 和唯一管理器锁文件时，同时检查 [**Node.js**](https://nodejs.org/) 与 npm / pnpm / Yarn。`engines.node`、数字 `.nvmrc` / `.node-version` 共同约束运行时，由 npm 自带 semver 解释范围；无法核验的别名停止，要求先固定版本。健康工具直接复用，缺失或不匹配时明确选择安装 / 切换 Node、只准备包管理器或自行处理后复检。
- Node 安装必须输入精确 `x.y.z`，从 [Node 官方归档](https://nodejs.org/dist/) 取得对应架构 ZIP 和 `SHASUMS256.txt`，核对 SHA-256 后放入本包 `toolchains/node-<版本>-<架构>/`；相同版本健康缓存直接复用，损坏分支条件修复，旧目录保留为具名备份。包管理器遵守 `packageManager` 精确版本，未固定时也须本人输入精确版本；使用当前 npm registry 及已有认证，通过显式 `--prefix` 安装到本包用户缓存，不写全局 npm 配置。现代 Yarn 使用 `@yarnpkg/cli-dist`。Node / npm、项目版本范围和管理器精确版本二次复检通过后，才继续 `npm ci` / 冻结锁安装；只刷新本次进程 PATH，结束恢复。生命周期脚本按项目原有行为执行。
- HarmonyOS 使用独立适配版 Flutter 和匹配的 DevEco／CLT。已有 SDK 缺少 HAP 能力时，终端用红字提示，绿色文字引导按回车查询正式版本。版本不符也可查询。fzf 首项推荐满足工程 Flutter 和 Dart 要求的最高正式版。若暂无匹配，首项改为独立安装官方 stable 范围内的最高鸿蒙正式版，另可选择「重新查询」。回车安装，Esc 取消。安装优先使用 FVM，必要时回退到当前用户的全局鸿蒙 SDK。
- 安装后自动复检 Flutter、Dart、HAP 命令与工程要求。若仍有版本差距，面板提示「鸿蒙 SDK 已就绪，工程待适配」，保留 SDK 缓存及原工程声明、主线绑定，继续其余所选平台。复检匹配后才继续准备 DevEco／CLT、补齐缺失的 `ohos/`、核对已有目录声明，检查 Hvigor、OHPM、Java、HDC 等，并按项目保存本机工具路径。
- 各平台执行对应 `flutter precache`，不擅自生成其它平台工程。

### <span id="jobs-toc-heading-5" data-jobs-toc="v2">原生仪表盘与完整日志</span><!-- jobs-toc:heading-end -->

系统标题栏与面板标题只显示功能名。点击左上角的「选择需要配置的平台（多选）」可全选当前可选的平台。部分选中时点击补齐全选，全部选中时点击清空。已锁定的平台保持勾选。标题后的数字实时显示已选总数，包含已锁定项。平台列表始终可见，显示各平台的勾选、状态和用时。单击左右控件之间的蓝色项目名显示绝对路径，再次单击恢复项目名。悬停可看完整路径。重开窗口默认显示项目名。调整平台选择或切换主题时，右侧圆键、主题框与语言框的尺寸和位置保持不变。

在 fzf 子菜单中，首行是「返回上一层」时，光标默认停在第二行，仍需按键确认。按 ← 逐层返回。到根菜单再按 ← 会提示按回车重新打开当前菜单，已完成的配置不会重跑。按 Esc 或 Ctrl+C 可取消。

阶段标题默认灰色，进行中变绿，完成后变蓝。连接到下一站的灰色虚线表示该站尚未开始。进入该站时，整段连线变为实线。尚未开始的阶段隐藏进度线下的等待行。失败和等待实际输入仍有独立提示。

按右侧圆键启动。运行时圆键中央显示本轮总耗时，按时长显示为 `9`、`1:05`、`30:29` 或 `1:02:03`。等待输入或手动暂停时停表。点击时间即可暂停，暂停后点击三角图标继续。任务结束后，圆键保留总耗时，时间下方显示「全部完成」「部分完成」「未完成」或「已取消」。只统计所选平台的实际成功数，待处理和失败均不计为成功。未选平台时按公共 SDK 结果结算。取消优先显示「已取消」。运行中，按钮外沿的蓝色彗星带着渐隐尾迹顺时针旋转，每圈约 1.6 秒。等待终端输入时继续旋转，暂停或结束时停止。关闭系统动画或开启高对比度时不绘制彗星。工作进程就绪后，可按同一按钮暂停或继续。等待 fzf 选择或终端输入时显示「等待中」。手动暂停和等待输入重叠时，只扣除一次停顿时长。节点接收实际事件后开始计时，结束时保留用时，悬停子步骤可查看实测版本与完整事件。主题可选跟随系统、白天、黑夜或液态玻璃。常规主题和语言沿用管理面板偏好，液态玻璃另存于当前用户。此模式跟随系统明暗，在支持的 Windows 11 窗框使用 Acrylic 材质。关闭透明效果、开启高对比度或材质不可用时使用实色。语言可跟随系统或选择十种界面语言。可拖动分隔条调整终端与阶段区的高度。终端默认显示。点击「打开完整日志」左侧的「隐藏终端」即可收起窗口内的终端或回退日志。配置和日志记录继续进行，独立 CMD 窗口保持原状。收起终端后，从首次回车确认到后续菜单及文本输入，遇到需要操作的步骤时，进度区顶部都会显示黄色「等待终端输入」。点击提示可展开终端并恢复焦点。排队、手动暂停和任务结束后不显示。点击「显示终端」恢复原来的分隔位置，窗口缩小时会按可用高度调整。繁体中文显示为「🇨🇳 繁體中文」，语言标识仍为 `zh-Hant`。[仪表盘实现](./Scripts/ProjectSetupDashboard.ps1/ProjectSetupDashboard.ps1)

Windows 版分为环境、平台工具链、依赖和配置检查四个阶段。WindowsOS 行依次显示「Windows · CMake」「Visual Studio C++」「Flutter / Pub」和「配置检查」。公共 Dart/Flutter SDK 集中显示一次。启动前即可勾选平台预览流程，取消勾选时移除对应行。预览不会启动配置或计时。每个平台独占一行，第一站靠近平台名，各行同序号节点上下对齐。行首放大的平台名沿用主题文字颜色，整个平台成功后变绿。下方显示平台总耗时，开始前显示「耗时：—」，开始后按时、分、秒计时，等待输入和手动暂停期间停表，结束后保留最终用时。各行独立保留状态、耗时、版本和诊断信息。平台较多时可向下滚动，列数保持不变。跳过的子步骤不占行。每列的阶段名和进度线固定在上方。内容超出可用高度时，单独滚动该列线下的耗时和子项，相邻列与终端保持原位。运行和完成阶段的首行只显示耗时，满一小时后显示小时位。暂停、等待输入及出错时保留状态提示。每条耗时或子步骤连同图标一起居中于对应节点下方，有实测版本时显示为 `Java SDK@21.0.13.1` 或 `Dart/Flutter SDK@3.50.3`。窗口较窄或诊断较长时，可悬停查看完整内容。运行时绿色波峰带渐隐尾迹沿线路向右流到当前站，站点同步显示向外扩散、变淡变细的同心圆。等待处理、结束或系统关闭动画时线路静止。点击阶段或子步骤「待处理」左侧的红底白色问号，弹窗指向图标，显示原因、下一步和日志入口。

底部保留输入、失败、待处理及最终结果提示和日志入口，不再重复滚动显示普通步骤摘要。终端中的 URL 显示为蓝色并带下划线，包括 HTTP、HTTPS 与 SOCKS5H 地址。Gradle 版本详情与 `flutter --version --machine` 输出的 JSON 显示为绿色，其中的地址仍用蓝色下划线。仅在支持样式的交互控制台启用，纯文本输出和原始日志不添加颜色控制码。

终端和回退日志都在下沿留出空隙。下方优先通过独立经典 `conhost.exe` 承载 CMD / PowerShell，再用 Win32 `SetParent`、子窗口样式和 `MoveWindow` 嵌入真实控制台；fzf、工具安装和许可确认均保持原生 TTY 输入。嵌入前核对 HWND 可见、未最小化且客户区非零；ConPTY 仅消息 HWND 或系统 DPI / 终端宿主等条件不允许嵌入时，界面明确显示“独立终端”回退，下方增量显示原始工具日志末尾；不能把该回退称为已成功嵌入。日志读取保留字节 offset 与 UTF8 Decoder，每轮最多读取 128 KiB，回退视图支持选中文本后按 Ctrl+C 复制，最多显示约 20 万 UTF16 字符，积压时直接追到有界尾部；跨块中文 / emoji 保持完整，原始文件从不截断。此原生路径仍须目标 Windows 桌面验收。

悬停「打开完整日志」可查看同包 [SetupVersion.json](./Scripts/SetupVersion.json) 中的工具版本与构建号，当前为 `v1.2.1 build 2026.12.13.1`。悬停相应节点可查看实测版本，包括Flutter / 同源 Dart / FVM、完整 Java / javac / 厂商构建号 / jEnv、Wrapper 实际 Gradle、同一 Gradle 进程已加载 AGP、Android API / Build Tools / platform-tools / NDK / CMake / cmdline-tools、VS / MSVC / Windows SDK 等。安装后读取实际工具输出、组件 `source.properties` 和本机文件版本；只展示收到的实际版本，完整提示包含该节点的本地化状态和诊断信息。AGP 探针以临时只读 init script 运行并清理，不改项目版本或仓库。

每次 GUI 会话在系统临时目录创建 `JobsFlutterSetup-<运行编号>/`：`events.jsonl` 保存里程碑，`raw.log` 保存未经过脱敏或摘要替换的工具 stdout / stderr，`transcript.log` 保存交互会话文本，`raw.log.stdout.bin` / `raw.log.stderr.bin` 额外保留两条原始字节流，便于外部工具使用不同编码时复核；fzf 原生屏幕绘制不作为可复现日志承诺。终端与原始文件同步输出，不用阶段摘要代替原始内容。日志仅保留在本机；“打开完整日志”可定位该会话目录。独立 CLI 的原始日志与本包 `project-setup-*.log` 审计日志相邻；审计日志继续脱敏。

运行中关闭窗口时，选择蓝色「最小化到任务栏并后台任务」会恢复已暂停的任务并最小化原窗口，点击任务栏图标可返回。选择红色「完全关闭界面并结束任务」会结束本轮作业及其控制台进程树。按 Esc 或关闭对话框可返回原窗口。若系统拒绝暂停、恢复或结束，窗口保留并显示错误。停止不卸载已经安装的设备应用、SDK 或已创建 AVD。

首次业务需要联网，离线仅复用完整缓存；没有 Windows 原生 PowerShell 5.1 / WinForms / conhost、真实 SDK 下载或设备运行结果时，只能说明源码与隔离回归通过，不能宣称已完成 Explorer 点击、控制台嵌入或真实项目运行验收。

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">分层依赖准备</span><!-- jobs-toc:heading-end -->

选择“📥 拉取 Flutter Pub 依赖”（`pub-get`）并确认自述后，终端用蓝色下划线显示工程根目录的 `pubspec.lock` 路径。**直接回车保留，输入任意字符（含空格）再回车直接删除。** 文件不存在时也会询问，随后提示无需删除。只处理根锁，子包和示例的锁文件交给 Pub 解析。遇到链接、确认期间文件状态变化、删除失败、输入结束或 `Ctrl+C` 就停止。后续 Pub 解析仍可能更新或重新生成锁文件。处理根锁后才列出计划并检查 SDK。计划包括所选工程根、目录内的独立子包和示例。跳过隐藏目录、链接、外部仓库、第三方目录、构建产物、SDK 和鸿蒙兼容层。带 `resolution: workspace` 的成员交给工作区根统一解析，直接选中成员时会提示改选工作区根。已有健康项目 FVM 或本机明确保存的系统 SDK 直接复用；未绑定、缺失或损坏时进入现有 SDK 安装/切换，完成并通过 Flutter / 同源 Dart 复检后继续；选版或最终确认取消就停止。不会借用父工程或未经选择的 PATH Flutter。支持颜色的终端用蓝色显示工程目录和 Flutter 命令路径，用绿色显示完整版本 JSON、Dart 版本行和成功提示。正在检查、升级、解析或下载时提示为黄色。失败项及含失败项的汇总显示为红色。禁色、重定向和日志均保留纯文本。

| 菜单 / 动作 | 当前能力与边界 |
| --- | --- |
| 📥 拉取 Flutter Pub 依赖 / `pub-get` | 先询问是否删除根目录的 `pubspec.lock`。各单元共用根工程 SDK，依次执行 `flutter pub upgrade --no-example` 和 `flutter pub get --no-example`。按现有约束选择最新兼容版本，保留 `pubspec.yaml` 中的版本声明，可能联网并更新各自的 `pubspec.lock` 与 `.dart_tool`。升级失败则跳过该单元的拉取并继续下一项，最终汇总并返回失败。取消立即停止。 |
| 📚 下载Gradled分发与构建插件 / `gradle-download` | 沿既有流程准备固定 Wrapper 分发、真实缓存初始化与配置阶段构建插件，以及必要的 Flutter / Pub 前置步骤；不会编译 App，不能代替全部 Maven / 原生依赖下载。 |
| Android 原生依赖 / `android-dependencies` | 准备 Java、Android SDK 与固定 Gradle Wrapper，先处理 Pub，再解析各主变体编译、运行类路径和构建脚本中的外部 Maven 制品。跳过测试类路径和需要本地构建的工程产物。保留原版本、仓库与私库认证，任何入选依赖解析失败都会停止。 |
| OpenHarmony 依赖 / `ohos-dependencies` | 在 `ohos/` 执行 `ohpm install`，并使用项目自己的 Hvigor wrapper `--sync` 同步固定配置中的构建插件；先核对 `--help` 能力，缺少 wrapper / DevEco 工具就停止，不全局安装最新 Hvigor。缺少项目 SDK 时由鸿蒙 SDK 管理流程准备。 |
| 🧱 准备原生库与构建依赖（组合操作） / `native-dependencies` | 从工程已有的 Android、Windows、Web、Ohos 中选择目标，复用入口 / flavor / dart-define 选择，以对应 Flutter debug 构建触发 CMake、NuGet、FFI build hooks 或该平台所需产物。可能编译和输出构建文件，但不安装、启动应用；不保证所有平台或后续完全离线。 |
| 🗃️ 下载Flutter平台资源 / `flutter-precache` | 按工程已有目标选择 SDK 缓存，先确认该 SDK 支持相应 `precache --<平台>`；不夹带 Pub、Java / Android 工具安装或原生构建。Flutter 引擎资源不能代替 Android SDK / NDK / CMake 或 DevEco 系统工具。 |
| 🌐 拉取 Web 工程依赖 / `web-dependencies` | 仅工程根或 `web/` 存在 `package.json` 时执行；按 npm / pnpm / Yarn 锁文件分别使用 `npm ci`、`pnpm install --frozen-lockfile`、Yarn Classic `--frozen-lockfile` 或现代 Yarn `--immutable`。复核 `packageManager` 固定版本，多个管理器锁或缺少锁文件停止；保留生命周期脚本输出与失败。不需要或安装 Flutter。没有 JS 清单明确报告不适用。 |

每项先打印用途与影响，空回车继续，非空重等；选择器 Esc / Ctrl+C 停止后续。仅当前进程绑定 Java / DevEco 等环境并在成功或失败后恢复；已完成的缓存、SDK 安装与生成文件保留。Android SDK 许可交由本人确认，不修改全局代理、仓库或依赖版本，不直接改第三方源码。Windows 不准备 Apple 平台或 Linux 宿主依赖；这些需在对应系统处理。

一键配置依次准备所选平台工具与 SDK 缓存、Pub 和构建插件，再按平台处理 Android Maven、OHOS 同步或可选 JS 依赖。最后检查选定平台的配置。Android 解析不会遍历 `debugAndroidTestCompileClasspath` 等测试配置，避免测试变体歧义阻断主工程依赖准备。

只读检查可在仓库或完整复制的发布目录运行，不执行工具、联网或写文件，也不要求已安装菜单：

```powershell
powershell -NoProfile -File Scripts\Invoke.ps1\Invoke.ps1 `
  -Target "<Flutter工程绝对路径>" `
  -Action android-dependencies `
  -Check
```

将 `-Action` 替换为表中动作或 `pub-get`。依赖操作的日志在本包用户数据 `logs/dependencies-<运行编号>.log`，终端显示实际位置；构建工具原始输出沿现有实时日志链保留。模块及取消/失败传播经过隔离假命令验证；真实 Windows Explorer、PowerShell 5.1、SDK 下载、Maven / ohpm / JS 安装、native 构建与设备运行须在目标机另验。

<strong id="dependency-faq">资源与组合操作常见问题</strong>

单独打开“下载Flutter平台资源”或“准备原生库与构建依赖（组合操作）”时，Terminal / CMD 会在首次回车确认之前逐行展示本项自述：一行一个要点，命令、资源示例和边界在对应要点下缩进。阅读后空回车继续，非空输入重等，取消时停止；不用先开始下载才能看清范围。

**“下载Flutter平台资源”具体下载什么？**

它运行所选 SDK 的 `flutter precache --<平台>`，把 Flutter 自己的引擎、编译和渲染配套资源放进 SDK 缓存。例如 Android 的引擎制品与 `gen_snapshot` AOT 工具，iOS 的 `Flutter.xcframework`，以及 Web 编译 SDK 和该版本配套的 CanvasKit / Skwasm 等 JS / Wasm 资源；具体文件、架构和 debug / profile / release 组合取决于 SDK 版本及目标。[平台缓存源码](https://github.com/flutter/flutter/blob/master/packages/flutter_tools/lib/src/flutter_cache.dart)、[引擎制品定义](https://github.com/flutter/flutter/blob/master/packages/flutter_tools/lib/src/artifacts.dart)和 [Web 渲染说明](https://docs.flutter.dev/platform-integration/web)给出了这些资源的职责。

Android 的 `--android` 在当前上游实现中还覆盖 Flutter 自身的 `android_maven` 制品，因此不能理解为“完全不碰 Maven”；它不会替工程解析全部 Maven / 第三方包，也不能代替工程 `pub get`、`pod install` 或完整 Android SDK / NDK / CMake、Xcode、DevEco 安装。已有健康缓存通常直接复用。以当前 SDK 的 `flutter precache --help` 和[官方命令实现](https://github.com/flutter/flutter/blob/master/packages/flutter_tools/lib/src/commands/precache.dart)为准。

Windows 此资源菜单只提供本机支持的已有 Android / Windows / Web / OpenHarmony 目标；上面的 iOS framework 用于解释资源类别，不表示 Windows 可以准备或构建 Apple 目标。

**“准备原生库与构建依赖（组合操作）”为什么与其它入口有重叠？**

它先检查当前目标 SDK 和必要工具，正常 `pub get`，然后复用 Android Maven、OpenHarmony OHPM / Hvigor 或已有 Web JS 工程的单类解析；Windows 桌面目标检查 C++ 工具链。单项 Windows 组合流程还会执行该目标 `precache`，再以选定入口、flavor 和 defines 实际 debug `flutter build`；项目采用 CMake、NuGet 或 FFI build hooks 时，构建可能下载或编译对应原生库。它会生成产物，不安装或启动应用，也不为其它平台准备全家桶。[执行模块](./Scripts/ProjectDependencies.ps1/ProjectDependencies.ps1)与 [Dart hooks 说明](https://dart.dev/tools/hooks)对应这一边界。

重叠来自共享前置、平台包和资源阶段；已有健康缓存会复用，需要限定范围时选择单类菜单。成功只覆盖本次目标与配置，不保证未来所有 flavor / 架构完全离线。一键配置不进入组合操作的实际构建步骤。

## <span id="jobs-toc-heading-7" data-jobs-toc="v2">原生依赖的配对提取与导入</span><!-- jobs-toc:heading-end -->

“提取Flutter项目工程依赖”中的“🧩 提取 Flutter Pub 依赖”与“导入Flutter项目工程依赖”中的“📤 导入 Flutter Pub 依赖”保留 Pub 已解析源码格式。Pub 及私库提取完成后可验证 ZIP，并再次选择是否删除本次提取目录。FVM Dart 优先，缺失时复用其他已通过健康探测的原生 Dart。另有五类平台缓存的十个配对动作，分别在两组逐项启用，动作名为 `export-<类型>-dependencies` / `import-<类型>-dependencies`；不能把原生缓存快照当作 Pub 源码快照，也不能把缓存目录作为另一类型导入。

| 类型 | 提取范围与导入兼容条件 |
| --- | --- |
| `gradle` | 在菜单内选择 Maven 原生库 / 插件 `caches/modules-2`，或项目 Wrapper 固定版本的分发目录，两种快照分开。同宿主、相同项目固定 Gradle / 组件与锁指纹才允许导入；支持项目配置的 Wrapper zipStorePath。`modules-2` 是共享缓存，可能包含其它工程包，不包含整个 Gradle 用户目录、`gradle.properties`、`init.d` 或 daemon。 |
| `ohos` | 分别选择 `ohos/oh_modules`（OHPM）或 `.hvigor` 缓存层；根据本机真实 OHPM / 工程 Hvigor wrapper 版本区分，不能互换。可显式指定同类型根目录；不捆绑 DevEco 安装目录或用户凭证。 |
| `native` | 仅当前工程所选目标的 `build/app`（Android）、`build/windows`、`build/web` 或 `build/ohos`，不会提取整个 `build`。绑定本机 OS / ABI、Flutter 版本及工程锁；这是目标构建缓存，不能替代源码或跨系统构建链，未选平台和散落在其它路径的插件缓存不在快照内。 |
| `precache` | v2 使用 SDK 缓存根白名单，包含 `artifacts`、`flutter_web_sdk`、缓存引擎包及与载荷配对的 stamp；完整载荷复制后最后写标记。不含 SDK 源码、Dart runtime 或 Flutter tools。旧 v1 仅恢复 artifacts，不补造 Web SDK / 标记；导入后仍需所选目标预缓存或构建复验。 |
| `web` | 根或 `web/` 中实际 `package.json` 所在目录的 `node_modules`；区分这两个作用域，核对同宿主 / Node / ABI 及锁指纹。导入只复制已校验内容，不运行 `postinstall` 等归档脚本；需要重新安装或运行构建钩子时使用相应依赖菜单。 |

提取时确认缓存组件、源根与输出父目录，默认输出父目录为系统桌面；共享引擎建立唯一快照目录，写入 `manifest.json` 与 `payload/`。清单包含类型、宿主、目标、工具版本、工程配置 / 锁指纹和逐文件 SHA-256 / 长度 / 执行权限信息，避免保存来源机器的绝对路径。Dart 运行时优先从项目 SDK、显式 `DART_SDK` 或已安装命令发现，健康检查失败可手动指定已有 SDK，本动作不自动安装运行时。

导入时输入或拖入完整快照目录，明确本次目标根；先逐文件预检宿主、版本、锁与校验，再精确输入大写 `YES` 才写入。空回车、小写 `yes`、取消或任一校验失败均不导入；实际执行会再次校验，发现同名不同内容拒绝覆盖。相同文件可复用，现有工程、第三方源码与不同缓存内容保留；失败或取消不会清掉已完成的其它任务。日志在本包用户数据 `logs/native-archive-<编号>.log`，终端显示实际路径。

可使用 `Scripts/Invoke.ps1/Invoke.ps1 -Target "<工程绝对路径>" -Action export-native-dependencies -Check` 查看不运行工具、不复制、不写日志的计划；将类型及 `export` / `import` 替换为对应动作。所有快照仅用于兼容环境中的缓存恢复，不保证跨系统、跨 ABI、全部平台或完全离线；分享前检查共享缓存中可能包含的私有包。Windows 真实拖入、SDK 工具版本探测与缓存恢复仍需目标机验证，Shell 隔离测试和 Dart 数据校验测试分别记录。

## <span id="jobs-toc-heading-8" data-jobs-toc="v2">私库便捷迁移</span><!-- jobs-toc:heading-end -->

源工程右键 → **🧩 提取Flutter项目工程依赖 → 🔐 提取Flutter项目工程私库依赖**（`export-private-dependencies`）。选择输出父目录，生成 `FlutterPrivateDependencies-<项目名>-<时间>-<随机值>/`；把整个目录随工程带到另一台机器。

目标工程右键 → **📤 导入Flutter项目工程依赖 → 📥 导入Flutter项目工程私库依赖**（`import-private-dependencies`）。输入或拖入完整快照目录，预检成功后输入 `YES`。源码写到当前工程的 `vendor/flutter_dependencies/<本次目录>/packages/`，并为全部私库（包括间接依赖）生成相对 `path` overrides。最后单独运行 `flutter pub get` 获取公共包；私库改用工程内的源码，不再访问旧机器路径或私库 Git 服务器。

- 提取范围：锁文件中所有 Git、path、自建 hosted Pub 源的已解析包，包含开发和间接依赖、Git 仓库子目录、插件包内平台源码、资源及许可证。公共 `pub.dev`、`pub.dartlang.org`、`pub.flutter-io.cn`、`pub-web.flutter-io.cn` 的包和 SDK 不复制，也不要求公共缓存仍存在。
- 无法仅凭 Git URL 判断仓库权限，所以 Git 依赖全部收录（包括公开 Git 仓库）；其它自建 Pub 镜像也按私库收录，以免漏包。
- macOS / Windows 使用同一 Dart 引擎与快照格式。提取端须已有 `pubspec.lock`、`.dart_tool/package_config.json` 和完整私库源码；导入端只需工程与健康的项目 FVM Dart，不需要旧私库缓存或 Git 凭据。
- 私库快照带文件级 SHA-256，缺包、内容损坏、包名/版本不符、Git url/ref/path 声明冲突会停止。导入前和发布覆盖文件前都会复检；普通 Pub 快照与私库快照不能混用入口。
- 保留 `pubspec.yaml` 和原锁文件；已有 `pubspec_overrides.yaml` 按字节备份，无关覆盖与注释保留。同名覆盖与来源一致时转换为新本地路径，不一致则拒绝覆盖。完整快照及导入后的 vendor 源码应一起备份；还原时使用本次目录中的配置备份。
- 当前支持独立 Flutter 工程，不支持 Pub workspace。包外/失效源码链接会导致私库提取失败，避免静默漏源码。跳过 `.git`、构建产物、生成链接目录；不迁移 Git 历史和机器凭据，也不承诺迁移独立 CocoaPods / Maven / Gradle 私服中的原生二进制。这些仍使用各自的平台依赖入口。

`flutter@aito_ie` 蓝本验证：5 个 Git 包（`eeasy_camera_plugin`、`flutter_im_plugin`、`flutter_nb_net`、`seres_flutter_plugin`、`seres_flutter_unionpay_plugin`）和 1 个本地包（`tigertally_flutter_plugin`）可提取，公共包不进入快照。

## <span id="jobs-toc-heading-9" data-jobs-toc="v2">固定菜单结构</span><!-- jobs-toc:heading-end -->

同层 `pubspec.yaml` 声明 Flutter SDK 的工程文件夹展示完整工具菜单，支持选中文件夹或工程内空白处；单选所属 Flutter 包内的 `.dart` 文件只显示已启用的“▶️ 从终端运行 Flutter Demo”。文件入口的运行叶子直接位于当前父级菜单，不套仅一项的 Flutter 子分组；目录多动作菜单保留原分组。文件入口向上定位最近 `pubspec.yaml`，不越过非 Flutter 或无效嵌套包，多选与链接不显示。菜单由单个扩展创建，子菜单顺序固定。其他软件提供的菜单相对于本组的位置由操作系统决定。

从[总面板](../README.md)安装或更新 Android 和 Harmony 的新建、检测与修复四个独立包后，单选 Flutter 项目根目录，主菜单与 Flutter 工具并列显示「新建Android模拟器」「Android模拟器检测与修复」「新建鸿蒙模拟器」「鸿蒙模拟器检测与修复」。每项与桌面入口共用开关。点击只管理模拟器，不启动项目。目录空白处和单个 Dart 文件不显示这四项。

```text
🦋 Flutter开发相关辅助工具
├─ ▶️ 从终端运行 Flutter 项目
├─ 📥 拉取Flutter项目工程相关依赖
│  ├─ 📥 拉取 Flutter Pub 依赖
│  ├─ 🤖 拉取 Android 原生依赖
│  ├─ 🕊️ 拉取 OpenHarmony 依赖
│  └─ 🌐 拉取 Web 工程依赖
├─ ⬆️ 升级 Flutter 项目依赖
│  ├─ 🔄 升级全部适用依赖
│  ├─ 📦 升级 Flutter Pub 依赖
│  ├─ 🤖 升级 Android 依赖
│  ├─ 🕊️ 升级 OpenHarmony 依赖
│  ├─ 🌐 升级 Web / JavaScript 依赖
│  ├─ 🪟 升级 Windows 依赖
│  ├─ 🧱 升级原生清单依赖
│  └─ 🐧 升级 Linux 依赖
├─ 🧩 提取Flutter项目工程依赖
│  ├─ 🚚 一键提取 Flutter 依赖
│  ├─ 🧩 提取 Flutter Pub 依赖
│  ├─ 🔐 提取Flutter项目工程私库依赖
│  ├─ 🧩 提取 Gradle 分发与依赖缓存
│  ├─ 🧩 提取 OpenHarmony 依赖
│  ├─ 🧩 提取 原生构建缓存
│  ├─ 🧩 提取 Flutter 平台资源
│  └─ 🧩 提取 Web 依赖
├─ 📤 导入Flutter项目工程依赖
│  ├─ 🚚 一键导入 Flutter 依赖
│  ├─ 📤 导入 Flutter Pub 依赖
│  ├─ 📥 导入Flutter项目工程私库依赖
│  ├─ 📤 导入 Gradle 分发与依赖缓存
│  ├─ 📤 导入 OpenHarmony 依赖
│  ├─ 📤 导入 原生构建缓存
│  ├─ 📤 导入 Flutter 平台资源
│  └─ 📤 导入 Web 依赖
├─ 🔀 安装/切换Flutter运行环境
│  ├─ 🔀 安装/切换Flutter SDK
│  ├─ 🕊️ 安装/切换Flutter@OpenHarmony SDK
│  └─ ☕ 安装/切换Java SDK
├─ 🧱 Flutter 资源与构建依赖
│  ├─ 📚 下载Gradled分发与构建插件
│  ├─ 🗃️ 下载Flutter平台资源
│  └─ 🧱 准备原生库与构建依赖（组合操作）
├─ 🚀 一键配置 Flutter 项目
├─ 📦 Flutter打包
├─ 🤖 打包 Android
├─ 📦 打包鸿蒙（HAP + APP）
├─ ⚙️ Flutter自动化生产代码
├─ 🏥 Flutter项目体检
│  ├─ 🔎 查看当前Flutter项目工程的SDK版本
│  ├─ 🧑‍⚕️ 原生Flutter项目体检
│  ├─ 💓 OpenHarmony Flutter 环境体检
│  ├─ 🤖 Android Flutter 环境体检
│  ├─ 🍏 iOS Flutter 环境体检
│  ├─ 🌐 Web Flutter 环境体检
│  ├─ 💻 macOS Flutter 环境体检
│  ├─ 🪟 Windows Flutter 环境体检
│  └─ 🐧 Linux Flutter 环境体检
└─ 🧹 Flutter清理维护
   ├─ 🗑️ 清空全局缓存（flutter pub cache clean）
   ├─ 🧹 清理构建产物（flutter clean）
   ├─ 🍏 清理 iOS 构建产物
   ├─ 🤖 清理 Android 构建产物
   ├─ 🕊️ 清理鸿蒙构建产物
   ├─ 🌐 清理 Web 构建产物
   ├─ 💻 清理 macOS 构建产物
   ├─ 🪟 清理 Windows 构建产物
   ├─ 🐧 清理 Linux 构建产物
   ├─ ♻️ 清理构建产物后拉取依赖（flutter clean → flutter pub get）
   ├─ 📥 刷新依赖（flutter pub get）
   ├─ ⬆️ 升级项目依赖（pub upgrade --major-versions）
   ├─ 🛠️ 修复全局缓存（flutter pub cache repair）
   ├─ 📦 清理 Pub 共享下载缓存（多个项目共用的下载包）
   ├─ 🧱 清理 Gradle 共享缓存（多个项目共用的构建依赖）
   └─ 🧰 清理 FVM SDK 共享缓存（同版本项目共用的引擎产物，保留 Dart SDK）
🔧 Flutter项目修复
├─ 🩹 修复 Android SDK / platforms 缺失
├─ 🈶 修复 Flutter 项目中文路径
├─ 🏷️ 修复 Flutter 插件 namespace
└─ 🔤 修复 Dart 相对 import 为 package 引用
```

<span id="dependency-upgrade"></span>

在 Flutter 工程根目录右键，展开「⬆️ 升级 Flutter 项目依赖」，选择全部或单组。终端显示绿色自述，按空回车后列出清单和执行范围，整行红色加粗提示输入区分大小写的 `YES`。每个成功步骤的 `[完成]` 行和末尾汇总中的已完成数量用绿色加粗显示，工具原始输出实时显示。禁色或重定向时输出纯文本。单组失败后，全部升级会继续处理其它组，并最终返回非零退出码。

Pub 使用工程当前 Flutter SDK，在 `pubspec.yaml` 约束内更新 `pubspec.lock`。Android 使用项目 Gradle Wrapper，解析 Gradle 锁文件并检查可安全识别的直接 Maven 声明。OpenHarmony 使用 OHPM 更新工程和模块。Web 根据 `packageManager` 或锁文件选择 npm、pnpm、Yarn 或 Bun。原生清单按项目实际检测 Bundler、Cargo、vcpkg 和 Conan 2。Apple 项目在全部升级日志中标注需要 macOS 与 Xcode。固定工具链版本、不能自动解析的声明和验收范围见[双端资产盘点](../../.项目相关报告/Flutter依赖升级资产盘点.md)。

「🤖 打包 Android」直接进入 APK、AAB 或两者的选择，按空格确认后交给现有打包内核。「🐧 升级 Linux 依赖」单独检查 Linux 平台清单，例如 `linux/Cargo.toml`，按预览范围确认后执行。

后续 Flutter 动作应增加到本包的固定动作表和对应分组，不再新增独立的顶层扩展。修复组也是一级菜单，其顺序固定在开发辅助组之后。

菜单中的分组标题不算可执行动作。共有 55 个安装 ID。「清理当前 Flutter 项目构建产物」独立控制 `flutter clean`，另外 15 个命令归「Flutter清理维护」。旧版已启用维护时保留原有功能，更新后可单独卸载其一。旧交互选择器需要两个开关同时启用。Windows 不添加 CocoaPods / Swift Package 的拉取或快照动作。

| 组 / 安装项数 | 固定动作 ID |
| --- | --- |
| 根层日常操作 / 8 | `run`、`project-setup`、`package`、`package-android`、`build-harmony`、`codegen`、`clean-build-artifacts`、`maintenance` |
| 拉取Flutter项目工程相关依赖 / 4 | `pub-get`、`android-dependencies`、`ohos-dependencies`、`web-dependencies` |
| 提取Flutter项目工程依赖 / 8 | `export-all-dependencies`、`extract`、`export-private-dependencies`、`export-gradle-dependencies`、`export-ohos-dependencies`、`export-native-dependencies`、`export-precache-dependencies`、`export-web-dependencies` |
| 导入Flutter项目工程依赖 / 8 | `import-all-dependencies`、`import-dependencies`、`import-private-dependencies`、`import-gradle-dependencies`、`import-ohos-dependencies`、`import-native-dependencies`、`import-precache-dependencies`、`import-web-dependencies` |
| 安装/切换Flutter运行环境 / 3 | `sdk-manage`、`ohos-sdk-manage`、`java-manage` |
| Flutter 资源与构建依赖 / 3 | `gradle-download`、`flutter-precache`、`native-dependencies` |
| 升级 Flutter 项目依赖 / 8 | `upgrade-dependencies`、`upgrade-pub`、`upgrade-android`、`upgrade-harmony`、`upgrade-web`、`upgrade-windows`、`upgrade-native`、`upgrade-linux` |
| Flutter项目体检 / 9 | `sdk-version`、`native-doctor`、`harmony-doctor`、`android-doctor`、`ios-doctor`、`web-doctor`、`macos-doctor`、`windows-doctor`、`linux-doctor` |
| 项目修复 / 4 | `repair-android`、`repair-imports`、`repair-namespace`、`repair-package-imports` |

## <span id="jobs-toc-heading-10" data-jobs-toc="v2">鸿蒙 HAP + APP 打包</span><!-- jobs-toc:heading-end -->

在总管理面板或本包 `Manage.cmd` 中勾选“📦 打包鸿蒙（HAP + APP）”，对应独立叶开关 `flutter-build-harmony`。合法 Flutter 根目录始终显示该已选入口，尚无 `ohos/` 也能看到；子目录、单文件及多选不显示。点击后仍要求普通非链接的 `lib/`、`ohos/`、`ohos/build-profile.json5` 和 `ohos/oh-package.json5`；缺少或无效时提示先完成鸿蒙平台适配，本次不启动构建。直接调用 PowerShell 分发器也保留同一门禁，不自动生成平台或切换 SDK。

在工程文件夹右键选择该项，独立 CMD 显示绿色自述后，空回车开始，非空输入重等，`Ctrl+C` 取消。快捷入口不再要求选择平台或产物：固定使用当前项目 `.fvm/flutter_sdk`，按 `pub get → build hap --release → build app --release` 顺序执行。`BUILD_MODE`、`OHOS_BUILD_TARGET`、`FLAVOR`、`FLUTTER_OHOS_SDK` 不会改变此快捷动作；不会回退全局 SDK。通用“Flutter打包”保留原平台/产物选择流程。

需要现有 DevEco Studio / command-line-tools、HarmonyOS SDK、Node、npm、ohpm、hvigorw 和 Java；沿用打包内核的进程级环境检查与恢复，并核对项目 FVM 同时支持 `build hap` 和 `build app`。缺任一命令、依赖获取失败、任一步构建失败、缺失或空产物都停止；仅两种非空产物均验证后报告整体完成；APP 构建结束还会复核本轮已验证路径仍同时存在，不重新挑选其它旧包替代。产物目录及其祖先中的链接不参与采集。产物从工程 `build/ohos/`、`ohos/build/outputs/` 及各模块 `build/**/outputs/` 查找，保留工程签名配置，未签名产物明确提示；缓存产物会标明需核对。日志在当前用户本地应用数据中的 `Jobs/WindowsExtension/extensions/flutter-tools/logs/harmony-*.log`，实际路径在 CMD 显示。源码中的快捷动作和原生菜单需通过管理入口安装 / 更新后生效；加入新动作后需重启 Explorer 或注销再登录以加载新 DLL，安装器不主动重启 Explorer。

## <span id="jobs-toc-heading-11" data-jobs-toc="v2">依赖导入</span><!-- jobs-toc:heading-end -->

源码更新后，先通过本包 `Manage.cmd` 或总管理面板执行安装 / 更新并勾选导入项，才能出现在已安装菜单；仅修改仓库文件不会改变 Explorer 当前产物。原生动作表发生变化时还需按下文重载 Explorer。

“导入Flutter项目工程依赖 → 📤 导入 Flutter Pub 依赖”与提取入口配对；只需有效 Flutter 声明，不要求项目已有 `lib/`：先在**目标工程**右键选择该项，再在独立 CMD 提示处输入或拖入**完整导出目录**（包含 `manifest.json`、`pubspec.yaml`、`pubspec.lock`、`packages/`）。目录提示处空回车或空白输入会持续重新询问，按 `Ctrl+C` 或输入结束退出；普通目录、单包源码、未完成导出或损坏包无法继续。完整校验清单格式、包名、版本、源码文件和目标冲突后显示计划，精确输入 `YES` 才导入，其它输入取消；不会执行依赖源码。

源码原样复制到项目 `vendor/flutter_dependencies/<唯一运行目录>/packages/`，增量合并 `pubspec_overrides.yaml` 的本地 path 覆盖；目标 pubspec 原始覆盖区与快照完整原文一致时允许恢复；其它同名覆盖冲突拒绝，既有配置先备份到该运行目录。保留项目原声明、锁文件与导出来源，不自动 pub get、不改全局缓存或 SDK；完成后按需手动获取依赖。当前仅支持独立 Flutter 项目，Pub workspace 根和成员均暂不支持；不保证 SDK / 原生依赖齐全或完全离线构建。交互、只读 CLI、产物与恢复边界见[导入核心说明](./Scripts/Actions/import-dependencies/Scripts/README.md)。日志在本包 `logs/import-*.log`，运行时显示精确位置。

## <span id="jobs-toc-heading-12" data-jobs-toc="v2">FVM 与体检</span><!-- jobs-toc:heading-end -->

**体检与维护**　终端先用绿色列出本次操作和影响，空回车继续，非空输入重等，输入结束或中断时停止。缺少 Dart 时先说明要准备的运行环境，转入体检后不重复等待。只读预览保留原调用方式。升级、修复和删除继续使用各自的确认步骤。

常规运行、打包、体检、修复及维护入口要求项目 `.fvmrc`（或旧 `.fvm/fvm_config.json`）及 `.fvm/flutter_sdk`。缺失时提示先安装/切换项目版本，不会调用全局 Flutter。原生 SDK 安装/切换沿用 FVM 管理流程；不执行 `fvm global`、不把 Flutter 写入全局 PATH 或 Shell 配置。检查、修复及维护引擎使用该 SDK 内的 Dart 3+，无需额外安装 Dart 包。

原生体检检查 FVM、Flutter 版本声明与实际版本、同源 Dart 及 `flutter doctor -v`。基础 doctor 的警告、错误或无法判定的输出都不能算健康。

Harmony 体检先检查同一套 **FVM 管理的 Harmony Flutter SDK 的基础环境**，再检查 `hap` 构建能力、DevEco/CLT、Node、OHPM、Hvigor、HDC、Java、SDK 编译组件、项目 `ohos/` 结构及已解析原生插件的 `ohos` 声明。只有全部通过才报告健康；不会仅凭模拟器已启动就报告项目可运行。静态插件声明检查不能代替实际构建，联邦插件的替代实现需按失败列表核对。

Windows 终端的 SDK 对照信息在官方 API 超时后依次查询官方存储、CFUG 同路径镜像，并标明返回数据的来源。FVM 的发布列表与系统 Flutter 安装也支持同路径镜像。系统安装从 releases 目录读取清单，归档按选定记录的 SHA-256 校验。

鸿蒙 SDK 约束探针实际运行后才判定工程版本是否兼容。SDK 工具索引失效或缺少 pub_semver、yaml 等库时，一键配置先在所选 SDK 的 flutter_tools 目录按已有锁文件离线恢复；仍缺包时用该 SDK 的私有 Pub 缓存补齐，再重跑探针。只读体检会列出缺失包和修复入口。

Harmony Flutter 是适配分支，普通 Flutter 安装并不会自动带来 Harmony 构建能力。“安装/切换Flutter@OpenHarmony SDK”从 [CPF-Flutter 适配仓库](https://gitcode.com/CPF-Flutter/flutter_flutter) 读取带 `ohos` 的正式或预发布 tag（兼容 `v` 前缀），稳定 tag 优先、同组按基础版本倒序，以 fzf 单选；Esc／Ctrl+C 取消，← 返回版本列表并保留查询。最终选中明确执行项后按空格继续。显示完整来源、tag、不可变 commit 和缓存位置，不默认安装浮动最新版。原生 SDK 选择器仍使用原生 Flutter 发布清单。

OpenHarmony SDK 下载到当前用户本地应用数据中的 `JobsFlutter/fvm/harmony/versions/custom_jobs_ohos_<commit>`，仅复用来源、commit 及源码状态相符的缓存；冲突目录和已有源码改动会阻断，不覆盖。克隆使用完整 Git 历史，所选 tag 在选择期间改变、与分支同名或缺少 `build hap` 能力时停止。Git 自动体检，缺 FVM/fzf 时沿用原生选版入口的分别确认安装；FVM 独立 ZIP 核对官方 SHA-256。

FVM 在私有影子项目中执行 `use custom_jobs_ohos_<commit> --skip-setup --skip-pub-get`，初始化并检查实际 Flutter commit、`build hap --help`，随后才发布真实项目的 `.fvmrc` 与 `.fvm/flutter_sdk` 绝对目录联接。保留已有额外配置、flavors、IDE、ignore、源码与其它 `.fvm` 元数据，不运行 pub get、不生成 `ohos/`、不安装 DevEco、不运行打包。`.fvmrc` 的 `cachePath` / `flutterUrl` 指向所选隔离缓存与适配来源；使用其它 flavors 前也要核对其版本是否在该来源可用。不会设置 FVM 全局 fork 或 global，不改用户/系统 PATH、`JAVA_HOME` 或全局 Flutter 配置。

发布前复查项目指纹；旧 `.fvmrc` 与链接目标写入本包 `backups/openharmony-*`，发布失败只在文件与链接仍是本次预期内容时恢复，发现并发改动则保留原链接与快照等待人工核对。失败下载目录保留便于诊断，不删除既有 SDK。所有临时 FVM 环境变量在结束时恢复。只读计划入口如下，不联网、不运行 Git/FVM/Flutter、不创建缓存；计划通过不代表实际构建环境健康：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass `
  -File Scripts\CheckHarmonySdk.ps1\CheckHarmonySdk.ps1 `
  -Target 'D:\Projects\MyFlutterApp'
```

SDK 安装/切换完成后使用“OpenHarmony Flutter 环境体检”核对 DevEco/CLT、插件与项目适配，真实签名和 HAP 构建另验。多套 DevEco/CLT 并存时，补齐流程可选择本次使用的工具，也可提前用 `TOOL_HOME` 或 `DEVECO_STUDIO_HOME` 指定。Java 安装 / 切换与一键配置使用上方的 Windows 原生流程。

需要切回原生 SDK 时，使用相邻的“安装/切换Flutter SDK”。仅当当前绑定符合本工具的 CPF 来源、`custom_jobs_ohos_<commit>` 与隔离 `harmony` 缓存约定时，进入专用反向流程：在影子项目选择官方 Flutter 版本，明确使用 `https://github.com/flutter/flutter.git` 和同级独立 `official` 缓存，安装、实际版本及来源核验通过后再发布真实项目绑定。失败或取消保留原 OpenHarmony SDK 与配置；SDK 缓存保留，可再次从 OpenHarmony 菜单切回。未知 fork 不自动迁移，也不会用官方发布清单从未知来源下载安装。

## <span id="jobs-toc-heading-13" data-jobs-toc="v2">修复范围与备份</span><!-- jobs-toc:heading-end -->

- **Android SDK / platforms**：优先使用项目已有 `sdk.dir`，再参考本机 SDK 环境。按工程 `compileSdk`（或 FVM SDK 的默认值）补齐 platform；优先遵循显式 `buildToolsVersion`，否则选稳定 build-tools。补齐所需 Java/官方命令行工具，校验组件，再备份并更新当前项目 `android/local.properties`。不会安装模拟器镜像，不写 `flutter config`，SDK 许可证仍由本人阅读接受。
- **中文路径**：修复 Dart `import` / `export` / `part` URI 中合法的中文 UTF-8 百分号编码。保留 URI 分隔符、注释和普通字符串；跳过构建及缓存目录。此功能不重命名项目文件夹、不升级依赖。
- **namespace**：从当前项目 `.dart_tool/package_config.json` 定位已解析 Flutter 插件，仅在其 Android Gradle 文件缺少 namespace、且 manifest 有明确 package 时修复。支持 Groovy/Kotlin，已有 namespace 不改，无法判断的插件跳过。不会遍历整个 Pub 缓存。插件可能被多个项目共用，确认前会列出具体文件。

后两项先预览，输入 `REPAIR` 才写入；备份在项目 `.jobs_flutter_backups/<时间>/`，`manifest.json` 保存每个原路径与唯一备份文件的映射，同名 Gradle/Dart 文件不会相互覆盖。Android 配置备份在 `android/.jobs-sdk-backup*`。取消或预览不改文件。恢复时应先核对目标文件此后是否有其他修改，再从映射取回原文件。

这些能力基于用户指定的 `JobsCommand@Flutter/小工具/` 中 Android SDK 修复、中文路径修复、namespace 修复和清理维护工具的用途接入；重用了本仓库的 SDK 引导，并收紧了全局安装、缓存扫描及备份范围。源工具是 `.command` 目录，namespace 工具目录名还包含一个字面双引号；安装后不依赖这些外部绝对路径。

## <span id="jobs-toc-heading-14" data-jobs-toc="v2">清理维护</span><!-- jobs-toc:heading-end -->

在 Flutter 项目根目录展开「Flutter开发相关辅助工具 → Flutter清理维护」。全部启用时可直接选择 16 项操作。终端以蓝色下划线显示项目和 FVM SDK 路径，禁色时改用纯文本。先按回车查看本次范围，再在 fzf 中按空格执行，回车或 Esc 取消。

| 操作 | 范围与注意事项 |
| --- | --- |
| 清空全局缓存 | 执行 `flutter pub cache clean`，清空当前 Pub 缓存，包括全局激活的工具。核对并确认后才传入 `--force`。多个项目可能需要重新下载依赖。 |
| 清理构建产物 | 只执行项目 SDK 的 `flutter clean`。要继续拉取，选择「清理构建产物后拉取依赖」，仅在清理成功后执行 `flutter pub get`，不主动删除锁文件。 |
| 按平台清理 | iOS、Android、鸿蒙、Web、macOS、Windows、Linux 各有独立入口。只删除列出的当前平台生成目录，保留其他平台产物、根 `.dart_tool`、源码、签名、锁文件和 `oh_modules`。 |
| 刷新或升级依赖 | 刷新执行 `flutter pub get`。升级执行 `flutter pub upgrade --major-versions`，可能改写约束。 |
| 修复全局缓存 | `flutter pub cache repair` 按项目 SDK 的默认范围重新安装缓存包，可能覆盖手工修改。本机 SDK 的 `--help` 显示默认按当前 `pubspec.lock` 修复，菜单不追加 `--all`。 |
| 共享缓存（多个项目共用的下载包或工具文件） | 定向清理 Pub 只删除 `hosted`、`hosted-hashes`、`git`，保留 `bin`。Gradle 只清 `caches`，保留配置与凭据。FVM SDK 仅清理当前版本的 `bin/cache/artifacts`，保留正在运行的 Dart SDK。 |

**锁文件**　清空全局缓存、刷新依赖，以及「拉取Flutter项目工程相关依赖 → 拉取 Flutter Pub 依赖」均单独询问项目根部的 `pubspec.lock`。直接回车保留，输入任意字符（含空格）后回车删除。先处理锁文件，再执行对应命令。没有锁文件时继续，遇到链接或文件变化就停止。保留表示不主动删除，后续依赖解析仍可能更新它。

**平台范围**　iOS 清理 `build/ios`、`ios/build`、`ios/Pods`、`ios/.symlinks` 和 `ios/Flutter/ephemeral`。Android 清理 `build/app`、`build/android` 和 `android` 下指定的构建、Gradle、Kotlin 与原生中间目录。鸿蒙清理 `build/ohos` 和 `ohos`、`ohos/entry` 下的 `build`、`.hvigor`、`.cxx`。Web 仅清 `build/web`。桌面端清理各自的 `build/<平台>` 和 Flutter 临时目录，macOS 还清理 `macos/build` 和 `macos/Pods`。请先关闭构建进程。目录直接删除，遇到路径链接或非目录停止。

**终端选择**　旧 `maintenance` 调用使用 fzf 搜索，↑↓ 选择，回车查看，← 返回。新菜单直接进入所选操作的复核。启动前检查终端、fzf 实际路径、版本、菜单参数和管道输入输出。检查失败会停止并提示修复。不会回退到手输编号。

## <span id="jobs-toc-heading-15" data-jobs-toc="v2">迁移</span><!-- jobs-toc:heading-end -->

安装本包后停用旧 Flutter 独立菜单，包括 Terminal 的旧 pub-get 项。其余菜单保留。旧 Flutter 安装入口会转到本包；旧源代码、运行数据及卸载入口保留供兼容和排查。卸载统一组不会重新启用已停用的旧菜单。

**运行设备分组：** 设备清单只展示一列官方可读名称，名称缺失显示“未命名设备”；内部设备 ID 和选择器行标识不作为可见列，同名设备按所选行保留精确映射，不按名称误连。 “从终端运行 Flutter 项目”的 fzf 先分为“目前已有的真实移动端设备 / 移动端虚拟设备 / 其他运行目标（桌面 / Web）”，另有刷新；Esc 取消。真实设备组仅列实体设备，可在详情页刷新。桌面 / Web 独立保留。虚拟设备按 Android / Harmony 分组，各系统先列已有实例，然后提供「刷新设备」，最后显示「新建模拟器…」，不要求工程已有相应平台目录，创建复用随包桌面入口。子层 ← 返回，Esc 取消；创建且启动成功后等待本次精确目标进入 Flutter 列表，自动运行当前工程；取消或失败不运行，目标不受当前工程支持时保留实例并返回选择。Windows 不提供 iOS 本地模拟器，真实设备为空时仍可重新加载或进入虚拟设备分组。

**运行前设备发现：** 设备枚举前先执行 `flutter precache --universal`，准备 `sky_engine`、patched SDK 等通用资源，再进入短时设备查询。只准备通用制品，不强制下载全部平台；保留项目绑定 SDK，复用健康缓存。缺失制品沿随包网络选路实时显示真实下载进度，失败持续自动重试，Ctrl+C／停止结束；准备失败不会被误报为“无设备”，也不启动应用。

现有运行、依赖提取、SDK 查询/管理、打包和代码生成流程复用本仓库对应工具；常规工具及附带 worker 约束到项目 FVM；一键配置、Java 与 Gradle 准备入口支持明确选择的系统 SDK。更新这些工具时应同步本包资源并运行回归测试。Mac / Windows 共用的 `FlutterProjectTools.dart` 必须保持逐字节一致。

## <span id="jobs-toc-heading-16" data-jobs-toc="v2">Windows 安装与验证</span><!-- jobs-toc:heading-end -->

运行唯一 `Manage.cmd` 打开本包安装 / 更新与卸载面板，无需父目录。面板展开上方菜单的 **55 个安装选项**（依据 `FeatureActions.psm1` 与 `FlutterToolsMenu.h` 按安装 ID 去重），按日常开发、联网拉取、依赖升级、本地提取、本地导入、运行环境、资源、体检和修复分组，每组和底部均有全选 / 全不选，短屏只滚动内容区。至少勾选一个功能才能安装；所有选中项仍由同一个包构建注册一次。安装 / 更新 Flutter 组时，将本次勾选合并到已启用动作；未选的兄弟动作保留。卸载面板可仅移除某些叶功能，剩余动作继续保留。未启用任何子项的归档、体检或修复组自动隐藏。

安装状态的 `ActionIds` 保存实际动作白名单；同一事务发布包根的 `menu-state.txt`，包含当前 release 和相同动作白名单。原生 DLL 每次展开和点击都读该稳定指针并派发当前 release，仅切换当前 DLL 已认识的动作时，后续重新选择不依赖 Explorer 重新载入 DLL；卸载墓碑使用空白名单。release 内另存 `menu-actions.txt` 作为兼容白名单。PowerShell 执行再次检查当前选择和 release。旧安装没有子功能字段时按全部现有动作兼容；损坏、重复或未知动作不会自动变成全开。**首次从不支持子功能选择的旧 DLL 升级，或安装包含新原生动作（例如“提取 / 导入原生构建缓存”）的版本后，需要先关闭正在操作的资源管理器窗口，再重启 Explorer，或注销重新登录，使新 DLL 被载入**；安装器不会主动终止窗口。独立面板默认空选，切换安装 / 更新与卸载保留原勾选；未安装功能在卸载时置灰且不进入执行计划，切回安装仍保留选择。空选或在任务开始前取消、关闭不会启动操作；安装 / 更新与卸载均以面板按钮为最终确认，在隐藏后台执行，无终端二次输入。

需要 Windows PowerShell 5.1、MSVC C++ 桌面构建工具和 Windows SDK；安装期间本地编译原生菜单 DLL 及运行宿主，不将 PowerShell/CLR/Flutter 注入 Explorer。Windows 11 在“显示更多选项”中显示。当前 macOS 已验证选择计划、兼容状态、白名单解析、包复制及语法；Windows 原生 DLL 编译、WinForms 控件与 Explorer 点击仍需 Windows 机器验证。

迁移与统一注册写入同一事务，只处理带本仓库 `JobsOwner` 的旧 Flutter 注册项。归属不明时停止并回滚；不删旧工具、工程、SDK 或缓存。卸载运行 `Manage.cmd` 并选择卸载，勾选一项、多项或全选；其它动作保留。

Windows 回归入口为 [FlutterTools.Tests.ps1](../Tests/FlutterTools.Tests.ps1/FlutterTools.Tests.ps1) 和 [HarmonyFlutterSdk.Tests.ps1](../Tests/HarmonyFlutterSdk.Tests.ps1/HarmonyFlutterSdk.Tests.ps1)。菜单动作表在 `Scripts/FlutterToolsMenu.h`，执行动作枚举须与之同步。

管理安装 / 卸载时双击 `Manage.cmd`，它只通过 WScript 唤起 GUI，随后立即结束本次脚本；不在 CMD 中编译、安装或等待输入。也可直接双击 `Manage.vbs/Manage.vbs` 进入同一面板。每个选项显示等待、执行中、完成或失败，底部实时滚动标准输出和错误，可选中复制或点击“复制全部日志”；无可靠百分比时显示执行中，总体显示完成项数。运行期间等当前事务结束后关闭，完整管理日志位于系统临时目录 `JobsExtensionManager-<运行编号>.log`。

平台依赖闭环回归：`Tests/FlutterProjectToolchains.Tests.ps1` 覆盖按平台跳过 Java、旧选择保留、Node 精确版本 / SHA / 缓存复用、包管理器修复与失败复检、OHOS 缺失引导、WindowsOS 模板隔离与目录保护，以及 VS 桌面 C++ 工作负载、SDK 和 CMake 复检。全部使用隔离替身，不执行真实安装、下载、构建或注册。

一键配置隔离回归：`Tests/FlutterProjectSetup.Tests.ps1`，验证版本门禁、官方 / 备用线路、SHA-256、标准 Wrapper 缓存、锁冲突、配置备份、阶段顺序、取消、失败停止与环境恢复；仪表盘、原始流与机器协议见 `Tests/FlutterProjectSetupDashboard.Tests.ps1`，增量日志与消息 HWND 门禁见 `Tests/FlutterProjectSetupLogTail.Tests.ps1`。版本、独立标题、站点连线及可拖分隔协议见 `Tests/FlutterProjectSetupVersion.Tests.ps1`；仪表盘回归还执行真实状态动画回调、终态清点及紧凑高度计算，不创建业务窗口。这些测试不会真实下载 SDK、注册菜单或修改业务工程。

迁移快照保留工程声明和锁文件，可能包含私有地址或开发机路径；自行写在源码、声明中的敏感内容不能依靠缓存文件名过滤消除，跨人分享前应检查产物。导入使用预检计划指纹绑定本次源文件与目标状态，确认期间发生变化会停止。

仅一键文件迁移允许在项目 FVM Dart 不可用时复用已有健康的原生系统 `dart.exe`；系统 Flutter 的 `dart.bat` 只用于定位旁边已安装的 `cache/dart-sdk/bin/dart.exe`，不执行 shim，不下载或切换项目 SDK。普通 Pub 提取 / 导入保持原有项目 FVM 约束。

**SDK 下载明细与进度：** 原生 Flutter 的 FVM 安装 / 切换、OpenHarmony Flutter 克隆、系统 SDK 归档、FVM 工具包，以及第一次执行 Flutter 时补齐 Dart / 工具缓存，都在当前业务终端显示下载过程。已有 FVM 原生安装输出保留；鸿蒙克隆强制显示 Git 进度，机器响应查询同时实时展示并独立保留 JSON。无 curl 的下载回退显示已收字节、总量（服务端未知时明确标记）、速度与完成字节，不依赖隐藏日志或宿主进度条设置。依赖 / 平台资源入口和一键配置复用相同 SDK 准备流程；安装管理面板只部署菜单，不下载 Flutter SDK。源码修改后需由现有管理入口安装 / 更新，已经运行中的旧脚本不会热更新。

| 入口 | 下载展示 |
| --- | --- |
| 安装 / 切换 Flutter SDK、OpenHarmony SDK；鸿蒙切回原生 | FVM 原生进度、Git `--progress`、初始化实时双流；返回 JSON 不混入展示文字。 |
| 一键配置；Pub / 原生 / 鸿蒙 / 平台资源依赖准备 | 复用 SDK 管理器；系统归档显示 curl 原生进度，无 curl 时显示真实字节与速度。 |
| 运行 / 依赖 / 打包前首次 Flutter 检查 | 若触发 SDK 初始化，准备输出即时显示；PubGet 沿用 URL 与认证字段脱敏。 |

隔离验证入口为 [`Tests/FlutterSdkDownloadProgress.Tests.ps1`](../Tests/FlutterSdkDownloadProgress.Tests.ps1/FlutterSdkDownloadProgress.Tests.ps1)，用假进程与回环 HTTP 检查任务结束前可见、CR / 无换行、跨块 UTF8、JSON、失败、超时和副本一致性；不代表 Windows 原生菜单、真实网络 SDK 安装及 Ctrl+C 已验收。

**SDK 平台缓存：** 选定运行设备／打包目标后先执行相应 `flutter precache --android`／`--windows`／`--web`；鸿蒙先核实当前 SDK 帮助支持 `--ohos` 再获取，平台引擎制品准备成功后才启动运行或构建。

**SDK 环境准备：** 已选择的 SDK／版本所需下载、安装及首次 Flutter／Dart 缓存补齐自动执行；网络失败或无进度超时后持续重试，间隔逐步增加并封顶 30 秒，没有次数和总时长上限，直到成功或本人 Ctrl+C／停止。仍在输出下载进度的传输不按总时长截断；成功后才进入后续业务。目标／版本选择、官方许可证与系统权限仍由本人处理；路径、权限、磁盘或明确不存在的版本会报告具体原因。每次尝试和真实进度追加到终端所示日志；同一 URL 有 ETag／Last-Modified 时安全续传，跨来源保留独立临时文件，不拼接不同来源。失败／取消保留下载现场；业务构建和配置写入不因网络重试而整体重放。

**下载前版本上下文：** 每次 SDK 初始化／平台缓存获取前，先显示项目声明的 Flutter、本地 SDK 的版本标识与实际路径、目标内置 Dart、engine 提交以及宿主系统／架构，并写入同一获取日志。本机版本取自 SDK 文件和本地 Git 精确标签。最新 stable 由运行器另行查询，官方服务超时后可读取 CFUG 镜像并显示来源。Dart 只采用明确的源码版本文件、engine 匹配的版本 JSON 或 engine stamp 匹配的当前缓存；旧缓存及 `dart-sdk.old` 不作为目标版本。缺少可信依据时明确显示“未解析”，下载完成后再确认。

**环境补齐与日志展示：** 体检每条结果单独显示，满足为绿色 ✅，缺项为整条红色 ❌。选定 Android / Harmony 后自动补齐必要环境并复检；选用已有目标时，可按提示为其它缺失移动平台启动可选后台准备。新建设备就绪后直接复检并运行原 Dart 入口。后台准备只在私有工程与 SDK 副本及私有缓存执行，不修改本次运行的FVM、平台或依赖索引，不等待后台下载结束才运行当前平台。日志保留任务位置和待应用说明，官方许可或外部链接无法安全处理时如实记录未完成。SDK 下载上下文的说明为绿色，网址为蓝色下划线。其它阶段标题和错误为红色，其它网址沿用绿色下划线。纯文本输出不添加 ANSI。

**运行前环境体检：** SDK 公共组件准备后先展示 iOS / Android / 鸿蒙状态（Windows 的 iOS 不适用）。设备选择或新建结束后复查，基础环境和本次运行平台全部通过才继续目标缓存准备与应用启动；其它平台未就绪只显示原因。检查不下载、不切换 SDK、不生成平台文件；原有 SDK 自动准备保持独立。普通 SDK 缺少 HAP、HDC / 工具链缺失、`ohos/` 或插件适配缺失、doctor 警告、超时和无法解析均明确显示。详细规则及验证边界见[体检说明](./Scripts/Actions/run/Scripts/RunPreflight.ps1/README.md)。

初次体检若发现公共依赖索引缺失或不属于本轮 SDK，在设备选择前先用同一 Flutter 执行 `pub get` 并复检；仍不通过就停止，不先安装无关 Android 工具。索引恢复后才准备仍缺失的选定平台组件。Android 许可仅采信本轮退出零且末尾官方完整“全部接受”结果，兼容句点有无、CR 和 ANSI，不替本人回答许可。当前源码、隔离结果与 Windows 原生边界见[文件 Demo 资产盘点](../../.项目相关报告/Flutter-Demo独立运行资产盘点.md#verification)。

**配置检查**只核对所选平台的工具和项目依赖。Web 校验 SDK 与依赖索引，无需浏览器。独立运行菜单保留[本地环境体检](./Scripts/Actions/run/Scripts/RunPreflight.ps1/README.md)及所选设备检查。

**鸿蒙 Flutter SDK 标签校验。** 新下载保留上游标签对象，并校验标签指向的实际提交。旧缓存只有提交时，先复用已有且与远端记录一致的标签对象，缺失才补取精确标签。缓存标签冲突会停止。仅备份匹配本次提交的未知版本缓存，由 Flutter 重新生成版本清单。

**已连接设备的诊断展示：** HDC 目标和当前 Windows 原生 USB 调试接口也会独立检查；即使 SDK 尚不支持、工程没有 `ohos/` 或 HDC 工具缺失，已确认连接的设备仍显示“鸿蒙USB设备—已连接，环境未就绪”。未启用双版本配置的工程选中该行后，会在当前运行流程自动准备兼容正式鸿蒙 SDK、项目 FVM 绑定、CLT 工具、缺失的 `ohos/` 及依赖；不需要另找配置入口。官方许可由本人确认，不下载模拟器镜像，不切换全局 SDK，不覆盖已有业务源码。准备后必须通过原有平台体检，并精确确认最初选中的设备才运行；插件缺实现、取消或失败会停止本轮。仅凭华为厂商名、普通 ADB、存储或键盘记录不会判为鸿蒙设备。

**面板标题与对齐：** 主标题为“自定义Explorer右键菜单”；原有图标和功能名分别放入固定图标列、文字列，逐行对齐，长文字按可用空间换行。点击复选框、图标、文字、普通状态区和行内空白均仅切换对应项一次，失败日志链接保留原动作，主题及语言切换继续保留窗口、勾选与运行状态。未安装项在卸载操作下保留勾选但禁用，不进入卸载计划；本人全不选仍可清空选择。

**启动虚拟设备：** 顶层选择“移动端虚拟设备”，二级按 Android / Harmony 分组，Windows 不提供 iOS；每个系统先列已有实例，然后提供「刷新设备」，末尾为「新建模拟器…」。选中已有实例直接复用或启动。选择新建后，选定机型和系统后可输入模拟器名称，直接回车采用提示中的默认名。核对绿色清单中的机型、系统和模拟器名，阅读黄色提示后按回车确认创建并启动，重名或格式不符只重问名称。没有实例时仍可刷新或新建。先自动体检、补齐启动工具与必要配置，复检后才列已有实例；仅启动阶段不切业务工程 FVM、不生成 `ohos/` 或检查项目插件，只启动本人选中的一项，不创建替代设备。Android 仅更新当前 SDK 的正式 Emulator / ADB 组件，缺镜像只补原 AVD 的确切包；鸿蒙仅补原实例的确切 Release 镜像，SDK 配置需修复时先保留原字节备份。已运行实例直接复用，不自动停止、重置或清数据。之后按原 AVD serial / 原实例 UUID、路径与 HDC 端口等待 Flutter，项目平台或插件门禁不通过时保留实例，不运行 App，也不改选其它设备。

Android 名称以英文字母或数字开头，可含下划线、点和连字符，最长 80 位，末尾不能是点。鸿蒙名称以英文字母开头，可含英文字母、数字、下划线、加号和空格，最长 64 位，末尾不能是空格。两者均排除 Windows 保留名。命名时按 Ctrl+C 或结束输入均取消新建。原有实例启动和官方许可步骤保持不变。

所有菜单 fzf 明确绑定 ↑ / ↓ 选择，子层 ← 返回，Esc 取消；仅在完整交互终端显式设置 `JOBS_FLUTTER_RUNNER_FZF=0` 时使用可返回和取消的文本菜单；非交互、输入／输出重定向或 Sourcetree 不读菜单、不安装依赖。正常键盘选择必需的 fzf 缺失或损坏时在本次流程准备并复检，空选不启动。官方更新目录或下载授权无法核验时停止启动，可在当前流程打开官方页面并返回本层重试，不读取浏览器 Cookie 或绕过认证。官方许可仍由本人接受，工具 / 镜像获取可取消，只有选定原虚拟设备且真实 HDC 已就绪、准备继续运行 Flutter 时，才按本工程约束核验兼容正式 SDK 并复用既有业务准备和门禁；项目绑定沿用精确备份，不切换全局 Flutter / Java。


<!-- JOBS_SOURCE_SCRIPT_PACKAGES -->
**同名脚本包：** [Manage.vbs](./Manage.vbs/README.md)。源码路径与发布目录的 flat 资源名分开维护。
<!-- /JOBS_SOURCE_SCRIPT_PACKAGES -->
**键盘选择依赖：** 仅实际进入多项选择或最终执行确认时准备 fzf；健康路径、版本和真实选项探针通过就复用。缺失或损坏时沿当前流程调用当前用户 WinGet 安装／修复并刷新本进程 PATH；App Installer 缺失时仅打开一次官方界面并等待本流程复检，许可与系统权限由本人处理。网络失败持续重试至成功或 Ctrl+C；明确权限、磁盘、许可、版本阻塞停止。选择器不继承用户执行选项。↑／↓／Tab 导航，← 返回上一层，Esc／Ctrl+C 取消。未进入选择、单一可复用目标、只读检查和管理 GUI 不因此安装依赖。

**代码生成必需依赖：** 计划与确认前只读，取消不准备 SDK 或生成工具。明确同意后复用所选项目 Flutter 与同源 Dart；精确 FVM 版本缺失时，Git／FVM 按需准备，FVM 官方独立 ZIP 核对发布摘要，在私有影子项目获取该版本并复检来源、缓存和真实配置 SHA，不执行 `fvm use` 或改写项目绑定。健康 custom SDK 保留；缺 SDK 又没有精确版本、未知 fork／channel 或来源冲突时要求先明确配置，不猜测任意最新版。只有计划确实包含 Protobuf 才准备当前用户 `Google.Protobuf` 和所选 Dart 的私有 `PUB_CACHE` 中的 `protoc_plugin`，通过明确 `--plugin` 路径及子进程环境使用，不覆盖全局插件／缓存。原生许可、系统权限仍由本人处理；网络失败沿当前流程重试，确定阻塞停止。除 Git 体检外，Doctor 仍为只读检查，不因此安装工具。

**必要 WinGet 分支：** 只有已经进入安装／修复且本人通过原有确认的流程才准备 App Installer／WinGet；工具健康、只读或取消时不获取。一键配置的 Web 目标不安装浏览器。缺失时只打开一次官方界面并在当前流程复检，不要求重开菜单；命令不再传自动接受协议或禁用交互旗标，许可和权限由本人处理。暂时网络失败沿本次流程退避，间隔封顶 30 秒，Ctrl+C 停止；取消／重启请求及确定的权限、许可、版本和包阻塞直接返回。成功后刷新本进程 PATH 并运行原必要工具复检，不持久化修改 PATH。

## 十四、<span id="工程识别与设备运行">工程识别与设备运行</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

运行 Flutter 项目或 Demo 时，CMD 开头突出显示实际项目目录名和路径，Demo 同时显示入口文件。右键 `.dart` 后在 CMD 选择设备，运行器在所属工程执行 `flutter run --machine -t "目标文件"`。同工程不同 Demo、工程默认入口各自维护运行会话，重复点击同一 Demo 可重连日志；`r`／`R` 热重载／热重启、`s` 停止本会话、`e` 停止本工程环境准备。辅助或 `part` 文件没有 main 时明确停止，轻量预检后的完整语法由 Flutter 编译器判断。当前源码需通过 `Manage.cmd` 安装／更新后才进入运行态，Windows 原生菜单与 CMD 参数运输仍须在目标机验收。

**两个示例共用主工程入口**　`JobsByPubs/JobsRefreshByPub/example` 请右键运行 `上拉加载&下拉刷新/Refresh.dart` 或 `上拉加载&下拉刷新/JobsRefreshLoad.dart`。`JobsByPubs/JobsRunnersByPub/example` 可运行 `lib/main.dart` 或示例目录。运行器核对示例路径、包名、示例与主工程的 `pubspec.ohos.yaml`，再向主工程脚本传入 `--package`。普通版复用主工程 SDK，仍需有目标平台目录。鸿蒙在对应示例副本内准备和运行，保留所选 Dart 文件。

**双版本工程**　右键运行 `jobs_flutter_base_config` 的工程或 Demo 时，运行器检查包根目录下的 `pubspec.ohos.yaml` 和 `Scripts/Tools/flutter.rb/flutter.rb`。两者齐全时，先用 [**Ruby**](https://www.ruby-lang.org/) 调用 `stable launcher` 发现设备。Android、Windows 和 Web 沿用官方最新 stable。选择鸿蒙真机或虚拟设备时，`ohos launcher` 返回鸿蒙推荐版 SDK 和独立工程副本，Demo 按原相对路径运行。主工程保留 stable 绑定，返回设备列表仍用普通版。鸿蒙副本在启动时复制源码，修改主工程后请按 `s` 停止会话，再次右键运行以刷新副本。此流程需要在 PATH 中提供 Ruby 和 [**FVM**](https://fvm.app/)。版本准备或所选平台体检失败即停止，本轮不在后台补齐其他平台。

“从终端运行 Flutter Demo”沿用现有原生菜单的固定中文文案；管理面板继续提供十语与三态主题切换，面板语言不会改变 Explorer 菜单或 Flutter 原始日志。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
