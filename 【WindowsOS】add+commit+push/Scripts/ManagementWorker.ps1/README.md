# 执行 add+commit+push 菜单的安装计划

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

[ManagementWorker.ps1](./ManagementWorker.ps1) 由[本包面板](../Manage.ps1/README.md)以 `-RequestPath` 传入管理请求。只处理本次确认的安装、更新、卸载或清理计划，不接受仓库路径，不运行 Git。

[安装器](../PackageInstaller.psm1) 负责创建运行副本、备份和注册表事务。失败时检查面板中的日志与回滚结果，不要单独重放旧请求。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
