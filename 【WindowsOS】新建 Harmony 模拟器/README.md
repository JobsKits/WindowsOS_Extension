# `JobsHarmonySimulatorCreator`：新建 Harmony 模拟器

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、安装、卸载与菜单范围](#installation)
  - [1.1、兼容性与运行依赖](#%E5%85%BC%E5%AE%B9%E6%80%A7%E4%B8%8E%E8%BF%90%E8%A1%8C%E4%BE%9D%E8%B5%96)
  - [1.2、管理面板与选择操作](#%E7%AE%A1%E7%90%86%E9%9D%A2%E6%9D%BF%E4%B8%8E%E9%80%89%E6%8B%A9%E6%93%8D%E4%BD%9C)
  - [1.3、部署位置与停止安装](#%E9%83%A8%E7%BD%B2%E4%BD%8D%E7%BD%AE%E4%B8%8E%E5%81%9C%E6%AD%A2%E5%AE%89%E8%A3%85)
- [二、工具来源、运行与参数](#run)
- [三、创建、验证与许可](#workflow)
- [四、文件、日志与验证](#files-tests)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：82（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

从桌面或项目菜单创建鸿蒙模拟器。

**最低支持系统：Windows 10 64 位（x64）。** 这是当前最低支持目标；具体最低 build 尚未锁定，完整实机兼容性仍待验证。最低基线不等于所有功能已经实测通过。

## 一、<span id="installation">安装、卸载与菜单范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**管理操作：** 本目录以 `Manage.cmd` 为轻量启动入口，只唤起 GUI 后结束本次脚本；先在面板选择安装 / 更新或卸载。在面板确认安装 / 更新或卸载后立即执行，无二次终端确认。任务开始前关闭或取消面板不会启动操作；卸载保留日志、备份、运行文件和工具。

仅复制本目录即可独立使用。双击 [Manage.cmd](./Manage.cmd) 编译并注册本包，或在总安装面板单独勾选本功能；[Manage.cmd](./Manage.cmd) 只卸载本包菜单，保留日志、备份和运行文件。Windows 11 在“显示更多选项”中查看。安装只写当前用户注册表，需要已有 Visual Studio / Build Tools 的 C++ 桌面工作负载、MSVC 和 Windows SDK；不自动安装编译器、不提权。

原生 DLL 在 `DesktopBackground` 和 `Directory` 共用本包 handler，显示与点击时核对桌面背景或单选项目以及原生 x64 宿主。不会在 Explorer 内启动 SDK 或 PowerShell。独立 CLI 也会检查宿主和桌面范围。官方本地模拟器不支持 Windows ARM、32 位处理器或虚拟机，并要求硬件虚拟化等条件，参见[使用环境](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-emulator-requirements)；本入口不自动修改 BIOS、Hyper-V、系统功能或安全设置。

### 1.1、<span id="兼容性与运行依赖">兼容性与运行依赖</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**系统兼容性：** 当前目标为 [**Windows**](https://www.microsoft.com/windows) 10 / 11 图形桌面，要求系统 [**Windows PowerShell**](https://learn.microsoft.com/powershell/scripting/windows-powershell/overview) 5.1 Desktop、.NET 与 STA；各系统版本和架构仍待实机验收，未锁定统一最低 build。XP / Vista / Windows 8 不支持当前入口；Windows 7 SP1 / 8.1 即使安装 [**WMF 5.1**](https://www.microsoft.com/en-us/download/details.aspx?id=54616)（要求 .NET Framework 4.5+），也只满足部分运行时前提；本包及当前原生菜单安装不在这两个旧系统的支持范围。Windows 11 使用“显示更多选项”或 `Shift+F10`；x86 / ARM64 均未获全功能实机兼容保证。

**本包依赖与测试范围：** 仅支持 AMD64（x64）Windows 10 / 11 物理机；Windows ARM、32 位系统及虚拟机不在 [DevEco 本地模拟器官方支持范围](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-emulator-requirements)。安装原生菜单需要已有 [**Visual Studio / Build Tools**](https://visualstudio.microsoft.com/visual-cpp-build-tools/) 的“使用 C++ 的桌面开发”、MSVC、Windows SDK 及与 Explorer 一致的架构工具；缺失即停止。源码中的 x86 / ARM64 分支不等于已支持，纯 32 位宿主还存在 `ProgramFiles(x86)` 工具定位风险。`Run.cmd/Run.cmd` 不要求编译菜单，但仍受相同宿主、SDK、镜像与硬件虚拟化限制。

### 1.2、<span id="管理面板与选择操作">管理面板与选择操作</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**面板外观与语言：** 总面板和独立功能面板右上角均可选择“黑夜 / 白天 / 跟随系统 / 液态玻璃”以及“简体中文 / 繁體中文 / བོད་ཡིག / English / 日本語 / Français / Español / Deutsch / Русский / 한국어 / 跟随系统”，默认均跟随系统，切换立即生效并保留当前勾选、任务和日志。窄窗或长文案放不下时，工具组移至标题下一行并保持右对齐；极窄窗口将主题、语言分两行，下拉控件右边缘对齐。选择保存在当前用户的 `%LOCALAPPDATA%\Jobs\WindowsExtension\panel-preferences.json`，下次打开自动恢复；保存失败在面板显示原因。跟随系统每秒检查应用主题和当前用户显示语言，繁体中文界面使用繁体、其它中文使用简体，其余已支持语种按系统语言匹配，未支持语言回退英文；Windows 显示语言通常须重新登录才生效。切换涵盖面板正文、功能说明、状态与动态计数、操作提示和辅助名称；藏文优先使用已安装 Microsoft Himalaya / Noto Sans Tibetan，日韩使用对应系统字体，缺失时回退。语言名称始终显示自称，图标、功能名和状态列独立，长文字换行；切换只影响管理面板，已安装右键菜单标题及后台工具的原始日志保持各自语言。共享完整译文以 `管理面板/Scripts/ManagerPanelTranslations.json` 为编辑来源，发布时内嵌到同源面板模块，独立包无需访问兄弟目录或联网翻译。

**管理面板关闭：** 空闲关闭时选择退到系统托盘或完全退出，默认回车为托盘、Esc 保留原窗；安装／卸载／构建清理进行中关闭直接后台，不询问、不终止任务。完工仍驻留，从托盘双击或“显示管理面板”恢复同一窗口；忙碌时不能完全退出。

**整行选择：** 点击复选框、图标、功能文字、普通状态区或该功能行空白，仅切换该项一次，保留原 Tab／Space 复选框操作及勾选事件。任务执行中及不可用项禁止切换；失败日志链接和独立按钮优先执行自身动作，不连带勾选。组标题拖动、分组按钮和组尾空白不算功能行；移动、离开、滚动或触控滑动会取消本次点击候选，不接管原生滚动。选择本身不执行安装、卸载或清理，原默认空选、主题／语言切换保留勾选及持久化规则不变。

### 1.3、<span id="部署位置与停止安装">部署位置与停止安装</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**两种部署路线：** 源码管理面板默认使用“默认程序安装位置”，运行文件仍位于 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\<功能ID>`。也可切换到“本地临时构建目录”，运行文件位于 `<功能包>\work\WindowsExtension\extensions\<功能ID>`；移走或清除该运行目录会使菜单失效。已部署副本的管理入口固定到自身真实路线，切换路线请从源码管理入口操作。菜单命令与 `deployment.json` 按当前路线定位配置，不依赖面板环境变量；提交失败恢复两侧状态。

**构建产物清理：** 安装位置选择、显示中的自动清理复选框与红色“🧹 清除构建产物”按钮排在同一行，垂直居中、间隔统一。英文或窄窗空间不足时，该行可水平滚动，文字保持完整，不拆成两行。仅默认安装位置路线显示默认关闭的“安装成功后清除此轮构建产物”和红底白字的“🧹 清除构建产物”独立按钮。自动清理仅处理本次成功安装产生的编译 GUID 子目录；独立按钮按当前选择清理本包 `work\JobsExtensionBuild` 专用编译工作区，不需要重新安装。临时路线隐藏清理控件。清理验证运行文件、标记与路径边界并持有事务锁，保留已经安装的 `.exe`、`.dll`、`.cmd`、`.ps1`、配置和注册表；自动清理失败明确显示“安装成功，清理失败”，独立清理失败正常报错。

**停止安装：** 安装进行中原按钮变为“停止安装”。点击只写停止请求，等待当前包事务完整结束，再把后续包标记为“未执行”；不强杀安装器、编译进程或资源管理器，未执行项不计失败或完成百分比。完成后可在同一面板继续清理、重试或关闭。

## 二、<span id="run">工具来源、运行与参数</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在 **x64 Windows 10 / 11** 的系统桌面空白处右键，点击 **新建 Harmony 模拟器**，通过 CMD 补齐工具与系统镜像，回车默认选择最新稳定版手机 [**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) 镜像，调用官方 DevEco Emulator 创建独立新实例，回读验证后由本人决定是否启动。也可单选鸿蒙或 Flutter 项目根目录，在主菜单选择「🌈 新建鸿蒙模拟器」。桌面与项目入口共用本包开关。普通目录、文件夹背景、文件、链接和多选均隐藏项目入口。Windows ARM / 32 位宿主不支持。

| 操作 | 结果 |
| --- | --- |
| 桌面空白右键 → 新建 Harmony 模拟器 | 显示说明并确认，体检并补齐工具和所选 Release 镜像，创建新实例，验证后可选启动。 |
| 未指定工具且没有兼容 DevEco Emulator | 首屏回车确认后，从 SDL 免登录镜像补齐 Windows x64 工具依赖，校验并复检；不升级健康工具。 |
| 没有已下载镜像 | 读取官方可下载清单；默认最新稳定版手机，阅读原文并本人回车同意后下载、复检，然后继续创建。 |
| 已有同名实例 | 拒绝覆盖；未指定名称时可手动输入或回车使用默认名。 |
| `Run.cmd -Check` | 只查询帮助、已下载镜像和实例；不创建、下载、启动或写安装状态。 |

需要具备创建能力的 DevEco Emulator。官方从 DevEco Studio **6.1.0 Beta1** 起提供 `-create` / `-imageList`，Command Line Tools 也可携带 Emulator。工具位置为 DevEco Studio 的 `tools/emulator/Emulator.exe` 或 Command Line Tools 的 `emulator/Emulator.exe`；按实际 `-help` 能力检查，不仅凭目录名或版本号判断。工具、镜像和实例目录属于不同对象，沿用现有配置。

华为官方下载中心下载模拟器配套工具（DevEco Studio / Command Line Tools）需要登录华为账号，依据[华为《账号服务与权限》](https://developer.huawei.com/consumer/cn/doc/app/hdc-services-and-benefits-0000002723168012)。如果希望免登录下载，**本入口使用 SDL 镜像作为替代下载源**。SDL（Simple DirectMedia Layer）项目托管并在[构建流程](https://discourse.libsdl.org/t/sdl-ci-add-harmonyos-openharmony-builds-to-github-actions/69513)中使用这份包；它是第三方镜像，不是另一种模拟器。

Windows x64 使用 [SDL 目录当前列出的 Windows x64 制品](https://libsdl.org/harmonyos-devtools/)，2,601,671,927 字节（约 2.60 GB）。桌面或项目菜单首屏回车授权后，缺少兼容工具时自动下载；校验固定大小、SHA-256 和 ZIP 路径，检查工具能力后新增到 `%LOCALAPPDATA%/Jobs/HarmonySimulator/tools/clt-<实际版本>-<唯一后缀>/`，下次自动发现。摘要固定于本次验证的 **SDL 镜像快照**，不是华为官方公布的摘要。失败清理本次暂存，不覆盖既有工具。macOS 桌面右键入口使用对应 ARM64 包，见[Mac 平行工程](<../../MacOS@Extension/【MacOS】新建 Harmony 模拟器/README.md>)。 镜像若轮换到尚无可信摘要的新制品，则保留现有工具并停止自动安装。

**SDL 工具包不含可启动的 Release 系统镜像**；脚本会通过官方 Emulator 自动下载选中的稳定版系统镜像；工具下载免登录不代表官方服务的所有地区或账号限制都不存在。已下载同一 ZIP 可用 `HARMONY_CLT_ARCHIVE` 指定本地文件，仍执行完整校验，不修改或删除原 ZIP。

| 配置 | 含义 |
| --- | --- |
| `HARMONY_EMULATOR_BIN` / `-EmulatorBin` | 显式指定 `Emulator.exe` 的绝对路径；文件无效时停止，不切其它工具。 |
| `DEVECO_STUDIO_HOME` / `TOOL_HOME` | 显式指定 DevEco / Command Line Tools 根目录；无完整 Emulator 时停止。 |
| 未显式指定工具 | 检查常见 DevEco 安装位置、脚本已安装 CLT 和 PATH；逐个过滤不兼容工具，多份兼容候选要求明确指定。没有兼容工具时，正常入口从 SDL 安装；`-Check` 只报告缺失。 |
| `HARMONY_CLT_ARCHIVE` | 已下载的同版本 SDL ZIP；安装时仍校验大小和 SHA-256。 |
| `-Name` | 可选实例名称；以英文字母开头，最多 64 字符，允许英文字母、数字、空格、下划线及加号，不能以空格结尾；官方 Emulator 不接受连字符 `-`。默认使用下划线生成唯一名称。 |
| `-NoStart` | 创建并验证后结束，不询问启动。 |
| `-Check` | 只读查询工具能力、已下载镜像及现有实例。 |

双击 [Run.cmd](./Run.cmd/Run.cmd) 也执行相同的新建流程，无需先注册菜单。需要精确参数时，在本目录使用已有 Windows PowerShell：

```powershell
powershell.exe `
  -NoProfile `
  -File Scripts\CreateHarmonySimulator.ps1\CreateHarmonySimulator.ps1 `
  -Check

powershell.exe `
  -NoProfile `
  -File Scripts\CreateHarmonySimulator.ps1\CreateHarmonySimulator.ps1 `
  -Name JobsHarmonyDemo `
  -NoStart
```

进入终端后，空回车继续，非空输入重等；选择器复用健康的 [**fzf**](https://github.com/junegunn/fzf)，缺失或损坏才沿本流程准备；列表可按 Esc／Ctrl+C 取消，取消或 EOF 停止。选择器临时隔离用户 execute 配置并使用 UTF-8，退出后恢复。工具会查询镜像元数据，可能访问华为服务；缺少工具时安装 SDL 镜像依赖；缺镜像时通过官方 CLI 下载所选项；不配置代理或持久 PATH，仅当前流程刷新工具搜索路径。

## 三、<span id="workflow">创建、验证与许可</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

流程只使用官方公开命令，参数依据[通过命令行使用模拟器](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-emulator-command-line)：

- 先检查 `Emulator -help`，再通过 `-imageList -downloaded true` 获取可选择的已下载镜像，并通过 `-list -details` 读取现有实例。
- 缺本地镜像时调用 `-imageList -downloaded false`，手机优先、数字版本降序；多项在键盘列表中明确选择，许可仍单独确认。展示 Emulator 随附 `agreement/` 中两份许可原文，用户在明确的“本人同意”提示下回车后才调用 `-license accept`。任意非空输入取消，每次任务最多确认一次。然后用 `-install -deviceType TYPE -osVersion VERSION -force` 下载；仅已确认的新镜像安装省略重复提示，创建与启动不用 `-force`。必须在本地清单验证到所选类型和版本才继续，返回 0 但未安装也视为失败，不无限复检。
- 先选机型，再选系统。输入模拟器名或直接回车采用默认名，核对清单后再按回车确认创建。清单用绿色显示机型、系统和模拟器名，用黄色显示工具来源、存储位置及日志等提示。确认页可按 ← 返回改名，命名页可按 ← 重选系统。确认后调用 `-create NAME -deviceType TYPE -osVersion VERSION`。实例 / 镜像路径沿用 DevEco 已配置默认值，机型使用官方最新默认模板。
- 确认后再次读取清单并复检重名，再执行创建；创建命令必须成功，且回读清单必须包含唯一、名称 / 产品类型 / 系统版本均匹配的新实例，才报告验证完成。不会覆盖或删除既有实例，也不传 `-force`。
- 独立 CLT 创建完成后，若新实例缺少 SDK 字段，验证同包 `sdk/default/openharmony/toolchains/hdc.exe` 后补入该实例的 `sdkPath`；保留官方已有路径，不改全局环境或旧实例。
- [**fzf**](https://formulae.brew.sh/formula/fzf) 首行是「← 返回上一层」时，未筛选默认选中下一行。用 ↑ / ↓ 或 Tab 移动，回车确认。按 ← 逐层返回，退到绿色自述后须再次回车。Esc 在菜单中取消，Ctrl+C 可中止流程。单独启动仍需按空格确认。只保留实例时可按 Esc 取消启动。启动使用 `-start NAME`，保留原生控制台及官方额外交互；若本次尚未确认许可，先展示许可原文并本人回车同意。

官方镜像查询示例使用 JSON 数组；实例详情文档只给字段说明，未提供实际顶层样例。当前解析器接受数组或单个包含无控制字符的字符串 `name` 的 JSON 对象，拒绝重复或大小写冲突的名称，针对同版本 Mac CLI 实测的空结果，仅将退出码为 0 的精确 `No images matching the criteria were found.` / `[Empty]` 转为空数组；其它容器、非 JSON、缺字段或验证不匹配均停止。命令返回后无法验证时，会保留现场并提示去 Device Manager 核对，避免把日志文案或仅打开 IDE 当成成功。

Phone、平板、折叠屏等模拟器受官方中国大陆使用区域限制，具体以[设备支持类型](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-emulator-devicetype)为准。需要登录开发者账号的版本不能通过命令行启动，应使用 DevEco Studio；本包不绕过登录、地域或许可。已创建的实例启动失败时继续保留，不自动删除重建。

## 四、<span id="files-tests">文件、日志与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```text
【WindowsOS】新建 Harmony 模拟器/
├── Manage.cmd   独立安装与卸载
├── Run.cmd                       独立新建与只读 Check 入口
├── Extension.json                本包身份与菜单信息
├── README.md
└── Scripts/                      原生桌面与项目菜单、业务、安装事务与说明
```

首屏确认后、依赖准备前，操作日志保存在当前用户本地应用数据 `Jobs/WindowsExtension/extensions/harmony-simulator-create/logs/`；工具启动前显示路径。原生创建 / 启动输出直接在终端显示，保留官方交互；SDK 自身日志位置沿用其配置。安装备份位于本包用户运行根目录；关闭终端可能影响前台任务。

macOS PowerShell 7.6.8 隔离验证基线：镜像流程 17、业务 64、SDL 依赖 36、总目录菜单 58 条断言均通过。

[依赖安装回归](../Tests/HarmonySimulatorBootstrap.Tests.ps1/HarmonySimulatorBootstrap.Tests.ps1)与[业务回归](../Tests/HarmonySimulatorCreator.Tests.ps1/HarmonySimulatorCreator.Tests.ps1)与[镜像流程回归](../Tests/HarmonySimulatorImages.Tests.ps1/HarmonySimulatorImages.Tests.ps1)使用临时目录和假 Emulator，不联网安装、不注册菜单、不创建真实实例；[桌面门禁探针](../Tests/HarmonyDesktopProbe.cpp)核对纯路径范围。macOS PowerShell 7 只能证明可移植业务和夹具行为；Windows PowerShell 5.1、真实 `Emulator.exe` 输出结构、MSVC DLL、Explorer 菜单、硬件虚拟化、许可和真实创建 / 启动仍需 Windows 实机验收。

2026-10-23 验证：PowerShell 7.6.8 下依赖安装回归 36 断言、创建业务 64 断言、独立 Action 模块 168 断言、独立包架构 558 断言全部通过；桌面范围 C++ 探针 13 断言通过。Windows 完整 ZIP 的 CRC 全检和 102,433 条路径核查通过；下载函数已对 SDL 站点完成真实流式读取验证。Windows PowerShell 5.1、扩展路径在 Windows 上的解压、真实 Emulator.exe 与 Explorer 菜单仍待 Windows 实机验收。

管理安装 / 卸载时双击 `Manage.cmd`，它只通过 WScript 唤起 GUI，随后立即结束本次脚本；不在 CMD 中编译、安装或等待输入。也可直接双击 `Manage.vbs/Manage.vbs` 进入同一面板。每个选项显示等待、执行中、完成或失败，底部实时滚动标准输出和错误，可选中复制或点击“复制全部日志”；无可靠百分比时显示执行中，总体显示完成项数。运行期间等当前事务结束后关闭，完整管理日志位于系统临时目录 `JobsExtensionManager-<运行编号>.log`。

**SDK 环境准备：** 已选择的 SDK／版本所需下载、安装及首次 Flutter／Dart 缓存补齐自动执行；网络失败或无进度超时后持续重试，间隔逐步增加并封顶 30 秒，没有次数和总时长上限，直到成功或本人 Ctrl+C／停止。仍在输出下载进度的传输不按总时长截断；成功后才进入后续业务。目标／版本选择、官方许可证与系统权限仍由本人处理；路径、权限、磁盘或明确不存在的版本会报告具体原因。每次尝试和真实进度追加到终端所示日志；同一 URL 有 ETag／Last-Modified 时安全续传，跨来源保留独立临时文件，不拼接不同来源。失败／取消保留下载现场；业务构建和配置写入不因网络重试而整体重放。



<!-- JOBS_TERMINAL_STYLE_V1:BEGIN -->

> Windows 终端配色保护：支持完整颜色查询的交互控制台会先保存当前会话默认前景、背景与16色色表，再临时使用黑底白字和统一强调色；正常结束、业务失败及可捕获中断后恢复。用户运行中自行改动的颜色保留并提示，不修改用户主题、共享 Profile、注册表或全局策略。快照不包含进入前任意叠加的临时文字样式。非控制台、重定向、`NO_COLOR`、Sourcetree 及无法可靠保存／恢复颜色的环境保持原状态或降级为纯文本。

> `.cmd`／`.bat` 入口内嵌完整会话守护：黑底白字及强调色保护就绪或明确降级后才开始业务，全部退出路径同步等待恢复回执；同时核对父进程身份。原 PowerShell／Python 启动命令和业务参数不经过再次解析，保护初始化后恢复进入时的延迟扩展模式，原业务自己的 `setlocal` 保留；嵌套 PowerShell 复用同一会话保护。守护脚本只写入本轮系统临时目录，成功恢复后清理控制文件。

> 强制结束进程或终端崩溃无法保证自动恢复。恢复失败时保留并提示本轮 `%TEMP%\JobsTerminalStyle-<PID>-*.ps1` 恢复脚本，需在原控制台核对后运行；不要通过重置用户配置恢复。`-ExecutionPolicy Bypass` 如被入口使用，仅作用于本次子进程，不持久修改策略。

> 验证范围：已完成 PowerShell 语法、参数／退出与隔离生命周期核验；Windows 原生控制台的显示、按键与 `Ctrl+C` 实机验证尚未完成。

<!-- JOBS_TERMINAL_STYLE_V1:END -->


<!-- JOBS_SOURCE_SCRIPT_PACKAGES -->
**同名脚本包：** [Manage.vbs](./Manage.vbs/README.md)、[Run.cmd](./Run.cmd/README.md)。源码路径与发布目录的 flat 资源名分开维护。
<!-- /JOBS_SOURCE_SCRIPT_PACKAGES -->

**键盘选择依赖：** 仅实际进入多项选择或最终执行确认时准备 fzf；健康路径、版本和真实选项探针通过就复用。缺失或损坏时沿当前流程调用当前用户 WinGet 安装／修复并刷新本进程 PATH；App Installer 缺失时仅打开一次官方界面并等待本流程复检，许可与系统权限由本人处理。网络失败持续重试至成功或 Ctrl+C；明确权限、磁盘、许可、版本阻塞停止。选择器不继承用户执行选项。↑／↓／Tab 导航，← 返回上一层，Esc／Ctrl+C 取消。未进入选择、单一可复用目标、只读检查和管理 GUI 不因此安装依赖。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
