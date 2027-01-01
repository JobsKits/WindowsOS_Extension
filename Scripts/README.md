# `Scripts`：组合安装入口与维护工具

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、文件用途速览](#script-purpose)
- [二、菜单安装、配置与卸载](#menu-entry)
  - [2.1、面板外观与后台运行](#%E9%9D%A2%E6%9D%BF%E5%A4%96%E8%A7%82%E4%B8%8E%E5%90%8E%E5%8F%B0%E8%BF%90%E8%A1%8C)
  - [2.2、部署、清理与停止](#%E9%83%A8%E7%BD%B2%E3%80%81%E6%B8%85%E7%90%86%E4%B8%8E%E5%81%9C%E6%AD%A2)
- [三、通用模板检查与同步](#template-sync)
- [四、本地动态目录与远端折叠目录](#toc-maintenance)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：110（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本目录保留组合入口转发、通用模板同步，以及 [**Markdown**](https://markdown.cn) 目录过滤器的兼容入口。首次使用先看[仓库总说明](../README.md)，安装菜单优先运行 [JobsExplorerManager.exe](../管理面板/JobsExplorerManager.exe)，也可使用根目录的 `.cmd` 轻量入口，唤起同一 GUI 后立即结束启动脚本；各项右键功能的业务实现位于对应包的 `Scripts/Action.psm1`。

## 一、<span id="script-purpose">文件用途速览</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[编程语言包](../【WindowsOS】编程语言开发辅助工具/README.md) 在 `Catalog.psm1` 按 `language-<语言>-<动作>` 展开。由面板按语言调整菜单顺序并保存到当前用户目录，后台按 `SelectionMode` 和去掉首个前缀的 `ActionIds` 增减子项。

| 文件 | 负责什么 | 如何使用 |
| --- | --- | --- |
| [Manage.ps1](../管理面板/Scripts/Manage.ps1/Manage.ps1) | 读取清单和安装状态，打开组合面板，按默认 `Manage` 面板选择的安装 / 卸载操作编排各独立包。 | 优先通过 `管理面板/JobsExplorerManager.exe` 启动；需要 Windows 图形桌面和 `STA` 进程，`-Preview` 只在面板日志显示选择而不部署。 |
| [ManagementWorker.ps1](../管理面板/Scripts/ManagementWorker.ps1/ManagementWorker.ps1) | 执行面板形成的逐包计划，流式输出日志和逐叶状态事件；单包失败后继续其它所选包，最后汇总结果。 | 内部隐藏后台入口，不直接双击；只调用选中包自己的安装器。 |
| [Catalog.psm1](../管理面板/Scripts/Catalog.psm1) | 按组合清单的 `Folder` 定位独立源码目录，校验总清单与各包身份，生成操作计划，再调用各包自己的安装模块。 | 内部模块，由 `Manage.ps1/Manage.ps1` 导入；不直接执行右键业务。 |
| [Installer.psm1](../管理面板/Scripts/Installer.psm1) | 按用途分组显示复选框，按字体与 DPI 测量全部计数、功能标题、状态及底部说明；宽度不足时减少列数或换行，保持文字完整且控件不重叠。功能内容可滚动，操作按钮始终可见，日志上沿可拖动调高；日志右键可复制 / 全选，支持 Ctrl+A / Ctrl+C。 | 界面与隐藏进程桥接模块；安装 / 卸载空选时禁用操作按钮与回车，点击后逐叶显示等待、执行中、成功、失败或未执行，实际注册仍由包安装器承担。 |
| [Sync-PackageInfrastructure.ps1](./Sync-PackageInfrastructure.ps1/Sync-PackageInfrastructure.ps1) | 对照 `../Infrastructure/` 核对各包内嵌的六份通用模板、[Git 体检模块](../Infrastructure/GitHealth.psm1)及其嵌套副本，以及各管理目录的 `Manage.cmd` / `Manage.vbs` 启动模板。 | 默认只检查；显式传入 `-Write` 才覆盖对应模板副本。 |
| [MarkdownToc.mjs](./MarkdownToc.mjs) | 提供目录过滤器的同源码兼容入口。 | 正式过滤器统一从 `../.jobs-markdown-toc/` 运行，按[目录维护说明](#toc-maintenance)操作。 |

安装、卸载、清理都按当前清单精确核对动作 ID。未知子项、大小写不符或已退役的 ID 会被拒绝。八个旧 Flutter 入口安装时转到统一包，并保留原有选择。旧包的卸载和清理保持独立。

总清单位于 [Extensions.json](../Extensions.json)，登记 42 个现行安装包，面板展开为 198 项可选功能，其中 Flutter 55 项、大前端 52 项、编程语言 52 项（依据 [Get-JobsSelectableFeatures](../管理面板/Scripts/Catalog.psm1)，2026-12-24）；磁盘保留的八个旧 Flutter 包不再各占一项面板入口；[Flutter SDK 安装/切换包](<../【WindowsOS】Flutter SDK 安装／切换（FVM）/README.md>) 同样只由面板编排，其工具链体检、fzf 选版与项目绑定在本包终端内进行。包内的 `Extension.json` 声明功能身份与菜单信息；`PackageInstaller.psm1` 承担本包部署、注册、备份和回滚；`Invoke.ps1` 是已安装菜单的运行入口。[Git 拉取包](<../【WindowsOS】拉取 Git 到最新/README.md>) 同样独立处理上游拉取、改动快照与冲突恢复。[Flutter 第三方依赖提取包](<../【WindowsOS】提取 Flutter 第三方依赖/README.md>) 通过本包健康 Dart 读取锁文件与解析记录，输出父目录空行默认系统桌面，不安装工具或自动获取依赖。[Flutter打包 包](../【WindowsOS】Flutter打包/README.md) 也独立编译 Flutter 根目录专属菜单，在 CMD 用 fzf 选择 Android / iOS / HarmonyOS 及 APK / AAB / HAP / APP；OpenHarmony 核对已有 ohos 平台、适配 SDK 和 DevEco 工具链，不自动安装或创建平台，Windows 选择 iOS 时提前停止。统一包另外提供[打包鸿蒙（HAP + APP）](../【WindowsOS】Flutter开发相关辅助工具/README.md#鸿蒙-hap--app-打包)独立叶，点击后检查鸿蒙适配，固定项目 FVM 与 release，一次生成并验证两种非空产物。组合面板保持打开，隐藏后台按清单逐包执行，底部实时追加标准输出 / 错误并支持复制；日志区上沿的分隔条可上下拖动，调节结果在当前窗口保留；上下限为功能行、操作按钮和日志工具栏留出空间。日志正文右键可“复制”或“全选”，也支持 Ctrl+A / Ctrl+C；全选仅针对当前可见缓冲区，完整输出使用“复制全部日志”。单包失败后继续其它所选包；已完成的包保持结果，失败包由自己的安装器回滚。

清单中的 `Folder` 保存一级中文目录名，`Id` 和 `Name` 继续标识安装身份。移动完整仓库时保留目录结构，重命名单个功能目录时同步核对清单、入口、测试和工作流。

[更新开发环境包](../【WindowsOS】更新开发环境（update）/README.md) 以 `environment-update` 接入安装面板。仅当前用户桌面背景注册，保留专用 `PackageInstaller.psm1` 及 `Invoke.ps1`。点击时先核实启用状态与当前发布路径，才在可见终端启动更新。

[新建Git本地仓并同步](../【WindowsOS】新建Git本地仓并同步/README.md) 以 `git-init` 独立注册单选文件夹和快捷方式菜单。原生入口只核对文件夹与本层 `.git`，首次提交、远端验证与推送均在新终端执行。

[🐙 仅创建GitHub远程仓库](../【WindowsOS】仅创建GitHub远程仓库/README.md)、[🚀 创建GitHub仓库并同步](../【WindowsOS】创建GitHub仓库并同步/README.md) 分别注册 `github-create` 与 `github-init-push`。[🧰 配置 Git 过滤器](<../【WindowsOS】配置 Git 过滤器/README.md>) 单独注册 `git-filter`，普通文件夹可预置。两项建仓菜单与 `git-init` 共用本层 `.git` 缺失判定。两项均使用已登录的 `gh` 创建公开仓库（public），安装时不访问 GitHub。

[仅push](<../【WindowsOS】仅push/README.md>) 以 `git-push` 独立注册目录和快捷方式菜单。本层有效工作树根才显示，查询和推送在单独的终端执行。

[加入父仓库](../【WindowsOS】加入父仓库/README.md) 以 `git-add-to-parent` 注册本层工作树根目录和对应快捷方式。经终端确认后登记子模块，无父仓库时默认取消。

[仅add](../【WindowsOS】仅add/README.md)、[add+commit](../【WindowsOS】add+commit/README.md) 和 [add+commit+push](../【WindowsOS】add+commit+push/README.md) 都从所选目录最近的工作树根执行 `git add -A -- .`。[commit+push](../【WindowsOS】commit+push/README.md) 保留原安装标识 `git-empty-commit-push`，仅提交当前暂存区。提交说明直接回车可留空，无暂存变更时允许空提交。两个提交并推送的操作会先检查目标，提交后另按回车才推送。优先使用上游，无上游时关联 `origin` 的同名分支。失败后回车仅重试推送。

[打开 Git 远程地址](<../【WindowsOS】打开 Git 远程地址/README.md>) 和 [复制 Git 远程地址](<../【WindowsOS】复制 Git 远程地址/README.md>) 遇到没有远端的工作树时会打开终端。粘贴地址可写入 `origin`。留空再按回车确认后，可通过已登录的 `gh` 创建公开空仓，默认仓库名取工作树根的目录名。核对创建回执并写入地址后继续原操作，不执行提交或推送。

`git-init`、`github-init-push`、`git-push`、`git-add-commit-push` 和 `git-empty-commit-push` 由各自的 `Action.psm1` 处理[推送后的打开确认](../README.md#git-open-after-push)。仅推送成功且实际推送地址能安全转换为唯一仓库网页时，另按一次回车才打开默认浏览器。此选择只对本次有效。五个包在[同步清单](./Sync-PackageInfrastructure.ps1/README.md)中保留各自的 `Invoke.ps1`，回答这一提示后不再重复等待回车。

[打开 README.md](<../【WindowsOS】打开 README.md/README.md>) 用原生处理器核对文件夹直属的文档。清单标识为 `open-readme`，本包安装器和面板词库随包保留。

[Mermaid 图导出包](<../【WindowsOS】导出 Mermaid 图/README.md>) 仅注册桌面空白与 `.md` 文件菜单。它使用独立安装器与可选路径入口，管理面板的十种语言资源和 [Installer.psm1](../管理面板/Scripts/Installer.psm1) 一致。同步基础设施时保留这三项覆盖。

[磁盘空间描述包](../【WindowsOS】磁盘剩余空间/README.md) 从 `disk-space-info` 映射到 `JobsDiskSpaceInfo`，统一向文件、文件夹、磁盘、目录背景和桌面背景的经典菜单注册动态容量行。菜单打开时汇总本机可读写挂载卷，GUID 去重、百分比两位小数；点击才定位本包自包含 Clean.ps1，在独立终端先分组选择、复核范围并确认后执行；不注册静态 shell 命令。Windows 10 1809+ 的实际容量 API 失败时显示不可用。安装仍经总面板或独立包确认，缺少 MSVC / Windows SDK 时停止注册。

[Flutter 项目体检包](<../【WindowsOS】Flutter 项目体检/README.md>)与[Flutter 代码生成包](<../【WindowsOS】Flutter 自动化生产代码/README.md>)同样独立构建根目录动态菜单；前者只运行版本与 doctor，后者经确认执行 pub get 和已配置的生成器。二者各自的 `Scripts/Check.ps1 -Target` 只读打印计划，不调用 SDK；FVM 已声明但项目 SDK 缺失时停止。

[Git 动态代理包](<../【WindowsOS】配置 Git 动态代理/README.md>)采用独立 DesktopBackground 静态注册，仅系统桌面背景显示；其 PackageInstaller.psm1 是通用模板明确覆盖项。菜单安装与卸载不触发 Git 环境修改；用户点击后在本包终端确认安装、C 检查或 R 恢复，动态运行态与菜单发布目录分开保存。

[新建 Harmony 模拟器包](<../【WindowsOS】新建 Harmony 模拟器/README.md>) 是独立的 Windows x64 桌面空白原生 handler，复用已安装的 [**DevEco Studio / Command Line Tools**](https://developer.huawei.com/consumer/cn/deveco-studio/)；终端选择本机已下载镜像并创建新实例，创建后可选择启动。缺工具或镜像时给出官方准备方式后停止，不自动下载、安装或接受许可；独立 `Run.cmd` 与菜单使用相同新建流程。

[Android 模拟器检测与修复包](<../【WindowsOS】Android 模拟器检测与修复/README.md>)同样采用独立桌面空白原生 handler；安装只注册菜单，点击后在可见终端诊断与修复已启动模拟器的安装空间。应用卸载和容量配置变更分别要求精确 `YES`；卸载会删除对应应用数据，不执行 Wipe Data；卸载菜单保留 AVD、备份与日志。

[单文件内容查看包](../【WindowsOS】用终端查看文件内容/README.md) 从 `file-content-viewer` 映射到 `JobsFileContentViewer`，原生桥接严格单选普通文件，新可见 PowerShell 运行本包 `FileViewer.ps1`；默认超过 1 MiB 前询问精确 `YES`，环境变量 `JOBS_FILE_VIEWER_MAX_BYTES` 可调，正文只显示在终端。

[脚本快捷入口包](../【WindowsOS】创建脚本快捷入口…/README.md) 从 `command-shortcut-create` 映射到 `JobsCommandShortcutCreator`。原生目录 handler 只对 `.cmd` / `.bat` / `.ps1` 同名普通脚本包显示菜单；GUI 确认名称后在同级排他写入相对路径转发脚本并定位，取消不写入，不执行源脚本或改写包内 README。包内 `PackageInstaller.psm1` 独立维护 Directory handler 与 CLSID 两项注册，总面板仅编排所选本包；标题和说明随全部面板镜像提供十语言，业务窗口提供三种主题。

[文件指纹包](<../【WindowsOS】查看文件指纹 Hash（SHA-256）/README.md>) 从 `file-hash` 映射到 `JobsFileHasher`，只接受一个普通文件；新 STA PowerShell 控制台流式计算 SHA-256，显示后复制 64 位纯摘要。读取或目标验证失败不更新剪贴板，复制失败保留终端摘要。`➕ 授予执行权限` / `➖ 移除执行权限` 继续使用原独立权限包，放开任意普通 NTFS 单文件，明确修改当前用户 ExecuteFile ACL，不将 Windows 表述为 POSIX chmod。

## 二、<span id="menu-entry">菜单安装、配置与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

运行根目录 [【Windows】🧩管理资源管理器扩展.cmd](../【Windows】🧩管理资源管理器扩展.cmd)。同一窗口上方选择安装 / 更新或卸载，默认空选；切换安装 / 更新与卸载保留原勾选；卸载时未安装项置灰并排除执行，切回安装仍保留选择。分组和底部均可全选 / 全不选，空选、取消、关闭不执行。Flutter 展开 38 个叶动作，卸载按已安装白名单减去所选动作，最后一项移除时注销包；其它动作保留。

勾选后点击安装 / 更新或卸载即在同一面板后台执行，不再要求终端回车或 YES。每包独立备份和回滚，单包失败后继续其它所选包并汇总各项结果；全局运行条件或管理计划无效时停止。独立功能目录使用 `Manage.cmd` 唤起同一面板后立即结束启动脚本，也可直接使用 `Manage.vbs`，不依赖总调度；每包携带同字节 `SelectionPanel.psm1` 和 `ManagementWorker.ps1/ManagementWorker.ps1`。总进度按已处理项 / 本次所选项显示计数和百分比；成功、未安装无需卸载与失败计入已处理，等待中、执行中和未执行项不计入；“未安装，无需卸载”单独显示且不算成功，最终分别汇总成功、无需卸载、失败与未执行数量。100% 仅表示本轮全部处理完毕。安装 / 更新、卸载和独立清理分别计时，只在当前面板会话内保留。首次执行前隐藏用时。点击执行时只重置当前操作的计时，后台任务全部结束或启动失败时停止计时，显示对应的总用时。安装成功显示绿色“✅ 安装成功”。

失败项显示红色“失败，见日志”，点击后新开 PowerShell 窗口，用 `Get-Content -LiteralPath` 只读显示本次完整会话日志；提示包含实际日志位置。其它状态不可点击，日志缺失、不可读或终端无法启动时在面板显示具体原因；不影响当前后台任务，也不执行日志正文。

清单枚举保留不可用包的诊断，不预先要求未选包源码完整；选中执行时再次核对包身份和安装器。

需要 Windows 10 / 11 图形桌面、系统 Windows PowerShell 5.1 Desktop、STA 与系统 .NET。在本目录可运行：

```powershell
powershell.exe `
  -NoLogo `
  -NoProfile `
  -STA `
  -ExecutionPolicy Bypass `
  -File Manage.ps1\Manage.ps1 `
  -Mode Manage `
  -Preview
```

去掉 `-Preview` 才进入执行确认；预览只在底部日志显示选择，不写状态或注册表。内部兼容 `Install / Configure / Uninstall` 模式，`Configure` 空选可形成全卸载计划，同样由面板操作按钮确认后执行。状态、日志、版本和注册表备份按包保存在当前用户本地应用数据的 `Jobs\WindowsExtension\extensions\<功能ID>` 中；卸载保留这些数据，详见[平台安装章节](../README.md#installation)。

### 2.1、<span id="面板外观与后台运行">面板外观与后台运行</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**面板外观与语言：** 总面板和独立功能面板右上角均可选择“黑夜 / 白天 / 跟随系统 / 液态玻璃”以及“简体中文 / 繁體中文 / བོད་ཡིག / English / 日本語 / Français / Español / Deutsch / Русский / 한국어 / 跟随系统”，默认均跟随系统，切换立即生效并保留当前勾选、任务和日志。主题和语言按钮使用紧凑宽度、文字居中，展开列表显示完整选项；标签与下拉按控件实际高度对齐并垂直居中；窄窗或长文案放不下时，工具组移至标题下一行并保持右对齐；极窄窗口将主题、语言分两行，下拉控件右边缘对齐。选择保存在当前用户的 `%LOCALAPPDATA%\Jobs\WindowsExtension\panel-preferences.json`，下次打开自动恢复；保存失败在面板显示原因。跟随系统每秒检查应用主题和当前用户显示语言，繁体中文界面使用繁体、其它中文使用简体，其余已支持语种按系统语言匹配，未支持语言回退英文；Windows 显示语言通常须重新登录才生效。切换涵盖面板正文、功能说明、状态与动态计数、操作提示和辅助名称；藏文优先使用已安装 Microsoft Himalaya / Noto Sans Tibetan，日韩使用对应系统字体，缺失时回退。语言名称始终显示自称，图标、功能名和状态列独立，长文字换行；切换只影响管理面板，已安装右键菜单标题及后台工具的原始日志保持各自语言。共享完整译文以 `管理面板/Scripts/ManagerPanelTranslations.json` 为编辑来源，发布时内嵌到同源面板模块，独立包无需访问兄弟目录或联网翻译。

“跟随系统”和“液态玻璃”随系统明暗变化，“白天”和“黑夜”固定外观。面板将液态玻璃记为 `glass`。在兼容的 [**Windows 11**](https://www.microsoft.com/windows/windows-11) 上，面板向桌面窗口管理器（`DWM`）请求 `Desktop Acrylic` 材质。关闭透明效果、开启高对比度或系统不支持该材质时，面板改用不透明背景。日志区沿用明暗两套配色。

**任务用时**　右上角以绿色大号数字显示用时，每秒刷新。计时从 `0` 开始，不足一分钟只显示秒，如 `9`。满一分钟显示分秒，如 `1:05`、`31:29`。满一小时显示时分秒，如 `1:00:05`，超过一天仍累计小时，如 `25:01:01`。窄窗自动调整布局。底部显示进度和结果，不重复显示用时。详见[计时与液态玻璃主题的实现及验证](../../.项目相关报告/管理面板日志资产盘点.md#panel-elapsed-glass)。

**功能搜索与分组**　有多个功能时可在右上角输入标题的一部分，按文字包含关系查找，英文字母不区分大小写。下拉列表距搜索框底部 10 个逻辑像素，随显示缩放，与搜索框等宽且左右对齐。命中片段在下拉及原功能标题中以黄底标出，重名结果在下拉中标出所在分组。点击结果或用方向键与回车定位原行，勾选保持原样。搜索框内按 Esc 收起列表，再按 Esc 清空搜索。蓝色分组标题与卡片等宽。点击组头或复选框切换本组时，通用工具的文件夹开合，Flutter 开发辅助蝴蝶和鸿蒙鸟扇翅，RN 标志和 Web 地球旋转。动效遵循 Windows 动画设置。右侧六点手柄用于拖动排序。搜索文字随本次窗口使用，拖动顺序沿用现有偏好记录。

**日志配色与滚动：** 日志使用独立的白天／黑夜背景、正文和错误／警告／成功／信息配色，ANSI 前景色按当前底色提高对比度；“跟随系统”和“液态玻璃”均按系统明暗采用对应配色。切换主题重配已有日志颜色，保留正文、选区和阅读位置。 Windows 高对比度开启、关闭或系统色变化时，已有日志和新输出同步采用对应底色与正文色，现有外观轮询同步面板。鼠标滚轮、触摸板、滚动条、方向／翻页键及选择正文暂停“自动滚动”，重新勾选才恢复追尾；后台继续接收日志。右键复制与 Ctrl+C 仅复制纯文本，可见区超过 100 万字符保留最后 70 万，原“复制全部日志”读取本次完整纯文本文件。追尾开关和阅读位置只保留当前窗口，不另存偏好。 日志文件仍为 `%TEMP%\JobsExtensionManager-<运行编号>.log`；过滤 ANSI 控制码，不执行 OSC、超链接或剪贴板控制。格式与追加隔离验证见[日志回归](../Tests/PanelLog.Tests.ps1/README.md)，Windows 原生控件、硬件滚动及系统主题实机仍需验收。

**重复打开管理面板**　CMD、VBS 和 PowerShell 使用当前用户的同一面板身份，总面板与独立包可各自打开一份。重复启动会恢复原窗口，保留勾选、任务和日志。

**关闭与系统托盘：** 安装／卸载／构建清理进行中，点击窗口关闭、按 Esc 或使用底部关闭入口都直接退到系统托盘，后台任务和日志继续运行，不弹询问。任务完成后仍驻留，双击通知图标或选择“显示管理面板”恢复同一窗口、勾选与日志；托盘菜单显示当前状态。只有空闲关闭才询问“退到系统托盘／完全退出”，回车默认托盘，Esc 或“保留窗口”取消关闭选择；托盘的“完全退出”在任务中禁用并说明原因，执行出口再次检查任务，不能中途终止工作进程。真正退出才释放通知图标、菜单及计时器；托盘不可用时保留可见窗口。关闭选择不记忆，下次空闲关闭仍询问；托盘和隐藏状态仅属于本次进程。图标复用当前管理窗口的应用图标，无额外下载。 隔离验证见[托盘生命周期回归](../Tests/PanelTray.Tests.ps1/README.md)。

**整行选择：** 点击复选框、图标、功能文字、普通状态区或该功能行空白，仅切换该项一次，保留原 Tab／Space 复选框操作及勾选事件。任务执行中及不可用项禁止切换；失败日志链接和独立按钮优先执行自身动作，不连带勾选。组标题拖动、分组按钮和组尾空白不算功能行；移动、离开、滚动或触控滑动会取消本次点击候选，不接管原生滚动。选择本身不执行安装、卸载或清理，原默认空选、主题／语言切换保留勾选及持久化规则不变。 验证及原生边界见[整行选择回归](../Tests/PanelRowSelection.Tests.ps1/README.md)。

### 2.2、<span id="部署、清理与停止">部署、清理与停止</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**两种部署路线：** 源码管理面板默认使用“默认程序安装位置”，运行文件仍位于 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\<功能ID>`。也可切换到“本地临时构建目录”，运行文件位于 `<功能包>\work\WindowsExtension\extensions\<功能ID>`；移走或清除该运行目录会使菜单失效。已部署副本的管理入口固定到自身真实路线，切换路线请从源码管理入口操作。菜单命令与 `deployment.json` 按当前路线定位配置，不依赖面板环境变量；提交失败恢复两侧状态。

**构建产物清理：** 安装位置选择与显示中的自动清理复选框排在同一行，垂直居中、间隔统一；红色“🧹 清除构建产物”按钮位于底部主按钮右侧。英文或窄窗空间不足时，该行可水平滚动，文字保持完整，不拆成两行。仅默认安装位置路线显示默认关闭的“安装成功后清除此轮构建产物”和红底白字的“🧹 清除构建产物”独立按钮。自动清理仅处理本次成功安装产生的编译 GUID 子目录；独立按钮按当前选择清理本包 `work\JobsExtensionBuild` 专用编译工作区，不需要重新安装。临时路线隐藏清理控件。清理验证运行文件、标记与路径边界并持有事务锁，保留已经安装的 `.exe`、`.dll`、`.cmd`、`.ps1`、配置和注册表；自动清理失败明确显示“安装成功，清理失败”，独立清理失败正常报错。

**卸载与清理**　使用默认程序安装位置时，卸载中可点「🧹 清除构建产物」。清理中可切换到「卸载所选功能」再点「卸载所选」。仅切换不会提交。每次只排一个后续操作，按本次已选范围执行，排队后显示「等待中」。前一项成功且日志读完后才启动下一项，两次操作分开计时，结果写入同一日志。卸载只涉及原选择中仍已安装的项目。前一项失败或卸载目标全部失效时，日志会标明「未执行」。期间禁止安装、重复提交和切换安装位置。

**停止安装：** 安装进行中原按钮变为“停止安装”。点击只写停止请求，等待当前包事务完整结束，再把后续包标记为“未执行”；不强杀安装器、编译进程或资源管理器，未执行项不计失败或完成百分比。完成后可在同一面板继续清理、重试或关闭。

面板偏好与十语言资源的隔离验证见[主题与语言回归](../Tests/PanelPreferences.Tests.ps1/README.md)；该入口只写临时偏好，不修改真实用户设置。

**卸载结果：** 当前所选部署路线未启用时，显示“未安装，无需卸载”，计入已处理并单列“无需卸载 N”，不报告卸载成功、不创建空备份，也不撤销另一部署路线的菜单或运行文件。读取状态失败、归属不明、登记或配置写入失败仍报告失败并返回非零；注册表与配置事务按原规则回滚，失败不阻止继续处理其它所选包。无需卸载仅接受对应包卸载操作的显式结果，安装或其它包不能借此冒充完成。 验证见[卸载结果隔离回归](../Tests/UninstallResults.Tests.ps1/README.md)。

## 三、<span id="template-sync">通用模板检查与同步</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

维护模板位于 `../Infrastructure/`。六份 PowerShell 同步范围为 `Common.psm1`、`Invoke.ps1`、`Manage.ps1/Manage.ps1`、`PackageInstaller.psm1`、`SelectionPanel.psm1`、`ManagementWorker.ps1/ManagementWorker.ps1`，目标为总清单登记的各包 `Scripts/` 副本；同时核对所有管理目录（包括旧 Flutter 包）根层的 `Manage.cmd` / `Manage.vbs` 启动模板，不会覆盖 `Action.psm1`、`Extension.json` 或功能业务配置。“用 Sourcetree 打开”已从 `Extensions.json` 移除；`【WindowsOS】用 Sourcetree 打开/` 只保留旧安装卸载与兼容源码，其原生菜单不再插入叶子。原生 Flutter、Android / Harmony 模拟器、单文件权限 / 内容查看和 Sourcetree 打开包声明仅覆盖 `PackageInstaller.psm1`，同步器对这项明确白名单跳过；本包原生构建与 COM 安装事务独立维护。各包运行时使用自己内嵌的副本，不依赖模板目录。

在本目录只读检查，一致时输出成功信息，发现差异时返回失败：

```powershell
powershell.exe `
  -NoProfile `
  -ExecutionPolicy Bypass `
  -File Sync-PackageInfrastructure.ps1\Sync-PackageInfrastructure.ps1
```

确认模板是预期版本后，显式写入各包副本：

```powershell
powershell.exe `
  -NoProfile `
  -ExecutionPolicy Bypass `
  -File Sync-PackageInfrastructure.ps1\Sync-PackageInfrastructure.ps1 `
  -Write
```

`-Write` 会覆盖上述六类中未声明合法白名单的副本，执行前先保存包内需要保留的修改。打开和复制 Git 远程地址两个包只将 `Invoke.ps1` 登记为专用入口，通过 `-SelectRemote` 处理无远端时的终端引导，打开操作也保留多远端选择；同步器同时核对包 ID、名称及精确覆盖名单，其它模板仍须一致。同步完成后运行[仓库回归](../README.md#verification)，检查模板一致性及各包行为。

## 四、<span id="toc-maintenance">本地动态目录与远端折叠目录</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

使用 [**Typora**](https://typora.io/) 时，本地文档保留 `[toc]`；安装 [**Git clean / smudge 过滤器**](https://git-scm.com/docs/gitattributes#_filter)后，整文件暂存自动生成默认收起的目录，检出时恢复本地标签。处理范围由 [manifest.json](../.jobs-markdown-toc/manifest.json) 精确登记，路径均相对仓库根；新增或移动文档须先确认有效标签，增量更新清单和根 `.gitattributes` 精确路径，再运行 `install` 与 `verify`。直接推送旧提交不会刷新目录。

过滤器维护需要 [**Node.js**](https://nodejs.org) `20` 或更新版本及 Git，不依赖第三方 npm 包。这套依赖用于文档维护；Windows 组合安装面板本身不需要 Node.js。个别右键功能的 Node.js 依赖按其包说明单独检查。

下列命令从本 `Scripts/` 目录运行；新克隆先安装一次，换机或 Node.js 可执行文件位置变化后重新安装：

```shell
node ../.jobs-markdown-toc/MarkdownToc.mjs install
node ../.jobs-markdown-toc/MarkdownToc.mjs status
```

仓库首次接入时，先在 [**Sourcetree**](https://www.sourcetreeapp.com/) 审查差异，按[首次提交步骤](../.jobs-markdown-toc/README.md#first-adoption)整文件暂存清单内全部文档，同时纳入 `.gitattributes`、完整工具目录及实际改动的兼容脚本、测试或 CI 文件，再运行全清单 `check`。这些操作由用户正常暂存完成，工具不自动暂存。已接入仓库的新克隆安装后，日常只需整文件暂存改过的受控文档。

| 命令 | 读取与写入边界 |
| --- | --- |
| `install` | 预检清单文档与属性，只安装本仓 local 过滤器配置，并将本工具发布块恢复为本地标签。 |
| `verify` | 只读核对清单工作区文档的转换往返与幂等性。 |
| `check` | 校验清单文档的**原始暂存区内容**，检查目录是否对应已暂存正文。缺失、未暂存或过期时报告失败。 |
| `preview [相对文档路径]` | 将指定清单文档的发布版输出到标准输出；参数仍相对仓库根，不相对当前终端目录。 |
| `uninstall` | 配置未被外部改动时恢复安装前配置，工作区保留生成目录；之后目录不再自动更新。 |

日常保存文档后，在自己的 Git 客户端将**改过的受控文档整文件暂存**，再执行检查；新增文档时还需暂存对应清单与属性改动。部分行或区块暂存、网页直接改标题、未安装过滤器的环境，都可能使提交中的目录过期。

```shell
node ../.jobs-markdown-toc/MarkdownToc.mjs verify
node ../.jobs-markdown-toc/MarkdownToc.mjs check
node ../.jobs-markdown-toc/MarkdownToc.mjs preview Scripts/README.md
```

停用目录转换使用下列命令；它与根管理入口的菜单卸载是两个独立操作：

```shell
node ../.jobs-markdown-toc/MarkdownToc.mjs uninstall
```

过滤器的安装、验证、预览与卸载均不暂存文件、不创建提交、不推送，也不改全局 Git 配置或 hooks。恢复记录位于本仓实际 Git 元数据目录的 `jobs-markdown-toc.json`；终端报告配置与错误，`preview` 的标准输出只有发布版文档。发布块、标题锚点的生成和还原属于同一受控转换，不能手工删除其中一半。

隔离回归位于 [MarkdownToc.Tests.mjs](../Tests/MarkdownToc.Tests.mjs/MarkdownToc.Tests.mjs)。网页折叠语法见 [**GitHub 官方说明**](https://docs.github.com/en/get-started/writing-on-github/working-with-advanced-formatting/organizing-information-with-collapsed-sections)与 [**GitLab 官方说明**](https://docs.gitlab.com/user/markdown/#collapsible-section)；[**Gitee**](https://gitee.com)及自建服务须以各自实际渲染效果验收，不能用本地预览代替远端验证。



<!-- JOBS_TERMINAL_STYLE_V1:BEGIN -->

> Windows 终端配色保护：支持完整颜色查询的交互控制台会先保存当前会话默认前景、背景与16色色表，再临时使用黑底白字和统一强调色；正常结束、业务失败及可捕获中断后恢复。用户运行中自行改动的颜色保留并提示，不修改用户主题、共享 Profile、注册表或全局策略。快照不包含进入前任意叠加的临时文字样式。非控制台、重定向、`NO_COLOR`、Sourcetree 及无法可靠保存／恢复颜色的环境保持原状态或降级为纯文本。

> 强制结束进程或终端崩溃无法保证自动恢复。恢复失败时保留并提示本轮 `%TEMP%\JobsTerminalStyle-<PID>-*.ps1` 恢复脚本，需在原控制台核对后运行；不要通过重置用户配置恢复。`-ExecutionPolicy Bypass` 如被入口使用，仅作用于本次子进程，不持久修改策略。

> 验证范围：已完成 PowerShell 语法、参数／退出与隔离生命周期核验；Windows 原生控制台的显示、按键与 `Ctrl+C` 实机验证尚未完成。

<!-- JOBS_TERMINAL_STYLE_V1:END -->

**面板标题与对齐：** 主标题为“自定义Explorer右键菜单”；原有图标和功能名分别放入固定图标列、文字列，逐行对齐，长文字按可用空间换行。点击复选框、图标、文字、普通状态区和行内空白均仅切换对应项一次，失败日志链接保留原动作，主题及语言切换继续保留窗口、勾选与运行状态。未安装项在卸载操作下保留勾选但禁用，不进入卸载计划；本人全不选仍可清空选择。

**卡片布局：** 默认 Flutter 分组放右侧，其余功能放左侧。按住分组标题拖动，可在蓝色插入线处松开，同列排序或跨列移动；高卡片可在标题上半区之前、下半区之后插入，无需滚到卡片底部。拖到列表边缘会继续滚动。布局按面板范围自动保存，窄屏折为一列，切换操作、语言或执行任务时均保留勾选与状态。红色“清除构建产物”入口在安装／更新和卸载主按钮右侧；自动清理复选框紧邻部署位置选择。


<!-- JOBS_SOURCE_SCRIPT_PACKAGES -->
**同名脚本包：** [Manage.ps1](../管理面板/Scripts/Manage.ps1/README.md)、[ManagementWorker.ps1](../管理面板/Scripts/ManagementWorker.ps1/README.md)、[Sync-PackageInfrastructure.ps1](./Sync-PackageInfrastructure.ps1/README.md)。源码路径与发布目录的 flat 资源名分开维护。
<!-- /JOBS_SOURCE_SCRIPT_PACKAGES -->

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>

[构建产物清理包](../【WindowsOS】清理构建产物/README.md)以 `clean-build-artifacts` 登记，沿用单功能安装器和文件夹菜单；运行时识别 Flutter、Android 或 OpenHarmony 工程，仅清理 Android 和 OpenHarmony 构建产物。总面板安装或卸载该包均不会执行清理。

[Harmony 模拟器检测与修复](<../【WindowsOS】Harmony 模拟器检测与修复/README.md>)、[运行授权](../【WindowsOS】授予执行权限/README.md)与[解除运行授权](../【WindowsOS】移除执行权限/README.md)同样按独立包编排；前者仅桌面空白，后两者仅普通单文件。安装和卸载不会重启实例或修改目标权限。
