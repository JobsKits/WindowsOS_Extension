# 【WindowsOS】导出Mermaid图.cmd

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、依赖与作用范围](#cmd)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：7（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

双击[导出入口](./【WindowsOS】导出Mermaid图.cmd)，或将 Markdown 文件作为参数传入。导出器按[上一级说明](../README.md)选择数据源、格式和输出目录。默认等待确认后再写文件。

## <span id="cmd">一、依赖与作用范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

需要 Windows PowerShell 和上级目录里的同名 PowerShell 脚本、`export.cjs` 及其依赖。源目录用同名包装，独立发布后 CMD 与 PowerShell 同目录。命令行参数和退出码直接传递给调用方，诊断显示在当前窗口。缺少启动脚本时返回 2，无参数运行结束时等待按键。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
