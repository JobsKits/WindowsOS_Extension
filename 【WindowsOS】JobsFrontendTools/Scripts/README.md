# <span id="前言">WindowsOS 前端右键实现</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、入口](#sources)
- [二、验证](#validation)

</details>
<!-- jobs-toc:end -->

---

## 一、<span id="sources">入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- [ContextMenu.cpp](./ContextMenu.cpp) 读取单对象选择和有限项目标记，按 [FrontendProject.h](./FrontendProject.h) 返回的类别创建子菜单。点击时重新识别类型。普通开发任务开启独立 PowerShell 控制台。启用的鸿蒙「用 DevEco-Studio 打开」显示在顶层，通过隐藏调度进程直接打开 IDE；失败显示提示。
- [Invoke.ps1](./Invoke.ps1/Invoke.ps1) 复核当前发布状态与真实目标，由 [Action.psm1](./Action.psm1) 将项目目录和动作交给 [项目辅助脚本](../Support/JobsFrontendTools.ps1)。运行时在自述开头突出显示项目目录名，确认且核对工程后，在纯文本日志首行记录该项目。
- [PackageInstaller.psm1](./PackageInstaller.psm1) 复制核对本包资源，先构建 DLL 再写当前用户注册表。其它安装面板能力沿用项目通用组件。

## 二、<span id="validation">验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[分类回归](../../Tests/FrontendProjectProbe.cpp)覆盖五种工程、混合标记、Flutter、纯后端、普通目录和非目录，以及 DevEco 顶层条目的作用范围与启用状态。[独立包回归](../../Tests/Architecture.Tests.ps1/Architecture.Tests.ps1)核对目录与快捷方式注册计划和发布文件。MSVC 驱动的实际构建及资源管理器显示、点击、进程生命周期由 Windows 桌面验收。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
