# Android 模拟器检测与修复

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、安装与使用](#quick-start)
  - [1.1、兼容性与运行依赖](#%E5%85%BC%E5%AE%B9%E6%80%A7%E4%B8%8E%E8%BF%90%E8%A1%8C%E4%BE%9D%E8%B5%96)
  - [1.2、管理面板与选择操作](#%E7%AE%A1%E7%90%86%E9%9D%A2%E6%9D%BF%E4%B8%8E%E9%80%89%E6%8B%A9%E6%93%8D%E4%BD%9C)
  - [1.3、部署位置与停止安装](#%E9%83%A8%E7%BD%B2%E4%BD%8D%E7%BD%AE%E4%B8%8E%E5%81%9C%E6%AD%A2%E5%AE%89%E8%A3%85)
- [二、依赖与设备边界](#dependencies)
- [三、容量调整、备份与恢复](#capacity-and-backup)
- [四、卸载、日志与文件](#uninstall-and-logs)
- [五、验证与实机边界](#verification)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：82（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

> 独立 [**Windows**](https://www.microsoft.com/windows) 扩展。

**最低支持系统：Windows 10 64 位（x64）。** 这是当前最低支持目标；具体最低 build 尚未锁定，完整实机兼容性仍待验证。最低基线不等于所有功能已经实测通过。

## 一、<span id="quick-start">安装与使用</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**管理操作：** 本目录以 `Manage.cmd` 为轻量启动入口，只唤起 GUI 后结束本次脚本；先在面板选择安装 / 更新或卸载。在面板确认安装 / 更新或卸载后立即执行，无二次终端确认。任务开始前关闭或取消面板不会启动操作；卸载保留日志、备份、运行文件和工具。

> 系统桌面空白右键 → `Android 模拟器检测与修复` → 可见终端，处理 [**Android Emulator**](https://developer.android.com/studio/run/emulator) 的 `INSTALL_FAILED_INSUFFICIENT_STORAGE`。安装菜单不修复设备；点击后先展示用途与影响，回车才开始。双击 `Run.cmd/Run.cmd` 使用相同内置核心，无须父工程、兄弟包或 JobsCommand@SourceTree。

| 场景 | 操作及结果 |
| --- | --- |
| 安装位置被固定为外部存储 | 默认恢复 `pm set-install-location 0`，回读确认为自动。 |
| `/data` 可用空间不足 | 精确 `YES` 后可重置编译状态，或卸载本人输入的单一精确包名，再复测空间。 |
| 仍然不足且需要调容量 | 完整备份 AVD 后改容量，冷启动后复核实际 `/data`；写配置不等于已经扩容。 |
| 只想检查 | `-Check` 只查询，不创建日志、改设备、备份、改配置或启动模拟器。异常非零退出。 |

1、双击 [`Manage.cmd`](./Manage.cmd)，确认本功能的当前用户菜单安装；也可以在仓库总面板只勾选本功能。只编译和登记本包，不操作 Android 设备。

2、正常启动已有 AVD，在系统桌面空白处右键选择本菜单。Windows 11 传统 COM 菜单位于“显示更多选项”。也可单选 Android 或 Flutter 项目根目录，在主菜单选择「🩺 Android模拟器检测与修复」。桌面与项目入口共用本包开关。普通目录、文件夹背景、文件、链接和多选均隐藏项目入口。

3、阅读终端内自述，直接回车授权默认恢复安装位置及空间检测。非空输入重等，EOF 或 Ctrl+C 停止。有多台模拟器时必须选择有效编号。

4、可选缓存重置、应用卸载及 AVD 容量调整分别需要输入精确大写 `YES`。退出时如果问题仍存在，明确失败并返回非零；不会把“已尝试”报成修复成功。

在本功能目录通过系统 [**PowerShell**](https://learn.microsoft.com/powershell/scripting/windows-powershell/overview) 5.1 运行只读检查：

```powershell
powershell.exe `
  -NoLogo `
  -NoProfile `
  -ExecutionPolicy Bypass `
  -File ./Scripts/RepairAndroidSimulator.ps1/RepairAndroidSimulator.ps1 `
  -Check
```

指定设备、待卸载包名及更大的容量：

```powershell
powershell.exe `
  -NoLogo `
  -NoProfile `
  -ExecutionPolicy Bypass `
  -File ./Scripts/RepairAndroidSimulator.ps1/RepairAndroidSimulator.ps1 `
  -Serial emulator-5554 `
  -AppId com.example.app `
  -ThresholdMB 1200 `
  -TargetDataSize 16G
```

`-AppId` 只选择包名，执行卸载仍需 `YES`。默认阈值 `800 MB`、容量 `8G`；已有配置或实际分区达到 / 超过目标时会停止，使用上述参数指定更大值。容量格式为正整数字节或大写 `K/M/G/T`。

### 1.1、<span id="兼容性与运行依赖">兼容性与运行依赖</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**系统兼容性：** 当前目标为 [**Windows**](https://www.microsoft.com/windows) 10 / 11 图形桌面，要求系统 [**Windows PowerShell**](https://learn.microsoft.com/powershell/scripting/windows-powershell/overview) 5.1 Desktop、.NET 与 STA；各系统版本和架构仍待实机验收，未锁定统一最低 build。XP / Vista / Windows 8 不支持当前入口；Windows 7 SP1 / 8.1 即使安装 [**WMF 5.1**](https://www.microsoft.com/en-us/download/details.aspx?id=54616)（要求 .NET Framework 4.5+），也只满足部分运行时前提；本包及当前原生菜单安装不在这两个旧系统的支持范围。Windows 11 使用“显示更多选项”或 `Shift+F10`；x86 / ARM64 均未获全功能实机兼容保证。

**本包依赖与测试范围：** 安装原生菜单需要已有 [**Visual Studio / Build Tools**](https://visualstudio.microsoft.com/visual-cpp-build-tools/) 的“使用 C++ 的桌面开发”、MSVC、Windows SDK 及与 Explorer 一致的架构工具；缺失即停止。源码中的 x86 / ARM64 分支不等于已支持，纯 32 位宿主还存在 `ProgramFiles(x86)` 工具定位风险。Android Emulator 本机运行及容量调整按 AMD64（x64）Windows 10 / 11 宿主验收，Windows ARM / 32 位不作支持承诺；只读 ADB 检查通过不代表宿主能启动模拟器。虚拟机菜单验证与真实 AVD 加速、停机、备份及扩容验收分开；模拟器完整业务在符合官方要求的物理机验证。`Run.cmd/Run.cmd` 无须菜单编译器。

### 1.2、<span id="管理面板与选择操作">管理面板与选择操作</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**面板外观与语言：** 总面板和独立功能面板右上角均可选择“黑夜 / 白天 / 跟随系统 / 液态玻璃”以及“简体中文 / 繁體中文 / བོད་ཡིག / English / 日本語 / Français / Español / Deutsch / Русский / 한국어 / 跟随系统”，默认均跟随系统，切换立即生效并保留当前勾选、任务和日志。窄窗或长文案放不下时，工具组移至标题下一行并保持右对齐；极窄窗口将主题、语言分两行，下拉控件右边缘对齐。选择保存在当前用户的 `%LOCALAPPDATA%\Jobs\WindowsExtension\panel-preferences.json`，下次打开自动恢复；保存失败在面板显示原因。跟随系统每秒检查应用主题和当前用户显示语言，繁体中文界面使用繁体、其它中文使用简体，其余已支持语种按系统语言匹配，未支持语言回退英文；Windows 显示语言通常须重新登录才生效。切换涵盖面板正文、功能说明、状态与动态计数、操作提示和辅助名称；藏文优先使用已安装 Microsoft Himalaya / Noto Sans Tibetan，日韩使用对应系统字体，缺失时回退。语言名称始终显示自称，图标、功能名和状态列独立，长文字换行；切换只影响管理面板，已安装右键菜单标题及后台工具的原始日志保持各自语言。共享完整译文以 `管理面板/Scripts/ManagerPanelTranslations.json` 为编辑来源，发布时内嵌到同源面板模块，独立包无需访问兄弟目录或联网翻译。

**管理面板关闭：** 空闲关闭时选择退到系统托盘或完全退出，默认回车为托盘、Esc 保留原窗；安装／卸载／构建清理进行中关闭直接后台，不询问、不终止任务。完工仍驻留，从托盘双击或“显示管理面板”恢复同一窗口；忙碌时不能完全退出。

**整行选择：** 点击复选框、图标、功能文字、普通状态区或该功能行空白，仅切换该项一次，保留原 Tab／Space 复选框操作及勾选事件。任务执行中及不可用项禁止切换；失败日志链接和独立按钮优先执行自身动作，不连带勾选。组标题拖动、分组按钮和组尾空白不算功能行；移动、离开、滚动或触控滑动会取消本次点击候选，不接管原生滚动。选择本身不执行安装、卸载或清理，原默认空选、主题／语言切换保留勾选及持久化规则不变。

### 1.3、<span id="部署位置与停止安装">部署位置与停止安装</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**两种部署路线：** 源码管理面板默认使用“默认程序安装位置”，运行文件仍位于 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\<功能ID>`。也可切换到“本地临时构建目录”，运行文件位于 `<功能包>\work\WindowsExtension\extensions\<功能ID>`；移走或清除该运行目录会使菜单失效。已部署副本的管理入口固定到自身真实路线，切换路线请从源码管理入口操作。菜单命令与 `deployment.json` 按当前路线定位配置，不依赖面板环境变量；提交失败恢复两侧状态。

**构建产物清理：** 安装位置选择、显示中的自动清理复选框与红色“🧹 清除构建产物”按钮排在同一行，垂直居中、间隔统一。英文或窄窗空间不足时，该行可水平滚动，文字保持完整，不拆成两行。仅默认安装位置路线显示默认关闭的“安装成功后清除此轮构建产物”和红底白字的“🧹 清除构建产物”独立按钮。自动清理仅处理本次成功安装产生的编译 GUID 子目录；独立按钮按当前选择清理本包 `work\JobsExtensionBuild` 专用编译工作区，不需要重新安装。临时路线隐藏清理控件。清理验证运行文件、标记与路径边界并持有事务锁，保留已经安装的 `.exe`、`.dll`、`.cmd`、`.ps1`、配置和注册表；自动清理失败明确显示“安装成功，清理失败”，独立清理失败正常报错。

**停止安装：** 安装进行中原按钮变为“停止安装”。点击只写停止请求，等待当前包事务完整结束，再把后续包标记为“未执行”；不强杀安装器、编译进程或资源管理器，未执行项不计失败或完成百分比。完成后可在同一面板继续清理、重试或关闭。

## 二、<span id="dependencies">依赖与设备边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 运行依赖已有 Android SDK 的 [**ADB**](https://developer.android.com/tools/adb)；容量调整另需 `emulator.exe`。显式 `ANDROID_HOME` 优先，其次 `ANDROID_SDK_ROOT`；显式路径缺失或损坏立即停止。没有显式 SDK 时依次发现当前 PATH 与 `%LOCALAPPDATA%\Android\Sdk`，不下载工具、不修改 PATH、代理或系统设置。
- 安装依赖已有 [**MSVC / Windows SDK**](https://visualstudio.microsoft.com/visual-cpp-build-tools/) 的 C++ 桌面开发工具。缺失时在注册表修改前停止，不自动安装编译器。
- 只选择在线 `emulator-数字`，并检查 `ro.kernel.qemu=1` 与 `adb emu avd name` 唯一名称；每次设备写入前复检。真机、离线、未授权和身份不明确的目标均拒绝。
- 不自动卸载内置应用、不执行 `wipe-data`、不删除 userdata / qcow2 / 锁。精确包名卸载会删除所选应用的数据；编译状态重置可能令应用下一次启动变慢。

## 三、<span id="capacity-and-backup">容量调整、备份与恢复</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- AVD 根路径依次为 `ANDROID_AVD_HOME`、`ANDROID_USER_HOME/avd`、当前用户 `.android/avd`，从 `<name>.ini` 的 `path` / `path.rel` 定位真实目录。拒绝越界相对路径、重复定位项、链接和重解析点，并回读唯一 `AvdId` 与目标一致；确认 / 停机期间路径或配置变化即停止。
- 调整前核对默认数据目录与启动参数；显式 `disk.dataPartition.path` / `initPath`、`-data` / `-datadir`、无法读取进程参数或无法关联目标时拒绝自动扩容，保留只读和轻量修复能力。
- 目标容量必须严格大于现有配置和实际 `/data` 总量，并不得小于已有 userdata 镜像逻辑长度。原容量缺失、重复或无法解析时停止，绝不猜测后缩容。
- 确认后先正常关闭目标，等待 ADB 消失、所有本机 Emulator / QEMU 进程退出且 AVD 锁释放；不杀其它 AVD，也不删除锁。超时保持配置原样。其它模拟器仍开着时须先正常关闭后重试。
- 在 AVD 同级创建 `.jobs-repair-backup-时间-唯一值/`，完整复制 AVD 与定位文件，逐文件 SHA-256 对账。磁盘须容纳完整备份、目标容量增长及 `1 GB` 余量；不足或备份失败停止，保留现场。
- 仅替换 `disk.dataPartition.size`，保留其它配置，使用 `-no-snapshot-load -no-snapshot-save` 冷启动。已有 userdata 是否自动扩容取决于 Emulator / 镜像版本，Emulator 可能迁移 userdata 或重建 qcow2 overlay，因此完整备份必须保留。没有实际分区增量或空间仍低于阈值均返回失败，不自动清空数据。
- 手工恢复时先退出所有模拟器并确认锁释放，从终端显示的备份中恢复 `avd/` 原目录内容及对应 `locator.ini`。保留现态另一份备份后再覆盖；不要在运行中恢复。卸载菜单不会撤回已单独确认的设备操作或删除这些备份。

官方依据：[Emulator 启动、数据路径与快照参数](https://developer.android.com/studio/run/emulator-commandline)、[AVD 环境变量](https://developer.android.com/tools/variables)、[Emulator 既有 userdata 扩容实现](https://android.googlesource.com/platform/external/qemu/+/refs/heads/emu-32-release/android-qemu2-glue/main.cpp#1904)。源码参考不代表所有 Emulator 版本都能无损扩容，最终以本机复测与备份为准。

## 四、<span id="uninstall-and-logs">卸载、日志与文件</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

双击 [`Manage.cmd`](./Manage.cmd) 仅卸载本包菜单与本包 CLSID，保留当前用户独立发布文件、禁用状态、工具、日志和 AVD 备份；不会停用其它扩展。

| 文件 / 路径 | 职责 |
| --- | --- |
| `Manage.cmd` | 本包独立安装 / 卸载。 |
| `Run.cmd/Run.cmd` | 无须安装菜单的独立运行，参数传给相同核心。 |
| `Scripts/RepairAndroidSimulator.ps1/RepairAndroidSimulator.ps1` / `Action.psm1` | 内置自述、只读、身份检查与修复流程。 |
| `Scripts/ContextMenu.cpp` / `DesktopScope.h` | 检查桌面背景或单选项目，不在 Explorer 内运行 SDK。 |
| `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\android-simulator-repair\logs` | 本功能状态日志；只读检查不创建。 |
| 同级 `backups` / `releases` | 当前用户菜单注册状态备份与版本化发布文件。 |
| AVD 同级 `.jobs-repair-backup-*` | 容量调整前完整设备备份，终端显示精确位置。 |

日志记录固定阶段与结果，详细错误在可见终端显示；失败的部分备份保留供核查，不自动当作可恢复成功备份。

## 五、<span id="verification">验证与实机边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[`AndroidSimulatorRepairer.Tests.ps1`](../Tests/AndroidSimulatorRepairer.Tests.ps1/AndroidSimulatorRepairer.Tests.ps1) 使用假 ADB / CIM 和隔离 AVD 文件验证设备过滤、身份伪装、只读无写入、精确卸载、失败传播、路径与容量保护、停机先于修改、完整备份和配置保留。架构 / Catalog 检查独立复制交付与桌面和目录共用原生 handler；所有 PowerShell 源码使用 UTF-8 BOM 并通过 Parser。

2026-10-23 本地验证：新业务 96、Architecture 499、Catalog 47、ActionModules 120、C++ 桌面门禁 9 断言通过；16 个现行包基础设施一致。Windows CI 已接入本业务回归和本包 MSVC 构建检查，但未推送触发。

macOS 的 PowerShell 7 夹具与纯 C++ 门禁验证不能替代 Windows PowerShell 5.1、MSVC 编译、Explorer 桌面菜单及真实 Emulator 扩容。没有在本机安装 / 注册本功能，也没有操作真实 Android 设备；Windows 实机与实际 userdata 迁移仍待目标电脑验收。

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
