# 打开 add+commit+push 菜单的管理面板

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、菜单入口与执行参数](#%E8%8F%9C%E5%8D%95%E5%85%A5%E5%8F%A3%E4%B8%8E%E6%89%A7%E8%A1%8C%E5%8F%82%E6%95%B0)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：7（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[Manage.cmd](../Manage.cmd) 调用 [Manage.vbs](./Manage.vbs)，通过 WScript 从本包相对路径找到 [Manage.ps1](../Scripts/Manage.ps1/README.md)，隐藏启动控制台。程序只负责启动，安装与卸载结果以管理面板的执行记录为准。

## 一、<span id="菜单入口与执行参数">菜单入口与执行参数</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

管理面板和右键运行入口均沿用项目的 `-NoProfile` 与进程级 `-ExecutionPolicy Bypass` 启动随包脚本，进程退出后结束，不修改系统或用户执行策略。若设备管理策略阻止启动，请使用管理员批准的运行方式。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
