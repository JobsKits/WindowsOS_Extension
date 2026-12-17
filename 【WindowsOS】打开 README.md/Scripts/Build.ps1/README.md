# 构建 README.md 右键菜单

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

[Build.ps1](./Build.ps1) 用本机 MSVC 与 Windows SDK 生成匹配资源管理器架构的 `JobsReadmeOpenerContextMenu.dll`。该步骤只构建，安装面板在构建成功后另行注册。

在当前目录用 Windows PowerShell 单独验证构建，`-SourceRoot` 默认指向完整功能目录，`-OutputRoot` 指定输出目录。

```powershell
.\Build.ps1 -OutputRoot (Join-Path $env:TEMP 'JobsReadmeOpener-build')
```

缺少工具链或编译失败时按输出检查 Visual Studio Installer 中的 C++ 桌面开发组件。返回[管理入口](../README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
