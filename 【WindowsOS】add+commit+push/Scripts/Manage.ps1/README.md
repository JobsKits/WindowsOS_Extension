# 管理 add+commit+push 菜单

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

> 当前总行数：7（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

日常双击 [Manage.cmd](../../Manage.cmd)。[Manage.ps1](./Manage.ps1) 读取本包清单及安装状态，用 [SelectionPanel.psm1](../SelectionPanel.psm1) 显示单项面板。

`-Mode` 默认为 `Manage`，也支持 `Install`、`Uninstall`。`-Preview` 仅预览。空选、取消和预览不写入部署内容。确认操作后由 [ManagementWorker.ps1](../ManagementWorker.ps1/README.md) 执行，进度和结果见面板日志。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
