# `WindowsOS@Extension`

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、功能对照](#features)
  - [1.1、开发与文件工具](#%E5%BC%80%E5%8F%91%E4%B8%8E%E6%96%87%E4%BB%B6%E5%B7%A5%E5%85%B7)
  - [1.2、系统与工具链支持范围](#%E7%B3%BB%E7%BB%9F%E4%B8%8E%E5%B7%A5%E5%85%B7%E9%93%BE%E6%94%AF%E6%8C%81%E8%8C%83%E5%9B%B4)
  - [1.3、右键操作与结果](#%E5%8F%B3%E9%94%AE%E6%93%8D%E4%BD%9C%E4%B8%8E%E7%BB%93%E6%9E%9C)
- [二、安装、配置与卸载](#installation)
  - [【Windows】🧩管理资源管理器扩展.cmd](#install)
  - [2.2、面板外观与操作](#%E9%9D%A2%E6%9D%BF%E5%A4%96%E8%A7%82%E4%B8%8E%E6%93%8D%E4%BD%9C)
  - [2.3、安装位置、卸载与清理](#%E5%AE%89%E8%A3%85%E4%BD%8D%E7%BD%AE%E3%80%81%E5%8D%B8%E8%BD%BD%E4%B8%8E%E6%B8%85%E7%90%86)
- [三、目录结构与安装状态](#structure)
  - [Sync-PackageInfrastructure.ps1](#sync-package-infrastructure)
- [四、命令执行与失败处理](#behavior)
- [五、验证与验收](#verification)
- [六、README 自动折叠目录](#markdown-toc)
  - [MarkdownToc.mjs 兼容入口](#markdown-toc-tool)
- [七、项目统计与复核口径](#project-statistics)
  - [7.1、工具链与锁文件](#jobs-toc-heading-17)
  - [7.2、源码与部署管理](#jobs-toc-heading-18)
  - [7.3、界面、功能与后端规模](#jobs-toc-heading-19)
  - [7.4、模块依赖与核心流程](#jobs-toc-heading-20)
  - [7.5、功能实现清单](#jobs-toc-heading-21)
  - [7.6、业务代码占比](#jobs-toc-heading-22)
- [八、直接依赖与风险](#direct-dependencies)
- [九、运行环境与常见问题补充](#runtime-environments)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：591（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

**Windows Git 体检**　依赖 Git 的右键业务在首次读取仓库或准备工具链前运行[随包模块](./Infrastructure/GitHealth.psm1)，部分仓库探测早于提交或推送确认。对照 [**Git for Windows**](https://github.com/git-for-windows/git/releases/latest) 官方最新稳定版，缺失或不可运行时安装，旧版升级，较新版不降级。校验安装器长度及 SHA-256，安装可能请求授权。复检当前进程的 `git.exe` 后继续。无法联网查版时，已有可用版本会告警后沿用，其余情况停止依赖 Git 的操作。仅展开菜单、部署菜单、检查或恢复动态代理不会触发安装。旧菜单需从管理面板重新安装或更新。

[**WindowsOS_Extension 官网**](https://jobskits.github.io/WindowsOS_Extension/) · [本地打开官网](./.官网/index.html)

**项目定位：** 面向 Windows 开发人员的独立右键功能包集合。

**最低支持系统：Windows 10 64 位（x64）。** 这是当前最低支持目标；具体最低 build 尚未锁定，完整实机兼容性仍待验证。最低基线不等于所有功能已经实测通过。

## 一、<span id="features">功能对照</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

为 [**Windows**](https://www.microsoft.com/windows) 开发人员提供资源管理器右键菜单，与同级 [`MacOS@Extension`](../MacOS@Extension/README.md) 对齐日常开发操作。一级目录使用 `【WindowsOS】` 加安装面板中文名，省略装饰图标，斜线写作 `／`。清单的 `Folder` 用于查找源码，`Name` 和 `Id` 保持安装身份。当前保留 **52 个功能源码目录**，含八个旧 Flutter 包及已退役的 Sourcetree 源码。根清单登记 **43 个现行安装包**，总面板提供 **199 个可选项**，其中 Flutter 55 项、大前端 52 项、编程语言 52 项（2026-12-28 按源码目录、[`Extensions.json`](./Extensions.json) 和 [Get-JobsSelectableFeatures](./管理面板/Scripts/Catalog.psm1) 实测）。现行包各自包含源码、安装、卸载和运行模块，可以只复制其中一个包使用。使用系统自带的 [**Windows PowerShell**](https://learn.microsoft.com/powershell/scripting/windows-powershell/overview) `5.1`，不需要管理员权限；Flutter 运行、打包、环境诊断、代码生成、Android / Harmony 模拟器、单文件运行权限 / 内容查看、新建Git本地仓并同步、仅创建GitHub远程仓库、创建GitHub仓库并同步、配置 Git 过滤器、仅add、add+commit、add+commit+push、commit+push、仅push、打开 README.md、打开项目官网、文件分卷、脚本快捷入口、编程语言开发辅助工具、磁盘空间描述、隐藏文件及 Android Studio / VSCode 菜单安装时需要现有 MSVC / Windows SDK 编译原生桥接，其它包直接部署脚本。



导航：[Windows 兼容范围](#windows-compatibility) · [仓库关联](#repository-link) · [功能对照](#features) · [安装配置](#installation) · [目录结构](#structure) · [运行边界](#behavior) · [验证](#verification)

| 功能源码目录（含旧兼容包） | 右键功能与行为 |
| --- | --- |
| [【WindowsOS】磁盘剩余空间](./【WindowsOS】磁盘剩余空间/README.md) | 💽 磁盘空间与终端清理入口。实时汇总去重后的总余量、总容量和两位小数百分比。点击打开独立清理终端，支持 Android 模拟器缓存与鸿蒙模拟器日志，逐组选择并确认范围后才清理。 |
| [【WindowsOS】Flutter开发相关辅助工具](./【WindowsOS】Flutter开发相关辅助工具/README.md) | 现行统一 Flutter 开发辅助入口；下列八个旧 Flutter 包保留源码，安装入口转交本包，旧动作由统一子菜单承接。 |
| [【WindowsOS】编程语言开发辅助工具](./【WindowsOS】编程语言开发辅助工具/README.md) | 仅在对应工程根目录显示语言动作，支持逐项启停、体检和组内排序。 |
| [【WindowsOS】前端开发相关辅助工具](./【WindowsOS】前端开发相关辅助工具/README.md) | 选中单个前端工程根目录后显示对应开发工具子菜单。RN 工程可在同层一键配置，鸿蒙工程可打开 DevEco Studio。 |
| [【WindowsOS】打开 Git 远程地址](<./【WindowsOS】打开 Git 远程地址/README.md>) | 打开 Git 远程地址；文件、文件夹及背景目录，无远端时引导粘贴或创建公开仓库。一个 remote 直接打开，多个 remote 在可见 PowerShell 中按空回车后用 fzf 选择后打开网页。 |
| [【WindowsOS】复制 Git 远程地址](<./【WindowsOS】复制 Git 远程地址/README.md>) | 复制 Git 远程地址。没有远端时先引导绑定。复制原始 remote，包括 SSH 协议与 `.git` 后缀，不把复制结果改成网页地址。 |
| [【WindowsOS】复制绝对路径](./【WindowsOS】复制绝对路径/README.md) | 复制绝对路径；单个文件、文件夹、磁盘根目录或当前背景目录。 |
| [【WindowsOS】显示 ／ 隐藏文件](<./【WindowsOS】显示 ／ 隐藏文件/README.md>) | 仅系统桌面空白显示“👁️ 显示文件”或“🙈 隐藏文件”；按当前用户 `Hidden` 状态显示下一动作，点击按标题固定的 Show / Hide 目标幂等写入并通知刷新，读取失败显示状态不可用并置灰。 |
| [【WindowsOS】用 Visual Studio 打开项目](<./【WindowsOS】用 Visual Studio 打开项目/README.md>) | 用 [**Visual Studio**](https://visualstudio.microsoft.com/) 打开项目；优先当前层 `.sln` / `.slnx`，其次项目文件，多个候选时明确选择。 |
| [【WindowsOS】用 VSCode 打开项目](<./【WindowsOS】用 VSCode 打开项目/README.md>) | 用 [**Visual Studio Code**](https://code.visualstudio.com) 打开非空且非 iOS 工程的普通目录；Flutter 根目录可用，不将文件转换为父目录。 |
| [【WindowsOS】用 Android Studio 打开项目](<./【WindowsOS】用 Android Studio 打开项目/README.md>) | 用 [**Android Studio**](https://developer.android.com/studio?hl=zh-c) 仅打开非空原生 Android 或有效 Flutter（官方 / OpenHarmony）项目根目录。 |
| [【WindowsOS】用终端打开](./【WindowsOS】用终端打开/README.md) | 用终端打开；优先 [**Windows Terminal**](https://learn.microsoft.com/windows/terminal/)，未安装时回退系统 PowerShell，工作目录为所选目录或文件父目录。 |
| [【WindowsOS】用终端查看文件内容](./【WindowsOS】用终端查看文件内容/README.md) | 📄 用终端查看文件内容；原生单文件菜单，默认超过 1 MiB 先询问 YES，环境变量 `JOBS_FILE_VIEWER_MAX_BYTES` 可调整阈值，疑似二进制 / 未知编码另行确认，正文不入日志。 |
| [【WindowsOS】打开 README.md](<./【WindowsOS】打开 README.md/README.md>) | 📖 打开 README.md。支持文件夹、文件夹快捷方式与目录空白处，不搜索子目录。 |
| [【WindowsOS】打开项目官网](./【WindowsOS】打开项目官网/README.md) | 🏠 打开项目官网。文件夹直属 `官网` 或 `.官网` 时显示，默认打开本地首页，可选择 GitHub Pages。 |
| [【WindowsOS】导出 Mermaid 图](<./【WindowsOS】导出 Mermaid 图/README.md>) | 🧜 导出 Mermaid 图。只在系统桌面和 Markdown 文档菜单出现，按图生成 SVG、PNG 或单页 PDF。 |
| [【WindowsOS】创建脚本快捷入口…](./【WindowsOS】创建脚本快捷入口…/README.md) | 创建脚本快捷入口；`.cmd` / `.bat` / `.ps1` 同名脚本包右键，确认后创建同级相对路径转发脚本，不执行源脚本、不覆盖已有对象。 |
| [【WindowsOS】查看文件指纹 Hash（SHA-256）](<./【WindowsOS】查看文件指纹 Hash（SHA-256）/README.md>) | 🔎 查看文件指纹 Hash（SHA-256）；任意单普通文件、新终端显示并复制纯摘要，不修改或执行文件。 |
| [【WindowsOS】永久删除（不进回收站）](./【WindowsOS】永久删除（不进回收站）/README.md) | 永久删除（不进回收站）；二次框左红确认、右蓝取消，默认取消。 |
| [【WindowsOS】隐藏 ／ 显示所选项目](<./【WindowsOS】隐藏 ／ 显示所选项目/README.md>) | 🫥 隐藏 / 显示所选项目；对最多 128 个普通文件／文件夹设置 Hidden 属性，显式隐藏或显示、不递归。 |
| [【WindowsOS】文件分卷合并 ／ 拆分](<./【WindowsOS】文件分卷合并 ／ 拆分/README.md>) | 🧩 合并分卷 / ✂️ 拆分文件；完整多选同组非空分卷才显示合并，单个普通文件显示拆分。50 / 100 / 1900 MiB 或自定义上限，SHA-256 与大小校验，无覆盖发布且始终保留原件；两入口共用一个安装开关。 |
| [【WindowsOS】新建 Android 模拟器](<./【WindowsOS】新建 Android 模拟器/README.md>) | 新建 Android 模拟器。桌面空白处或单选 Android / Flutter 项目根目录时可用。CMD 首屏回车后体检 SDK / Java / 命令行工具 / Emulator / ADB，缺失或损坏自动补齐并复检；选择镜像和型号、创建并等待启动，SDK 许可由本人确认；独立 Run.cmd 另可启动已有 AVD。 |
| [【WindowsOS】Android 模拟器检测与修复](<./【WindowsOS】Android 模拟器检测与修复/README.md>) | Android 模拟器检测与修复。桌面空白处或单选 Android / Flutter 项目根目录时可用。只处理已启动的模拟器，检查安装位置与 `/data` 空间；按需恢复安装位置、清理编译缓存、卸载指定包或备份后调整 AVD 容量配置；不 Wipe Data。 |
| [【WindowsOS】新建 Harmony 模拟器](<./【WindowsOS】新建 Harmony 模拟器/README.md>) | 新建 Harmony 模拟器。Windows x64 桌面空白处或单选鸿蒙 / Flutter 项目根目录时可用。复用本机 [**DevEco Studio / Command Line Tools**](https://developer.huawei.com/consumer/cn/deveco-studio/) 的 Emulator CLI，选择已下载镜像并创建新实例，随后可选启动；缺工具时从 SDL 免登录镜像补齐，系统镜像由官方 CLI 按所选项下载，展示许可后本人回车同意。 |
| [【WindowsOS】Harmony 模拟器检测与修复](<./【WindowsOS】Harmony 模拟器检测与修复/README.md>) | Harmony 模拟器检测与修复。桌面空白处或单选鸿蒙 / Flutter 项目根目录时可用。保留数据冷启动及运行状态闭环。 |
| [【WindowsOS】授予执行权限](./【WindowsOS】授予执行权限/README.md) | 任意普通单文件授予执行权限；当前用户 ExecuteFile 允许项，不执行目标。 |
| [【WindowsOS】移除执行权限](./【WindowsOS】移除执行权限/README.md) | 任意普通单文件移除执行权限；当前用户 ExecuteFile 拒绝项，与授权包共享精确恢复记录。 |
| [【WindowsOS】从终端运行 Flutter 项目](<./【WindowsOS】从终端运行 Flutter 项目/README.md>) | 从终端运行 Flutter 工程或单个 `.dart` Demo；最近 Flutter 包定位、CMD 设备选择、后台日志与按目标重连，支持 r / R / s。现行安装由统一包承接。 |
| [【WindowsOS】Flutter打包](./【WindowsOS】Flutter打包/README.md) | Flutter打包；精确 Flutter 根目录显示单一菜单，CMD 用 fzf 选 Android / iOS / HarmonyOS，支持 APK / AAB 和 HAP / APP；默认 release，OpenHarmony 复用适配 SDK 与 DevEco 工具链，Windows iOS 提示需要 macOS + Xcode。 |
| [【WindowsOS】Flutter 项目体检](<./【WindowsOS】Flutter 项目体检/README.md>) | Flutter 项目体检；精确根目录动态菜单，CMD 显示当前 SDK 版本与 doctor -v，不 clean、不获取依赖或升级工具。 |
| [【WindowsOS】Flutter 自动化生产代码](<./【WindowsOS】Flutter 自动化生产代码/README.md>) | Flutter 自动化生产代码；精确根目录动态菜单，预览并确认 pub get 与已配置的七类生成器，冲突删除仅精确 YES 才追加参数。 |
| [【WindowsOS】清理构建产物](./【WindowsOS】清理构建产物/README.md) | 识别当前 Flutter、Android 或 OpenHarmony 工程，预览并确认后只清理 Android 和 OpenHarmony 构建产物，保留其他平台与共享缓存。 |
| [【WindowsOS】Flutter 安装依赖（pub get）](<./【WindowsOS】Flutter 安装依赖（pub get）/README.md>) | Flutter 安装依赖（pub get）；仅文件夹，检查同层 `pubspec.yaml`、`lib/` 和 Flutter SDK 声明后执行 [**Flutter**](https://flutter.dev/) 依赖获取。 |
| [【WindowsOS】Flutter SDK 安装／切换（FVM）](<./【WindowsOS】Flutter SDK 安装／切换（FVM）/README.md>) | Flutter SDK 安装/切换（FVM）；严格识别目标根 Flutter 项目，在终端体检工具链、用 fzf 选择历史/最新或离线缓存版本，经确认后备份并安装/切换指定 SDK。 |
| [【WindowsOS】查看当前 Flutter SDK 版本](<./【WindowsOS】查看当前 Flutter SDK 版本/README.md>) | 查看当前 Flutter SDK 版本；只读显示 FVM 项目 SDK 或系统 SDK 的实际版本，核对项目 SDK 约束，不安装或切换 SDK。 |
| [【WindowsOS】更新代码地图（.codegraph）](./【WindowsOS】更新代码地图（.codegraph）/README.md) | 更新代码地图（.codegraph）。仅用于文件夹，首次创建，已有图按状态增量同步或全量重建，并核对结果指向精确目标。 [**CodeGraph**](https://github.com/colbymchenry/codegraph) |
| [【WindowsOS】新建Git本地仓并同步](./【WindowsOS】新建Git本地仓并同步/README.md) | 🌱 新建Git本地仓并同步。支持指向目录的快捷方式，无空白处入口。点击前复核目标，已有 `.git` 文件、目录或链接时隐藏。 |
| [【WindowsOS】仅创建GitHub远程仓库](./【WindowsOS】仅创建GitHub远程仓库/README.md) | 🐙 仅创建GitHub远程仓库。核对账号与回执，确认有效名称后即创建。目录名不合规时需手填，不接管同名仓库。 |
| [【WindowsOS】创建GitHub仓库并同步](./【WindowsOS】创建GitHub仓库并同步/README.md) | 🚀 创建GitHub仓库并同步。使用新仓库返回的克隆地址，无需手填远端。可跳过推送，保留仓库、提交和 `origin`。 |
| [【WindowsOS】配置 Git 过滤器](<./【WindowsOS】配置 Git 过滤器/README.md>) | 🧰 配置 Git 过滤器。[独立包](./Dist/JobsGitFilter-Windows.zip)解压后双击 `Manage.cmd`，安装菜单不会改动仓库。 |
| [【WindowsOS】仅push](<./【WindowsOS】仅push/README.md>) | 🌿 Git操作 → ⏫ 仅push。只接受有有效本层 `.git` 的工作树根，目标分支无对应本地分支时停止。 |
| [【WindowsOS】加入父仓库](./【WindowsOS】加入父仓库/README.md) | 🌿 Git操作 → 🪆 加入父仓库。仅工作树根可用。将当前仓库登记为最近父仓库的子模块，找不到父仓时询问是否初始化直属上级，默认否。 |
| [【WindowsOS】仅add](./【WindowsOS】仅add/README.md) | 🌿 Git操作 → ➕ 仅add。只暂存新增、修改和删除，不提交、不推送。 |
| [【WindowsOS】add+commit](./【WindowsOS】add+commit/README.md) | 🌿 Git操作 → 📝 add+commit。暂存后询问提交说明，完成本地提交后停止。 |
| [【WindowsOS】add+commit+push](./【WindowsOS】add+commit+push/README.md) | 🌿 Git操作 → 🚀 add+commit+push。暂存整个工作树，询问说明并提交，确认后推送当前分支。 |
| [【WindowsOS】commit+push](./【WindowsOS】commit+push/README.md) | 🌿 Git操作 → 📤 commit+push。只提交暂存区，确认后推送，保留未暂存的改动。 |
| [【WindowsOS】提取 Flutter 第三方依赖](<./【WindowsOS】提取 Flutter 第三方依赖/README.md>) | 提取 Flutter 第三方依赖；联合锁文件与包配置复制已解析的直接、间接和开发依赖源码及许可证，输入或拖入输出父目录，回车默认系统桌面。 |
| [【WindowsOS】Git 提交回退](<./【WindowsOS】Git 提交回退/README.md>) | Git操作 → Git 提交回退；仅有效 Git 工作树目录显示，识别子模块 / 嵌套仓库 / worktree，fzf 选择 soft / hard 及远端快照 / 历史 / tag / reflog；hard 需精确 YES。 |
| [【WindowsOS】拉取 Git 到最新](<./【WindowsOS】拉取 Git 到最新/README.md>) | 拉取 Git 到最新；非 Git 静默返回，有改动时回车确认；保护 index / 工作文件后整合当前分支 upstream，冲突时恢复、确认放弃改动或输入可为空的信息提交后重试。 |
| [【WindowsOS】更新开发环境（update）](./【WindowsOS】更新开发环境（update）/README.md) | 仅桌面背景。安装菜单不触发工具更新，点击后在可见终端运行。 |
| [【WindowsOS】配置 Git 动态代理](<./【WindowsOS】配置 Git 动态代理/README.md>) | 配置 Git 动态代理；仅系统桌面空白显示，终端进入安装 / C 检查 / R 恢复；系统静态代理可达优先、不可用再直连，原生 Git 业务最多一次。 |

macOS 原版的 [**Xcode**](https://developer.apple.com/xcode/) 项目入口由 Visual Studio 项目入口承接；[**CocoaPods**](https://cocoapods.org/) 的安装 / 升级入口属于 macOS 工具链，Windows 版不提供。Windows 当前提供 43 个现行安装单元，macOS 侧的当前功能见同级说明。

IDE 打开规则以各包 README 和源码为准：Android Studio 仅原生 Android / 有效 Flutter（官方 / OpenHarmony）根目录；VSCode 对非空且非 iOS 工程的普通目录可见，Flutter 根中含 `ios/` 仍允许，纯 macOS Xcode / Swift Package 不据此排除。两项均排除文件、多选、包及链接，忽略仅含 `.DS_Store` / `Thumbs.db` / `desktop.ini` 的空壳目录，其余隐藏项算内容；只查当前层及 workspace 明确引用（含正规化的 `..`），不递归猜父子工程。iOS 元数据不可读、超过读取边界或引用无法解析时，VSCode 按未知状态隐藏。Windows 不提供 Xcode 菜单，Visual Studio 保持原有工程选择范围。

每项功能拥有独立源码包、运行目录、菜单注册、配置、日志及卸载入口；包内运行代码不引用总目录或其他包。通用基础代码在维护时同步到各包，安装后不需要共享运行模块。三项建仓入口只在本层缺少 `.git` 的文件夹主菜单显示，已有仓库的「仅add、add+commit、add+commit+push、commit+push」与「仅push」「加入父仓库」「Git 提交回退」共用「🌿 Git操作」分组，安装和卸载不会提交代码。[推送进度](<./【WindowsOS】仅push/README.md#push-progress>)区分已检查文件、对象写入和远端确认，显示 Git 报告的累计量和速率。Git 提交回退包使用共享父菜单的原生动态 Git 子菜单。其中普通非 Git 目录、链接、裸仓、元数据内部和畸形内层 .git 隐藏，执行时再次用 Git 校验。Flutter 运行、打包、体检和代码生成包使用原生 `IContextMenu`，在菜单构建时精确识别项目，无效目录不插入菜单。四个独立模拟器包各自控制桌面和项目两处入口。安装或更新所需的模拟器包后，单选本机项目根目录，在与开发辅助工具同级的主菜单操作。菜单与点击时都按原生工程和 Flutter 的标记检查，普通目录、目录背景、文件、多选、链接和网络路径不显示。点击沿用桌面流程，不在所选工程中执行命令。鸿蒙新建入口保留原生 x64 限制。单文件内容查看包仅对一个普通文件显示，后台复核并在可见终端按大小 / 编码确认后固定块只读输出；目录、多选和链接隐藏。两个独立的单文件权限 handler 在每次打开菜单时检查当前用户 ExecuteFile。有权限时显示“➖ 移除执行权限”，无权限时显示“➕ 添加执行权限”。无法可靠读取权限时隐藏对应动作，点击时再次检查。隐藏文件包仅在系统桌面空白显示动态下一动作，查询不写设置、点击后只按该标题固定的目标设置当前用户 `Advanced\Hidden` 并通知刷新；Android Studio / VSCode 两包使用原生动态非空 / 工程门禁，点击及后台再校验，旧静态入口精确清退；其余包沿用静态菜单，点击后再校验并给出具体错误，非法目标不会运行依赖或提交命令。除所选项目隐藏／显示与永久删除明确支持多选外，其它普通菜单按单选设计，多选批量操作不在支持范围内。

### 1.1、<span id="开发与文件工具">开发与文件工具</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

> [Flutter清理维护](./【WindowsOS】Flutter开发相关辅助工具/README.md#清理维护) 中，单独勾选「清理当前 Flutter 项目构建产物」启用 `flutter clean`，其余 15 项由「Flutter清理维护」控制。

> Flutter 菜单由 [【WindowsOS】Flutter开发相关辅助工具](【WindowsOS】Flutter开发相关辅助工具/README.md)：固定顺序的“Flutter开发相关辅助工具”和“Flutter项目修复”，开发组内直属“拉取Flutter项目工程相关依赖”“升级 Flutter 项目依赖”“提取Flutter项目工程依赖”“导入Flutter项目工程依赖”“安装/切换Flutter运行环境”“Flutter 资源与构建依赖”，资源组内包含“准备原生库与构建依赖（组合操作）”；另有“打包鸿蒙（HAP + APP）”、原生/Harmony 双层体检、清理维护及三项修复。OpenHarmony 版从 CPF-Flutter tag 选择、锁定 commit，并通过独立缓存绑定当前项目 FVM；支持“安装/切换Java SDK”、“下载Gradled分发与构建插件”和“一键配置 Flutter 项目”；[环境配置说明](./【WindowsOS】Flutter开发相关辅助工具/README.md#一键配置与-gradle-插件下载)。旧 Flutter 单项安装入口转到统一包；常规业务使用项目 FVM，环境配置支持用户明确选择系统 SDK。详细菜单、显示条件与执行边界见功能说明。提取 / 导入子菜单首项提供[一键依赖迁移](./【WindowsOS】Flutter开发相关辅助工具/README.md#一键迁移依赖)：默认只提取私库候选，明确非空输入才全提取；支持按内容识别改名的 Pub / Gradle 原始缓存，并预检后融合到本机环境。

“安装/切换Flutter运行环境”分为 Flutter SDK、Flutter@OpenHarmony SDK 和 Java SDK 三项；“Flutter 资源与构建依赖”分为“下载Gradled分发与构建插件”“下载Flutter平台资源”“准备原生库与构建依赖（组合操作）”。“查看当前Flutter项目工程的SDK版本”归入“Flutter项目体检”。资源内容和组合流程见 [Flutter FAQ](./【WindowsOS】Flutter开发相关辅助工具/README.md#dependency-faq)。



[编程语言开发辅助工具](./【WindowsOS】编程语言开发辅助工具/README.md) 提供 Rust、Java、Go、C++、C、Ruby、Python 七组共 52 项命令。勾选后仅在单选匹配的工程根目录时出现对应子菜单。每组可独立启用工具链体检，点「✍️ 编辑」后用浅绿 ↑、浅黄 ↓ 或拖动调整当前组内顺序，点等宽的「✅ 完成」保存，重新右键即可看到新顺序。

RN、Android、鸿蒙、Web 和 uni-app 共用独立的 [前端开发辅助工具包](./【WindowsOS】前端开发相关辅助工具/README.md)。选中项目根目录时显示该类型的子菜单，提供运行、环境配置、依赖维护、打包、自动化、体检与清理。RN 可独立启用顶层「🚀 一键配置 RN 项目」，在终端确认后通过进度窗口查看配置结果。原生鸿蒙工程另有顶层「🛠️ 用 DevEco-Studio 打开」，可在鸿蒙管理分组独立启用。Windows 侧的 RN 原生目标为 Android。

“创建脚本快捷入口…”由独立 [【WindowsOS】创建脚本快捷入口…](./【WindowsOS】创建脚本快捷入口…/README.md) 提供，功能标识 `command-shortcut-create`。对内含同名普通脚本的 `.cmd` / `.bat` / `.ps1` 文件夹右键，确认入口名称后，在所选文件夹旁排他创建同扩展名的相对路径转发脚本。它是普通脚本入口，参数与退出码交给原脚本；创建时不运行或改写源脚本，原 README 保留，同名文件、目录及链接均不覆盖。总面板和本包 `Manage.cmd` 均可独立安装 / 卸载。命名窗口沿用当前用户的面板语言与主题偏好。菜单安装需要 MSVC / Windows SDK，原生 Explorer 和 WinForms 交互仍须在 Windows 桌面验收。

“磁盘剩余空间”由独立 [【WindowsOS】磁盘剩余空间](./【WindowsOS】磁盘剩余空间/README.md) 提供，功能标识 `disk-space-info`。文件、文件夹、磁盘、目录背景及桌面背景的经典右键菜单显示可点击容量行，例如 `💽 磁盘剩余：250.00 GB / 1.00 TB (25.00%)`；汇总本机可读写挂载卷，按卷 GUID 去重，不逐盘展开。每次打开重新读取，百分比固定两位小数；点击才打开随包独立 PowerShell clean，先选择与确认后才清理。开发分组先问再扫描，跳过/未选不被后续常规步骤补清；Windows仅提供有证据的等价组，不调用Apple能力。描述跟随 Windows 显示语言，支持十语言；要求 Windows 10 1809（Build 17763）或更新版本的真实容量 API，获取失败显示不可用。安装 / 卸载走独立包和总面板原流程，需要 MSVC / Windows SDK；Windows 原生菜单和真实卷验收另行完成。



Flutter 新增“🔐 提取Flutter项目工程私库依赖”和“📥 导入Flutter项目工程私库依赖”，支持 Git、path、自建 hosted Pub 包及间接依赖的源码与 SHA-256 校验迁移。验证快照类型、包名、版本和声明后精确输入 `YES` 才写入，原配置保留备份；不迁移机器凭据、不自动 `pub get`。详见 [Flutter 工具说明](./【WindowsOS】Flutter开发相关辅助工具/README.md)。

### 1.2、<span id="系统与工具链支持范围">系统与工具链支持范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

<strong id="windows-compatibility">Windows 版本、架构与测试边界</strong>

**当前以 Windows 10 / 11 图形桌面为目标，仍待真实 Windows 桌面逐项验收；不能将系统版本名称、PowerShell 语法 / CI 通过或菜单注册成功理解为全功能兼容。** EXE 要求系统 Windows PowerShell 5.1 Desktop、STA 与 .NET Framework 4.8 / WinForms，PowerShell 7 不能替代这些入口。

| 系统 | 当前适用范围 |
| --- | --- |
| Windows XP / Vista / 8 | 不支持当前入口；微软没有为这些客户端系统提供 WMF 5.1。兼容模式不能补齐所需运行时。 |
| Windows 7 SP1 / 8.1 | 可按微软要求补装 WMF 5.1 与 .NET Framework 4.5+，但仅列为基础静态菜单的探索性测试，尚不属于本仓支持范围；原生菜单、IDE / SDK 与联网业务不随之获得支持。 |
| Windows 10 | 当前目标系统，要求实际存在 Windows PowerShell 5.1 Desktop；5.1 从 1607 起内置，这一运行时起点不构成全部功能的最低 build 承诺。不同 build、x86 / x64 与外部工具版本须分别验收。 |
| Windows 11 | 当前目标系统；本仓菜单位于“显示更多选项”，也可按 `Shift+F10`。x64 / ARM64 须分别验收，ARM64 不代表可运行所有模拟器或原生工具。 |

旧系统运行时依据：[微软 WMF 适用系统表](https://learn.microsoft.com/powershell/scripting/windows-powershell/wmf/setup/install-configure?view=powershell-5.1)及 [WMF 5.1 下载与 .NET 前提](https://www.microsoft.com/en-us/download/details.aspx?id=54616)。能安装该运行时只说明具备部分入口前提，不证明本仓应用兼容。

- **基础静态菜单：** 路径 / Git / Visual Studio / 终端等普通包直接部署脚本，无须 MSVC；菜单动作仍要求各自可用的 Git、IDE、浏览器或剪贴板。
- **原生菜单：** 现行 JobsFlutterTools、新建Git本地仓并同步、仅创建GitHub远程仓库、创建GitHub仓库并同步、配置 Git 过滤器、仅add、add+commit、add+commit+push、commit+push、仅push、加入父仓库、Git 提交回退、Android / Harmony 模拟器、单文件权限、隐藏文件、Android Studio / VSCode 包安装需要已有 Visual Studio / Build Tools 的“使用 C++ 的桌面开发”、MSVC、Windows SDK 和与 Explorer 一致的架构工具；Flutter 后台运行另需系统 .NET Framework 的 `csc.exe`。缺少时在注册前停止，不会自动安装编译器。
- **CPU 架构：** 原生构建有 x64 / ARM64 / x86 分支，但尚无完整实机兼容保证；纯 32 位 Windows 的 `ProgramFiles(x86)` 工具定位存在风险。部分业务（如 CodeGraph）仅提供 x64 / ARM64，Android / Harmony 本地模拟器仅面向 AMD64（x64），不得用 x86 分支或 ARM64 虚拟机菜单通过推定全功能可用。
- **虚拟机与物理机：** 虚拟机适合验证菜单安装 / 卸载、显示条件、参数传递及实际 EXE / 工具启动；Android Emulator 的加速、AVD 启动与扩容需在符合官方要求的 AMD64 物理机单独验收，虚拟机 / 嵌套虚拟化不作为支持结论。Harmony 本地模拟器官方不支持虚拟机、Windows ARM 或 32 位宿主，须使用符合要求的 AMD64 Windows 10 / 11 物理机。见 [Android 环境要求](https://developer.android.com/studio/install#windows)、[Android 加速要求](https://developer.android.com/studio/run/emulator-acceleration)与 [Harmony 环境要求](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-emulator-requirements)。
- **外部工具与最低 build：** Flutter / Dart / FVM、Node / WinGet、Java、Android Studio、DevEco 等各版本可能提高系统、build 或 CPU 下限。本仓尚未锁定全套依赖和原生编译工具版本，也未统一强制最低 Windows build；应记录目标系统 build、CPU、工具版本及测试结果，按更高要求判断具体功能。
- **旧 Flutter 包：** 八个旧目录保留源码与卸载入口，当前 `Manage.cmd` 的安装 / 更新转交同级 `JobsFlutterTools`；不能只复制旧目录进行新安装。可独立交付统一包，或保留完整仓目录。各功能 README 中的旧实现描述不代替当前入口说明。

### 1.3、<span id="右键操作与结果">右键操作与结果</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

右键菜单的功能文字统一带语义 emoji 前缀，例如“📋 复制绝对路径”“➕ 添加执行权限”“📦 Flutter打包”；同一功能在独立包和聚合菜单保持同一图形，不同功能使用不同图形。已有安装需重新安装 / 更新对应包后读取新标题。

**快速开始：** 将整个 `WindowsOS@Extension` 文件夹复制到 Windows，双击 [JobsExplorerManager.exe](./管理面板/JobsExplorerManager.exe) 或原 [`【Windows】🧩管理资源管理器扩展.cmd`](./【Windows】🧩管理资源管理器扩展.cmd)，启动脚本唤起 GUI 后结束，在同一原生面板选择安装 / 更新或卸载，再勾选功能。只需一项功能时，也可单独复制对应现行包，双击包内 `Manage.cmd` 后选择安装 / 更新；例如 [`【WindowsOS】复制绝对路径/Manage.cmd`](./【WindowsOS】复制绝对路径/Manage.cmd) 只安装复制绝对路径。也可运行[同名 VBS 脚本](./【Windows】🧩管理资源管理器扩展.vbs/【Windows】🧩管理资源管理器扩展.vbs)打开同一面板。两个入口按自身所在位置寻址，移动完整目录后也能定位面板。重新右键文件、文件夹、磁盘或文件夹空白处即可；**Windows 11 需要点击“显示更多选项”**，也可使用 `Shift+F10` 打开经典菜单。

| 操作 | 实际结果 |
| --- | --- |
| 右键 `D:\项目\Demo` → 复制绝对路径 | 剪贴板得到 `D:\项目\Demo`，无额外引号。 |
| 右键源文件 → 用终端打开 | 在源文件的父目录启动终端。 |
| 右键单文件 → 📄 用终端查看文件内容 | 新可见 PowerShell 只读流式显示正文；超过 1 MiB 或疑似二进制时精确输入 YES 才继续。 |
| 单选文件夹 → [🌱 新建Git本地仓并同步](./【WindowsOS】新建Git本地仓并同步/README.md) | 仅本层没有 `.git` 时显示。提交信息与分支直接回车分别用 `first commit` 和 `main`。填写并验证远端地址后，直接回车推送，输入任意字符后回车则保留本地提交和 `origin`、跳过推送。 |
| 单选文件夹 → [🐙 仅创建GitHub远程仓库](./【WindowsOS】仅创建GitHub远程仓库/README.md) | 仅本层没有 `.git` 时显示。仓库名直接回车采用所选文件夹名，也可手填。使用 [**GitHub CLI**](https://cli.github.com/) 登录的当前账号创建公开空仓（public），保留本地目录原样。成功后直接回车打开网页。 |
| 单选文件夹 → [🚀 创建GitHub仓库并同步](./【WindowsOS】创建GitHub仓库并同步/README.md) | 仅本层没有 `.git` 时显示。仓库名直接回车采用所选文件夹名，也可手填。创建 GitHub 公开空仓（public），再初始化本地仓库并配置 `origin`。首次提交与分支默认 `first commit` 和 `main`，确认后推送。 |
| 单选文件夹 → [🧰 配置 Git 过滤器](<./【WindowsOS】配置 Git 过滤器/README.md>) | 需要 Git 和 Node.js。在普通文件夹预置文件，在工作树根启用本仓过滤器。已有配置时输入大写 `YES` 可升级已识别的旧版工具，回车取消。遇到未知工具时保留原件并停止。整文件暂存生成折叠目录，检出还原 `[toc]`，同步前言有效行数。菜单本身不建仓、不暂存。两个本地建仓入口会在首次暂存前按需配置，并在提交前校验索引。 |
| 单选工作树根目录 → 🌿 Git操作 → [⏫ 仅push](<./【WindowsOS】仅push/README.md>) | 实时查询 `origin`。有分支时用 fzf 单选，成功查到零条时输入分支名，回车默认 `main`。只推送同名本地分支并设上游。 |
| 单选工作树根目录 → 🌿 Git操作 → [🪆 加入父仓库](./【WindowsOS】加入父仓库/README.md#use) | 已有父仓时空回车确认。无父仓时仅输入 `y`、`yes` 或「是」才初始化直属上级并加入。只暂存 `.gitmodules` 和子仓当前提交指针，不访问仓库远端、不提交、不推送。 |
| 首次提交范围（两项本地建仓入口） | 暂存普通文件、`.gitignore` 和 `.github/`，另按需加入四份过滤器文件。排除其他顶层隐藏项与 Git 忽略项，工作区和首次提交使用同一份过滤器清单。 |
| 失败后重试 | 推送失败后直接回车重试推送，可多次重试。每次核对原仓库、地址、分支与提交，不重复建仓或提交。「仅push」查不到远端时也可直接回车重试查询。输入任意字符再回车、输入结束或 `Ctrl+C` 都会停止。 |
| <span id="git-open-after-push">推送后打开远端</span> | 推送成功且能确定唯一仓库网页时，终端询问是否打开远端。空回车用默认浏览器打开，回答后无需再按回车关闭窗口。输入任意字符（含空格）再回车、取消或输入结束均不打开。推送失败或跳过推送时不询问。本地路径、`file://` 或多个推送目标等无法安全确定网页的情况会提示并跳过。 |
| 右键文件夹或目录空白处 → 📖 打开 README.md | 只用默认应用打开该目录直属的 `README.md`。没有符合条件的文件时隐藏入口。 |
| 右键单个文件夹或其快捷方式 → 🏠 打开项目官网 | 依次查找 `.官网/index.html`、`官网/index.html`。无首页不打开。按回车用默认 HTTPS 浏览器查看本地版本，远程版本通过 GitHub Pages 可用性检查后打开。 |
| 桌面空白处或 `.md` 文件 → 🧜 导出 Mermaid 图 | 文档直接用作来源，桌面可输入或拖入文件及目录。两条路径都会询问保存位置，回车默认系统桌面。 |
| 右键 `备份.cmd/` 等同名脚本包 → 创建脚本快捷入口… | 确认名称后在同级生成相对路径脚本入口；原脚本及 README 保留，创建不执行源脚本。 |
| 右键单文件 → 🔎 查看文件指纹 Hash（SHA-256） | 新终端显示 SHA-256 并自动复制纯摘要；只读流式计算，失败不更新剪贴板。 |
| 安装面板只勾选其中几项 | 只安装或更新勾选项；Flutter 合并本次选择与已启用动作，其它未选包继续保留。 |
| 管理面板选择卸载并勾选某一已安装功能 | 调用该包自己的卸载逻辑；未勾选功能保留，空选不执行。 |
| 只复制 `JobsPathCopier` 并运行包内 `Manage.cmd` | 只部署复制路径包，不需要总目录或其他功能包。 |
| 右键 Flutter 根目录 → 从终端运行 Flutter 项目 | CMD 选择设备并显示日志。新建 Android / 鸿蒙模拟器可输入名称或回车用默认名，核对绿色清单中的机型、系统和模拟器名，阅读黄色提示后按回车确认创建并启动。关闭 CMD 后保持后台运行；再次右键重连，`r` / `R` / `s` 热重载 / 热重启 / 停止。 |
| 右键 Flutter 根目录 → 一键配置 Flutter 项目 / 下载Gradled分发与构建插件 | fzf 选择 FVM / 系统 Flutter、jEnv / 系统 Java；标题栏仅显示功能名。一键配置默认勾选工程中已有的 Android 和 Web，可在左侧改选或清空。单击中央蓝色项目名切换绝对路径。右侧圆键负责启动、暂停与继续，关窗时可选择后台运行或结束本轮。仪表盘与真实 CMD 准备所选平台工具链，校验固定 Gradle、Pub 和平台依赖。完成配置检查后结束，不编译、安装或启动应用。Web 无需浏览器。[流程与边界](./【WindowsOS】Flutter开发相关辅助工具/README.md#一键配置与-gradle-插件下载)。 |
| 右键 Flutter 根目录 → 拉取Flutter项目工程相关依赖 | Pub、Android 原生、OpenHarmony 和 Web JS 依赖分别独立勾选；资源与原生库组合操作位于各自入口；Windows 不提供 CocoaPods / Swift Package 入口。原生库准备会编译但不安装 / 启动 App；下载Flutter平台资源不等于 Android SDK / NDK / CMake 等系统工具。 |
| 右键 Flutter 根目录 → [升级 Flutter 项目依赖](./【WindowsOS】Flutter开发相关辅助工具/README.md#dependency-upgrade) | CMD 支持全部或按组升级，显示计划、分组日志与汇总。 |
| 右键 Flutter 根目录 → 提取Flutter项目工程依赖 / 导入Flutter项目工程依赖 | Pub 两项和平台依赖十个配对动作分别独立启用；Gradle 分发 / modules-2、OHPM / Hvigor 组件分别选择，导入校验宿主 / 工具 / 锁指纹和完整 hash 后精确 YES，冲突不覆盖。不包含认证、全局配置、SDK 源码或 Dart，也不自动执行归档脚本。 |
| 右键已有鸿蒙平台的 Flutter 根目录 → 打包鸿蒙（HAP + APP） | 回车确认后固定项目 FVM、release，一次依次生成并验证 HAP 和 APP；任一构建或非空产物检查失败即停止。[依赖、日志与安装开关](./【WindowsOS】Flutter开发相关辅助工具/README.md#鸿蒙-hap--app-打包)。 |
| 右键 Flutter 根目录 → Flutter打包 | CMD 内用 fzf 选 Android / iOS / HarmonyOS；Android 选 APK / AAB，OpenHarmony 选 HAP / APP，均可选两者；Windows iOS 提示 macOS + Xcode 后停止。 |
| 右键 Flutter 根目录 → Flutter 项目体检 | 在可见 CMD 只读诊断当前项目 SDK；FVM 已声明但 SDK 缺失时停止，不静默改用全局版本。 |
| 右键 Flutter 根目录 → Flutter 自动化生产代码 | 预览后回车执行 pub get 与配置生成；任何非空输入取消，追加 build_runner 冲突删除标志需要精确 YES。 |
| 系统桌面空白右键 → 👁️ 显示文件 / 🙈 隐藏文件 | 只显示下一步动作，点击即时切换当前用户资源管理器的普通隐藏文件显示并通知刷新；不改受保护系统文件策略，安装 / 卸载不切状态。 |
| 单选 Android 项目根目录 → 右键 | 主菜单显示「📱 新建Android模拟器」「🩺 Android模拟器检测与修复」。 |
| 单选 Flutter 项目根目录 → 右键 | 主菜单依次显示「📱 新建Android模拟器」「🩺 Android模拟器检测与修复」「🌈 新建鸿蒙模拟器」「🧰 鸿蒙模拟器检测与修复」。Windows 不提供 iOS 模拟器。 |
| 单选鸿蒙项目根目录 → 右键 | 主菜单显示「🌈 新建鸿蒙模拟器」「🧰 鸿蒙模拟器检测与修复」。 |
| 系统桌面空白右键 → 新建 Android 模拟器 | CMD 内选择机型与系统，确认创建并等待启动。 |
| 系统桌面空白右键 → Android 模拟器检测与修复 | 终端检查模拟器安装位置与可用空间，确认后修复或清理；指定应用卸载、AVD 配置调整要求 YES，不执行 Wipe Data；卸载会删除对应应用数据。 |
| 系统桌面空白右键 → Harmony 模拟器检测与修复 | 检查已有官方工具、镜像及实例；选择后保留数据冷启动，运行中需 YES 才停止再冷启动；未知身份 / 状态停止。 |
| 普通单文件右键 → ➕ 添加执行权限 / ➖ 移除执行权限 | 按当前用户 NTFS ExecuteFile 只显示适用动作，读取失败时隐藏；精确 YES 后修改，保护快照冲突及全局策略。操作不执行目标文件。 |
| 系统桌面空白右键 → 新建 Harmony 模拟器 | 仅 Windows x64。选择机型和系统，缺少本地镜像时按所选版本下载。许可由本人确认，创建后可选择启动。 |
| 系统桌面空白右键 → 更新开发环境（update） | 回车确认后检查并按需安装或升级 Git，再检查已安装的 WinGet 开发工具及全局 npm 工具。单行显示进度，保留警告、失败与本次日志。 |
| 系统桌面空白右键 → 配置 Git 动态代理 | 用户确认后安装动态 git.exe；检查显示实际解析路径，机器 PATH 更早或应用未选用时按独立说明使用专用终端 / 选择 Git。 |
| 在 Windows 11 找不到菜单 | 进入“显示更多选项”；不修改系统菜单样式。 |
| 单包卸载 | 只移除该包菜单，保存 `Enabled=false`，保留运行文件、日志、备份和工具依赖。 |
| 总面板中一包失败 | 停止后续操作，列出已完成和失败的包；已完成的包保持其结果。 |

## 二、<span id="installation">安装、配置与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**Windows 管理面板**　双击 [JobsExplorerManager.exe](./管理面板/JobsExplorerManager.exe)。[C# 工程](./管理面板/JobsExplorerManager.csproj)、[WinForms 源码](./管理面板/Scripts/Installer.psm1)、[构建和使用说明](./管理面板/README.md) 都在 `管理面板/`。请保留同目录脚本、上级清单和各功能包。

**日常 Git 操作**　[下载 Windows 六项安装包](./Dist/JobsGitOperations-Windows.zip)，解压后双击所需目录中的 `Manage.cmd`。可分别安装或更新「仅add」「add+commit」「add+commit+push」「commit+push」「打开 Git 远程地址」「复制 Git 远程地址」。

**加入父仓库**　[下载 Windows 单项安装包](./Dist/JobsGitParent-Windows.zip)，解压后运行 [Manage.cmd](./【WindowsOS】加入父仓库/Manage.cmd)。安装时编译本项原生菜单，使用时按[子模块登记步骤](./【WindowsOS】加入父仓库/README.md#use)确认父子仓路径。

**双端管理面板**　点击截图查看原图。Git 操作可在各自面板逐项勾选，安装与更新不会替你提交或推送。

| 操作 | **macOS · Finder** | **Windows · 资源管理器** |
| --- | --- | --- |
| **勾选功能** | [![macOS · Finder · 勾选功能](./管理面板/Screenshots/macOS/manager.png)](./管理面板/Screenshots/macOS/manager.png) | [![Windows · 资源管理器 · 勾选功能](./管理面板/Screenshots/manager.png)](./管理面板/Screenshots/manager.png) |
| **组内排序** | [![macOS · Finder · 组内排序](./管理面板/Screenshots/macOS/edit.png)](./管理面板/Screenshots/macOS/edit.png) | [![Windows · 资源管理器 · 组内排序](./管理面板/Screenshots/edit.png)](./管理面板/Screenshots/edit.png) |

[原生窗口截图测试](./Tests/PanelPreferences.Tests.ps1/README.md)可在临时预览里记录勾选、编辑和窄窗三种状态。默认启动不截图。

系统前提：以 Windows 10 / 11 图形桌面为目标，要求 Windows PowerShell `5.1` Desktop 与系统 .NET；具体系统、架构和 build 的支持边界见 [Windows 版本矩阵](#windows-compatibility)，未完成完整实机兼容验收。各功能只在执行时检查自己的 Git、IDE 或 SDK 依赖；安装菜单本身不下载软件。Flutter 运行 / 打包 / 环境诊断 / 代码生成、新建Git本地仓并同步、仅创建GitHub远程仓库、创建GitHub仓库并同步、配置 Git 过滤器、仅add、add+commit、add+commit+push、commit+push、仅push、加入父仓库、Git 提交回退包及 Android / Harmony 模拟器、单文件权限和隐藏文件包额外要求现有 Visual Studio / Build Tools 的 C++ 桌面工作负载、MSVC 与 Windows SDK；缺失时在注册前停止，详见[独立说明](<./【WindowsOS】从终端运行 Flutter 项目/README.md#installation>)。企业执行策略、应用控制或杀毒策略可能阻止未签名脚本，须遵循设备管理策略处理。

### <span id="install">[【Windows】🧩管理资源管理器扩展.cmd](./【Windows】🧩管理资源管理器扩展.cmd)</span>

[JobsExplorerManager.exe](./管理面板/JobsExplorerManager.exe) 在自身进程内打开 WinForms 面板。根目录 CMD 和 VBS 默认及仅传 `-Preview` 时优先打开该 EXE，缺少 EXE 或使用旧 `-Mode` 参数时调用兼容脚本。直接双击 EXE 无需 Windows Script Host。

面板顶部并排提供「安装 / 更新」与「卸载」。初次进入不勾选任何功能，在窗口上方选择操作，再勾选一个或多个功能并点击确认；全选 / 全不选只改变选择，取消、关闭或空选不执行。切换安装 / 更新与卸载保留原勾选；卸载时未安装项置灰并排除执行，切回安装仍保留选择。

- 轻量启动：双击原总入口 `.cmd` 或各包 `Manage.cmd`，脚本只通过 Windows Script Host 唤起 GUI，随后立即结束本次脚本；安装、卸载、编译和输出均交给隐藏 PowerShell 进程，持续显示在面板内。也可直接双击同名 `.vbs`；设备需允许 Windows Script Host。不会关闭用户已打开的其它 CMD 会话。
- 面板内执行：操作按钮直接启动隐藏的后台事务，窗口保持打开。每项显示等待、正在安装 / 更新或卸载、已完成、失败、未执行；同包的多个叶子共用一次事务，并在事务结束后一起更新状态。总进度按已处理项 / 本次所选项显示计数和百分比；成功、未安装无需卸载与失败计入已处理，等待中、执行中和未执行项不计入；“未安装，无需卸载”单独显示且不算成功，最终分别汇总成功、无需卸载、失败与未执行数量。100% 仅表示本轮全部处理完毕。安装 / 更新、卸载和独立清理分别计时，只在当前面板会话内保留。首次执行前隐藏用时。点击执行时只重置当前操作的计时，后台任务全部结束或启动失败时停止计时，显示对应的总用时。安装成功显示绿色“✅ 安装成功”。无可靠编译百分比时，当前项仍显示执行中。
- 实时日志：底部同时显示后台标准输出和标准错误，未换行的命令进度也增量显示；支持选中文字复制、自动滚动开关及“复制全部日志”。日志区上沿的分隔条可上下拖动，调节结果在当前窗口保留；上下限为功能行、操作按钮和日志工具栏留出空间。日志正文右键可“复制”或“全选”，也支持 Ctrl+A / Ctrl+C；全选仅针对当前可见缓冲区，完整输出使用“复制全部日志”。完整输出保存在本次独立的系统临时 `JobsExtensionManager-<运行编号>.log`；可见区限长，复制全部读取完整文件。执行中关闭窗口仅转入系统托盘，注册或回滚继续完成。
- 失败项显示红色“失败，见日志”，点击后新开 PowerShell 窗口，用 `Get-Content -LiteralPath` 只读显示本次完整会话日志；提示包含实际日志位置。其它状态不可点击，日志缺失、不可读或终端无法启动时在面板显示具体原因；不影响当前后台任务，也不执行日志正文。
- 安装 / 更新：只部署本次勾选的功能包；Flutter 合并本次勾选与已启用动作，未选兄弟动作保留。在面板确认安装 / 更新后立即执行，无二次终端确认。
- <span id="uninstall">卸载</span>：未安装项置灰；只移除勾选的已安装功能，面板确认后立即执行，无二次终端确认。Flutter 可仅移除一项或几项，剩余叶功能继续保留，最后一项移除时注销整个包。
- 功能按用途分组，组内及底部提供全选 / 全不选；按实际字体及 DPI 为所有计数状态、功能标题和执行状态测量空间，宽度不足时减少列数或换行并增加行高。进度说明和日志工具栏按内容留出空间，内容区可滚动，操作区固定；悬停说明包含当前安装状态。选择本身不修改系统。
- 每包逐文件校验 SHA-256，独立备份、提交和回滚本包菜单与配置；同名注册项归属不明时停止。只校验本次选择的包；某包缺少源码、安装器或执行失败时标记本包失败并继续其它所选包，成功结果保留；平台 / 共享管理环境或计划无效仍停止。卸载沿现有状态与注册流程执行，不要求构建源码。
- 只修改当前用户本包菜单键和状态；保留运行版本、日志、备份、工具及正在运行的会话。不会强制重启资源管理器，Windows 11 从“显示更多选项”查看。
- 独立功能目录的 `Manage.vbs` 和兼容 `Manage.cmd` 均进入同一个管理面板，不需要总目录；Flutter 独立包提供 55 个安装开关。旧 Flutter 包的安装 / 更新转入同级统一包，合并已启用的动作。卸载和清理只处理所选旧包。

各入口从自身位置定位源码。EXE 遵守显式执行策略，无显式策略时仅本进程临时使用 `RemoteSigned`。原脚本路径中的 `-ExecutionPolicy Bypass` 只影响当前 PowerShell 进程，不提权、不持久修改策略、不配置代理。各包现有开始菜单卸载快捷方式仍调用内部 `-Mode Uninstall`，不增加二次终端确认。

在本仓根目录的 Windows PowerShell 也可直接运行：

```powershell
powershell.exe `
  -NoLogo `
  -NoProfile `
  -STA `
  -ExecutionPolicy Bypass `
  -File Scripts\Manage.ps1\Manage.ps1 `
  -Mode Manage
```

只预览时追加 `-Preview`，或运行 `"【Windows】🧩管理资源管理器扩展.cmd" -Preview`。窗口标明仅预览，确认只在底部日志显示所选功能与操作，不部署、不写状态或注册表。内部仍支持 `-Mode Install / Uninstall / Configure`；`Configure` 的空选表示显式关闭全部，确认计划后直接执行，不增加二次终端确认。默认管理面板空选始终不执行。

### 2.2、<span id="面板外观与操作">面板外观与操作</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**面板外观与语言：** 总面板和独立功能面板右上角均可选择“黑夜 / 白天 / 跟随系统 / 液态玻璃”以及“简体中文 / 繁體中文 / བོད་ཡིག / English / 日本語 / Français / Español / Deutsch / Русский / 한국어 / 跟随系统”，默认均跟随系统，切换立即生效并保留当前勾选、任务和日志。主题和语言按钮使用紧凑宽度、文字居中，展开列表显示完整选项；窄窗或长文案放不下时，工具组移至标题下一行并保持右对齐；极窄窗口将主题、语言分两行，下拉控件右边缘对齐。选择保存在当前用户的 `%LOCALAPPDATA%\Jobs\WindowsExtension\panel-preferences.json`，下次打开自动恢复；保存失败在面板显示原因。跟随系统每秒检查应用主题和当前用户显示语言，繁体中文界面使用繁体、其它中文使用简体，其余已支持语种按系统语言匹配，未支持语言回退英文；Windows 显示语言通常须重新登录才生效。切换涵盖面板正文、功能说明、状态与动态计数、操作提示和辅助名称；藏文优先使用已安装 Microsoft Himalaya / Noto Sans Tibetan，日韩使用对应系统字体，缺失时回退。语言名称始终显示自称，图标、功能名和状态列独立，长文字换行；切换只影响管理面板，已安装右键菜单标题及后台工具的原始日志保持各自语言。共享完整译文以 `管理面板/Scripts/ManagerPanelTranslations.json` 为编辑来源，发布时内嵌到同源面板模块，独立包无需访问兄弟目录或联网翻译。

“跟随系统”和“液态玻璃”随系统明暗变化，“白天”和“黑夜”固定外观。面板在兼容的 [**Windows 11**](https://www.microsoft.com/windows/windows-11) 上使用原生玻璃材质。关闭透明效果、开启高对比度或系统不支持该材质时，面板改用不透明背景。日志区沿用明暗两套配色。

**任务用时**　右上角以绿色大号数字显示用时，每秒刷新。计时从 `0` 开始，不足一分钟只显示秒，如 `9`。满一分钟显示分秒，如 `1:05`、`31:29`。满一小时显示时分秒，如 `1:00:05`，超过一天仍累计小时，如 `25:01:01`。窄窗自动调整布局。底部显示进度和结果，不重复显示用时。详见[计时与液态玻璃主题的实现及验证](../.项目相关报告/管理面板日志资产盘点.md#panel-elapsed-glass)。

**组内顺序**　点「✍️ 编辑」，用浅绿色 ↑、浅黄色 ↓ 或拖动插入调整当前组。点「✅ 完成」保存顺序，勾选状态不变。Flutter 和前端工具按已保存的顺序显示同一层级的可见项，保留子菜单与独立顶层入口。七种编程语言各自保存顺序。不同扩展包的顶层菜单位置由资源管理器决定。

**功能搜索与分组**　有多个功能时可在右上角输入标题的一部分，按文字包含关系查找，英文字母不区分大小写。下拉列表距搜索框底部 10 个逻辑像素，随显示缩放，与搜索框等宽且左右对齐。命中片段在下拉及原功能标题中以黄底标出，重名结果在下拉中标出所在分组。点击结果或用方向键与回车定位原行，勾选保持原样。搜索框内按 Esc 收起列表，再按 Esc 清空搜索。浅色主题采用浅蓝组头，深色主题采用深蓝组头。宽窗并排显示两列，缩窄窗口会暂时合并为单列。点击组头或复选框切换本组时，通用工具的文件夹开合，Flutter 开发辅助蝴蝶和鸿蒙鸟扇翅，RN 标志和 Web 地球旋转。动效遵循 Windows 动画设置。右侧六点手柄用于拖动排序。搜索文字随本次窗口使用，拖动顺序沿用现有偏好记录。

**重复打开管理面板**　同一 Windows 登录会话内，再次通过 CMD、VBS 或 PowerShell 打开同一个面板会恢复原窗口和托盘会话，保留任务、勾选与日志。完全退出后下一次启动创建新会话。

**关闭与系统托盘：** 安装／卸载／构建清理进行中，点击窗口关闭、按 Esc 或使用底部关闭入口都直接退到系统托盘，后台任务和日志继续运行，不弹询问。任务完成后仍驻留，双击通知图标或选择“显示管理面板”恢复同一窗口、勾选与日志；托盘菜单显示当前状态。只有空闲关闭才询问“退到系统托盘／完全退出”，回车默认托盘，Esc 或“保留窗口”取消关闭选择；托盘的“完全退出”在任务中禁用并说明原因，执行出口再次检查任务，不能中途终止工作进程。真正退出才释放通知图标、菜单及计时器；托盘不可用时保留可见窗口。关闭选择不记忆，下次空闲关闭仍询问；托盘和隐藏状态仅属于本次进程。图标复用当前管理窗口的应用图标，无额外下载。 验证与目标系统边界见[托盘生命周期回归](./Tests/PanelTray.Tests.ps1/README.md)。

**整行选择：** 点击复选框、图标、功能文字、普通状态区或该功能行空白，仅切换该项一次，保留原 Tab／Space 复选框操作及勾选事件。任务执行中及不可用项禁止切换；失败日志链接和独立按钮优先执行自身动作，不连带勾选。组标题拖动、分组按钮和组尾空白不算功能行；移动、离开、滚动或触控滑动会取消本次点击候选，不接管原生滚动。选择本身不执行安装、卸载或清理，原默认空选、主题／语言切换保留勾选及持久化规则不变。 验证及原生边界见[整行选择回归](./Tests/PanelRowSelection.Tests.ps1/README.md)。

### 2.3、<span id="安装位置、卸载与清理">安装位置、卸载与清理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**两种部署路线：** 源码管理面板默认使用“默认程序安装位置”，运行文件仍位于 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\<功能ID>`。也可切换到“本地临时构建目录”，运行文件位于 `<功能包>\work\WindowsExtension\extensions\<功能ID>`；移走或清除该运行目录会使菜单失效。若旧版使用本地临时构建路线，移动或重命名源码目录后，请在管理面板中对原选功能执行“安装 / 更新”，将菜单登记指向当前目录。已部署副本的管理入口固定到自身真实路线，切换路线请从源码管理入口操作。菜单命令与 `deployment.json` 按当前路线定位配置，不依赖面板环境变量；提交失败恢复两侧状态。

**构建产物清理：** 安装位置与自动清理复选框相邻，红色“🧹 清除构建产物”按钮位于底部主按钮右侧。英文或窄窗空间不足时，该行可水平滚动，文字保持完整，不拆成两行。仅默认安装位置路线显示默认关闭的“安装成功后清除此轮构建产物”和“🧹 清除构建产物”独立按钮。清理可用时用红色提示，禁用时显示灰色。自动清理仅处理本次成功安装产生的编译 GUID 子目录；独立按钮按当前选择清理本包 `work\JobsExtensionBuild` 专用编译工作区，不需要重新安装。两条部署路线均已禁用时，可凭有效归属标记清理卸载残留；先核对本包注册键值与进程均未引用工作区，再同盘暂存并复核原生目录文件 ID、归属及引用；版本元数据、链接、查询失败或状态变化均阻止删除，保留或恢复产物。临时路线仍启用时保留残留，自动清理仍要求本次正常安装。临时路线隐藏清理控件。清理验证运行文件、标记与路径边界并持有事务锁，保留已经安装的 `.exe`、`.dll`、`.cmd`、`.ps1`、配置和注册表；自动清理失败明确显示“安装成功，清理失败”，独立清理失败正常报错。

**卸载与清理**　使用默认程序安装位置时，卸载中可点「🧹 清除构建产物」。清理中可切换到「卸载所选功能」再点「卸载所选」。仅切换不会提交。每次只排一个后续操作，按本次已选范围执行，排队后显示「等待中」。前一项成功且日志读完后才启动下一项，两次操作分开计时，结果写入同一日志。卸载只涉及原选择中仍已安装的项目。前一项失败或卸载目标全部失效时，日志会标明「未执行」。期间禁止安装、重复提交和切换安装位置。

**停止安装：** 安装进行中原按钮变为“停止安装”。点击只写停止请求，等待当前包事务完整结束，再把后续包标记为“未执行”；不强杀安装器、编译进程或资源管理器，未执行项不计失败或完成百分比。完成后可在同一面板继续清理、重试或关闭。

**卸载结果：** 当前所选部署路线未启用时，显示“未安装，无需卸载”，计入已处理并单列“无需卸载 N”，不报告卸载成功、不创建空备份，也不撤销另一部署路线的菜单或运行文件。读取状态失败、归属不明、登记或配置写入失败仍报告失败并返回非零；注册表与配置事务按原规则回滚，失败不阻止继续处理其它所选包。无需卸载仅接受对应包卸载操作的显式结果，安装或其它包不能借此冒充完成。

## 三、<span id="structure">目录结构与安装状态</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

<strong id="repository-link">仓库与父仓关联</strong>

本仓独立维护 `main`，由父仓 [`JobsGenesis`](../../README.md) 的 [`.gitmodules`](../../.gitmodules) 直接登记为子模块：

```ini
[submodule "WindowsOS@Extension"]
    path = OS@Extension/WindowsOS@Extension
    url = ../WindowsOS_Extension.git
    branch = main
```

`OS@Extension/` 仅用于普通目录分类，没有独立 Git；两个扩展仓仍由 `JobsGenesis` 直接管理。`path` 是相对父仓的本地路径，`url` 使用真实远端仓名 `WindowsOS_Extension`。父仓当前两条线路的相对地址解析如下：

| 父仓 remote | 父仓地址 | 子仓解析地址 |
| --- | --- | --- |
| `origin` | `ssh://git@github.com/JobsKits/JobsGenesis.git` | `ssh://git@github.com/JobsKits/WindowsOS_Extension.git` |
| `gitee` | `git@gitee.com:JobsGo/JobsGenesis.git` | `git@gitee.com:JobsGo/WindowsOS_Extension.git` |

本仓自身的 `origin` 保留 [**GitHub**](https://github.com/JobsKits/WindowsOS_Extension) HTTPS 地址，`gitee` 使用 [**Gitee**](https://gitee.com/JobsGo/WindowsOS_Extension) HTTPS 地址；本地 `main` 继续跟踪 `origin/main`，向 Gitee 显式推送 `main`。父仓标准下载入口会把 Gitee 的标准 SSH 解析地址转换为 HTTPS；只增加 remote 不会自动切换默认线路。两平台必须都有父仓 gitlink 引用的固定提交，`branch = main` 不能代替该提交；父仓关联须提交并推送后才会随远端克隆分发。

```text
WindowsOS@Extension/
├── 【Windows】🧩管理资源管理器扩展.vbs  无控制台的总管理面板
├── 【Windows】🧩管理资源管理器扩展.cmd  只唤起 GUI 后立即结束的轻量入口
├── Extensions.json             包名与功能标识清单
├── 管理面板/                   Windows 图形工程和分发成品
│   ├── JobsExplorerManager.exe  可双击的图形应用，随附 .exe.config
│   ├── JobsExplorerManager.csproj
│   ├── Program.cs              C# 进程内宿主
│   └── Scripts/                面板、清单校验、逐包编排、后台与翻译
├── Scripts/                    兼容入口及维护工具
│   ├── README.md               脚本目录职责、入口与依赖说明
│   ├── Manage.ps1              旧参数转发
│   └── MarkdownToc.mjs         目录过滤器的兼容入口
├── .jobs-markdown-toc/          本仓自包含文档目录过滤器、清单与说明
├── Infrastructure/             纯通用基础代码的维护模板
├── 【WindowsOS】打开 Git 远程地址/         打开 Git 远程地址
├── 【WindowsOS】复制 Git 远程地址/         复制 Git 远程地址
├── 【WindowsOS】复制绝对路径/              复制绝对路径
├── 【WindowsOS】磁盘剩余空间/           文件系统上下文磁盘总余量与独立终端clean
├── 【WindowsOS】显示 ／ 隐藏文件/       桌面动态显示 / 隐藏文件
├── 【WindowsOS】用 Visual Studio 打开项目/      用 Visual Studio 打开项目
├── 【WindowsOS】用 VSCode 打开项目/            用 VSCode 打开项目
├── 【WindowsOS】用 Android Studio 打开项目/     用 Android Studio 打开项目
├── 【WindowsOS】用终端打开/          用终端打开
├── 【WindowsOS】用终端查看文件内容/       单文件终端查看与大文件确认
├── 【WindowsOS】打开 README.md/        用默认应用打开该文件夹直属的 README.md
├── 【WindowsOS】打开项目官网/          打开本地首页或 GitHub Pages
├── 【WindowsOS】导出 Mermaid 图/       桌面与 Markdown 文档导出 Mermaid 图
├── 【WindowsOS】创建脚本快捷入口…/   同名脚本包生成同级相对路径快捷入口
├── 【WindowsOS】查看文件指纹 Hash（SHA-256）/              单文件SHA-256终端显示与剪贴板
├── 【WindowsOS】永久删除（不进回收站）/        永久删除（二次确认，独立安装）
├── 【WindowsOS】隐藏 ／ 显示所选项目/          所选文件／文件夹隐藏属性（多选，独立安装）
├── 【WindowsOS】从终端运行 Flutter 项目/           动态 Flutter 运行菜单、CMD 与独立后台宿主
├── 【WindowsOS】Flutter打包/         Flutter打包动态菜单、fzf平台与Android/OpenHarmony 产物选择
├── 【WindowsOS】Flutter 项目体检/           Flutter 根目录只读体检、可见 CMD 日志
├── 【WindowsOS】Flutter 自动化生产代码/          Pub 获取与配置驱动的七类代码生成
├── 【WindowsOS】Harmony 模拟器检测与修复/ Harmony 模拟器检测与修复
├── 【WindowsOS】授予执行权限/           当前用户单文件 ExecuteFile 授权
├── 【WindowsOS】移除执行权限/ 当前用户单文件 ExecuteFile 撤权
├── 【WindowsOS】清理构建产物/    自动识别 Flutter / Android 并清理构建产物
├── 【WindowsOS】Flutter 安装依赖（pub get）/           Flutter 依赖获取
├── 【WindowsOS】查看当前 Flutter SDK 版本/   查看当前 Flutter SDK 版本
├── 【WindowsOS】Flutter SDK 安装／切换（FVM）/  Flutter SDK 安装与切换（FVM）
├── 【WindowsOS】更新代码地图（.codegraph）/        创建或更新代码地图
├── 【WindowsOS】新建Git本地仓并同步/    初始化、首次提交与可选推送
├── 【WindowsOS】仅创建GitHub远程仓库/   仅创建公开空仓
├── 【WindowsOS】创建GitHub仓库并同步/   创建公开仓库并可选推送
├── 【WindowsOS】配置 Git 过滤器/       预置工具或启用本仓 Markdown 过滤器
├── 【WindowsOS】仅push/                查询 origin 分支并推送同名本地分支
├── 【WindowsOS】加入父仓库/             注册子模块，缺少父仓库时默认不创建
├── 【WindowsOS】仅add/    只暂存新增、修改和删除，不提交、不推送
├── 【WindowsOS】add+commit/    暂存后询问提交说明，完成本地提交后停止
├── 【WindowsOS】add+commit+push/    暂存整个工作树，询问说明并提交，确认后推送当前分支
├── 【WindowsOS】commit+push/    只提交暂存区，确认后推送，保留未暂存的改动
├── 【WindowsOS】提取 Flutter 第三方依赖/ 提取已解析 Pub 第三方源码与许可证
├── 【WindowsOS】拉取 Git 到最新/               拉取当前分支 upstream 与冲突恢复
├── 【WindowsOS】Android 模拟器检测与修复/ 桌面模拟器检测与修复、空间诊断及受保护的容量配置
├── 【WindowsOS】新建 Harmony 模拟器/ 桌面新建 Harmony 模拟器、已下载镜像选择与可选启动
├── 【WindowsOS】更新开发环境（update）/     桌面开发工具更新与独立日志
├── 【WindowsOS】配置 Git 动态代理/     桌面 Git 动态代理配置、检查与恢复
├── Tests/                      架构、独立包与行为回归
└── .github/workflows/          Windows PowerShell 5.1 验证入口
```

各扩展的源码目录都以 `【WindowsOS】` 开头。总管理面板读取 `Extensions.json` 的 `Folder` 定位中文源码目录，各包 `Extension.json` 的 `Name` 与 `Id` 继续用于识别现有的注册、收据与安装目录。

每个功能包采用同一自包含结构：

```text
【WindowsOS】<中文功能名>/
├── Extension.json              包身份、菜单名称与适用范围
├── Manage.vbs  只管理本包的无控制台双击入口
├── Manage.cmd  只唤起 GUI 后立即结束的轻量入口
├── README.md                   本包的独立使用说明
└── Scripts/
    ├── Manage.ps1              本包安装 / 卸载入口
    ├── PackageInstaller.psm1   本包注册、备份、回滚与状态提交
    ├── Common.psm1             随包内嵌的纯通用基础模块
    ├── Invoke.ps1              本包菜单运行入口
    └── Action.psm1             仅本功能的业务实现
```

包内模块不向上查找总目录或相邻包。`Infrastructure/` 仅用于维护时同步基础代码，运行和独立安装不读取它。`Extension.json` 声明 `Id`、`Name`、`Label`、`Description`、`DirectoryOnly` 和 `Console`；组合清单只登记包身份，业务逻辑归各包的 `Action.psm1`。

安装状态位于**当前用户本地应用数据**的 `Jobs\WindowsExtension\extensions\<功能ID>` 下：每包的 `settings.json` 以 `Version: 2`、`Enabled`、`ReleasePath` 保存启用状态与生效版本；`releases/` 保存该包运行文件；`backups/` 保存该包菜单 CLIXML 快照；`logs/` 保存该包运行日志；`tools/` 保存该包经确认安装的私有依赖。菜单直接启动本包运行入口，业务函数在本包进程内执行。

安装状态按功能独立管理：优先读取对应包状态；缺少时才读取兼容总 `settings.json` 的 `Features`。重装或卸载只更新所选项，保留其它功能状态、运行目录和备份；`Enabled=false` 优先于兼容总配置。

注册范围仅当前用户 `HKCU\Software\Classes`：普通包在 `*`、`Directory`、`Directory\Background`、`Drive` 的 `shell\Jobs.WindowsExtension.<功能ID>`；Git 提交回退、Android Studio / VSCode 及 Flutter 运行、打包、体检和代码生成包分别独立登记三个 `shellex\ContextMenuHandlers` 与本包 CLSID / 原生 `InprocServer32`；Android / Harmony 模拟器包各自在 `DesktopBackground` 和 `Directory` 注册同一原生 handler 和独立 CLSID。三项建仓入口、「仅push」「加入父仓库」和四项暂存及提交操作各自只登记 `Directory`、`lnkfile` 与本包 CLSID。隐藏文件包仅登记 `DesktopBackground` 和自己的 CLSID。不修改文件默认关联、不占用其他软件的菜单键、不写 `HKLM`。

本目录与 `MacOS@Extension` 平行，作为独立 Git 子仓由 `JobsGenesis` 管理；登记功能包仍是本仓源码目录，未分别登记子模块。父仓登记、两平台地址和分支关系见[仓库关联](#repository-link)；子仓根部 `.git` 指向 `../../.git/modules/WindowsOS@Extension`，元数据继续由父仓实际 Git 目录下的 `modules/WindowsOS@Extension` 管理。

### <span id="sync-package-infrastructure">[Sync-PackageInfrastructure.ps1](./Scripts/Sync-PackageInfrastructure.ps1/Sync-PackageInfrastructure.ps1)</span>

> **目的：** 在开发维护时核对或显式同步各独立包内嵌的纯通用基础代码。

- 默认只检查 `Infrastructure/` 中的 `Common.psm1`、`Invoke.ps1`、`Manage.ps1`、`PackageInstaller.psm1` 与登记包的副本是否一致，有差异时报告并失败，不写文件。
- 原生 Flutter 运行 / 打包 / 体检 / 代码生成、Android / Harmony 模拟器、单文件权限 / 内容查看和 Android Studio / VSCode 包只覆盖 `PackageInstaller.psm1`；隐藏文件包另外覆盖 `Invoke.ps1` 以传递明确 Show / Hide，文件分卷包另外覆盖 `Invoke.ps1` 以接收精确多选清单；统一 Flutter 多叶包固定覆盖 `PackageInstaller.psm1,Invoke.ps1,Manage.ps1`。专用构建与 COM 事务按白名单独立维护，未覆盖模板按字节保持一致。
- Git 分组的独立菜单各自保留原生安装器和面板。`git-add-to-parent` 另保留取消后直接关闭的终端入口。带推送的 `git-init`、`github-init-push` 和 `git-push` 另保留 [推送后只确认一次](#git-open-after-push)的 `Invoke.ps1`。
- 显式传入 `-Write` 才同步未声明覆盖的模板到各包；不修改 `Action.psm1`、`Extension.json` 或包的业务配置。
- 修改模板后先同步，再执行回归；CI 使用默认只检查模式，防止维护副本漂移。

后续修改从 [管理面板/Scripts/Manage.ps1/Manage.ps1](./管理面板/Scripts/Manage.ps1/Manage.ps1) 的 `MAINTENANCE_INDEX` 开始：它列出总面板、稳定功能 ID、包清单、原生 / 后台核心、构建产物、注册与状态的对应关系。总管理 CMD 只唤起相邻同名 VBS 后结束，VBS 隐藏调用该调度入口；只改源码，安装 release 的清单 / 脚本由哈希校验复制，勿手改部署副本。

从总目录只检查：

```powershell
powershell.exe `
  -NoProfile `
  -ExecutionPolicy Bypass `
  -File Scripts\Sync-PackageInfrastructure.ps1\Sync-PackageInfrastructure.ps1
```

开发者确认需要同步后，显式写入：

```powershell
powershell.exe `
  -NoProfile `
  -ExecutionPolicy Bypass `
  -File Scripts\Sync-PackageInfrastructure.ps1\Sync-PackageInfrastructure.ps1 `
  -Write
```

## 四、<span id="behavior">命令执行与失败处理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**交互脚本**　支持颜色的终端用绿色显示用途、影响和风险，用红色粗体显示确认提示。输入前恢复原样，按空回车继续。输入文字或空格会重新等待，`Ctrl+C` 或输入结束时停止。首屏不代替后续的范围选择、覆盖或删除确认。禁色和重定向输出使用纯文本。由右键菜单新开的控制台自行判断文字颜色能力。隐藏启动器不替它设置禁色。

在文件资源管理器对 `.lnk` 快捷方式执行 Jobs 右键动作时，操作使用背后的真实文件或文件夹。原生菜单处理器按解析后的目标筛选可用动作。缺失、循环或无法解析到文件系统路径的快捷方式会停止处理。永久删除仍需核对确认框中的实际路径，目标沿用该功能的本地磁盘及重解析点校验。

使用静态注册的目录功能可能在指向文件的快捷方式上显示，点击时会检查真实目标，仅目录能进入业务。更新对应功能后即可使用新增的快捷方式入口。

- **路径传递：** 使用注册表参数和原生进程参数传递路径，菜单仅启动对应包的 `Invoke.ps1`；不把项目路径拼成可执行的 PowerShell 表达式。目录背景、盘符根目录、中文、空格及 `&` / `%` 等特殊字符均按路径数据处理。
  - Flutter、CodeGraph 和 Git 写操作要求目标及父目录均为普通目录；符号链接、目录联接和其他重解析目录会被拒绝，避免操作落到另一个位置。
- **Git 远程：** 通过 Git 自身解析工作树与子模块，兼容 `.git` 文件、linked worktree 和上级工作树。打开时一个 remote 直接打开，多个 remote 在可见 PowerShell 中按空回车后用 fzf 选择，不自动采用分支关联或 `origin`；列表显示远端名和脱敏网页地址，↑/↓ 或 Tab 选择、回车确认，取消行 / ← / Esc / Ctrl+C / 空选及失败不打开浏览器。单 remote 无需 fzf，多 remote 缺少或损坏 fzf 时显示修复提示并停止。复制功能仍优先当前分支关联 remote，再选 `origin`，最后只接受唯一 remote，保留原地址；浏览器转换移除凭据，拒绝本地路径和非网络协议。
- **还没配置远端**　执行 `git init` 后，选择「打开 Git 远程地址」或「复制 Git 远程地址」。可以粘贴不含密码或令牌的 `HTTPS` 或 `SSH` 地址。没有现成地址时，在地址提示处直接回车，再按回车同意创建 GitHub **公开空仓库**。在确认处输入其他内容可取消。核对 `gh` 账号后，仓库名回车使用工作树根目录名，也可以手填。新建时会核对公开状态和仓库地址。复核本仓仍无远端后，写入 `origin`，再继续打开网页或复制原始地址。中途可按 `Ctrl+C` 停止。两项操作均不提交、不推送。
- **暂存范围**　带 `add` 的三个入口从所选文件夹定位最近的工作树根，在根目录执行 `git add -A -- .`。即使右键的是子目录，也会暂存整个工作树的新增、修改和删除，包含未被忽略的隐藏文件。不会强制添加被忽略的未跟踪文件。已有的部分暂存也会更新。只想提交已挑好的内容时，用「commit+push」。
- **提交说明**　三项包含 `commit` 的操作都会询问说明。输入文字后按回车提交，直接回车使用空说明。暂存区没有改动时也可创建无文件变化的提交。要取消请按 `Ctrl+C`。
- **推送目标**　「add+commit+push」和「commit+push」使用当前分支的上游，未设置上游时使用 `origin` 的同名分支。提交后再按回车推送并设置上游，输入其他内容则只保留本地提交。推送失败后，直接回车只重试推送，不会再次暂存或提交。
  - 推送前复核提交、分支和目标地址。Git hooks 按仓库原配置运行，若 hooks 改变提交树，停止推送并保留本地现场。
- **IDE：** 查询常规安装位置、PATH，以及 Visual Studio 的 `vswhere.exe`。非标准安装可把真实 IDE 可执行文件目录加入用户 PATH；Android Studio 也支持 `ANDROID_STUDIO_HOME`。缺失时提示并打开官方安装页后结束，不继续打开项目。
- **Flutter 依赖获取：** 选中工程后预览根目录、子包和示例，确认后共用根工程 SDK 逐包升级到约束内最新兼容版本并拉取。详见[统一菜单说明](./【WindowsOS】Flutter开发相关辅助工具/README.md#分层依赖准备)。
- **Flutter 项目体检：** 只读检查根项目与同源 SDK，运行 --version 和 doctor -v；Flutter 自身可能检查网络及更新 SDK 缓存。
- **Flutter 代码生成：** 回车确认后先 pub get，随后只执行直接依赖且具备配置的生成器；没有生成器时仅获取依赖。生成器可改写自己管理的产物，执行前保存修改，失败立即停止。详见[独立说明](<./【WindowsOS】Flutter 自动化生产代码/README.md#workflow>)。
- **Flutter SDK 安装/切换：** [独立 FVM 包](<./【WindowsOS】Flutter SDK 安装／切换（FVM）/README.md>) 先校验精确项目，健康工具复用；Git 单独体检，缺 fzf 时经确认用当前用户 WinGet 安装，缺 FVM 时用官方架构 ZIP 并校验 SHA-256。查询官方历史与最新版本后用 fzf 单选，离线只列就绪缓存；最终直接回车执行安装/切换、任意非空输入取消。项目外备份后只绑定当前根，保留配置字段并关闭父 Melos 同步，复核实际 SDK 版本；不设全局版本、不自动获取 pub 依赖。
- **CodeGraph：** 固定使用已核对命令行为的 `1.6.2`，兼容 Windows x64 / ARM64。每次体检 PowerShell / .NET、已有 [**Node.js**](https://nodejs.org/) / [**npm**](https://docs.npmjs.com/)、WinGet、CLI 随包 Node / [**SQLite**](https://sqlite.org/)；健康独立 CLI 可直接运行，未使用的缺失上游仅诊断。缺少健康 CLI 时，安装通道要求 Node `>=20 <25`；需要修复则从 WinGet 官方源动态筛选并精确安装最高 `24.x`，确认后强制重跑该版本官方安装器，再刷新本进程 PATH 并复检；安装器可能替换不兼容 Node、登记 PATH 和请求系统授权。然后检查官方 npm 源连通性，确认安装[官方包 `1.6.2`](https://www.npmjs.com/package/@colbymchenry/codegraph/v/1.6.2) 到本包私有前缀并复检。各层只尝试一次修复，失败停止；WinGet 自身不健康时打印官方修复来源。原生 Windows 不使用仅支持 WSL 2 的 [**Homebrew**](https://docs.brew.sh/Homebrew-on-Linux)。不主动升级健康工具，不启动 watcher / server，不安装 Git hooks。已有图写前只读核对精确 SQLite 数据库，写后要求 JSON 的绝对路径与完成状态匹配；拒绝父目录回退。详见[包说明](./【WindowsOS】更新代码地图（.codegraph）/README.md)。
- **Git 拉取：** [独立拉取包](<./【WindowsOS】拉取 Git 到最新/README.md>) 对非 Git 目录静默返回；有未提交内容时列出改动、空行确认。fetch 成功后保存 HEAD / index / 含未跟踪文件的快照，再 merge 唯一 upstream；冲突时可恢复、精确 `YES` 后放弃本轮改动，或输入允许为空的信息提交后重试。新提交和已确认放弃结果成为下一轮基线；保留原恢复锚点、不清除用户 stash、不递归子模块、不清理忽略文件或嵌套仓库。
- **更新开发环境（update）** 只在当前用户桌面背景注册。点击并按回车后开始[限定范围的开发工具升级](./【WindowsOS】更新开发环境（update）/Scripts/Update.ps1/README.md)。终端在同一行刷新工具报告的下载量或百分比，末尾 `| / - \` 轮换，按 `Ctrl+C` 停止后续更新。卸载菜单保留已升级工具和历史日志。
- **Git 动态代理：** [桌面独立配置包](<./【WindowsOS】配置 Git 动态代理/README.md>)只在当前用户 DesktopBackground 注册同名菜单；菜单安装不执行 Git 配置，菜单卸载不恢复已配置的 Git。用户 PATH 可能晚于机器 Git，使用专用终端入口或在 Sourcetree 等应用选择真实 shim；不宣称全部终端和 GUI 已被接管。
- **Flutter 依赖提取：** [独立提取包](<./【WindowsOS】提取 Flutter 第三方依赖/README.md>) 严格校验所选项目，终端自述回车后接受输出父目录，空行默认系统桌面；复用项目 FVM、Flutter 内置或 PATH 的健康原生 Dart，不下载工具。锁文件和包配置联合解析直接、间接与开发用非 SDK Pub 包，复制源码及许可证；缺少或过期记录时提示手动 `flutter pub get` 后重试。不会自动获取依赖，不包含单独解析的 CocoaPods/Gradle 依赖，不修改原项目或缓存。
  - 各类拉取按工程锁定版本与本次目标处理，原生编译只覆盖当前 target、flavor、模式和架构，不承诺其它配置或后续构建全部离线；Apple 目标须 macOS，Linux 桌面须 Linux。Pub 源码快照保持原格式；平台缓存另由“提取Flutter项目工程依赖”和“导入Flutter项目工程依赖”中的十个配对动作处理 Gradle、OpenHarmony、native、precache 与 Web，Apple 两类仅 macOS。归档记录宿主、工具版本、组件、锁指纹和文件 hash；导入先完整预检再 YES，同名不同内容拒绝覆盖，不执行快照脚本。native 是本机构建缓存、precache 只含 artifacts，node_modules 原生扩展要求兼容宿主 / Node，不保证任意跨宿主离线。
- **Flutter 依赖导入：** 在[统一 Flutter 菜单](./【WindowsOS】Flutter开发相关辅助工具/README.md)中选择“导入Flutter项目工程依赖 → 📤 导入 Flutter Pub 依赖”，CMD 输入或拖入完整导出目录；完整识别与校验通过后显示计划，精确 `YES` 才复制源码到当前项目独立 vendor 目录，备份并增量合并 `pubspec_overrides.yaml`。同名覆盖冲突拒绝，目录提示处空回车会持续询问，`Ctrl+C` 或 EOF 退出；最终确认处非 `YES` 取消；不执行依赖源码、不自动 pub get、不改全局缓存。当前仅支持独立 Flutter 项目；Pub workspace 根和成员均暂不支持，具体边界见[导入说明](./【WindowsOS】Flutter开发相关辅助工具/Scripts/Actions/import-dependencies/Scripts/README.md)。
- **日志：** 安装管理和业务终端分别保留日志。Git 远程可能包含凭据；不把原始凭据地址写入日志，复制动作仍按需求保留原地址。终端命令失败返回错误并停止当前流程，窗口保留到回车关闭。
  - Flutter 三项功能、CodeGraph、Git 暂存与提交、Git 拉取各自在可见的交互终端中运行本包业务，确认提示和执行结果保持可见。

注册表快照用于排查和恢复本工具菜单状态，保存在安装器输出的精确文件位置；不是整个注册表的备份。旧版本目录默认保留，正在运行的会话继续使用自己的版本文件。

- **Harmony 模拟器：** [独立包](<./【WindowsOS】新建 Harmony 模拟器/README.md>) 优先复用现有 Emulator CLI，缺工具时从 SDL 免登录镜像补齐。缺少本地系统镜像时从官方清单选择并下载，许可由本人确认。创建前检查宿主、命令能力及实例名称，保留已有实例。系统桌面、项目菜单与独立 `Run.cmd` 入口均新建实例，创建验证后由本人决定是否启动。Windows ARM、虚拟机等不受官方支持；Phone / Tablet / 2in1 / TV 等仅支持中国大陆，具体见[官方设备支持范围](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-emulator-devicetype)。

## 五、<span id="verification">验证与验收</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

面板主题、语言、偏好保存及中文路径保护的隔离验证见[主题与语言回归](./Tests/PanelPreferences.Tests.ps1/README.md)。当前跨平台检查通过；Windows 原生控件、不同 DPI 和系统切换仍须在目标桌面运行该回归及手动验收。

CMD 转发入口关闭继承的延迟展开，保留路径和参数中的 `!`。[NativeFixtures.ps1](./Tests/NativeFixtures.ps1/NativeFixtures.ps1) 是内部测试夹具：Windows 参数往返使用显式 UTF-8 的 C# 原生进程；创建真实符号链接缺少权限时只标记该项 `SKIP`，其余检查继续。测试不会开启开发者模式或修改用户权限，部分验证不能等同于原生菜单与真实 SDK 业务通过。

**Windows 原生隔离回归（2026-10-26）：** 在 Windows 11 ARM64 虚拟机、Windows PowerShell `5.1 Desktop` / `STA` 中，本目录纳入编排器的 **29 套回归**按套件取最近有效结果，为 **24 通过、5 部分验证、0 失败、0 超时**。数据来自全量运行与后续定向重测，历史汇总 `windows11-arm64-2026-10-26/summary.json` 未随当前项目提供，本次 EXE 不在该轮验证范围内。已覆盖原生参数往返、临时 Git 工作树、WinForms 控件事件、隔离注册表事务及临时 NTFS 文件运行权限；部分验证保留符号链接权限不足及原生构建、真实工具业务尚未执行的边界。此结果不改变前部最低 Windows 10 x64 目标，也不推定其它系统、架构或完整桌面功能已获支持。

macOS 逻辑回归可通过 [**Homebrew**](https://brew.sh/) 安装 PowerShell：`brew install powershell`，然后使用 `pwsh -NoProfile -NonInteractive -File ./Tests/FlutterSdkInspector.Tests.ps1/FlutterSdkInspector.Tests.ps1` 等入口；稳定版已改为 formula，见[官方安装说明](https://learn.microsoft.com/powershell/scripting/install/alternate-install-methods#install-on-macos-using-homebrew)。此方式无法运行 Windows 专属分支。

从根目录运行无第三方测试框架的回归：

```powershell
powershell.exe `
  -NoProfile `
  -ExecutionPolicy Bypass `
  -File Scripts\Sync-PackageInfrastructure.ps1\Sync-PackageInfrastructure.ps1

powershell.exe `
  -NoProfile `
  -ExecutionPolicy Bypass `
  -File Tests\Core.Tests.ps1\Core.Tests.ps1

powershell.exe `
  -NoProfile `
  -ExecutionPolicy Bypass `
  -File Tests\Installer.Tests.ps1\Installer.Tests.ps1

powershell.exe `
  -NoProfile `
  -ExecutionPolicy Bypass `
  -File Tests\SelectionPanel.Tests.ps1\SelectionPanel.Tests.ps1

powershell.exe `
  -NoProfile `
  -ExecutionPolicy Bypass `
  -File Tests\Worker.Tests.ps1\Worker.Tests.ps1

powershell.exe `
  -NoProfile `
  -ExecutionPolicy Bypass `
  -File Tests\PackageInstaller.Tests.ps1\PackageInstaller.Tests.ps1

powershell.exe `
  -NoProfile `
  -ExecutionPolicy Bypass `
  -File Tests\Architecture.Tests.ps1\Architecture.Tests.ps1

powershell.exe `
  -NoProfile `
  -ExecutionPolicy Bypass `
  -File Tests\ActionModules.Tests.ps1\ActionModules.Tests.ps1

powershell.exe `
  -NoProfile `
  -ExecutionPolicy Bypass `
  -File Tests\FlutterSdkInspector.Tests.ps1\FlutterSdkInspector.Tests.ps1

powershell.exe `
  -NoProfile `
  -ExecutionPolicy Bypass `
  -File Tests\FlutterVersionMgr.Tests.ps1\FlutterVersionMgr.Tests.ps1

powershell.exe `
  -NoProfile `
  -ExecutionPolicy Bypass `
  -File Tests\GitPuller.Tests.ps1\GitPuller.Tests.ps1

powershell.exe `
  -NoProfile `
  -ExecutionPolicy Bypass `
  -File Tests\FlutterDependencyExtractor.Tests.ps1\FlutterDependencyExtractor.Tests.ps1
```

Flutter打包 回归使用临时工程与假工具，覆盖项目识别、FVM 绑定、严格 mode / flavor 产物匹配、依赖和 APK 失败停止、Gradle 缓存复用，OpenHarmony 适配 SDK 能力 / DevEco 健康链 / HAP 与 APP 产物、失败后环境恢复，以及 Windows iOS 在任何 Flutter 命令前停止。运行 `Tests/FlutterPackager.Tests.ps1/FlutterPackager.Tests.ps1` 与 `Tests/FlutterHarmonyPackage.Tests.ps1/FlutterHarmonyPackage.Tests.ps1`，后者覆盖快捷动作的固定双产物参数、缺平台/FVM、取消/EOF、失败传播及聚合派发；原生 DLL、Explorer 显隐、CMD / fzf 交互与真实 Android / HarmonyOS 签名构建仍待 Windows 实机。

Android 模拟器检测修复的隔离回归见 [功能包说明](<./【WindowsOS】Android 模拟器检测与修复/README.md>)：使用假 ADB 与临时 AVD 覆盖真机排除、确认门禁、停机失败保护、备份与不缩容；不操作真实设备。`-Check` 只读诊断，容量配置写入后仍须启动复测；Windows PowerShell 5.1 隔离夹具已在上述虚拟机运行，MSVC 构建、Explorer 菜单及真实 AVD 启动和容量复测仍须在受支持宿主验收。

[项目与桌面菜单回归](./Tests/DesktopMenuOrderTests.cpp/README.md)在模拟的 Windows 接口下验证实际菜单源码、项目识别、命令绑定和桌面顺序。Windows 原生构建、资源管理器显示和设备操作另验。

Harmony 模拟器隔离回归从根目录运行 `Tests/HarmonySimulatorCreator.Tests.ps1/HarmonySimulatorCreator.Tests.ps1`，仅用临时目录与假 CLI 核对已下载镜像、创建能力、失败停止、无自动许可与桌面范围；不创建真实设备。相关组合回归同时检查唯一清单身份、独立 COM 注册、单包复制、基础设施覆盖及 58 项可选功能 / 23 个安装包的面板布局。Windows PowerShell 5.1 隔离夹具结果见本节汇总；MSVC DLL、Explorer 显隐、官方镜像与启动许可交互仍须在受支持的 AMD64 物理机验收。

核心回归覆盖独立包的参数转义、路径处理、远程网页转换、进程树超时清理和临时真实 Git 工作树。总安装器回归核对逐包操作计划、坏包隔离与失败后继续其它所选包；独立包安装器回归核对隔离注册、卸载、冲突保护、配置提交与事务回滚。架构回归将功能包单独复制到临时目录，检查包内容完整、功能业务归属和不依赖总目录的边界。业务模块回归覆盖各包独立导入与调用、项目门禁、Git 推送计划、暂存区保护及数据库只读检查，不运行真实安装入口或实际推送。FVM 选版回归另覆盖严格 pubspec、离线只选就绪缓存、取消不写项目、配置字段保留、备份与父项目保护，全部采用临时夹具。Git 拉取回归使用临时裸远端覆盖暂存 / 未暂存 / 未跟踪恢复、三选项重试、空提交信息、已有 stash 保护和失败停止。Flutter 依赖提取回归以临时夹具核对根项目门禁、路径不求值、系统桌面默认、健康 Dart 发现及 release 包内引擎完整性。仓库附带 Windows CI 配置，包含基础模板一致性检查及上述回归；但未推送触发，不能将其视为已通过的远程结果。

Flutter 动作的隔离回归从仓库根运行：

```powershell
powershell.exe `
  -NoProfile `
  -File Tests\FlutterDoctorCodegen.Tests.ps1\FlutterDoctorCodegen.Tests.ps1
```

该回归用临时项目和假工具检查严格项目识别、同源 SDK / FVM、七类配置计划、取消、默认 / 显式冲突标志、子进程失败传播及只读 Check 入口。两个包还各自提供 `Scripts/Check.ps1 -Target`，只打印计划，不调用 SDK、获取依赖或写生成文件。

`Tests/SelectionPanel.Tests.ps1/SelectionPanel.Tests.ps1` 另核对面板选择规则、普通屏 / 矮屏布局计算、空选门禁和安装 / 配置 / 卸载操作计划。面板按实际条目与工作区分组排布，当前 199 项可选功能对应 43 个安装包（2026-12-28 按清单与动作表核对）；选项超过可见区域时滚动内容，操作按钮始终固定，只有连固定操作区都无法容纳的工作区才停止。`Tests/FlutterFeatureSelection.Tests.ps1/FlutterFeatureSelection.Tests.ps1` 核对 36 个 Flutter 叶动作、旧状态兼容、精确替换、部分卸载及组内选择，`Tests/FlutterSelectionProbe.cpp` 检查原生白名单、指针版本、中文路径及空动作墓碑。回归通过不代替真实 WinForms 窗口、MSVC 构建与 Explorer 的验收。

交付已完成 macOS 逻辑检查及上述 Windows 原生隔离回归；**Explorer 中的菜单显示、真实功能包安装 / 卸载、剪贴板、IDE 与终端交互仍须在目标桌面验收**。管理 GUI 的隐藏后台、字符流日志和逐叶事务使用假安装模块隔离验证，见 `Tests/ManagementExecution.Tests.ps1/ManagementExecution.Tests.ps1`；完整日志终端的特殊字符路径、正文不求值、超长文件与不可读分支由 `Tests/ManagementLogTerminal.Tests.ps1/ManagementLogTerminal.Tests.ps1` 隔离检查；真实 WinForms 链接点击、新终端窗口、Windows PowerShell 5.1 与 WScript 无闪启动仍须 Windows 桌面验收。先用 `-Preview` 验证一至三列选项与底栏完整可见、悬停说明、全选 / 全不选、空选安装 / 卸载置灰且回车无效、配置全不选可保存，以及取消 / 关闭窗口。再依次验证首次组合安装、安装部分选择且保留其他已安装包、配置关闭功能、单独复制一包安装、卸载一包而保留其他包、目录空白处、磁盘根目录、中文特殊路径、依赖缺失提示及旧版逐项迁移。

官方实现依据：[当前用户菜单注册](https://learn.microsoft.com/windows/win32/shell/context-menu-handlers)、[Windows 11 经典菜单兼容入口](https://blogs.windows.com/blog/2021/07/19/extending-the-context-menu-and-share-dialog-in-windows-11/)。

## 六、<span id="markdown-toc">README 自动折叠目录</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

本仓含有效 `[toc]` 的文档使用 [**Typora**](https://typora.io/) 编写时保留本地标签；安装过滤器后，正常整文件暂存会根据当次正文生成默认收起的目录，不需要手工维护链接。规则按 [manifest.json](./.jobs-markdown-toc/manifest.json) 逐文件登记，覆盖本仓含标签的根说明、功能包文档及脚本目录说明，不接管无标签文档。正式工具与完整用法见 [.jobs-markdown-toc/README.md](./.jobs-markdown-toc/README.md)，脚本目录职责见 [Scripts/README.md](./Scripts/README.md)。过滤器需要 [**Node.js**](https://nodejs.org/) 20 或更新版本及 Git，不依赖 npm 包，不联网安装工具，也不是 Windows 菜单功能的运行依赖。

| 环节 | 实际内容与行为 |
| --- | --- |
| 本地编辑 | Typora 继续识别 `[toc]`，随正文标题动态更新。 |
| 整文件暂存 | `clean` 只读取 Git 传入的正文，生成带 `jobs-toc` 注释标记的 `<details>` 目录；工作区仍是 `[toc]`。 |
| 提交与推送 | 保存的是已经生成的目录，网页无需运行脚本；单独执行 push 不会重新生成旧提交。 |
| 检出与首次安装 | `smudge` 把本工具标记的目录还原成 `[toc]`；其他手写折叠块保留。 |
| 新电脑、新克隆或更新 Node 路径后 | 每个本地克隆运行一次 `install`；Git 不会从仓库自动信任或安装过滤器命令。 |
| 只暂存部分行、网页直接改标题或其他未安装环境 | 可能生成过期目录；`check` 与仓库 CI 校验会报错，不自动提交或回写。 |

目录包含正文二至六级标题，保留层级；已有唯一且可靠的语义 `id` 优先作为跳转目标，其余标题在发布形态使用可逆的非空 `span` 锚点，检出会撤销包装。多个合法目录标签及大小写原样保留。支持 ATX（`## 标题`）及单行 Setext 标题，忽略代码围栏、缩进代码、注释、YAML 头和 `pre / script / style / textarea` 示例区；这是本仓文档工具，不是完整 CommonMark 解析器。GitHub、GitLab 的折叠语法已有官方说明，Gitee 当前网页折叠效果仍待实际验收。

### <span id="markdown-toc-tool">[MarkdownToc.mjs 兼容入口](./Scripts/MarkdownToc.mjs)</span>

> **目的：** 保留仓内已有脚本调用方式；正式安装使用 `.jobs-markdown-toc/MarkdownToc.mjs`，统一管理清单内文档的目录转换。

- `install` 核对脚本所属 Git 根与属性规则，拒绝覆盖未知同名过滤器或 `process` 配置。
  - 只配置本仓 `filter.jobs-markdown-toc.clean / smudge / required`，记录当前 Node 可执行文件路径；脚本路径相对仓库根定位，兼容仓库改名或移动。
  - 恢复记录保存在本仓实际 Git 元数据目录的 `jobs-markdown-toc.json`；安装器会将本工具生成的目录还原成 `[toc]`，保留正文和其他折叠块。
- 日常修改正文或标题，保存后将改过的受控文档**整文件暂存**；在 Sourcetree 选择整个文件，避免使用“暂存选中行 / 区块”。
  - `check` 读取清单内所有文档的原始暂存内容，发现目录缺失或与已暂存标题不符时失败；它不读取工作区来冒充检查结果，也不把未暂存修改加入索引。
  - Git 差异视图可能显示生成后的目录；磁盘上的实际 README 仍保留 `[toc]`。
- `status` 显示本仓过滤器配置、受控文档数与清单路径；`preview` 将当前正文的发布版 Markdown 输出到标准输出，不改文件。
- `uninstall` 在本工具配置未被其他操作改动时恢复安装前配置，并把工作区 `[toc]` 展开成最新目录。
  - 不改全局 Git 配置、hooks、远端、分支或暂存区，不创建提交、不推送；停用后目录不再自动更新。命令结果显示在终端，错误写入标准错误，过滤器标准输出只包含文档。

从仓库根安装并查看状态：

```shell
node .jobs-markdown-toc/MarkdownToc.mjs install
node .jobs-markdown-toc/MarkdownToc.mjs status
```

仓库首次接入时，先在 Sourcetree 审查差异，再按[首次提交步骤](./.jobs-markdown-toc/README.md#first-adoption)将清单内**全部文档整文件暂存**，并把根 `.gitattributes`、完整 `.jobs-markdown-toc/` 工具目录及本仓实际改动的兼容脚本、测试和 CI 文件一并纳入待发布提交，再运行全清单 `check`。工具不会自动暂存，已有提交和暂存内容不会因安装而更新。

首次接入完成后，日常只改根 `README.md` 时可按下例操作；其它受控文档改动也分别整文件暂存：

```shell
git add -- README.md
node .jobs-markdown-toc/MarkdownToc.mjs check
```

新增或移动含标签文档时，先更新清单和根 `.gitattributes` 的精确路径，再运行 `install` 与 `verify`；将文档及对应清单、属性改动正常暂存后运行 `check`。已接入仓库的新克隆安装一次后按日常流程使用。

预览输出与停用分别使用：

```shell
node .jobs-markdown-toc/MarkdownToc.mjs preview
node .jobs-markdown-toc/MarkdownToc.mjs uninstall
```

回归验证使用 `node --test Tests/MarkdownToc.Tests.mjs/MarkdownToc.Tests.mjs`，只在临时 Git 仓库中测试暂存、检出和配置恢复，不操作本仓真实索引。CI 使用同一回归及 `check` 校验已提交目录，只有获得正常提交、推送后才会在远端执行；CI 不自动修复网页编辑产生的过期目录。过滤器机制依据 [Git 官方文档](https://git-scm.com/docs/gitattributes#_filter)，折叠写法见 [GitHub](https://docs.github.com/en/get-started/writing-on-github/working-with-advanced-formatting/organizing-information-with-collapsed-sections) 与 [GitLab](https://docs.gitlab.com/user/markdown/#collapsible-section) 官方说明。

## 七、<span id="project-statistics">项目统计与复核口径</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**状态：维护中，Windows 桌面验收待完成**；负责人 **Jobs** / [**JobsKits**](https://github.com/JobsKits)，未登记其他维护团队。功能数核验于 **2026-12-21**，本地验证基线见验证章节；统计章其余数据保留各自注明的日期。

本章除功能包数量与 7.6 源码行数外的数量统计日期为 **2026-10-19（Asia/Shanghai）**；功能包数量按当前清单与安装面板复核于 **2026-10-27**，7.6 源码行数按同日工作树重算。规模统计使用当前磁盘工作树，包含已存在的未提交新增功能。根目录无 `.codegraph/`，直接核对清单、源码、测试和 CI 配置，未建立索引。功能、依赖或目录变化时同步更新本章；超过一个迭代周期须重新复核。

### <span id="jobs-toc-heading-17" data-jobs-toc="v2">7.1、工具链与锁文件 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 类别 | 名称 / 版本 | 依据 / 锁定状态 |
| --- | --- | --- |
| 语言 / 运行时 | C#、Windows PowerShell `5.1` Desktop、.NET Framework 4.8 / WinForms | [管理面板](./管理面板/README.md) 在 STA 线程运行。 |
| 目标系统 / 最低版本边界 | Windows `10 / 11` 图形桌面，完整实机验收待完成 | [兼容矩阵](#windows-compatibility)区分旧系统探索、CPU 架构与外部工具要求；入口检查 Win32NT / Desktop / PowerShell 5.1，最低具体 Windows build 未统一强制。 |
| 构建 | 普通包直接部署脚本 / Dart 引擎；原生 Flutter 运行 / 打包 / 体检 / 代码生成及 Android / Harmony 模拟器、单文件权限 / 内容查看、隐藏文件及 Android Studio / VSCode 包使用现有 MSVC / Windows SDK；运行包另需系统 .NET csc | `【WindowsOS】从终端运行 Flutter 项目/Scripts/Build.ps1/Build.ps1`；按 Explorer 原生架构构建 C++ DLL，后台宿主为独立 .NET EXE，工具版本未锁定。 |
| Dart | 复用项目 FVM / Flutter / PATH 的健康原生运行时，未锁精确版本 | `【WindowsOS】提取 Flutter 第三方依赖/Scripts/Action.psm1` 及 `ExtractFlutterDependencies.dart`；最低 Dart 版本待矩阵核实。 |
| Node.js | 文档工具 `20+`；CI 为 `24` | `.jobs-markdown-toc/README.md`、`.github/workflows/windows-tests.yml`；仅工具 / CI 依赖，菜单安装不依赖 Node。 |
| 功能工具 | Git、IDE、Flutter、FVM、fzf、CodeGraph 按功能检查 | CodeGraph 精确限制 `1.6.2`；其它版本来源见[依赖表](#direct-dependencies)。 |
| 锁文件 | [NuGet 编译引用](./管理面板/packages.lock.json) | .NET Framework 4.8 与 Windows PowerShell 5 引用程序集只参与开发构建。 |

### <span id="jobs-toc-heading-18" data-jobs-toc="v2">7.2、源码与部署管理 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

本仓自有源码、功能目录与配套说明统一管理。功能目录不是独立后端服务，用户运行的是本地菜单、宿主、终端和工具链；安装单元与功能数量按下方当前目录及清单说明读取。

### <span id="jobs-toc-heading-19" data-jobs-toc="v2">7.3、界面、功能与后端规模 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 端 / 计数单位 | 页面数 | 子页面数 | 路由数 | 依据与边界（2026-10-19） |
| --- | --- | --- | --- | --- |
| Windows / 页面组件（WinForms Form） | `3` | `0` | `0` | 2026-10-28：总面板 / 独立 Flutter 共用同款功能选择组件；其它独立包使用 `Show-PackageOperation` 操作组件，分卷包增加 `Show-JobsVolumeLimit` 上限组件，按源码组件去重；不同操作模式和随包副本不重复计数。 |
| iOS / Android / Web | 不适用 | 不适用 | 不适用 | 本仓未交付这些平台应用；无 H5 / 跨端容器。消息框、文件选择、fzf、交互终端与外部 IDE 不计页面。 |

`Extensions.json` 于 **2026-12-28** 复核的功能 `Id` 去重数为 `43`，对应 43 个现行安装包。磁盘另保留八个旧 Flutter 兼容源码目录及一个已退役的 Sourcetree 源码目录，共 52 个源码目录。这些包当前没有各自独立 Git 元数据或 `.gitmodules`，按本仓普通目录聚合。注册表 `shell` 菜单与 PowerShell 方法是本地入口，不作为 Web 路由或后端 RPC。

| 后端统计项 | 结果与依据（2026-10-19） |
| --- | --- |
| 对外接口 HTTP / RPC / MQ | 均为 `0`；`Action.psm1` 为本地命令，没有对外服务监听；下载、Git 和包源请求仅为出站调用。 |
| 服务模块 / 部署单元 | 后端服务 `0`；客户端部署单元 `43` 个（2026-12-28），按 `Extensions.json` 对应包独立 release / 安装器计数。 |
| 核心业务表 | `0`；状态用 `settings.json`，备份用 CLIXML；目标代码地图数据库不归本仓所有。 |
| 业务状态机 | 后端业务状态机 `0`；本地安装 / 启用 / 停用、Git 冲突恢复属于操作流程，不算服务业务对象。 |
| 外部系统集成 | 未集成支付、短信、实名、ERP 等业务服务；条件工具集成列于依赖表，Git 目标服务随用户仓库变化，不固定远端数量。 |
| 定时任务 / 异步消费者 | `0` 个常驻调度任务 / MQ 消费者；仅用户触发的菜单与安装批次；Flutter 运行包按会话启动本地监督进程，不作为定时任务或后端服务计数。 |
| 中间件 | 无 Redis、MQ、搜索或对象存储部署依赖；不将目标工程的依赖算入。 |
| 运行时规模 | QPS、日增数据量不适用；本地缓存 / 日志存储量与执行耗时未测量。 |

本地命令工具不符合“页面 : 接口”的业务关系，页面与接口比例校验不适用。

### <span id="jobs-toc-heading-20" data-jobs-toc="v2">7.4、模块依赖与核心流程 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

以下为可编辑 [**Mermaid**](https://mermaid.js.org) 源码，虚线标出外部进程 / 系统边界。

```mermaid
flowchart TD
    A["总入口<br/>JobsExplorerManager.exe 或原 CMD"] --> B["总编排<br/>管理面板/Scripts/Manage.ps1/Manage.ps1"]
    B --> C["清单<br/>Extensions.json / 管理面板/Scripts/Catalog.psm1"]
    B --> D["唯一面板<br/>管理面板/Scripts/Installer.psm1<br/>按清单分组 / 内容滚动 / 底栏固定"]
    D --> P{"取消或 Preview?"}
    P -->|是| Q["返回选择或取消<br/>不部署、不写状态与注册表"]
    P -->|否| R["Catalog.psm1 生成计划<br/>安装保留未选包 / 配置保存全量状态<br/>卸载只处理已安装勾选项"]
    R --> E["各包安装入口<br/>包内 Scripts/Manage.ps1/Manage.ps1"]
    E --> F["包内 Scripts/PackageInstaller.psm1<br/>独立备份与部署"]
    F -.-> G["外部系统<br/>HKCU 菜单 / 用户 release 与状态"]
    G --> H["包内运行入口<br/>Scripts/Invoke.ps1"]
    H --> I["各包业务<br/>Scripts/Action.psm1"]
    I --> J["随包工具<br/>Common.psm1 / 提取包 Dart 引擎"]
    I -.-> K["外部 Git / IDE / FVM / Flutter / CodeGraph"]
    G --> N["Flutter 运行包<br/>原生 ContextMenu.cpp 只插入有效项目菜单"]
    N --> O["OpenCmd.ps1 / CMD<br/>Action.psm1 设备选择与日志重连"]
    O --> T["RunnerHost.cs 独立后台<br/>machine 协议 / 专属 Job / 文件日志"]
    T -.-> K
    L["维护模板<br/>Infrastructure + Sync-PackageInfrastructure.ps1"] -.->|维护时显式同步| F
```

```mermaid
flowchart TD
    A["资源管理器菜单<br/>PackageInstaller.psm1 注册项"] --> B["本包 Invoke.ps1<br/>解码路径、载入 Action.psm1"]
    B --> C{"精确目标与功能前提合法?"}
    C -->|否| D["停止 / 提示 / 记录日志"]
    C -->|是| E{"直接系统操作或写操作?"}
    E -->|打开或复制 Git 地址且无远端| G
    E -->|打开 / 复制| F["Action.psm1<br/>解析路径与远端后调用系统"]
    E -->|SDK / Pub / 代码地图 / Git| G["本包交互终端<br/>健康检查、来源显示与对应确认"]
    G -->|取消 / 检查失败| D
    G -->|确认| H["Action.psm1 / 自有 Dart 引擎<br/>执行业务并检查结果"]
    H -->|失败 / 冲突| I["按功能停止或提供快照恢复选择"]
    H -->|成功| J["展示结果 / 日志路径"]
    F -.-> K["外部系统 / IDE / 浏览器 / 剪贴板"]
    H -.-> L["外部工具 / 远端 / 目标项目"]
```

```mermaid
flowchart TD
    A["打开或复制 Git 远程地址"] --> B{"已配置远端？"}
    B -->|是| C["沿用现有远端选择规则"]
    B -->|否| D["终端询问远程地址"]
    D -->|粘贴| E{"HTTPS 或 SSH 地址有效？"}
    E -->|否| D
    D -->|空回车| F{"创建公开 GitHub 仓库？"}
    F -->|取消| X["停止，不写入 origin"]
    F -->|回车同意| G["核对账号与仓库名<br/>默认工作树根目录名"]
    G --> H["创建公开空仓，核对公开状态和地址"]
    H --> I{"校验通过且本仓仍无远端？"}
    E -->|是| I
    I -->|否| X
    I -->|是| J["新增并复核 origin"]
    J --> K{"原来选择的动作？"}
    C --> K
    K -->|打开| L["打开仓库网页"]
    K -->|复制| M["复制原始地址"]
```

```mermaid
flowchart TD
    A["核对工作树根，含 push 时预检目标"] --> B{"入口包含 add？"}
    B -->|是| C["从仓库根执行 git add -A -- ."]
    C -->|仅add| X["保留暂存结果"]
    B -->|commit+push| D["沿用当前暂存区"]
    C -->|包含 commit| E["询问提交说明，空回车留空"]
    D --> E
    E --> F["提交一次，允许无文件改动"]
    F -->|add+commit| G["仅保留本地提交"]
    F -->|包含 push| M{"回车确认推送？"}
    M -->|非空| G
    M -->|是| H{"原提交、分支和推送目标仍一致？"}
    H -->|否| I["停止，保留已完成的操作"]
    H -->|是| J{"推送成功？"}
    J -->|是| K["推送完成"]
    J -->|否| L{"回车重试推送？"}
    L -->|是| H
    L -->|否| I
```

### <span id="jobs-toc-heading-21" data-jobs-toc="v2">7.5、功能实现清单 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 类目 | 是否涉及 / 实现与证据 |
| --- | --- |
| 网络 / 安全 | 涉及 Git 认证复用与官方 HTTPS 下载；FVM ZIP 校验 SHA-256，见 `【WindowsOS】Flutter SDK 安装／切换（FVM）/Scripts/Action.psm1`；没有自有 OAuth / JWT / Session、接口加解密、证书绑定或密钥托管。 |
| 数据 / 缓存 / 迁移 | 涉及每包 JSON 状态、CLIXML 菜单备份、release / logs / tools、旧总状态逐包迁移；见 `Infrastructure/PackageInstaller.psm1` 及各包副本。无自有业务数据库、通用数据库迁移。 |
| 端能力 | 注册表经典菜单、剪贴板、IDE / 浏览器 / 终端启动，分别由包内 `Action.psm1` 实现；蓝牙、推送、定位、相机、相册、生物识别、扫码、NFC、支付、系统分享未实现。 |
| 国际化 / 分析 / 崩溃 | 当前中文文案，未发现国际化资源框架、分析 SDK 或崩溃上传 SDK；只保留本地诊断日志。 |
| 热更新 / CI / 环境 | 没有远程热更新服务；重装生成包 release，正在执行会话保持自己的版本；CI 见 `.github/workflows/windows-tests.yml`，dev / test / prod 未分离 API。 |
| 后台 Flutter | `JobsFlutterRunner` 以原生 COM 动态隐藏、CMD 选择设备及读取文件日志，Win32 detached 宿主持有 Flutter 专属 Job，r / R / s 通过 machine 协议控制；真实 Windows 菜单、编译与关闭 CMD 存活待实机验收。 |
| 后端能力 | 无幂等服务、限流、熔断、分布式锁、服务事务、链路追踪、灰度、对账。每包安装事务 / 回滚、Git 快照及进程超时属于本地保护，不宣称后端能力。 |
| 权限 / 隐私 / 日志 | 仅当前用户 `HKCU`，不提权；外部地址日志脱敏、原始地址按复制功能需求保留；路径不拼接为表达式。见 `Common.psm1`、`PackageInstaller.psm1`。不收集遥测；尚无单独产品隐私声明，发布前按实际分发方式核实。 |

### <span id="jobs-toc-heading-22" data-jobs-toc="v2">7.6、业务代码占比 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

源码行数快照日期 **2026-10-29**。以本仓 `git ls-files -c -o --exclude-standard` 返回的现存普通文件为候选，纳入该快照当日清单登记的二十四个功能包（统一 Flutter 包内物理副本分别计数）、管理面板、唯一总入口与各包管理入口、基础设施及隔离测试；八个未登记的旧 Flutter 兼容目录不纳入。功能包均为本仓普通源码目录，该快照不等于远端已发布代码，也不代表现行 23 包清单的重算结果。

按物理行数（含空行、注释）计算。纳入 `.ps1`、`.psm1`、`.cmd`、`.mjs`、`.json`、`.yml`、`.yaml`、`.dart`、`.cpp`、`.h`、`.cs`、`.def` 和根 Git 属性 / 忽略配置。业务为登记包内 `Action.psm1`、Dart 引擎、原生菜单桥接 / 识别 / 后台宿主、模拟器创建 / 修复核心、Harmony SDK、ProjectSetup 环境 / 平台 / 阶段业务模块与动作业务模块、运行权限的 `RunPermissions.ps1 / ChangeRunPermission.ps1`、隐藏文件的 `ToggleHiddenFiles.ps1`、两份 `ProjectEligibility.ps1`、文件查看的 `FileViewer.ps1`，以及 Git 动态入口 `Configure.ps1`、`Policy.ps1`、`NetworkPolicy.psm1`；`Tests/` 单列，其余为配置与脚本。排除 Markdown、资源、锁文件、第三方、生成代码、依赖和构建产物；本表不衡量去重后的逻辑复杂度。

| 类别 | 文件数 | 行数 | 行数占比 |
| --- | --- | --- | --- |
| 业务代码 | `100` | `17,956` | `24.59%` |
| 测试代码 | `60` | `8,932` | `12.23%` |
| 配置与脚本 | `287` | `46,124` | `63.17%` |
| 纳入合计 | `447` | `73,012` | `100.00%` |
| 第三方源码（排除） | 候选中未发现 | — | 不参与分母 |

```mermaid
pie showData
    title 2026-10-29 自有源码物理行数占比
    "业务代码" : 17956
    "测试代码" : 8932
    "配置与脚本" : 46124
```

## 八、<span id="direct-dependencies">直接依赖与风险</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

统计日期 **2026-10-28**。扩展包未内嵌第三方 PowerShell / npm / Pub 源码包，第三方嵌入式直接源码包为 `0`；一键配置选 jEnv 时会运行时下载作者源码到用户缓存，Dart 引擎只用标准库。下表统计直接工具及 CI 依赖，公有来源、私库地址不适用，不合计传递依赖，也不统计被操作项目的依赖。许可证为官方上游声明，具体分发版本须再核 LICENSE / NOTICE。

| 直接依赖 | 版本 / 来源 | 许可证 | 用途 / 是否仍在使用 |
| --- | --- | --- | --- |
| MSVC / Windows SDK / vswhere | 复用现有版本，未锁定；[官方来源](https://visualstudio.microsoft.com/visual-cpp-build-tools/) | Microsoft 分发条款；不随包内嵌 | 是，原生 Flutter 运行 / 打包 / 体检 / 代码生成及 Android / Harmony 模拟器、单文件权限 / 内容查看、隐藏文件及 Android Studio / VSCode 包安装时构建原生 COM DLL。缺失停止，不自动安装。 |
| Windows PowerShell / .NET / WinForms | 系统 `5.1` Desktop；[Microsoft](https://learn.microsoft.com/powershell/scripting/windows-powershell/overview) | Windows 系统组件许可，不套用 PowerShell 7 的开源许可 | 是；系统运行与面板。 |
| Git | 未锁定；[公有来源](https://git-scm.com/) | [GPL-2.0](https://github.com/git/git/blob/master/COPYING) | 是，按功能需要；远端解析与绑定、拉取、暂存、提交和推送。 |
| Flutter / Dart | 目标项目或健康本机版本，未锁定；[Flutter](https://github.com/flutter/flutter) / [Dart](https://github.com/dart-lang/sdk) 公库 | [Flutter BSD-3-Clause](https://github.com/flutter/flutter/blob/master/LICENSE) / [Dart BSD-3-Clause](https://github.com/dart-lang/sdk/blob/main/LICENSE) | 是；Pub、SDK 校验、运行提取引擎。 |
| DevEco Studio / Command Line Tools / Emulator | 复用本机已有且支持创建实例的版本，未锁精确版本；[华为官方命令说明](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-emulator-command-line) | 华为软件 / SDK 许可；不随包分发，许可由本人按官方交互确认 | Harmony 模拟器只选已下载镜像；缺工具或镜像停止，不自动安装、下载或接受协议。 |
| protoc / protoc-gen-dart | 复用用户已安装版本，未锁定；[protoc](https://github.com/protocolbuffers/protobuf) / [Dart 插件](https://pub.dev/packages/protoc_plugin) 官方来源 | 上游 BSD-3-Clause；不随包分发 | 仅配置 protobuf 生成时使用，缺失停止、不自动安装；目标项目的生成器依赖与系统 LLVM 需求按项目配置维护。 |
| JEnv-for-Windows | 首次克隆作者 main 后记录 commit，缓存不自动更新；[公有来源](https://github.com/FelixSelter/JEnv-for-Windows) | [Apache-2.0](https://github.com/FelixSelter/JEnv-for-Windows/blob/main/LICENSE) | 一键配置的可选 Java 管理；仅调用 add/local 模块，不将源码内嵌到扩展包。 |
| Gradle | 工程 Wrapper 固定版本；[官方分发](https://services.gradle.org/distributions/) | [Apache-2.0](https://github.com/gradle/gradle/blob/master/LICENSE) 及分发包内第三方条款 | 校验 SHA-256 后预填标准 Wrapper 缓存与构建插件解析；不自动升级工程版本。 |
| Temurin JDK | 用户选择主版本，官方 API 解析具体包；[Adoptium](https://adoptium.net/) | GPL-2.0 with Classpath Exception，按实际发行包核对 | 可选用户缓存 JDK；不将 JDK 随扩展包分发。 |
| FVM | 官方最新 ZIP 或健康本机版，未锁精确版本；[公库](https://github.com/leoafarias/fvm) | [MIT](https://github.com/leoafarias/fvm/blob/main/LICENSE) | 是；项目 SDK 安装 / 切换，代码中接受 `btwld` / `leoafarias` 官方发行路径。 |
| fzf | 健康本机版 / WinGet，未锁定；[公库](https://github.com/junegunn/fzf) | [MIT](https://github.com/junegunn/fzf/blob/master/LICENSE) | 是；SDK 版本单选。 |
| WinGet | 系统健康工具，未锁定；[公库](https://github.com/microsoft/winget-cli) | [MIT](https://github.com/microsoft/winget-cli/blob/master/LICENSE) | 是，FVM 缺 fzf，或 CodeGraph 缺健康 Node/npm 时经确认安装依赖；分发包条款按各包核实。 |
| CodeGraph | **精确 `1.6.2`**；[公有 npm 包](https://www.npmjs.com/package/@colbymchenry/codegraph/v/1.6.2) | [MIT](https://github.com/colbymchenry/codegraph/blob/main/LICENSE) | 是；`【WindowsOS】更新代码地图（.codegraph）/Scripts/Action.psm1` 按版本门禁并安装到私有前缀。 |
| Node.js / npm | 文档 Node `20+`、CI Node `24`；CodeGraph 安装通道 `>=20 <25`，WinGet 修复精确选择 `24.x`；[Node](https://nodejs.org/) / [npm](https://docs.npmjs.com/) 公有来源 | [Node MIT 及附带第三方条款](https://github.com/nodejs/node/blob/main/LICENSE)；npm 实际分发版完整条款待核实 | 是；文档 / CI 与 CodeGraph 安装工具链；健康 CLI 业务复用随包运行时。 |
| `actions/checkout` | `v4`，直接 CI 公库 [actions/checkout](https://github.com/actions/checkout) | [MIT](https://github.com/actions/checkout/blob/main/LICENSE) | 是；工作流检出，浮动 major tag 未锁 SHA。 |
| `actions/setup-node` | `v4`，直接 CI 公库 [actions/setup-node](https://github.com/actions/setup-node) | [MIT](https://github.com/actions/setup-node/blob/main/LICENSE) | 是；工作流 Node 24，浮动 major tag 未锁 SHA。 |
| IDE / Windows Terminal / 浏览器 | 用户本机版本，产品来源见功能列表 | 各产品分发许可；非随包第三方代码 | 是，按功能选择；缺失提示官方安装页。 |

**处置边界：** Git 的 GPL-2.0 明确列示，当前调用独立 CLI，不将其源码或二进制内嵌分发；若未来打包这些工具，应按实际组件重新审查。FVM / fzf / Flutter / Node / Git 等浮动环境须保留实际版本与来源；CodeGraph 固定旧版本应在兼容回归后才调整。CI `windows-latest`、major actions tag 与 Node major 未锁具体镜像 / SHA / 补丁，重跑环境可能变化。未做完整安全公告、CVE 与归档状态审计，不能据此认定不存在漏洞或停止维护风险。

## 九、<span id="runtime-environments">运行环境与常见问题补充</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 场景 | 配置位置 / 操作 |
| --- | --- |
| 环境准备 / 启动 | 使用 Windows 图形桌面与系统 PowerShell 5.1，双击 `管理面板/JobsExplorerManager.exe` 或根 `【Windows】🧩管理资源管理器扩展.cmd`；也可按第二章运行 `Scripts/Manage.ps1/Manage.ps1 -Mode Manage`，追加 `-Preview` 只预览。原生 Flutter、Android / Harmony 模拟器、单文件权限 / 内容查看、隐藏文件及 Android Studio / VSCode 包需要现有 MSVC / Windows SDK，其它包直接部署脚本；各功能运行依赖按包检查。 |
| 构建 / 分发 | Flutter 运行包编译原生桥接与后台宿主，打包 / 体检 / 代码生成及 Android / Harmony 模拟器、单文件权限 / 内容查看、隐藏文件及 Android Studio / VSCode 包仅编译独立原生桥接；其它包直接部署；独立复制某包即可交付，`Extension.json` 和 `Scripts/` 必须完整。安装由 `PackageInstaller.psm1` 校验并保存 release，不手工拷贝半个包。 |
| 测试 | 第五章保留全部行为回归命令；CI 另含 `Tests/Catalog.Tests.ps1/Catalog.Tests.ps1`。目录只读校验使用 `node ./.jobs-markdown-toc/MarkdownToc.mjs verify`；`check` 检查原始索引，不能替代 Windows 菜单验收。 |
| dev / test / prod | 无服务器地址或三套 API 环境；源码开发、临时夹具测试、当前用户安装状态分别管理。`Extensions.json` 控制总包清单，包内 `Extension.json` 控制菜单身份，安装状态 `settings.json` 和系统位置见第三章。 |
| PowerShell 7 / 非 STA | 菜单入口要求 Desktop 5.1 与 STA；用 `.cmd` 启动，不用 `pwsh` 直接运行面板。 |
| 缺工具 / 目标不合法 | 功能在点击时校验；修复精确目标与对应依赖后重试，不跨目录猜测项目。企业策略阻止脚本时由设备策略处理。 |
| 离线 | 不提供 API 假数据；FVM 仅列已就绪缓存，Pub / Git / CodeGraph 的联网失败按功能停止并保留日志。 |
| 状态与菜单不一致 | 检查当前用户包状态、release、日志及经典菜单；单包失败停止其事务，不通过删除全部注册表或卸载其它软件排障。 |

Windows 回归仅写入临时工程、临时 NTFS 文件 ACL 及 GUID 隔离的当前用户注册表子键，结束后清理或恢复；Git 操作限定临时仓库。实际用户菜单、系统策略与 SDK 环境保持原状；真实安装 / 卸载、依赖下载及业务仓库提交 / 推送未执行，桌面交互和实际工具链业务仍按第五章验收。

Flutter SDK 获取前的[网络预检模块](./【WindowsOS】Flutter开发相关辅助工具/Scripts/SdkDownloadRoute.ps1/README.md)只影响当前请求及子进程；显式源与代理（含空值）保留，AUTO 核验精确官方／CFUG 公开制品与已有代理，失败持续获取并轮换坏路线。隔离回归见[网络证据与重试](./Tests/SdkNetworkRoute.Tests.ps1/README.md)及[三仓分发、独立包与 CLI](./Tests/SdkNetworkIntegration.Tests.ps1/README.md)；实际 Windows 原生 BITS／PAC、桌面交互和企业代理仍需目标机器验收。

文件分卷隔离回归：`Tests/FileVolumes.Tests.ps1/FileVolumes.Tests.ps1` 与 `Tests/FileVolumesMenuProbe.cpp`，覆盖完整多选显隐、特殊路径、数字卷序、真实跨块拆分 / 重组、缺卷 / 重复 / 空卷、禁止覆盖和失败候选保留。右键始终保留原件，Windows PowerShell 5.1、MSVC / Explorer 与真实锁仍须目标机验证。

单文件内容查看隔离回归：`Tests/FileContentViewer.Tests.ps1/FileContentViewer.Tests.ps1` 与 `Tests/FileViewerMenuProbe.cpp`，覆盖大小阈值、精确 YES / 取消 / EOF、特殊路径、UTF-8 / UTF-16 / UTF-32、采样 / 输出跨块、终端控制字符、疑似二进制和无换行大文本。只用临时文件和本包注册计划，不注册真实菜单；Windows PowerShell 5.1、MSVC 与 Explorer 真实交互仍需目标桌面验收。



<!-- JOBS_TERMINAL_STYLE_V1:BEGIN -->

> Windows 终端配色保护：支持完整颜色查询的交互控制台会先保存当前会话默认前景、背景与16色色表，再临时使用黑底白字和统一强调色；正常结束、业务失败及可捕获中断后恢复。用户运行中自行改动的颜色保留并提示，不修改用户主题、共享 Profile、注册表或全局策略。快照不包含进入前任意叠加的临时文字样式。非控制台、重定向、`NO_COLOR`、Sourcetree 及无法可靠保存／恢复颜色的环境保持原状态或降级为纯文本。

> 强制结束进程或终端崩溃无法保证自动恢复。恢复失败时保留并提示本轮 `%TEMP%\JobsTerminalStyle-<PID>-*.ps1` 恢复脚本，需在原控制台核对后运行；不要通过重置用户配置恢复。`-ExecutionPolicy Bypass` 如被入口使用，仅作用于本次子进程，不持久修改策略。

> 验证范围：已完成 PowerShell 语法、参数／退出与隔离生命周期核验；Windows 原生控制台的显示、按键与 `Ctrl+C` 实机验证尚未完成。

<!-- JOBS_TERMINAL_STYLE_V1:END -->

**面板标题与对齐：** 主标题为“自定义Explorer右键菜单”；原有图标和功能名分别放入固定图标列、文字列，逐行对齐，长文字按可用空间换行。点击复选框、图标、文字、普通状态区和行内空白均仅切换对应项一次，失败日志链接保留原动作，主题及语言切换继续保留窗口、勾选与运行状态。未安装项在卸载操作下保留勾选但禁用，不进入卸载计划；本人全不选仍可清空选择。

**卡片布局：** 默认 Flutter 分组放右侧，其余功能放左侧。按住分组标题拖动，可在蓝色插入线处松开，同列排序或跨列移动；高卡片可在标题上半区之前、下半区之后插入，无需滚到卡片底部。拖到列表边缘会继续滚动。布局按面板范围自动保存，窄屏折为一列，切换操作、语言或执行任务时均保留勾选与状态。红色“清除构建产物”入口在安装／更新和卸载主按钮右侧；自动清理复选框紧邻部署位置选择。


<!-- JOBS_SOURCE_SCRIPT_PACKAGES -->
**同名脚本包：** [【Windows】🧩管理资源管理器扩展.vbs](./%E3%80%90Windows%E3%80%91%F0%9F%A7%A9%E7%AE%A1%E7%90%86%E8%B5%84%E6%BA%90%E7%AE%A1%E7%90%86%E5%99%A8%E6%89%A9%E5%B1%95.vbs/README.md)。源码路径与发布目录的 flat 资源名分开维护。
<!-- /JOBS_SOURCE_SCRIPT_PACKAGES -->

所选文件／文件夹提供独立功能“永久删除（不进回收站）”（`permanent-delete`）。二次确认框沿用管理面板的语言和主题，隐藏两项选择及标题栏系统按钮。左侧红底白字“确认”，右侧蓝底白字“取消”，默认取消，普通回车或 Esc 可取消。确认前预检并固定完整树句柄，确认后直接删除。支持本地盘普通项目，拒绝所有重解析点与关键系统目录。路径及规模限制、两架构原生成品、独立分发包和实机验证范围见[功能说明](./【WindowsOS】永久删除（不进回收站）/README.md)。

所选文件／文件夹新增“🙈 隐藏所选项目 / 👁️ 显示所选项目”，对应独立 `file-visibility` 包。已隐藏时只显示恢复动作，可见时只显示隐藏动作。多选状态混合时提供两个批量动作。它修改所选对象 Hidden 属性；已有桌面菜单 `hidden-files-toggle` 继续只切换全局显示偏好。先通过系统“隐藏的项目”或已有菜单让隐藏对象可选，再右键恢复显示；其它属性和子项保留。源码／隔离发布已验，Windows 原生 DLL 构建及菜单点击待目标机验证，详见[功能说明](<./【WindowsOS】隐藏 ／ 显示所选项目/README.md>)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>

构建产物清理隔离回归：`pwsh -NoProfile -File Tests/BuildArtifactCleaner.Tests.ps1/BuildArtifactCleaner.Tests.ps1`。测试只操作临时工程，覆盖 Flutter、Android 多模块、OpenHarmony、未知工程 / iOS 拒绝、确认取消、链接 / 联接保护和源码保留；Windows PowerShell 5.1 隔离夹具已验，Explorer 真实右键调用及用户工程操作仍需目标机验收。

隐藏文件与 IDE 门禁回归：`Tests/HiddenFiles.Tests.ps1/HiddenFiles.Tests.ps1`、`Tests/HiddenFilesMenuProbe.cpp`、`Tests/IDEProject.Tests.ps1/IDEProject.Tests.ps1`、`Tests/IDEProjectMenuProbe.cpp`，覆盖动态下一动作、陈旧菜单幂等目标、只写普通隐藏文件设置、空目录 / Android / Flutter / iOS 正反例与旧静态入口清退；不修改真实 Explorer 偏好或打开 IDE。MSVC 与 Explorer 展示仍须 Windows 目标机验证。

运行权限与 Harmony 检测回归：`Tests/RunPermissions.Tests.ps1/RunPermissions.Tests.ps1`、`Tests/HarmonySimulatorRepairer.Tests.ps1/HarmonySimulatorRepairer.Tests.ps1`；前者已在临时 NTFS 文件验证 `ExecuteFile` ACL 授予、解除与恢复，后者仅使用假 CLI。配套原生构建回归覆盖三个功能包；MSVC 编译、Explorer / DevEco 真实入口及实际业务文件的运行效果仍需独立验收。

Flutter 一键配置仪表盘：`Tests/FlutterProjectSetup.Tests.ps1/FlutterProjectSetup.Tests.ps1`、`Tests/FlutterProjectSetupDashboard.Tests.ps1/FlutterProjectSetupDashboard.Tests.ps1`、`Tests/FlutterProjectSetupLogTail.Tests.ps1/FlutterProjectSetupLogTail.Tests.ps1` 与 `Tests/FlutterProjectSetupVersion.Tests.ps1/FlutterProjectSetupVersion.Tests.ps1` 覆盖 SDK / Gradle / 状态 / 原始输出 / 版本 / 可拖分隔、项目路径切换、阶段耗时与版本、独立滚动范围、终端配色、圆键动画、菜单逐层返回、输入等待、暂停计时、关窗选择与配置结束边界。作业暂停与恢复、原生控制台嵌入及 Windows 5.1 安装器须目标环境验证。[完整流程与日志](./【WindowsOS】Flutter开发相关辅助工具/README.md#一键配置与-gradle-插件下载)。
