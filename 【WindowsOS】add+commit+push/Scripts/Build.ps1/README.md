# 构建 add+commit+push 菜单

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、构建命令与参数](#%E6%9E%84%E5%BB%BA%E5%91%BD%E4%BB%A4%E4%B8%8E%E5%8F%82%E6%95%B0)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：9（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[Build.ps1](./Build.ps1) 在 Windows 中用本机 MSVC 与 Windows SDK 构建匹配资源管理器的 `JobsGitAddCommitPusherContextMenu.dll`。只构建，不写注册表。

## 一、<span id="构建命令与参数">构建命令与参数</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从此目录启动 Windows PowerShell 后可单独编译。

```powershell
.\Build.ps1 -OutputRoot (Join-Path $env:TEMP 'JobsGitAddCommitPusher-build')
```

`-SourceRoot` 默认为完整功能目录。`-OutputRoot` 是构建产物和中间文件目录。缺少编译器或 SDK 时，请在 Visual Studio Installer 检查 C++ 桌面组件和对应架构工具。返回[管理入口](../README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
