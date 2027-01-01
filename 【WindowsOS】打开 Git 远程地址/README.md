# `JobsGitRemoteOpener`

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、适用范围与前提](#jobs-toc-heading-2)
- [二、安装与卸载](#jobs-toc-heading-3)
  - [安装 / 更新： Manage.cmd](#jobs-toc-heading-4)
  - [卸载： Manage.cmd](#jobs-toc-heading-5)
  - [2.3、兼容性与运行依赖](#%E5%85%BC%E5%AE%B9%E6%80%A7%E4%B8%8E%E8%BF%90%E8%A1%8C%E4%BE%9D%E8%B5%96)
  - [2.4、管理面板与选择操作](#%E7%AE%A1%E7%90%86%E9%9D%A2%E6%9D%BF%E4%B8%8E%E9%80%89%E6%8B%A9%E6%93%8D%E4%BD%9C)
  - [2.5、部署位置与停止安装](#%E9%83%A8%E7%BD%B2%E4%BD%8D%E7%BD%AE%E4%B8%8E%E5%81%9C%E6%AD%A2%E5%AE%89%E8%A3%85)
- [三、功能行为与风险](#jobs-toc-heading-9)
- [四、目录与状态](#jobs-toc-heading-10)
- [五、排查与验证](#jobs-toc-heading-11)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

> 当前总行数：81（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

业务首次调用 Git 前，运行随包的[Git 体检](./Scripts/GitHealth.psm1)。缺失时安装，旧版升级到官方最新稳定版，安装器可能请求授权。无法联网查版时仅警告并复用可运行的 Git。安装或复检失败则停止本项。

**右键功能：打开 Git 远程地址。** 找到所选文件或目录所属的 [**Git**](https://git-scm.com/) 工作树，通过系统默认浏览器打开对应远程仓库网页。

目标已初始化但没有远端时，本包自动打开终端。粘贴 `https://github.com/org/demo.git` 或 `git@github.com:org/demo.git` 后回车，核对当前工作树仍未配置远端后写入 `origin`，随后在默认浏览器打开仓库网页。已有远端的处理方式不变。

地址为空时，终端询问是否创建 [**GitHub**](https://github.com/) 公开空仓库。输入其他内容取消。按回车同意后，使用已登录的 [**GitHub CLI**](https://cli.github.com/) 账号，仓库名默认取当前工作树根目录名，回车使用默认值或手填其他名称。创建后核对可见性及仓库地址，确认无误才写回。本项不提交、不推送、不覆盖已有远端。按 `Ctrl+C` 可中止，已完成的操作保留。

```mermaid
flowchart TD
    A["解析工作树"] --> B{"已有远端"}
    B -->|有| C["在默认浏览器打开仓库网页"]
    B -->|无| D["在终端粘贴地址"]
    D -->|地址有效| E["复查后写入并核对 origin"]
    D -->|直接回车| F{"创建 GitHub 公开仓库"}
    F -->|其他输入| G["取消"]
    F -->|回车| H["确认账号和仓库名，创建并核验公开空仓"]
    H --> E
    E --> C
```

**最低支持系统：Windows 10 64 位（x64）。** 这是当前最低支持目标；具体最低 build 尚未锁定，完整实机兼容性仍待验证。最低基线不等于所有功能已经实测通过。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、适用范围与前提 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 系统为 Windows 10 / 11，系统自带的 [**Windows PowerShell**](https://learn.microsoft.com/powershell/scripting/windows-powershell/overview) `5.1` Desktop、系统 .NET 与图形桌面可用。
- 单个文件、文件夹、磁盘根目录和文件夹空白处；文件按其父目录解析。
- 执行时需要健康的 Git 与默认浏览器；安装菜单本身不下载工具。
- 菜单按单选设计，多选批量操作不在支持范围内。**Windows 11 需要进入“显示更多选项”或使用 `Shift+F10` 打开经典菜单。**
- 安装作用于当前用户，不需要管理员权限；不修改系统菜单样式、默认关联或永久执行策略。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、安装与卸载 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

**管理操作：** 本目录以 `Manage.cmd` 为轻量启动入口，只唤起 GUI 后结束本次脚本；先在面板选择安装 / 更新或卸载。在面板确认安装 / 更新或卸载后立即执行，无二次终端确认。任务开始前关闭或取消面板不会启动操作；卸载保留日志、备份、运行文件和工具。

### <span id="jobs-toc-heading-4" data-jobs-toc="v2">安装 / 更新： [Manage.cmd](./Manage.cmd)</span><!-- jobs-toc:heading-end -->

> **目的：** 只安装或更新“打开 Git 远程地址”。

- 打印脚本来源、包身份、目标目录与注册表范围，确认后部署本包。
- 复制本包运行文件到独立版本目录，逐文件核对 SHA-256，备份本包菜单注册。
- 只写本包菜单和配置；遇到同名但无本工具归属标记的注册表键则停止。
- 本包提交失败时回滚本包菜单与配置；完成后重新右键查看，不强制重启资源管理器。

### <span id="jobs-toc-heading-5" data-jobs-toc="v2">卸载： [Manage.cmd](./Manage.cmd)</span><!-- jobs-toc:heading-end -->

> **目的：** 只移除“打开 Git 远程地址”，保留可追溯数据。

- 确认后备份本包注册，移除本包菜单和开始菜单卸载快捷方式。
- 保留 `settings.json` 并写入 `Enabled=false`，避免兼容配置重新启用本项。
- 保留本包运行版本、日志、备份和私有工具；不删除其他软件，也不停止其他会话。
- 需要彻底清理时，先等待本包会话退出，再手动清理本包部署目录。

入口从自身位置查找脚本，不依赖启动目录。`-ExecutionPolicy Bypass` 仅作用于本次进程。企业执行策略或应用控制仍可能限制未签名脚本，应遵循设备管理策略。

### 2.3、<span id="兼容性与运行依赖">兼容性与运行依赖</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**系统兼容性：** 当前目标为 [**Windows**](https://www.microsoft.com/windows) 10 / 11 图形桌面，要求系统 [**Windows PowerShell**](https://learn.microsoft.com/powershell/scripting/windows-powershell/overview) 5.1 Desktop、.NET 与 STA；各系统版本和架构仍待实机验收，未锁定统一最低 build。XP / Vista / Windows 8 不支持当前入口；Windows 7 SP1 / 8.1 安装 [**WMF 5.1**](https://www.microsoft.com/en-us/download/details.aspx?id=54616)（要求 .NET Framework 4.5+）后，也仅可探索基础静态菜单，不构成对本包完整功能的支持承诺。Windows 11 使用“显示更多选项”或 `Shift+F10`；x86 / ARM64 均未获全功能实机兼容保证。

**本包依赖与测试范围：** 本包采用静态菜单，安装无需 MSVC；Git for Windows、默认浏览器及其网络 / 认证能力的系统要求单独满足。多远端选择另需健康的 fzf，缺失或损坏时在本次流程准备并复检，许可与权限仍由本人处理；不改用编号输入。虚拟机可验证路径解析与浏览器打开，菜单能显示不代表旧系统浏览器已具备访问远端的能力。

### 2.4、<span id="管理面板与选择操作">管理面板与选择操作</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**面板外观与语言：** 总面板和独立功能面板右上角均可选择“黑夜 / 白天 / 跟随系统 / 液态玻璃”以及“简体中文 / 繁體中文 / བོད་ཡིག / English / 日本語 / Français / Español / Deutsch / Русский / 한국어 / 跟随系统”，默认均跟随系统，切换立即生效并保留当前勾选、任务和日志。窄窗或长文案放不下时，工具组移至标题下一行并保持右对齐；极窄窗口将主题、语言分两行，下拉控件右边缘对齐。选择保存在当前用户的 `%LOCALAPPDATA%\Jobs\WindowsExtension\panel-preferences.json`，下次打开自动恢复；保存失败在面板显示原因。跟随系统每秒检查应用主题和当前用户显示语言，繁体中文界面使用繁体、其它中文使用简体，其余已支持语种按系统语言匹配，未支持语言回退英文；Windows 显示语言通常须重新登录才生效。切换涵盖面板正文、功能说明、状态与动态计数、操作提示和辅助名称；藏文优先使用已安装 Microsoft Himalaya / Noto Sans Tibetan，日韩使用对应系统字体，缺失时回退。语言名称始终显示自称，图标、功能名和状态列独立，长文字换行；切换只影响管理面板，已安装右键菜单标题及后台工具的原始日志保持各自语言。共享完整译文以 `管理面板/Scripts/ManagerPanelTranslations.json` 为编辑来源，发布时内嵌到同源面板模块，独立包无需访问兄弟目录或联网翻译。

**管理面板关闭：** 空闲关闭时选择退到系统托盘或完全退出，默认回车为托盘、Esc 保留原窗；安装／卸载／构建清理进行中关闭直接后台，不询问、不终止任务。完工仍驻留，从托盘双击或“显示管理面板”恢复同一窗口；忙碌时不能完全退出。

**整行选择：** 点击复选框、图标、功能文字、普通状态区或该功能行空白，仅切换该项一次，保留原 Tab／Space 复选框操作及勾选事件。任务执行中及不可用项禁止切换；失败日志链接和独立按钮优先执行自身动作，不连带勾选。组标题拖动、分组按钮和组尾空白不算功能行；移动、离开、滚动或触控滑动会取消本次点击候选，不接管原生滚动。选择本身不执行安装、卸载或清理，原默认空选、主题／语言切换保留勾选及持久化规则不变。

### 2.5、<span id="部署位置与停止安装">部署位置与停止安装</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**两种部署路线：** 源码管理面板默认使用“默认程序安装位置”，运行文件仍位于 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\<功能ID>`。也可切换到“本地临时构建目录”，运行文件位于 `<功能包>\work\WindowsExtension\extensions\<功能ID>`；移走或清除该运行目录会使菜单失效。已部署副本的管理入口固定到自身真实路线，切换路线请从源码管理入口操作。菜单命令与 `deployment.json` 按当前路线定位配置，不依赖面板环境变量；提交失败恢复两侧状态。

**构建产物清理：** 安装位置选择、显示中的自动清理复选框与红色“🧹 清除构建产物”按钮排在同一行，垂直居中、间隔统一。英文或窄窗空间不足时，该行可水平滚动，文字保持完整，不拆成两行。仅默认安装位置路线显示默认关闭的“安装成功后清除此轮构建产物”和红底白字的“🧹 清除构建产物”独立按钮。自动清理仅处理本次成功安装产生的编译 GUID 子目录；独立按钮按当前选择清理本包 `work\JobsExtensionBuild` 专用编译工作区，不需要重新安装。临时路线隐藏清理控件。清理验证运行文件、标记与路径边界并持有事务锁，保留已经安装的 `.exe`、`.dll`、`.cmd`、`.ps1`、配置和注册表；自动清理失败明确显示“安装成功，清理失败”，独立清理失败正常报错。

**停止安装：** 安装进行中原按钮变为“停止安装”。点击只写停止请求，等待当前包事务完整结束，再把后续包标记为“未执行”；不强杀安装器、编译进程或资源管理器，未执行项不计失败或完成百分比。完成后可在同一面板继续清理、重试或关闭。

## <span id="jobs-toc-heading-9" data-jobs-toc="v2">三、功能行为与风险 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

这是可独立复制和使用的 [**Windows**](https://www.microsoft.com/windows) 功能包，自带安装、卸载和运行源码，不需要总目录或其他功能包。**只复制整个 `JobsGitRemoteOpener` 文件夹，双击 [`Manage.cmd`](./Manage.cmd)，在面板选择“安装 / 更新”或“卸载”；只处理本项。**

| 操作 | 结果 |
| --- | --- |
| 右键仓库子目录 → 打开 Git 远程地址 | 将 `git@github.com:org/repo.git` 转成 `https://github.com/org/repo` 后打开。 |
| 仓库只配置一个 remote | 直接打开，不要求安装 fzf，也不弹选择窗口。 |
| 仓库配置多个 remote | 在 PowerShell 阅读绿色自述并按空回车，再用 [**fzf**](https://github.com/junegunn/fzf) 选择远端名与网页地址；↑/↓ 或 Tab 选择，回车确认。按 ←、Esc 或 Ctrl+C 取消，空选时也不会打开浏览器。 |
| 在 `Manage.cmd` 选择“安装 / 更新” | 仅安装或更新 `open-git-remote`。 |
| 在 `Manage.cmd` 选择“卸载” | 仅移除本包菜单，保留其他包。 |

- 通过 Git 自身解析普通仓库、子模块、`.git` 指针文件、linked worktree 和上级工作树。
- 无 remote 时明确停止；一个 remote 直接打开，多个 remote 按空回车后进入 fzf，不因当前分支跟踪关系或 `origin` 名称跳过选择。
- fzf 列表显示远端名与脱敏后的网页地址，取消项默认高亮；取消、无匹配、空选、选择器失败或返回列表外内容都不打开任何远端。不同 remote 即使指向同一地址也分别列出，每个 remote 沿用第一条配置 URL。
- 无远端或多远端时启动可见的本包 PowerShell 选择窗口，选择成功或取消后自动关闭；依赖缺失或错误时显示原因并等待回车关闭，不修改仓库、远端或全局配置。
- 浏览器转换移除凭据，拒绝本地路径和非网络协议；复制原始地址由独立的 `JobsGitRemoteCopier` 包提供。

## <span id="jobs-toc-heading-10" data-jobs-toc="v2">四、目录与状态 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```text
【WindowsOS】打开 Git 远程地址/
├── Extension.json              本包身份与菜单属性
├── Manage.cmd                  本包安装 / 更新与卸载管理
├── README.md
└── Scripts/
    ├── Manage.ps1              本包管理入口
    ├── PackageInstaller.psm1   本包注册、备份、回滚与状态提交
    ├── Common.psm1             随包内嵌的通用基础实现
    ├── Invoke.ps1              本包菜单运行入口
    └── Action.psm1             本功能业务实现
```

全部运行文件均在包内。即使移走总目录及其他包，本包仍能独立安装、运行和卸载。

状态位于当前用户本地应用数据的 `Jobs\WindowsExtension\extensions\open-git-remote` 中；`settings.json` 保存 `Version: 2`、`Enabled` 和 `ReleasePath`。`releases/`、`logs/`、`backups/` 和 `tools/` 分别保存本包运行版本、日志、菜单快照和私有依赖；实际日志及备份位置由运行入口打印。菜单直接运行本包业务，不使用总目录的集中请求队列。

注册表范围限于当前用户 `HKCU\Software\Classes` 下的 `shell\Jobs.WindowsExtension.open-git-remote` 菜单键，不写 `HKLM`。适用对象由本包 `Extension.json` 的 `DirectoryOnly` 控制。

安装状态按功能独立读取：本包状态优先；缺少时才读取兼容总配置中的本项选择。安装或卸载只更新本项，其它功能、运行目录和备份保留。

## <span id="jobs-toc-heading-11" data-jobs-toc="v2">五、排查与验证 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

不能打开时，先确认目标位于 Git 工作树、已选择或补齐可用的网络仓库地址；多个 remote 时还须确认 fzf 可正常运行。需要登录的仓库仍由浏览器处理登录。

菜单未出现时，重新右键并检查 Windows 11 经典菜单入口，再查看本包安装日志。其他包的菜单状态与日志无需改动。

源码的语法、独立包结构和跨平台回归不能代替 Windows 真实桌面验收；应在 Windows 核对安装确认、菜单对象、中文特殊路径、依赖缺失分支以及只卸载本包后其他功能仍可用。普通验证不执行真实业务写操作。

管理安装 / 卸载时双击 `Manage.cmd`，它只通过 WScript 唤起 GUI，随后立即结束本次脚本；不在 CMD 中编译、安装或等待输入。也可直接双击 `Manage.vbs/Manage.vbs` 进入同一面板。每个选项显示等待、执行中、完成或失败，底部实时滚动标准输出和错误，可选中复制或点击“复制全部日志”；无可靠百分比时显示执行中，总体显示完成项数。运行期间等当前事务结束后关闭，完整管理日志位于系统临时目录 `JobsExtensionManager-<运行编号>.log`。


<!-- JOBS_SOURCE_SCRIPT_PACKAGES -->
**同名脚本包：** [Manage.vbs](./Manage.vbs/README.md)。源码路径与发布目录的 flat 资源名分开维护。
<!-- /JOBS_SOURCE_SCRIPT_PACKAGES -->

**键盘选择依赖：** 仅实际进入多项选择或最终执行确认时准备 fzf；健康路径、版本和真实选项探针通过就复用。缺失或损坏时沿当前流程调用当前用户 WinGet 安装／修复并刷新本进程 PATH；App Installer 缺失时仅打开一次官方界面并等待本流程复检，许可与系统权限由本人处理。网络失败持续重试至成功或 Ctrl+C；明确权限、磁盘、许可、版本阻塞停止。选择器不继承用户执行选项。↑／↓／Tab 导航，← 返回上一层，Esc／Ctrl+C 取消。未进入选择、单一可复用目标、只读检查和管理 GUI 不因此安装依赖。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
