# 构建 README.md 右键菜单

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

[Build.ps1](./Build.ps1) 用本机 MSVC 与 Windows SDK 生成匹配资源管理器架构的 `JobsReadmeOpenerContextMenu.dll`。该步骤只构建，安装面板在构建成功后另行注册。

## 一、<span id="构建命令与参数">构建命令与参数</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在当前目录用 Windows PowerShell 单独验证构建，`-SourceRoot` 默认指向完整功能目录，`-OutputRoot` 指定输出目录。

```powershell
.\Build.ps1 -OutputRoot (Join-Path $env:TEMP 'JobsReadmeOpener-build')
```

缺少工具链或编译失败时按输出检查 Visual Studio Installer 中的 C++ 桌面开发组件。返回[管理入口](../README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
