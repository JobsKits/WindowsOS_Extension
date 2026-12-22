# 鸿蒙准备的自包含工具快照

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、工具来源与脚本目录](#%E5%B7%A5%E5%85%B7%E6%9D%A5%E6%BA%90%E4%B8%8E%E8%84%9A%E6%9C%AC%E7%9B%AE%E5%BD%95)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

此目录复用本仓 Jobs 维护的 SDK 管理器、下载路由与 CLT 工具核心，随独立运行包和聚合包完整运输，运行时不查找兄弟工程。`SourceSnapshots.json` 记录来源、哈希和提取函数。

## 一、<span id="工具来源与脚本目录">工具来源与脚本目录</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

只调用正式 tag / commit、缓存安装、精确备份与绑定发布函数，不调用 SDK 管理器交互总入口或全局版本切换。CLT 复用现有校验下载逻辑，仅准备工具，不执行模拟器镜像、AVD 创建或启动。


<!-- JOBS_SOURCE_SCRIPT_PACKAGES -->
**同名脚本包：** [HarmonyTools.ps1](./HarmonyTools.ps1/README.md)、[SdkDownloadOutput.ps1](./SdkDownloadOutput.ps1/README.md)。源码路径与发布目录的 flat 资源名分开维护。
<!-- /JOBS_SOURCE_SCRIPT_PACKAGES -->

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
