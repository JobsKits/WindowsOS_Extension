# 编程语言命令隔离测试

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行方式与验证范围](#%E8%BF%90%E8%A1%8C%E6%96%B9%E5%BC%8F%E4%B8%8E%E9%AA%8C%E8%AF%81%E8%8C%83%E5%9B%B4)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：7（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

从本目录执行 `pwsh -NoProfile -File ./LanguageCommands.Tests.ps1`。

## 一、<span id="运行方式与验证范围">运行方式与验证范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

测试在临时工程核对 52 个动作、Gradle 字符串、CMake 注释、非法输入和取消。另用 PowerShell 解析脚本，替换外部命令核对 Rust 的 MSVC、GNU 和显式链接器，Go 格式化检查及 [**Python**](https://www.python.org) 工具隔离与复检。用含中文、空格、`&` 和方括号的临时目录分别验证缺少 `.venv`、同名文件占位和已有虚拟环境三种情况。不会注册扩展、安装工具或清理实际工程。通过后输出断言数量，失败时返回非零退出码。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
