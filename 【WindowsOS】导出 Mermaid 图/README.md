# 🧜 导出 Mermaid 图

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、管理菜单](#manage)
- [二、选择来源与保存位置](#export)
- [三、独立验证](#verification)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：20（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

要把长流程图放大查看，右键单击 `.md` 文件，选择「🧜 导出 Mermaid 图」，在输出目录提示处按回车，再选择 SVG。核对计划并输入 `y` 后，完整矢量图会保存到系统桌面。Windows 11 可在「显示更多选项」中查找该入口。

## 一、<span id="manage">管理菜单</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 双击 [Manage.cmd](./Manage.cmd) 只管理本项。也可在[总面板](../README.md)中勾选同一项。首次打开默认空选，点击安装或卸载执行操作。开始前取消或关闭不会改动菜单。
- 将完整功能目录复制到 Windows 10 / 11 后即可单独管理。面板用系统 Windows PowerShell 5.1 和 WScript，部署到当前用户或构建目录，无需管理员权限。安装只登记桌面空白及 `.md` 文件两处菜单。
- 卸载移除当前用户的两个入口并停用本包。导出的图、原文、工具缓存、日志、运行副本与备份保留。会话日志在 `%TEMP%\JobsExtensionManager-*.log`，默认安装状态在 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\mermaid-export`。

## 二、<span id="export">选择来源与保存位置</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

`.ps1` 检查依赖后，用 Node.js 运行同目录的 [`export.cjs`](./Scripts/【WindowsOS】导出Mermaid图.ps1/export.cjs)。它负责校验路径、提取 Markdown 中的 Mermaid 图、调用本机浏览器渲染并保存。来源留空、指定路径无效或整批找不到图时会反复询问。输出目录不可用时只重问保存位置。按 Ctrl+C 可停止。

| 右键位置 | 来源 |
| --- | --- |
| 系统桌面空白处 | 输入或拖入文件、文件夹，目录会递归查找 Markdown 文档。 |
| `.md` 文件，含 `.MD` | 直接读取选中文档，跳过来源询问。多选使用 [Document 模式](https://learn.microsoft.com/en-us/windows/win32/shell/how-to-employ-the-verb-selection-model)，每份文档各开一个终端。批量导出到同一目录建议从桌面入口操作。 |

两种入口都会询问保存位置。输入或拖入文件夹，回车默认使用系统桌面。可选 SVG、PNG、PDF 或全部格式。取消选择或拒绝确认不会写入图像。

每个终端按本次成功导出的文件数保存。只有一个文件时直接保存在所选目录。多个文件放进同一个新建的 `Mermaid 导出` 子文件夹，包括一张图导出多种格式的情况。文件或文件夹重名时自动追加编号。命令行、工具下载及缓存详见[导出器说明](./Scripts/【WindowsOS】导出Mermaid图.ps1/README.md)。启动日志在 `%TEMP%\JobsMermaidExporter-*.log`。

## 三、<span id="verification">独立验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

已在 macOS 的 PowerShell 伪终端核对两条路径。桌面入口会询问来源，文档入口扫描后直接询问输出文件夹。

在 `WindowsOS@Extension` 源码仓库根目录执行以下命令，可检查[随包资源及入口](./Scripts/README.md)。测试在临时目录构造运行副本，用替身记录传入参数，不改注册表。Windows Explorer 显示、点击和桌面交互仍需在目标系统验收。

```powershell
pwsh -NoProfile -NonInteractive -File ./Tests/Architecture.Tests.ps1/Architecture.Tests.ps1 -PackageId mermaid-export
```

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
