# 🧜 Mermaid 菜单与运行模块

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、从菜单到渲染器](#runtime)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：9（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

使用[本包管理入口](../Manage.cmd)安装或卸载。右键操作与输出示例见[功能说明](../README.md)。

## 一、<span id="runtime">从菜单到渲染器</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

1. [安装器](./PackageInstaller.psm1)按[清单](../Extension.json)将管理脚本、[独立面板](./SelectionPanel.psm1)和[导出器](./【WindowsOS】导出Mermaid图.ps1/README.md)复制到当前版本目录。四个导出资源保留同一目录，逐文件校验摘要。安装前备份现有菜单和设置，失败按原事务回滚。
2. [菜单入口](./Invoke.ps1/README.md)在可见 PowerShell 中读取本功能启用状态。[业务模块](./Action.psm1)用[通用路径处理](./Common.psm1)还原文件路径，再验证文档存在和扩展名。桌面不传文件参数。
3. 导出器在当前终端询问输出位置并渲染，失败时保留错误信息。管理界面由 [Manage.ps1](./Manage.ps1/README.md) 启动，安装和卸载由 [ManagementWorker.ps1](./ManagementWorker.ps1/README.md) 执行。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
