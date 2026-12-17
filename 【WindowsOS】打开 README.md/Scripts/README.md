# 打开 README.md 的原生菜单与管理脚本

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

本目录随[独立功能包](../README.md)部署。公开入口是 [Manage.cmd](../Manage.cmd)，无需手动运行内部脚本。

| 入口 | 行为 |
| --- | --- |
| [Manage.ps1](./Manage.ps1/README.md) 与 [SelectionPanel.psm1](./SelectionPanel.psm1) | 显示本项安装、更新和卸载选择，管理日志在面板查看 |
| [ManagementWorker.ps1](./ManagementWorker.ps1/README.md) 与 [PackageInstaller.psm1](./PackageInstaller.psm1) | 校验发布文件，调用 [Build.ps1](./Build.ps1/README.md) 构建原生 DLL，再处理当前用户的目录、目录背景及快捷方式菜单。状态在功能运行目录的 `settings.json`，管理记录在 `logs` |
| [ContextMenu.cpp](./ContextMenu.cpp)、[ReadmeTarget.h](./ReadmeTarget.h) | 通过 [ShortcutTarget.h](./ShortcutTarget.h) 解析选中项，检查单个文件夹直属 `README.md`，点击复核文件身份后用 `ShellExecuteExW` 打开 |
| [ReadmeRuntime.h](./ReadmeRuntime.h) | 匹配当前用户登记的 DLL 路径，按管理面板偏好显示菜单语言 |
| [Invoke.ps1](./Invoke.ps1/README.md) 与 [Action.psm1](./Action.psm1) | 兼容直接调用，在本功能启用时核对给定目录和文件类型。资源管理器菜单直接使用原生实现 |

安装使用独立标识 `open-readme`，COM 类标识为 `{1EF7D3DF-13FD-47D5-8D11-DC11416A9244}`。卸载后原生处理器会在展示和点击时拒绝旧登记。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
