# `JobsFileVolumes`

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、使用与输出](#usage)
- [二、安装、更新与卸载](#management)
  - [2.1、管理面板与选择操作](#%E7%AE%A1%E7%90%86%E9%9D%A2%E6%9D%BF%E4%B8%8E%E9%80%89%E6%8B%A9%E6%93%8D%E4%BD%9C)
  - [2.2、部署位置与停止安装](#%E9%83%A8%E7%BD%B2%E4%BD%8D%E7%BD%AE%E4%B8%8E%E5%81%9C%E6%AD%A2%E5%AE%89%E8%A3%85)
- [三、精确多选、日志与验证](#transport)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：44（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

文件右键提供 **🧩 合并分卷** 与 **✂️ 拆分文件**，两项按当前选择互斥显示，共享 `file-volumes` 一个安装开关。

最低目标为 [**Windows**](https://www.microsoft.com/windows) 10 x64 图形桌面、系统 [**Windows PowerShell**](https://learn.microsoft.com/powershell/scripting/windows-powershell/overview) 5.1 Desktop。

## 一、<span id="usage">使用与输出</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

分卷格式与同级 macOS 工具、`WindowsOS_11` 的 `merge.command` / `split.command` 兼容：`完整文件名@序号of总数`，支持补零编号和名称中的 `@`。不要求另一个仓库存在，不调用 macOS `.command`。

1、右键 `D:\资料\archive.tar.gz`，选择“✂️ 拆分文件”，在控制台阅读自述并回车，再在原生窗口选择上限。取消或关闭选择窗口不生成分卷，`Ctrl+C` 可中断。

2、结果发布到 `D:\资料\archive.tar.gz.chunks\`，文件为 `archive.tar.gz@1ofN` 至 `archive.tar.gz@NofN`。先计算 `N = ceil(大小 / 上限)`，再按 `ceil(大小 / N)` 均匀拆分，每卷不超过上限。

3、在分卷目录中完整选中这一组分卷，右键“🧩 合并分卷”；合并发布到**分卷所在目录**的 `archive.tar.gz`。不同组分开处理，目录内其它未选文件不会参与。合并后完整文件与分卷共存，再次合并需另选输出位置或自行处理已有结果。

所有输出先在同目录独占 `.JobsSplit-<随机值>.partial/` 或 `.JobsMerge-<随机值>.partial` 生成；校验总长度、分卷上限、SHA-256 和输入状态后以不覆盖的文件 / 目录移动发布。分卷读取在 Windows 使用 `FileShare.Read` 阻止写入 / 删除共享冲突；已有写入者导致操作失败。失败候选保留并在窗口提示精确路径，不把残缺结果当作完整文件；确认不需要后可自行清理。未提供断点续传，重新运行会创建新的候选。

菜单识别与点击间文件可能发生变化，运行端会重新校验。菜单识别保守比较完整原名和父路径大小写；不跨目录猜测同组，不支持其它工具的 ZIP / 7z 压缩分卷。设备名、非法 Windows 原文件名、零 / 越界编号及超过 9 位的数字标记被拒绝。

## 二、<span id="management">安装、更新与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

Windows 11 使用“显示更多选项”或 `Shift+F10`；原生菜单需要匹配 Explorer 架构的 MSVC / Windows SDK。完整实机兼容性仍需目标机验收。

| 右键选择 | 可见入口 / 结果 |
| --- | --- |
| 单个普通文件，包括分卷本身 | ✂️ 拆分文件；显示自述并回车继续后选择分卷上限。 |
| 完整多选同目录、同原名的一组非空分卷 | 🧩 合并分卷；按数字卷号恢复，与选择顺序无关。 |
| 少选一卷、混组、混总数、重复编号、普通文件多选、空卷 | 隐藏合并，不扫描目录补齐未选文件。 |
| 文件夹、背景、链接、设备、多选混入目录 | 两项均不显示；执行前再次检查。 |
| 拆分上限 | 默认 50 MiB，另有 100 MiB、1900 MiB、自定义 0.001 至 1048576 MiB（3 位小数，向下取整为字节）。 |
| 文件不大于上限、超过 10000 卷 | 报错停止；调小或调大上限后重试。 |

**始终保留源文件及分卷，不提供自动删除。** 输出存在时停止，绝不覆盖。业务采用固定 1 MiB 缓冲区，无需将整个大文件装入内存。

整个 `JobsFileVolumes` 目录可独立复制。双击 [Manage.cmd](./Manage.cmd) 进入管理面板，选“安装 / 更新”或“卸载”后直接执行；任务开始前关闭 / 取消不处理。也可通过上级总管理面板选择 `file-volumes`。本包统一启用 / 停用两个互斥入口，不影响其它功能。

安装先复制独立 release、校验复制摘要，再用现有 [**MSVC / Windows SDK**](https://visualstudio.microsoft.com/visual-cpp-build-tools/) 编译动态菜单 DLL；缺失时停止，不联网安装编译器。只登记当前用户的 `HKCU\Software\Classes\*\shellex\ContextMenuHandlers\Jobs.WindowsExtension.file-volumes` 和 `HKCU\Software\Classes\CLSID\{6F7BA84C-324C-472C-B618-B0E3D44244DB}`。不登记静态菜单作为降级，保证多选条件由真实选择决定。

安装失败事务恢复本包注册表及设置；卸载停用菜单并保留运行文件、备份、日志和禁用墓碑。运行状态在当前用户本地应用数据 `Jobs\WindowsExtension\extensions\file-volumes\`，下分 `settings.json`、`releases/`、`backups/`、`logs/`。不提权，不修改永久执行策略，不读取其它功能的选择。

### 2.1、<span id="管理面板与选择操作">管理面板与选择操作</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**面板外观与语言：** 总面板和独立功能面板右上角均可选择“黑夜 / 白天 / 跟随系统 / 液态玻璃”以及“简体中文 / 繁體中文 / བོད་ཡིག / English / 日本語 / Français / Español / Deutsch / Русский / 한국어 / 跟随系统”，默认均跟随系统，切换立即生效并保留当前勾选、任务和日志。窄窗或长文案放不下时，工具组移至标题下一行并保持右对齐；极窄窗口将主题、语言分两行，下拉控件右边缘对齐。选择保存在当前用户的 `%LOCALAPPDATA%\Jobs\WindowsExtension\panel-preferences.json`，下次打开自动恢复；保存失败在面板显示原因。跟随系统每秒检查应用主题和当前用户显示语言，繁体中文界面使用繁体、其它中文使用简体，其余已支持语种按系统语言匹配，未支持语言回退英文；Windows 显示语言通常须重新登录才生效。切换涵盖面板正文、功能说明、状态与动态计数、操作提示和辅助名称；藏文优先使用已安装 Microsoft Himalaya / Noto Sans Tibetan，日韩使用对应系统字体，缺失时回退。语言名称始终显示自称，图标、功能名和状态列独立，长文字换行；切换只影响管理面板，已安装右键菜单标题及后台工具的原始日志保持各自语言。共享完整译文以 `管理面板/Scripts/ManagerPanelTranslations.json` 为编辑来源，发布时内嵌到同源面板模块，独立包无需访问兄弟目录或联网翻译。

**管理面板关闭：** 空闲关闭时选择退到系统托盘或完全退出，默认回车为托盘、Esc 保留原窗；安装／卸载／构建清理进行中关闭直接后台，不询问、不终止任务。完工仍驻留，从托盘双击或“显示管理面板”恢复同一窗口；忙碌时不能完全退出。

**整行选择：** 点击复选框、图标、功能文字、普通状态区或该功能行空白，仅切换该项一次，保留原 Tab／Space 复选框操作及勾选事件。任务执行中及不可用项禁止切换；失败日志链接和独立按钮优先执行自身动作，不连带勾选。组标题拖动、分组按钮和组尾空白不算功能行；移动、离开、滚动或触控滑动会取消本次点击候选，不接管原生滚动。选择本身不执行安装、卸载或清理，原默认空选、主题／语言切换保留勾选及持久化规则不变。

### 2.2、<span id="部署位置与停止安装">部署位置与停止安装</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**两种部署路线：** 源码管理面板默认使用“默认程序安装位置”，运行文件仍位于 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\<功能ID>`。也可切换到“本地临时构建目录”，运行文件位于 `<功能包>\work\WindowsExtension\extensions\<功能ID>`；移走或清除该运行目录会使菜单失效。已部署副本的管理入口固定到自身真实路线，切换路线请从源码管理入口操作。菜单命令与 `deployment.json` 按当前路线定位配置，不依赖面板环境变量；提交失败恢复两侧状态。

**构建产物清理：** 安装位置选择、显示中的自动清理复选框与红色“🧹 清除构建产物”按钮排在同一行，垂直居中、间隔统一。英文或窄窗空间不足时，该行可水平滚动，文字保持完整，不拆成两行。仅默认安装位置路线显示默认关闭的“安装成功后清除此轮构建产物”和红底白字的“🧹 清除构建产物”独立按钮。自动清理仅处理本次成功安装产生的编译 GUID 子目录；独立按钮按当前选择清理本包 `work\JobsExtensionBuild` 专用编译工作区，不需要重新安装。临时路线隐藏清理控件。清理验证运行文件、标记与路径边界并持有事务锁，保留已经安装的 `.exe`、`.dll`、`.cmd`、`.ps1`、配置和注册表；自动清理失败明确显示“安装成功，清理失败”，独立清理失败正常报错。

**停止安装：** 安装进行中原按钮变为“停止安装”。点击只写停止请求，等待当前包事务完整结束，再把后续包标记为“未执行”；不强杀安装器、编译进程或资源管理器，未执行项不计失败或完成百分比。完成后可在同一面板继续清理、重试或关闭。

## 三、<span id="transport">精确多选、日志与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

原生 handler 读取 `CF_HDROP` 的全部选择，只启动一个可见 PowerShell 控制台。选择路径写为 UTF-8 JSON 临时清单，以文件参数传递，避免命令行长度限制和路径脚本注入；最多 10000 项，清单上限 16 MiB。成功读取后删除本次清单；内容不写日志。启动失败删除本次清单，启动后被强制终止或清单解析失败可能留下 `%TEMP%\JobsFileVolumes\selection-<GUID>.json`，只包含所选路径，可自行删除。控制台显示具体路径，持久日志只记操作状态。

| 文件 | 职责 |
| --- | --- |
| [Extension.json](./Extension.json) | 功能身份、总面板名称和基础设施覆盖白名单。 |
| [Scripts/README.md](./Scripts/README.md) | 原生菜单、精确选择、流式业务与安装模块说明。 |
| [Manage.cmd](./Manage.cmd) | 当前用户安装 / 更新与卸载入口。 |

隔离回归 `Tests/FileVolumes.Tests.ps1` 覆盖真实随机字节跨块拆分 / 重组、数值排序、特殊路径、缺卷 / 重复 / 空卷、无覆盖、链接、输入变化及失败保留；`Tests/FileVolumesMenuProbe.cpp` 覆盖单选 / 完整多选和隐藏条件。独立复制、组合清单、安装计划与模板由共享回归核对。测试只用临时夹具，不注册真实菜单或处理用户业务文件；本轮 macOS PowerShell 7 与 portable C++ 通过不代替 Windows PowerShell 5.1、MSVC、Explorer 和真实锁行为验收。

管理安装 / 卸载时双击 `Manage.cmd`，它只通过 WScript 唤起 GUI，随后立即结束本次脚本；不在 CMD 中编译、安装或等待输入。也可直接双击 `Manage.vbs/Manage.vbs` 进入同一面板。每个选项显示等待、执行中、完成或失败，底部实时滚动标准输出和错误，可选中复制或点击“复制全部日志”；无可靠百分比时显示执行中，总体显示完成项数。运行期间等当前事务结束后关闭，完整管理日志位于系统临时目录 `JobsExtensionManager-<运行编号>.log`。


<!-- JOBS_SOURCE_SCRIPT_PACKAGES -->
**同名脚本包：** [Manage.vbs](./Manage.vbs/README.md)。源码路径与发布目录的 flat 资源名分开维护。
<!-- /JOBS_SOURCE_SCRIPT_PACKAGES -->

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
