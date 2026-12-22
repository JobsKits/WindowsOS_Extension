# `Invoke.ps1` 桌面更新入口

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、调用条件](#launch)
- [二、执行结果](#result)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：8（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[Invoke.ps1](./Invoke.ps1) 是[更新开发环境](../../README.md)菜单的内部入口。直接调用已启用的发布副本会触发真实升级。

## 一、<span id="launch">调用条件</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

Windows 桌面空白处的菜单启动可见 PowerShell 窗口，不传入所选文件或当前目录。启动参数 `-ExecutionPolicy Bypass` 仅用于该进程，系统策略保持原样。入口要求 `environment-update` 已启用且路径匹配当前发布副本。

## 二、<span id="result">执行结果</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[Action.psm1](../Action.psm1) 核对当前用户桌面后调用 [Update.ps1](../Update.ps1/README.md)，透传退出状态。交互窗口在完成或失败后等候回车关闭，取消和输入输出重定向时直接退出。入口校验异常时返回 `1`。若菜单已失效，请重新打开右键菜单或从管理面板重新安装。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
