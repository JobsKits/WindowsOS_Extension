# 直接调用打开项目官网

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、菜单入口与执行参数](#%E8%8F%9C%E5%8D%95%E5%85%A5%E5%8F%A3%E4%B8%8E%E6%89%A7%E8%A1%8C%E5%8F%82%E6%95%B0)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：9（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[Invoke.ps1](./Invoke.ps1) 是随包运行入口。它检查 Windows 平台、已启用的安装状态和必填参数 `-Target`，解析文件夹快捷方式，再由 [Action.psm1](../Action.psm1) 检查当前目录下的 `.官网/index.html` 与 `官网/index.html`。异常时显示原因并以非零状态退出。

## 一、<span id="菜单入口与执行参数">菜单入口与执行参数</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在已安装的运行版本中，使用 Windows PowerShell 调用同目录下的脚本。

```powershell
.\Invoke.ps1 -Target 'D:\项目\Demo'
```

找到首页后按回车用默认 HTTPS 浏览器打开本地版本，或选择远程官网。找不到首页时退出。资源管理器的[原生菜单](../README.md)会在展开和点击时复核直属目录的身份。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
