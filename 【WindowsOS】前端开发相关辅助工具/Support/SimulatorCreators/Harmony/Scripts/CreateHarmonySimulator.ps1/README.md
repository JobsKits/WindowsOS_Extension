# 鸿蒙 模拟器创建入口

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、创建参数与工具来源](#%E5%88%9B%E5%BB%BA%E5%8F%82%E6%95%B0%E4%B8%8E%E5%B7%A5%E5%85%B7%E6%9D%A5%E6%BA%90)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在运行项目的模拟器列表选择「新建模拟器…」，由当前功能包内的 [操作模块](../Action.psm1) 处理。需要 Windows PowerShell 5.1，可在本目录通过 `.\CreateHarmonySimulator.ps1 -Check` 检查环境。

## 一、<span id="创建参数与工具来源">创建参数与工具来源</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

`-EmulatorBin` 指定模拟器程序，`-Name` 可指定名称，`-NoStart` 可跳过启动。工具包校验见 [鸿蒙工具](../HarmonyTools.ps1/README.md)。`-RunAfterCreate` 用于把启动后的目标回传给调用方。主动返回上级时退出码为 `3`。

创建可能下载或安装 SDK 并写入本机模拟器目录，操作前请核对版本与剩余空间。下载进度由 [输出助手](../SdkDownloadOutput.ps1/README.md) 处理。

[查看脚本](./CreateHarmonySimulator.ps1) · [前端开发辅助工具](../../../../../README.md)

源码位于 `CreateHarmonySimulator.ps1/CreateHarmonySimulator.ps1`。安装时沿用原位置的单层文件 `CreateHarmonySimulator.ps1`，请保留所在功能包的其他依赖。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
