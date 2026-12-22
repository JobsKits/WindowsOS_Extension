# Dart 相对导入回归

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、隔离边界](#checks)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：7（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

从此目录执行 `dart ./RepairPackageImports.Tests.dart`。该[测试](./RepairPackageImports.Tests.dart)使用 Dart SDK 和[修复脚本](../../【WindowsOS】Flutter开发相关辅助工具/Scripts/RepairPackageImports.dart/README.md)，无需下载依赖。

## <span id="checks">一、隔离边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

仅在系统临时目录创建工程，覆盖条件 import、预览、非交互拒绝、嵌套工程、备份、原有换行、并发修改和重复运行。符号链接夹具在非 Windows 主机运行。输出写到终端，断言失败返回非零，结束时删除临时工程。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
