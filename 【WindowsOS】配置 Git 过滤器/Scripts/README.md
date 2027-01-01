# 配置 Git 过滤器菜单与运行脚本

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、菜单入口与脚本职责](#%E8%8F%9C%E5%8D%95%E5%85%A5%E5%8F%A3%E4%B8%8E%E8%84%9A%E6%9C%AC%E8%81%8C%E8%B4%A3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：16（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[GitHealth.psm1](./GitHealth.psm1) 随本包部署。依赖 Git 的执行分支调用 `Invoke-JobsWindowsGitHealth` 检查官方版本，按需安装或升级，复检通过后继续。

通过[功能目录](../README.md)的 [Manage.cmd](../Manage.cmd) 安装，使用资源管理器右键菜单启动。完整业务由本包提供，不依赖总面板或其他 Git 功能。

## 一、<span id="菜单入口与脚本职责">菜单入口与脚本职责</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 入口 | 职责 |
| --- | --- |
| [Manage.vbs](../Manage.vbs/README.md)、[Manage.ps1](./Manage.ps1/README.md) 与 [SelectionPanel.psm1](./SelectionPanel.psm1) | 打开独立管理面板，支持安装、更新、卸载及查看日志 |
| [ManagementWorker.ps1](./ManagementWorker.ps1/README.md)、[PackageInstaller.psm1](./PackageInstaller.psm1) 与 [Build.ps1](./Build.ps1/README.md) | 生成运行副本和原生 DLL，按当前用户登记 `Directory`、`lnkfile` 与独立 CLSID，保存 `settings.json` 和回滚备份 |
| [ContextMenu.cpp](./ContextMenu.cpp)、[GitFilterTarget.h](./GitFilterTarget.h) 与 [ShortcutTarget.h](./ShortcutTarget.h) | 解析真实单选目标，排除 Git 元数据目录。点击时比较卷序列号和目录索引，拒绝已替换的目录 |
| [GitFilterRuntime.h](./GitFilterRuntime.h) | 核对 DLL 路径和当前用户登记，按管理面板语言偏好选择菜单标题 |
| [Invoke.ps1](./Invoke.ps1/README.md)、[Action.psm1](./Action.psm1) 与 [Common.psm1](./Common.psm1) | 在独立终端复检启用状态和目录，先只读探测。已有配置须输入大写 `YES` 确认覆盖，复核目标后预置或启用过滤器 |
| [MarkdownToc](./MarkdownToc/README.md) | [PrepareMarkdownToc.mjs](./MarkdownToc/PrepareMarkdownToc.mjs) 将 CRLF 统一为 LF 后比对已有工具内容和已知旧版的 SHA-256。未知版本原样保留，已识别版本更新为随包 [MarkdownToc.mjs](./MarkdownToc/MarkdownToc.mjs)，再处理清单、精确属性及工作区校验 |

菜单标识 `git-filter`，COM 类标识 `{98304B0B-3E8D-4386-B3CB-389163BB8ACB}`。已卸载或已被新版本替换的 DLL 会停止响应。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
