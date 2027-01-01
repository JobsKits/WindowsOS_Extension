# <span id="前言">WindowsOS 前端右键实现</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、入口](#sources)
- [二、验证](#validation)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：14（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[GitHealth.psm1](./GitHealth.psm1) 随本包部署。依赖 Git 的执行分支调用 `Invoke-JobsWindowsGitHealth` 检查官方版本，按需安装或升级，复检通过后继续。

## 一、<span id="sources">入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- [ContextMenu.cpp](./ContextMenu.cpp) 读取单对象选择和有限项目标记，按 [FrontendProject.h](./FrontendProject.h) 返回的类别创建子菜单。点击时重新识别类型。普通开发任务开启独立 PowerShell 控制台。启用的鸿蒙「用 DevEco-Studio 打开」显示在顶层，通过隐藏调度进程直接打开 IDE；失败显示提示。
- RN 顶层动作 `rn-project-setup` 通过 [动作清单](./FrontendActionCatalog.h) 独立启用。[配置窗口](./RNSetupDashboard.psm1) 读取本机管理面板主题和语言，缺省跟随系统。窗口启动时不配置工程。点击开始后，作业调用本包原 `rn configure`，由交互终端确认。`%TEMP%\JobsRNSetup-<本轮标识>` 下的 `events.jsonl` 记录阶段、时间与平台请求，`steps.log` 保存步骤日志，工具交互保留在终端。
- 每轮先按锁文件准备公共依赖，再通过 `target-序号` 文件逐项领取仍勾选的平台。界面用单次文件更名交付选择，领取后只锁本平台。未选平台时跳过全部原生工具链，平台勾选只在当前窗口生效。

- WindowsOS 通过 vswhere 检查 MSBuild 和 MSVC，核对本机 Windows SDK 后只运行 `-t:Restore`。Web 沿用工程的包管理器与本地 Expo CLI。鸿蒙调用随包的[版本解析器](../Support/ResolveRNOH.cjs/ResolveRNOH.cjs)，首次传入 `--select`，确认最高兼容稳定版后按该版本重验并安装。未确认则该平台待处理。工具环境仅在本轮鸿蒙步骤内生效。

- [连线](./SetupConnector.psm1) 按目标节点切换灰色虚线或实线。此模块和 Flutter 包内同名文件独立分发，由[独立包与菜单测试](../../Tests/FrontendManagement.Tests.ps1/FrontendManagement.Tests.ps1)比对字节、校验任务收尾和终端事件。[前端动作测试](../../Tests/FrontendActions.Tests.ps1/FrontendActions.Tests.ps1)在替身工具上验证动态领取、平台失败隔离、NuGet 还原、Web 补齐、鸿蒙确认和 Expo 复核。
- [Invoke.ps1](./Invoke.ps1/Invoke.ps1) 复核当前发布状态与真实目标，由 [Action.psm1](./Action.psm1) 将项目目录和动作交给 [项目辅助脚本](../Support/JobsFrontendTools.ps1/JobsFrontendTools.ps1)，详见[入口参数](../Support/JobsFrontendTools.ps1/README.md)。运行时在自述开头突出显示项目目录名，确认且核对工程后，在纯文本日志首行记录该项目。
- [PackageInstaller.psm1](./PackageInstaller.psm1) 复制核对本包资源，先构建 DLL 再写当前用户注册表。其它安装面板能力沿用项目通用组件。

## 二、<span id="validation">验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[分类回归](../../Tests/FrontendProjectProbe.cpp)覆盖五种工程、混合标记、Flutter、纯后端、普通目录和非目录，以及 RN 一键配置和 DevEco 顶层条目的作用范围与启用状态。[独立包回归](../../Tests/Architecture.Tests.ps1/Architecture.Tests.ps1)核对目录与快捷方式注册计划和发布文件。MSVC 驱动的实际构建及资源管理器显示、点击、进程生命周期由 Windows 桌面验收。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
