# 鸿蒙模拟器依赖回归

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行方式](#entry)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[HarmonySimulatorBootstrap.Tests.ps1](./HarmonySimulatorBootstrap.Tests.ps1) 使用临时 ZIP 和下载替身检查[鸿蒙模拟器](<../../【WindowsOS】新建 Harmony 模拟器/README.md>)的工具准备、包校验与失败恢复。

不联网，不启动模拟器，不修改系统注册表。

## 一、<span id="entry">运行方式</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从 WindowsOS@Extension 仓库根目录运行

```powershell
pwsh -NoProfile -File Tests/HarmonySimulatorBootstrap.Tests.ps1/HarmonySimulatorBootstrap.Tests.ps1
```

测试成功会打印 `PASS`，断言失败会报告具体步骤。返回[测试目录](../README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green;"><b>🔼 返回前言</b></a>
