# Jobs [**Windows**](https://www.microsoft.com/windows) Git 提交回退

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、安装与卸载](#installation)
  - [1.1、管理面板与选择操作](#%E7%AE%A1%E7%90%86%E9%9D%A2%E6%9D%BF%E4%B8%8E%E9%80%89%E6%8B%A9%E6%93%8D%E4%BD%9C)
  - [1.2、部署位置与停止安装](#%E9%83%A8%E7%BD%B2%E4%BD%8D%E7%BD%AE%E4%B8%8E%E5%81%9C%E6%AD%A2%E5%AE%89%E8%A3%85)
- [二、选择、取消与边界](#behavior)
- [三、验证](#verification)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：43（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

业务首次调用 Git 前，运行随包的[Git 体检](./Scripts/GitHealth.psm1)。缺失时安装，旧版升级到官方最新稳定版，安装器可能请求授权。无法联网查版时仅警告并复用可运行的 Git。安装或复检失败则停止本项。

仅普通本地 [**Git**](https://git-scm.com/) 工作树文件夹及其内部文件夹显示；支持子模块、嵌套 Git 和 worktree。

> **最低支持系统：** 目标为 Windows 10 x64、Windows PowerShell 5.1 Desktop；最低 build 与完整 Windows 实机兼容性尚未验收。

## 一、<span id="installation">安装与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**管理操作：** 本目录以 `Manage.cmd` 为轻量启动入口，只唤起 GUI 后结束本次脚本；先在面板选择安装 / 更新或卸载。在面板确认安装 / 更新或卸载后立即执行，无二次终端确认。任务开始前关闭或取消面板不会启动操作；卸载保留日志、备份、运行文件和工具。

> Windows 11 位于“显示更多选项”（或 `Shift+F10`）。菜单名称为 **Git操作 → Git 提交回退**。

- 单独复制本目录，双击 [`Manage.cmd`](./Manage.cmd)；或在[总安装面板](../README.md#installation)勾选“Git 提交回退”。只注册当前用户的本包 COM handler 和 CLSID，不提权、不改系统菜单样式。32 位宿主通过 `Sysnative` 选择系统原生 PowerShell；直接从 32 位 PowerShell 调用安装器时，在写入前拒绝，避免 COM 注册视图与 Explorer 架构不符。
- 菜单使用原生 C++ handler。安装需要已有 [**Visual Studio Build Tools**](https://visualstudio.microsoft.com/visual-cpp-build-tools/) 的 C++ 桌面工作负载、MSVC、Windows SDK 及与 Explorer 对应的 x64 / ARM64 / x86 工具；缺少时在注册前停止，不自动下载编译器。
- 执行回退需要可用 Git 和 fzf。Git 缺失、损坏或过旧时按需安装或升级；fzf 必需时在当前流程安装／修复，不退回手输编号。普通确认和精确 `YES` 保留文本输入。
- 双击 [`Manage.cmd`](./Manage.cmd) 只移除本包菜单并禁用状态，保留运行版本、日志和安装快照。安装 / 卸载不会运行 Git 回退。

### 1.1、<span id="管理面板与选择操作">管理面板与选择操作</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**面板外观与语言：** 总面板和独立功能面板右上角均可选择“黑夜 / 白天 / 跟随系统 / 液态玻璃”以及“简体中文 / 繁體中文 / བོད་ཡིག / English / 日本語 / Français / Español / Deutsch / Русский / 한국어 / 跟随系统”，默认均跟随系统，切换立即生效并保留当前勾选、任务和日志。窄窗或长文案放不下时，工具组移至标题下一行并保持右对齐；极窄窗口将主题、语言分两行，下拉控件右边缘对齐。选择保存在当前用户的 `%LOCALAPPDATA%\Jobs\WindowsExtension\panel-preferences.json`，下次打开自动恢复；保存失败在面板显示原因。跟随系统每秒检查应用主题和当前用户显示语言，繁体中文界面使用繁体、其它中文使用简体，其余已支持语种按系统语言匹配，未支持语言回退英文；Windows 显示语言通常须重新登录才生效。切换涵盖面板正文、功能说明、状态与动态计数、操作提示和辅助名称；藏文优先使用已安装 Microsoft Himalaya / Noto Sans Tibetan，日韩使用对应系统字体，缺失时回退。语言名称始终显示自称，图标、功能名和状态列独立，长文字换行；切换只影响管理面板，已安装右键菜单标题及后台工具的原始日志保持各自语言。共享完整译文以 `管理面板/Scripts/ManagerPanelTranslations.json` 为编辑来源，发布时内嵌到同源面板模块，独立包无需访问兄弟目录或联网翻译。

**管理面板关闭：** 空闲关闭时选择退到系统托盘或完全退出，默认回车为托盘、Esc 保留原窗；安装／卸载／构建清理进行中关闭直接后台，不询问、不终止任务。完工仍驻留，从托盘双击或“显示管理面板”恢复同一窗口；忙碌时不能完全退出。

**整行选择：** 点击复选框、图标、功能文字、普通状态区或该功能行空白，仅切换该项一次，保留原 Tab／Space 复选框操作及勾选事件。任务执行中及不可用项禁止切换；失败日志链接和独立按钮优先执行自身动作，不连带勾选。组标题拖动、分组按钮和组尾空白不算功能行；移动、离开、滚动或触控滑动会取消本次点击候选，不接管原生滚动。选择本身不执行安装、卸载或清理，原默认空选、主题／语言切换保留勾选及持久化规则不变。

### 1.2、<span id="部署位置与停止安装">部署位置与停止安装</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**两种部署路线：** 源码管理面板默认使用“默认程序安装位置”，运行文件仍位于 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\<功能ID>`。也可切换到“本地临时构建目录”，运行文件位于 `<功能包>\work\WindowsExtension\extensions\<功能ID>`；移走或清除该运行目录会使菜单失效。已部署副本的管理入口固定到自身真实路线，切换路线请从源码管理入口操作。菜单命令与 `deployment.json` 按当前路线定位配置，不依赖面板环境变量；提交失败恢复两侧状态。

**构建产物清理：** 安装位置选择、显示中的自动清理复选框与红色“🧹 清除构建产物”按钮排在同一行，垂直居中、间隔统一。英文或窄窗空间不足时，该行可水平滚动，文字保持完整，不拆成两行。仅默认安装位置路线显示默认关闭的“安装成功后清除此轮构建产物”和红底白字的“🧹 清除构建产物”独立按钮。自动清理仅处理本次成功安装产生的编译 GUID 子目录；独立按钮按当前选择清理本包 `work\JobsExtensionBuild` 专用编译工作区，不需要重新安装。临时路线隐藏清理控件。清理验证运行文件、标记与路径边界并持有事务锁，保留已经安装的 `.exe`、`.dll`、`.cmd`、`.ps1`、配置和注册表；自动清理失败明确显示“安装成功，清理失败”，独立清理失败正常报错。

**停止安装：** 安装进行中原按钮变为“停止安装”。点击只写停止请求，等待当前包事务完整结束，再把后续包标记为“未执行”；不强杀安装器、编译进程或资源管理器，未执行项不计失败或完成百分比。完成后可在同一面板继续清理、重试或关闭。

## 二、<span id="behavior">选择、取消与边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

点击后打开独立 PowerShell 窗口，先展示用途和回车确认，再用 [**fzf**](https://github.com/junegunn/fzf) 选择模式及目标。远端快照仅读取本机已有跟踪引用，不 fetch、不推送。

| 模式 | 目标与结果 |
| --- | --- |
| soft 回退到 upstream | 多远端时明确选当前分支的本地跟踪快照；仅接受 HEAD 祖先，移动分支并保留工作区和既有索引。 |
| 选择提交 soft 回退 | 最近最多 200 条全部分支历史中选提交，目标必须是当前 HEAD 祖先；撤回已同步提交也只影响本地。 |
| hard 回退到 upstream | 本地快照固定到完整提交号，精确输入 `YES` 后回退。 |
| 选择提交 hard 回退 | 从最近最多 200 条全部分支历史选择，允许回到非祖先提交；精确 `YES`。 |
| 选择 tag hard 回退 | 选择 tag 后解析为提交号；精确 `YES`。 |
| 选择 reflog hard 回退 | 选择最近最多 200 条 reflog；完整提交号固定目标，精确 `YES`。 |

hard 会丢弃已跟踪的未提交修改；阻挡目标检出的未跟踪路径也可能被 Git 删除。不会执行 `git clean`，也不会递归重置子模块工作树。子仓回退后父仓可能显示 gitlink 差异，父仓索引不会被本功能暂存或提交。请先自行保护重要文件；本功能没有自动备份。

回退模式用方向键或筛选定位，按空格确认。目标按回车选择，也可用 `←` 返回模式层，`Esc` 取消整个流程。无匹配、空选或输入结束均不回退；选择器失败返回失败。hard 的回车、非 `YES` 输入和输入结束都取消。`Ctrl+C` 可结束当前窗口流程。

- 文件、多选、链接、目录联接、网络目录、普通非 Git 文件夹、裸仓与 Git 元数据内部隐藏。最近内层 `.git` 畸形时直接拒绝，不会越过它回退父仓。菜单只读本地元数据，执行时再用真实 Git 复核。
- 无提交仓库、未解决冲突、merge / rebase / cherry-pick / revert / bisect 等未完成操作及索引锁会停止。游离 HEAD 只允许明确历史提交 / tag / reflog 模式，远端模式停止。选择期间仓库身份、分支或 HEAD 变化会停止；hard 确认期间索引、工作区差异或文件状态变化也会停止。
- 多远端逐项显示本地跟踪引用和提交号；选择期间引用变化会停止。soft 目标不在 HEAD 祖先链时停止，不自动选择其它线路。选择相同 HEAD 只报告实际索引状态，不虚报待提交文件。
- 运行文件全部随包部署，不依赖原 SourceTree 目录。只读 Git 检查设短超时；真正 reset 等待其原始退出结果，避免大工作树写入被固定超时强杀。每个 Git 子进程清除仓库定位覆盖变量，父进程环境保持原值。
- 日志位于 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\git-rollback\logs`；安装快照和禁用状态同属该包，不影响其它扩展。

## 三、<span id="verification">验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[隔离 Git 回归](../Tests/GitRollback.Tests.ps1/GitRollback.Tests.ps1)创建临时仓库验证仓库边界、soft / hard、确认取消与现场变化；[便携菜单判定探针](../Tests/GitRollbackMetadataProbe.cpp)直接调用原生 handler 共用的元数据判定头。测试不安装系统菜单，不操作真实工作仓库。编码回归可先编译 `Tests/GitRollbackFzfProbe.cpp`，再给 Git 回归传入 `-FzfProbeExecutable <可执行路径>`，验证初始 ASCII 管道下中文模式 UTF8 往返及编码恢复；实际 fzf 的目标选择与无匹配左键返回已在 macOS PowerShell 7 的真实 TTY 验证。原生 DLL 的 MSVC 构建、Windows 5.1 窗口与 Explorer 实际显示仍需 Windows 验收。

管理安装 / 卸载时双击 `Manage.cmd`，它只通过 WScript 唤起 GUI，随后立即结束本次脚本；不在 CMD 中编译、安装或等待输入。也可直接双击 `Manage.vbs/Manage.vbs` 进入同一面板。每个选项显示等待、执行中、完成或失败，底部实时滚动标准输出和错误，可选中复制或点击“复制全部日志”；无可靠百分比时显示执行中，总体显示完成项数。运行期间等当前事务结束后关闭，完整管理日志位于系统临时目录 `JobsExtensionManager-<运行编号>.log`。


<!-- JOBS_SOURCE_SCRIPT_PACKAGES -->
**同名脚本包：** [Manage.vbs](./Manage.vbs/README.md)。源码路径与发布目录的 flat 资源名分开维护。
<!-- /JOBS_SOURCE_SCRIPT_PACKAGES -->

**键盘选择依赖：** 仅实际进入多项选择或最终执行确认时准备 fzf；健康路径、版本和真实选项探针通过就复用。缺失或损坏时沿当前流程调用当前用户 WinGet 安装／修复并刷新本进程 PATH；App Installer 缺失时仅打开一次官方界面并等待本流程复检，许可与系统权限由本人处理。网络失败持续重试至成功或 Ctrl+C；明确权限、磁盘、许可、版本阻塞停止。选择器不继承用户执行选项。↑／↓／Tab 导航，← 返回上一层，Esc／Ctrl+C 取消。未进入选择、单一可复用目标、只读检查和管理 GUI 不因此安装依赖。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
