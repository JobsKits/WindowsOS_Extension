# 安装面板主题与语言回归

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行与覆盖](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：30（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[Git 建仓面板](../../【WindowsOS】新建Git本地仓并同步/README.md)、[🐙 仅创建GitHub远程仓库](../../【WindowsOS】仅创建GitHub远程仓库/README.md)、[🚀 创建GitHub仓库并同步](../../【WindowsOS】创建GitHub仓库并同步/README.md)、[配置 Git 过滤器](<../../【WindowsOS】配置 Git 过滤器/README.md>)、[仅push](../../【WindowsOS】仅push/README.md)、[加入父仓库](../../【WindowsOS】加入父仓库/README.md)、[仅add](../../【WindowsOS】仅add/README.md)、[add+commit](../../【WindowsOS】add+commit/README.md)、[add+commit+push](../../【WindowsOS】add+commit+push/README.md)、[commit+push](../../【WindowsOS】commit+push/README.md)、[打开](<../../【WindowsOS】打开 Git 远程地址/README.md>)及[复制 Git 远程地址](<../../【WindowsOS】复制 Git 远程地址/README.md>)、前端工具、Mermaid 和打开 README.md 的面板副本均按总面板词库核对，其余包按公共模板核对。

[PanelPreferences.Tests.ps1](./PanelPreferences.Tests.ps1) 只使用系统临时目录中的偏好文件，不注册、安装或卸载扩展，不改真实用户偏好、系统主题或显示语言。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行与覆盖 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 从当前目录运行：

  ```powershell
  pwsh -NoLogo -NoProfile -File ./PanelPreferences.Tests.ps1
  ```

- [**Windows PowerShell**](https://learn.microsoft.com/powershell/scripting/windows-powershell/overview) 5.1 图形桌面使用 `powershell.exe -NoProfile -STA -File .\PanelPreferences.Tests.ps1`，可额外验证原生控件的十语言右上角工具组、窗口缩放与窄窗布局、安装位置与自动清理复选框紧邻、清理按钮位于底部、切换时保留活动任务与勾选、旧日志重着色和文本选择。
- 跨平台覆盖默认值、全部偏好组合保存与替换、未知或损坏配置、UI 语言映射、主题覆盖、右上角布局的不同 DPI 与窄窗回退计算、安装位置与自动清理复选框紧邻及窄窗水平滚动计算、当前功能清单英文资源、动态进度及中文路径保护，以及总面板、模板和独立包模块的字节一致、BOM 和语法。每份副本分别检查 SHA-256 和 UTF-8 BOM，内容相同的脚本只解析一次，减少虚拟机内存占用。
- 图标检查读取实际可勾选清单，当前覆盖 198 项，新增项自动纳入。逐项检查 ID 唯一且有专用图标类别。核对 Flutter 独立入口与总面板的图标一致，并检查无前缀的永久删除项。空 ID 和未知 ID 使用通用图标。
- Windows 默认在隐藏的 WinForms 预览中逐项检查图标绑定、列边界和绘制结果。直接绘制每个图标控件，不读取桌面像素。图标中央至少四个像素与中心点形成明显色差，才能排除空白和纯色底板。另验证缺少图形前缀的未知功能仍能绘制。
- 单项面板按 1,280 → 680 → 1,600 逻辑像素先放宽、再收窄、再放宽。每次调整后按实际客户区宽度核对工具组的布局和最终位置，失败时输出目标、计算及实际右边界和页眉滚动状态。
- 通过输出 `PASS` 和断言数量；Windows 控件分支未运行时输出 `SKIP`。真实 Windows 10 / 11 的系统主题与显示语言变更、原生菜单安装以及不同 DPI 桌面仍须单独验收。
- 测试失败返回非零状态，临时偏好在结束时清理；不会修改或清除用户实际偏好。



<!-- JOBS_TERMINAL_STYLE_V1:BEGIN -->

> Windows 终端配色保护：支持完整颜色查询的交互控制台会先保存当前会话默认前景、背景与16色色表，再临时使用黑底白字和统一强调色；正常结束、业务失败及可捕获中断后恢复。用户运行中自行改动的颜色保留并提示，不修改用户主题、共享 Profile、注册表或全局策略。快照不包含进入前任意叠加的临时文字样式。非控制台、重定向、`NO_COLOR`、Sourcetree 及无法可靠保存／恢复颜色的环境保持原状态或降级为纯文本。

> 强制结束进程或终端崩溃无法保证自动恢复。恢复失败时保留并提示本轮 `%TEMP%\JobsTerminalStyle-<PID>-*.ps1` 恢复脚本，需在原控制台核对后运行；不要通过重置用户配置恢复。`-ExecutionPolicy Bypass` 如被入口使用，仅作用于本次子进程，不持久修改策略。

> 验证范围：已完成 PowerShell 语法、参数／退出与隔离生命周期核验；Windows 原生控制台的显示、按键与 `Ctrl+C` 实机验证尚未完成。

<!-- JOBS_TERMINAL_STYLE_V1:END -->

在 Windows 图形桌面运行 `powershell.exe -NoProfile -STA -File .\PanelPreferences.Tests.ps1 -RenderDirectory .\Previews`。测试使用临时偏好和示例日志，打开实际 WinForms 预览面板，在新建的 `Panel-<编号>` 子目录里保存三张客户区原图。仅导图时隐藏预览窗框，核对窗体和客户区尺寸相同后直接绘制，避免高 DPI 下按屏幕坐标裁剪越界。正常安装面板仍保留系统窗框。省略参数不会保存图片。

| 文件 | 观察重点 |
| --- | --- |
| `manager.png` | 1,240 × 900 逻辑像素，勾选首项，显示两列功能 |
| `edit.png` | 同一宽度，点击首组编辑，显示排序箭头 |
| `narrow.png` | 760 × 740 逻辑像素，缩窄至单列，保持编辑和选择 |

测试检查实际列数、勾选状态、右上角工具组边距以及三个视图中每一行图标控件的可见性。滚动区域外的行也要保留图标。桌面需容纳 1,240 × 900 逻辑像素的预览窗口。若系统限制窗口尺寸，按报错中的实际宽度检查虚拟机分辨率与缩放。本次在 VMware Windows 11 ARM64 上使用 2,560 × 2,048 分辨率和 200% 缩放，通过 19,820 条断言。发布前打开原图，核对标题、图标、下拉框、滚动条和按钮，检查是否含有私人信息。客户区导图可能不含富文本框正文，日志内容由原生控件断言另验。平台 README 和已有官网使用核验后的截图，系统标题栏和 EXE 启动需另验。

完整词库隔离回归逐项覆盖七种新增语言的 366 个英文键、原三语兼容、动态占位、大小写仅差异的键、系统语种映射、全部偏好组合和藏文字体回退；原生条件分支覆盖十语言长文案与切换后勾选、日志和状态列。

卡片布局补充验证覆盖默认 Flutter 右列、同列／跨列排序、空列回移、高卡片标题前后落点、独立范围隔离、真实 JSON 整数读写与坏布局回退；顶部自动清理紧邻部署选择，红色清理入口在两种操作的底部主按钮右侧。Windows 原生拖放、居中文本绘制与 DPI 字体仍需在 Windows 运行此套件核对。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
