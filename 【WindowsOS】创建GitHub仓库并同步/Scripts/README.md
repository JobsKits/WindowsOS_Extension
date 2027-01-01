# 创建GitHub仓库并同步菜单与运行脚本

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

> 当前总行数：17（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[GitHealth.psm1](./GitHealth.psm1) 随本包部署。依赖 Git 的执行分支调用 `Invoke-JobsWindowsGitHealth` 检查官方版本，按需安装或升级，复检通过后继续。

通过[功能目录](../README.md)的 [Manage.cmd](../Manage.cmd) 安装，使用资源管理器右键菜单启动。完整业务由本包提供，不依赖总面板或其他 Git 功能。

## 一、<span id="菜单入口与脚本职责">菜单入口与脚本职责</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 入口 | 职责 |
| --- | --- |
| [Manage.vbs](../Manage.vbs/README.md)、[Manage.ps1](./Manage.ps1/README.md) 与 [SelectionPanel.psm1](./SelectionPanel.psm1) | 打开独立管理面板，支持安装、更新、卸载及查看日志 |
| [ManagementWorker.ps1](./ManagementWorker.ps1/README.md)、[PackageInstaller.psm1](./PackageInstaller.psm1) 与 [Build.ps1](./Build.ps1/README.md) | 生成运行副本和原生 DLL，按当前用户登记 `Directory`、`lnkfile` 与独立 CLSID，保存 `settings.json` 和回滚备份 |
| [ContextMenu.cpp](./ContextMenu.cpp)、[GitInitTarget.h](./GitInitTarget.h) 与 [ShortcutTarget.h](./ShortcutTarget.h) | 解析真实单选目标，查询和点击时均核对本层 `.git` 是否缺失。点击时比较卷序列号和目录索引，拒绝已替换的目录 |
| [GitInitRuntime.h](./GitInitRuntime.h) | 核对 DLL 路径和当前用户登记，按管理面板语言偏好选择菜单标题 |
| [Invoke.ps1](./Invoke.ps1/README.md)、[Action.psm1](./Action.psm1) 与 [Common.psm1](./Common.psm1) | 在独立终端复检启用状态和目录。仓库名直接回车采用真实目标文件夹名，也可手填。确认有效后，创建 GitHub 公开仓库，再完成本地初始化、首次提交和可选推送 |

[推送进度与异常排查](../README.md#push-progress)由本包 [Action.psm1](./Action.psm1) 处理。首次暂存包含普通文件、`.gitignore`、`.github/` 和必要的过滤器文件，遵守 Git 忽略规则。推送失败后按回车重试原提交，每次重新核对仓库和目标，不依赖其他功能包。

[MarkdownToc](./MarkdownToc/README.md) 随包发布。首次暂存前运行 [PrepareMarkdownToc.mjs](./MarkdownToc/PrepareMarkdownToc.mjs) 的 `prepare`，按需配置清单、属性与本仓驱动。暂存后以 `check` 验证原始索引。无 Node.js 时仅放行未检测到目录或行数标记的普通项目。

菜单标识 `github-init-push`，COM 类标识 `{488D2312-788E-4521-8A19-9E45933249C7}`。已卸载或已被新版本替换的 DLL 会停止响应。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
