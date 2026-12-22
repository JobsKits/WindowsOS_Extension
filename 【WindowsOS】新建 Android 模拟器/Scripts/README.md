# Android 模拟器扩展脚本与原生桥接

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、调用与验证](#jobs-toc-heading-2)
- [二、项目运行与获取工具](#%E9%A1%B9%E7%9B%AE%E8%BF%90%E8%A1%8C%E4%B8%8E%E8%8E%B7%E5%8F%96%E5%B7%A5%E5%85%B7)
- [三、管理面板与日志](#%E7%AE%A1%E7%90%86%E9%9D%A2%E6%9D%BF%E4%B8%8E%E6%97%A5%E5%BF%97)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：42（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

> 本目录是独立 Android 模拟器功能的运行与安装实现。用户入口为上级目录的 `Manage.cmd`、`Manage.cmd`、`Run.cmd`；单包复制到任意目录后仍可独立安装。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、调用与验证 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 文件 | 职责 |
| --- | --- |
| `Manage.ps1/Manage.ps1` / `PackageInstaller.psm1` | 当前用户安装、精确卸载和本包注册 / 状态管理。 |
| `Build.ps1/Build.ps1` | 使用已有 MSVC / Windows SDK 构建原生菜单，不自动安装编译器。 |
| `ContextMenu.cpp` / `.def` / `DesktopScope.h` | 桌面与项目 COM 桥接，点击后交给独立终端。 |
| `OpenCmd.ps1/OpenCmd.ps1` / `Invoke.ps1/Invoke.ps1` | 安全打开 CMD 并传递桌面目标；右键固定进入新建流程，SDK 工具不进入 Explorer 进程。 |
| `CreateAndroidSimulator.ps1/CreateAndroidSimulator.ps1` | 独立交互入口及 `-Check` 只读体检。 |
| `Action.psm1` | SDK / Java / 工具健康检查、官方源自动补齐 / 修复、映像和机型选择、唯一命名、创建与启动验证。 |
| `SdkDownloadOutput.ps1/SdkDownloadOutput.ps1` | SDK 获取持续重试、续传、真实输出与追加日志；仅包围环境获取。 |
| `Common.psm1` | 当前用户路径、进程参数、日志与通用基础设施。 |

在本目录使用 Windows PowerShell 5.1：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass `
  -File ./CreateAndroidSimulator.ps1/CreateAndroidSimulator.ps1 `
  -Check
```

只读体检不安装、卸载或创建 SDK 根目录。两个运行入口统一在首屏说明自动下载和修复边界，回车后体检整条依赖链，健康复用，缺失依赖自动补齐，损坏组件修复后立即复检（获取过程持续重试）。Java 21 从 [**Adoptium**](https://adoptium.net/installation/archives) 官方元数据及 ZIP 安装到用户目录，SHA-256 校验，采用与最终目录同卷的私有 stage；Command-Line Tools 同样保留旧版本并同卷安装。没有镜像时自动查询官方清单，核对并确认创建清单后才安装，取消或 EOF 不创建。SDK 官方许可证仍由用户本人处理，不自动回答 `yes`。仅重装损坏 Emulator / ADB 包，保留映像及 AVD，失败停止；创建 AVD 前回车确认，不覆盖已有设备。

日志位于本功能当前用户数据目录的 `logs/`。详细依赖、安装边界、日志及隔离测试见[功能 README](../README.md)。本机 macOS 下的 Parser / PowerShell / C++ 夹具不能替代 Windows MSVC 与 Explorer 实机验收。

本目录的 `Manage.ps1/Manage.ps1`、`SelectionPanel.psm1` 和 `ManagementWorker.ps1/ManagementWorker.ps1` 构成本包自包含管理面板；由上级 `Manage.vbs` 无控制台启动。安装 / 卸载在隐藏后台执行，逐项状态与可复制实时日志留在面板中。日志区上沿的分隔条可上下拖动，调节结果在当前窗口保留；上下限为功能行、操作按钮和日志工具栏留出空间。日志正文右键可“复制”或“全选”，也支持 Ctrl+A / Ctrl+C；全选仅针对当前可见缓冲区，完整输出使用“复制全部日志”。总进度按已处理项 / 本次所选项显示计数和百分比；成功、未安装无需卸载与失败计入已处理，等待中、执行中和未执行项不计入；“未安装，无需卸载”单独显示且不算成功，最终分别汇总成功、无需卸载、失败与未执行数量。100% 仅表示本轮全部处理完毕。安装 / 更新和卸载分别计时；点击时只清零并启动当前操作计时，后台全部结束或启动失败时只冻结当前耗时。右上角以绿色大号数字显示“安装用时”或“卸载用时”，每秒刷新，结束后显示对应的总用时。用时按秒、分秒或时分秒显示，如 `9`、`31:29`、`25:01:01`，小时持续累计。底部保留进度和结果。两份耗时只在当前面板会话内独立保留。安装成功显示绿色“✅ 安装成功”。不改变右键业务工具自己的交互方式。失败状态可点击，在独立 PowerShell 中只读显示本次完整会话日志；包失败不阻止其它所选包，日志不可用时在面板提示。

**Flutter SDK网络预检：** 下载／首次Dart自举／precache前，随包网络模块以真实小Range验证来源、TLS、字节和吞吐并择优；显式storage、Pub和代理（含空值）保留，仅大陆出口允许自动探测和使用 CFUG。境外、港澳台和地区未知时只用官方源，慢速、断网和旧缓存均不能触发大陆镜像请求。保留当前已配置代理，不猜端口、不改系统代理或 Git。真实获取失败会降权坏路线、轮换其它已验证候选并持续重试。FVM按实际api context来源处理，能力允许时Git与Dart制品分阶段；用户fork不改源。原生BITS按真实WinINET通道衡量，PAC未能有界解析时保留既有通道并明确未测速。详细边界见[随包选路模块](./SdkDownloadRoute.ps1/README.md)。

**调用参数：** `CreateAndroidSimulator.ps1 -Create` 直接进入新建流程，复用桌面创建核心及全部原确认、许可和日志；不传 `-Create` 保留原操作选择，`-Check` 始终只读优先。Flutter Runner 使用此参数，不会误选成启动旧 AVD。

由 Flutter Runner 调用且设置本轮 `JOBS_FLUTTER_CREATED_DEVICE_FILE` 时，仅在新建 AVD 并确认系统启动完成后写入 `Android<TAB>serial`；取消、失败和普通只启动入口不写结果。此变量仅在调用子进程时临时传入，不改全局环境。


<!-- JOBS_TERMINAL_STYLE_V1:BEGIN -->

> Windows 终端配色保护：支持完整颜色查询的交互控制台会先保存当前会话默认前景、背景与16色色表，再临时使用黑底白字和统一强调色；正常结束、业务失败及可捕获中断后恢复。用户运行中自行改动的颜色保留并提示，不修改用户主题、共享 Profile、注册表或全局策略。快照不包含进入前任意叠加的临时文字样式。非控制台、重定向、`NO_COLOR`、Sourcetree 及无法可靠保存／恢复颜色的环境保持原状态或降级为纯文本。

> 强制结束进程或终端崩溃无法保证自动恢复。恢复失败时保留并提示本轮 `%TEMP%\JobsTerminalStyle-<PID>-*.ps1` 恢复脚本，需在原控制台核对后运行；不要通过重置用户配置恢复。`-ExecutionPolicy Bypass` 如被入口使用，仅作用于本次子进程，不持久修改策略。

> 验证范围：已完成 PowerShell 语法、参数／退出与隔离生命周期核验；Windows 原生控制台的显示、按键与 `Ctrl+C` 实机验证尚未完成。

<!-- JOBS_TERMINAL_STYLE_V1:END -->

<!-- JOBS_SOURCE_SCRIPT_PACKAGES -->
**同名脚本包：** [Build.ps1](./Build.ps1/README.md)、[CreateAndroidSimulator.ps1](./CreateAndroidSimulator.ps1/README.md)、[Invoke.ps1](./Invoke.ps1/README.md)、[Manage.ps1](./Manage.ps1/README.md)、[ManagementWorker.ps1](./ManagementWorker.ps1/README.md)、[OpenCmd.ps1](./OpenCmd.ps1/README.md)、[SdkDownloadOutput.ps1](./SdkDownloadOutput.ps1/README.md)。源码路径与发布目录的 flat 资源名分开维护。
<!-- /JOBS_SOURCE_SCRIPT_PACKAGES -->

## 二、<span id="项目运行与获取工具">项目运行与获取工具</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**项目菜单**　`SimulatorProject.h` 读取唯一选中项，使用随包的 `FrontendProject.h` 和 `FlutterProject.h` 识别本机Android或 Flutter 项目根目录。项目菜单按平台排列，同平台先新建再检测与修复。项目只决定入口是否显示。点击时再次识别，随后使用原桌面路径启动本包终端，不向脚本传入项目目录。安装和卸载同时管理 `Directory` 与 `DesktopBackground`。

**固定桌面菜单顺序：** 本包随附 [DesktopMenuOrder.h](./DesktopMenuOrder.h)。已更新的 Android 新建 → Harmony 新建 → Android 修复 → Harmony 修复 → 文件显示切换 → 磁盘剩余菜单按固定功能次序协作插入，不依赖安装先后、标题语言或 handler 回调顺序。只识别本协议的整数标记，不更改其它菜单项、命令 ID、资格和业务入口；卸载任一项后其余项保持相对顺序，独立包仍可单独使用。相关包都须安装／更新后才完整采用此协议；旧版 handler 未带标记，不能保证与新版混用时的排序。菜单顺序不写入偏好或注册表。隔离验证见[生产 handler 排列回归](../../Tests/DesktopMenuOrderTests.cpp/README.md)，目标 Windows 的真实 Explorer 显示仍须单独验收。

**Flutter 集成运行** 使用 `-RunAfterCreate`。选定机型和系统后可输入模拟器名称，直接回车采用提示中的默认名。核对清单后确认创建并启动，重名或格式不符只重问名称。桌面入口沿用同一流程。带返回行的 fzf 菜单默认选中第一项业务。按 `←` 可从确认页依次返回命名、系统和机型，独立入口继续返回自述，重新按回车进入。按 `Esc` 取消菜单，`Ctrl+C` 中止。

**SDK 获取策略：** Java、Android Command-Line Tools、SDK 组件和模拟器系统镜像的下载／远程清单获取失败后持续自动重试，直到成功或按 Ctrl+C／停止主动结束，无须确认重试；等待逐步延长且最多 30 秒。实时显示真实输出，重试日志追加到系统临时目录的 `JobsSdkAcquisition-进程号.log`。归档校验失败仅重取本次私有文件；成功后清理本次暂存，失败／取消保留未提交暂存并显示位置，不删除已有健康 SDK。许可证、架构／参数／权限等确定的本地问题单独处理；创建和启动 AVD 不在重试循环中。

## 三、<span id="管理面板与日志">管理面板与日志</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**面板外观与语言：** 总面板和独立功能面板右上角均可选择“黑夜 / 白天 / 跟随系统 / 液态玻璃”以及“简体中文 / 繁體中文 / བོད་ཡིག / English / 日本語 / Français / Español / Deutsch / Русский / 한국어 / 跟随系统”，默认均跟随系统，切换立即生效并保留当前勾选、任务和日志。窄窗或长文案放不下时，工具组移至标题下一行并保持右对齐；极窄窗口将主题、语言分两行，下拉控件右边缘对齐。选择保存在当前用户的 `%LOCALAPPDATA%\Jobs\WindowsExtension\panel-preferences.json`，下次打开自动恢复；保存失败在面板显示原因。跟随系统每秒检查应用主题和当前用户显示语言，繁体中文界面使用繁体、其它中文使用简体，其余已支持语种按系统语言匹配，未支持语言回退英文；Windows 显示语言通常须重新登录才生效。切换涵盖面板正文、功能说明、状态与动态计数、操作提示和辅助名称；藏文优先使用已安装 Microsoft Himalaya / Noto Sans Tibetan，日韩使用对应系统字体，缺失时回退。语言名称始终显示自称，图标、功能名和状态列独立，长文字换行；切换只影响管理面板，已安装右键菜单标题及后台工具的原始日志保持各自语言。共享完整译文以 `管理面板/Scripts/ManagerPanelTranslations.json` 为编辑来源，发布时内嵌到同源面板模块，独立包无需访问兄弟目录或联网翻译。

**日志配色与滚动：** 日志使用独立的白天／黑夜背景、正文和错误／警告／成功／信息配色，ANSI 前景色按当前底色提高对比度；跟随系统采用对应一套。切换主题重配已有日志颜色，保留正文、选区和阅读位置。 Windows 高对比度开启、关闭或系统色变化时，已有日志和新输出同步采用对应底色与正文色，现有外观轮询同步面板。鼠标滚轮、触摸板、滚动条、方向／翻页键及选择正文暂停“自动滚动”，重新勾选才恢复追尾；后台继续接收日志。右键复制与 Ctrl+C 仅复制纯文本，可见区超过 100 万字符保留最后 70 万，原“复制全部日志”读取本次完整纯文本文件。追尾开关和阅读位置只保留当前窗口，不另存偏好。

**关闭与系统托盘：** 安装／卸载／构建清理进行中，点击窗口关闭、按 Esc 或使用底部关闭入口都直接退到系统托盘，后台任务和日志继续运行，不弹询问。任务完成后仍驻留，双击通知图标或选择“显示管理面板”恢复同一窗口、勾选与日志；托盘菜单显示当前状态。只有空闲关闭才询问“退到系统托盘／完全退出”，回车默认托盘，Esc 或“保留窗口”取消关闭选择；托盘的“完全退出”在任务中禁用并说明原因，执行出口再次检查任务，不能中途终止工作进程。真正退出才释放通知图标、菜单及计时器；托盘不可用时保留可见窗口。关闭选择不记忆，下次空闲关闭仍询问；托盘和隐藏状态仅属于本次进程。图标复用当前管理窗口的应用图标，无额外下载。

**整行选择：** 点击复选框、图标、功能文字、普通状态区或该功能行空白，仅切换该项一次，保留原 Tab／Space 复选框操作及勾选事件。任务执行中及不可用项禁止切换；失败日志链接和独立按钮优先执行自身动作，不连带勾选。组标题拖动、分组按钮和组尾空白不算功能行；移动、离开、滚动或触控滑动会取消本次点击候选，不接管原生滚动。选择本身不执行安装、卸载或清理，原默认空选、主题／语言切换保留勾选及持久化规则不变。

<a id="🔚" href="#前言">回到首页</a>
