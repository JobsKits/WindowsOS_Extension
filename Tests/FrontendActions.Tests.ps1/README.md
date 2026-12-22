# 前端项目动作回归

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

[FrontendActions.Tests.ps1](./FrontendActions.Tests.ps1) 运行 [前端开发工具](../../【WindowsOS】前端开发相关辅助工具/Support/JobsFrontendTools.ps1/JobsFrontendTools.ps1) 的计划模式，再用工具替身验证项目识别、平台选择与失败处理。

React Native 项目分别验证 Android、Windows、Web、OpenHarmony 任务。版本选择器从独立的 Support 目录解析。

## 一、<span id="entry">运行方式</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从 WindowsOS@Extension 仓库根目录运行

```powershell
pwsh -NoProfile -File Tests/FrontendActions.Tests.ps1/FrontendActions.Tests.ps1
```

测试成功会打印已通过的前端动作断言数，断言失败会报告具体步骤。返回[测试目录](../README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green;"><b>🔼 返回前言</b></a>
