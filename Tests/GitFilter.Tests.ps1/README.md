# Git 过滤器菜单回归

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行入口](#run)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：9（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在当前目录使用 PowerShell 5.1 或 7 运行 [GitFilter.Tests.ps1](./GitFilter.Tests.ps1)。需要可写的临时目录、[Git](https://git-scm.com/) 和 [Node.js](https://nodejs.org/)。测试不联网，不注册菜单。

## 一、<span id="run">运行入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```powershell
.\GitFilter.Tests.ps1
```

测试从[配置 Git 过滤器](<../../【WindowsOS】配置 Git 过滤器/README.md>)构建临时发布副本，检查父仓隔离、预置、已有配置的取消与大写 `YES` 覆盖、重复配置、已有暂存保护、折叠目录与行数、检出还原，以及仅换行不同的工具可更新、内容被改动的工具不会执行或覆盖。结束时恢复临时环境并清理夹具。通过时显示 `PASS`，Windows 资源管理器实机交互需单独验证。

可选参数 `-LegacyTool` 接受一份已知旧版 `MarkdownToc.mjs` 的文件路径，例如 JobsSkills 中的目录与有效行数模板。测试只读取样本，分别复制成 LF、CRLF 两种形式，确认输入 `YES` 后两者都更新为随包版本，原有暂存内容不变。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
