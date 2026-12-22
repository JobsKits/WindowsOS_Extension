# 前端工程操作入口

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、调用参数与使用示例](#%E8%B0%83%E7%94%A8%E5%8F%82%E6%95%B0%E4%B8%8E%E4%BD%BF%E7%94%A8%E7%A4%BA%E4%BE%8B)
- [二、脚本入口与发布方式](#%E8%84%9A%E6%9C%AC%E5%85%A5%E5%8F%A3%E4%B8%8E%E5%8F%91%E5%B8%83%E6%96%B9%E5%BC%8F)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：12（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在资源管理器中右键单个项目目录，按工程类型选择要执行的动作。需 Windows PowerShell 5.1。先在本目录执行只读计划，替换示例工程路径即可核对入口。

## 一、<span id="调用参数与使用示例">调用参数与使用示例</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```powershell
powershell.exe -NoProfile -File .\JobsFrontendTools.ps1 -Kind rn -Action run -Project 'D:\Projects\MyRNApp' -Plan
```

- `-Kind` 支持 `rn`、`android`、`harmony`、`web` 和 `uniapp`。`-Action` 按工程支持的菜单选择，`-Project` 使用项目根目录。去掉 `-Plan` 后，具体动作可能下载依赖、修改项目或运行项目脚本，请先核实项目来源。
- 指定运行目标用 `-Target`，快照路径用 `-SnapshotPath`。菜单传入 `-ContextMenuTitle`，RN 配置窗口单独管理 `-SetupId`。
- 工具从包内读取 [RNOH 解析器](../ResolveRNOH.cjs/README.md)、[Android 创建器](../SimulatorCreators/Android/Scripts/CreateAndroidSimulator.ps1/README.md) 与 [鸿蒙创建器](../SimulatorCreators/Harmony/Scripts/CreateHarmonySimulator.ps1/README.md)。缺少依赖时请更新对应功能包。

## 二、<span id="脚本入口与发布方式">脚本入口与发布方式</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[查看脚本](./JobsFrontendTools.ps1) · [前端开发辅助工具](../../README.md)

源码位于 `JobsFrontendTools.ps1/JobsFrontendTools.ps1`。安装时沿用原位置的单层文件 `JobsFrontendTools.ps1`，请保留所在功能包的其他依赖。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
