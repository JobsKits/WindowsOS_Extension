# 鸿蒙工具包校验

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

> 当前总行数：9（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[鸿蒙模拟器创建器](../CreateHarmonySimulator.ps1/README.md) 的内部依赖，由 [操作模块](../Action.psm1) 加载，无需单独执行。

## 一、<span id="创建参数与工具来源">创建参数与工具来源</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从 [SDL 镜像](https://libsdl.org/harmonyos-devtools/) 选择工具包或使用调用方传入的本地压缩包。固定大小与 SHA-256 来自镜像快照。校验失败时请核实来源和版本，保留原有工具。

[查看脚本](./HarmonyTools.ps1) · [前端开发辅助工具](../../../../../README.md)

源码位于 `HarmonyTools.ps1/HarmonyTools.ps1`。安装时沿用原位置的单层文件 `HarmonyTools.ps1`，请保留所在功能包的其他依赖。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
