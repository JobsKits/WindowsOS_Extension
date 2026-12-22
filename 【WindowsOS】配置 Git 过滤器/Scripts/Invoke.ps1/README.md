# 启动 配置 Git 过滤器终端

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

> 当前总行数：9（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[Invoke.ps1](./Invoke.ps1) 接收必填的 `-Target` 绝对路径和可选的 `-ContextMenuTitle`。默认从资源管理器[右键菜单](../../README.md#use)启动。脚本核对本包启用状态并解析文件夹，随后由 [Action.psm1](../Action.psm1) 复核本层是否已有 `.git`。

## 一、<span id="手动调用与确认步骤">手动调用与确认步骤</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从**已安装的运行目录**进入 `Scripts`，在 Windows PowerShell 中也可手工指定目标。

```powershell
.\Invoke.ps1 -Target 'D:\项目\Demo'
```

核对目标和两项过滤规则，直接回车开始检查。已有预置或本仓配置时，输入大写 `YES` 才继续，空回车、任意其他输入或输入结束取消。需要 Git 与 Node.js。不会建仓、暂存、提交或推送。异常时显示失败原因并返回非零状态，运行日志见首屏目录。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
