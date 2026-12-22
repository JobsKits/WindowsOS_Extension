# 前端安装与菜单回归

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

[FrontendManagement.Tests.ps1](./FrontendManagement.Tests.ps1) 校验菜单白名单、增量安装与卸载计划、RN 配置状态以及[前端包](../../【WindowsOS】前端开发相关辅助工具/README.md)的独立发布目录。

用临时目录和模拟安装器比对源码与发布文件，不注册真实右键菜单。

## 一、<span id="entry">运行方式</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从 WindowsOS@Extension 仓库根目录运行

```powershell
pwsh -NoProfile -File Tests/FrontendManagement.Tests.ps1/FrontendManagement.Tests.ps1
```

测试成功会打印 `PASS`，断言失败会报告具体步骤。返回[测试目录](../README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green;"><b>🔼 返回前言</b></a>
