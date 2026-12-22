# 构建产物清理隔离回归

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

[BuildArtifactCleaner.Tests.ps1](./BuildArtifactCleaner.Tests.ps1) 用临时工程核对 Flutter、Android 和 OpenHarmony 根目录识别、清理预览、确认取消、目录链接和共享缓存保护。

仅在临时目录创建并删除测试产物，不调用真实工程的构建命令。

## 一、<span id="entry">运行方式</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从 WindowsOS@Extension 仓库根目录运行

```powershell
pwsh -NoProfile -File Tests/BuildArtifactCleaner.Tests.ps1/BuildArtifactCleaner.Tests.ps1
```

测试成功会打印 `PASS`，断言失败会报告具体步骤。返回[测试目录](../README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green;"><b>🔼 返回前言</b></a>
