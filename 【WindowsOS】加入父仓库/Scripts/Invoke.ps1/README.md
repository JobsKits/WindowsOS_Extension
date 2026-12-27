# 启动 加入父仓库 终端

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、手动调用与确认步骤](#%E6%89%8B%E5%8A%A8%E8%B0%83%E7%94%A8%E4%B8%8E%E7%A1%AE%E8%AE%A4%E6%AD%A5%E9%AA%A4)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[Invoke.ps1](./Invoke.ps1) 接收必填的 `-Target` 绝对路径和可选的 `-ContextMenuTitle`。默认从资源管理器[右键菜单](../../README.md#use)启动。脚本核对本包启用状态并解析文件夹，随后由 [Action.psm1](../Action.psm1) 复核本层 `.git` 与工作树身份。

## 一、<span id="手动调用与确认步骤">手动调用与确认步骤</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从**已安装的运行目录**进入 `Scripts`，在 Windows PowerShell 中也可手工指定目标。

```powershell
.\Invoke.ps1 -Target 'D:\项目\Demo'
```

已有父仓库时，核对两处路径后空回车确认。缺少父仓库时，只有输入 y、yes 或「是」才初始化直属上级。直接回车或结束输入会保留原状。

运行失败时请查看窗口提示和本包日志。成功或失败后按回车关闭窗口，主动取消无需再次确认。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
