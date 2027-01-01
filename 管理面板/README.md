# Jobs 资源管理器扩展管理

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、打开和预览](#jobs-toc-heading-2)
- [二、源码和构建](#jobs-toc-heading-3)
- [三、权限与验证](#jobs-toc-heading-4)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：36（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本次「🌿 Git操作」支持分别管理[➕ 仅add](../【WindowsOS】仅add/README.md)（`git-add`）、[📝 add+commit](../【WindowsOS】add+commit/README.md)（`git-add-commit`）、[🚀 add+commit+push](../【WindowsOS】add+commit+push/README.md)（`git-add-commit-push`）、[📤 commit+push](../【WindowsOS】commit+push/README.md)（`git-empty-commit-push`）。其中 `commit+push` 沿用旧标识。打开和复制 Git 远程地址支持在终端补齐 `origin` 或确认新建公开仓库。安装或卸载本身不执行 Git 操作。

在 Windows 10 / 11 x64 上完整解压 `WindowsOS@Extension`，双击 [**JobsExplorerManager.exe**](./JobsExplorerManager.exe)。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、打开和预览 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

日常使用无需安装开发工具即可打开面板。需要系统自带的 Windows PowerShell 5.1 Desktop、.NET Framework 4.8 和图形桌面。部分扩展安装时另需 MSVC 和 Windows SDK，详见[Windows 扩展说明](../README.md)。

保留 `.exe.config`、`Scripts`、上层 [Extensions.json](../Extensions.json) 和清单中的功能包。单独复制 EXE 会缺少面板和功能资源。

默认空选，确认后才执行勾选项。只预览请在本目录的 PowerShell 运行 `.\JobsExplorerManager.exe -Preview`。原有根目录 [.cmd](../【Windows】🧩管理资源管理器扩展.cmd) 和 [.vbs](../【Windows】🧩管理资源管理器扩展.vbs/【Windows】🧩管理资源管理器扩展.vbs) 在默认或仅预览时优先使用 EXE，缺少 EXE 或传入 `-Mode` 时保留原脚本入口。

**双端管理面板**　点击截图查看原图。下表的 Windows 截图来自 2026-12-22 的 197 项版本，尚未包含「加入父仓库」。

当前清单有 199 个安装项。[🏠 打开项目官网](../【WindowsOS】打开项目官网/README.md)位于「打开 README.md」之后。新增的[🪆 加入父仓库](../【WindowsOS】加入父仓库/README.md)默认排在「仅push」与「Git 提交回退」之间。

| 操作 | **macOS · Finder** | **Windows · 资源管理器** |
| --- | --- | --- |
| **勾选功能** | [![macOS · Finder · 勾选功能](./Screenshots/macOS/manager.png)](./Screenshots/macOS/manager.png) | [![Windows · 资源管理器 · 勾选功能](./Screenshots/manager.png)](./Screenshots/manager.png) |
| **组内排序** | [![macOS · Finder · 组内排序](./Screenshots/macOS/edit.png)](./Screenshots/macOS/edit.png) | [![Windows · 资源管理器 · 组内排序](./Screenshots/edit.png)](./Screenshots/edit.png) |

**卸载与清理**　使用默认程序安装位置时，卸载中可点「🧹 清除构建产物」。清理中可切换到「卸载所选功能」再点「卸载所选」。仅切换不会提交。每次只排一个后续操作，按本次已选范围执行，排队后显示「等待中」。前一项成功且日志读完后才启动下一项，两次操作分开计时，结果写入同一日志。卸载只涉及原选择中仍已安装的项目。前一项失败或卸载目标全部失效时，日志会标明「未执行」。期间禁止安装、重复提交和切换安装位置。

**安装项图标**　每项功能名称前都有图标。切换语言、编辑顺序或选择卸载时，图标跟随原功能。面板按功能标识绘制图形，无需额外安装表情字体。

**组内顺序**　总面板和独立面板都可分别调整每组的功能顺序。点「✍️ 编辑」后可用浅绿 ↑ 和浅黄 ↓ 逐格移动，或在此组拖动插入。首行不可上移，末行不可下移，中间行均可双向移动。高对比度模式保留系统配色。「✅ 完成」与编辑按钮等宽，按当前界面语言中较宽的文字收紧两侧空隙。完成后保存在当前用户的面板偏好目录，预览模式不写入顺序。

七个编程语言组沿用各自的 `language-<语言>-order.txt`。其余组共用 `panel-row-order.txt`，按动作 ID 匹配。仅调整可见项目，不改变勾选、启用状态和其他组。Flutter 与前端包在原菜单层级内读取顺序，旧版原生扩展需更新后生效。不同扩展包之间的顶层顺序由资源管理器决定。

直接在「安装 / 更新」与「卸载」之间切换，已有勾选保留。拖宽窗口或最大化可并排查看两列功能，缩窄后临时合并为一列。分组顺序仍按原来的设置保存。

需要复查窗口外观时，按[原生窗口截图测试](../Tests/PanelPreferences.Tests.ps1/README.md)打开预览，分别记录勾选、排序和窄窗状态。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、源码和构建 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 文件 | 作用 |
| --- | --- |
| [JobsExplorerManager.csproj](./JobsExplorerManager.csproj) · [Program.cs](./Program.cs) | C# WinExe 在 STA 主线程内托管 Windows PowerShell。 |
| [Manage.ps1](./Scripts/Manage.ps1/Manage.ps1) · [Catalog.psm1](./Scripts/Catalog.psm1) | 加载独立包、查找可用功能、读取状态并生成操作计划。 |
| [Installer.psm1](./Scripts/Installer.psm1) · [界面词库](./Scripts/ManagerPanelTranslations.json) | WinForms 窗口、分组排序、搜索、主题、语言和日志。 |
| [ManagementWorker.ps1](./Scripts/ManagementWorker.ps1/ManagementWorker.ps1) · [SelectionPanel.psm1](./Scripts/SelectionPanel.psm1) | 确认后在独立后台进程处理计划，隔离每个包的结果。 |

用 Visual Studio 打开工程，或在本目录用 .NET SDK 运行以下命令。首次还原从 NuGet 获取[已锁定](./packages.lock.json)的编译引用。构建后自动将 EXE 及其配置放在工程旁。脚本修改后重新启动即可生效。

```powershell
dotnet restore --locked-mode
dotnet build -c Release --no-restore
```

`.ps1` 是 PowerShell 脚本，`.psm1` 是模块。EXE 和原脚本入口共用一份面板及安装逻辑。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、权限与验证 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

按当前用户身份运行。仅在所有作用域都未配置执行策略时，EXE 为本进程临时使用 `RemoteSigned`，退出时恢复。显式策略保持有效。若安全提示指出 Internet 来源或组织限制，请核实下载来源、文件标记和设备政策。程序不会自动解除下载标记，也不会修改用户或计算机策略。

[启动与后台测试](../Tests/ManagementExecution.Tests.ps1/ManagementExecution.Tests.ps1) 使用隔离脚本验证 PE 图形子系统、进程内调用、预览和旧入口转发。[排序测试](../Tests/LanguageManagement.Tests.ps1/LanguageManagement.Tests.ps1) 包含七组按钮与顺序回归。已在 macOS 完成交叉构建和非原生测试。

**新版面板复拍**　上方两张 Windows 图取自 Windows 11 ARM64 上的 Windows PowerShell 5.1 预览窗口。实测 197 个安装项均显示图标。1,240 × 900 时排成两列，760 × 740 时切换为一列。

**Windows 实测**　VMware Windows 11 ARM64 的 197 项版本通过 19,820 条面板偏好及截图断言、16,273 条安装选择断言。未注册资源管理器菜单。此前使用 194 项版本运行 `JobsExplorerManager.exe -Preview`，勾选「配置 Git 过滤器」并进入编辑后，漏斗图标仍在功能名称前。选择「完全退出」后，进程退出码为 0。当时两次拍摄的三幅客户区图片逐字节一致。跨屏缩放、拖放持久化、托盘和注册表操作另行验证。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
