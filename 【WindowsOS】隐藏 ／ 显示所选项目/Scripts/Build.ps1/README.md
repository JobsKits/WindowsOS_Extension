# Build.ps1 · 构建原生隐藏属性菜单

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

本脚本只构建右键菜单组件，注册操作由安装器完成。

## 一、<span id="构建命令与参数">构建命令与参数</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从完整功能目录运行，只构建不登记：

```powershell
powershell.exe -NoLogo -NoProfile -File .\Scripts\Build.ps1\Build.ps1 -OutputRoot .\work\native
```

[Build.ps1](./Build.ps1) 从自身位置解析源码，输出 `JobsFileVisibilityContextMenu.dll`；匹配当前 Explorer 架构并检查 MSVC／Windows SDK。依赖系统库含 Shell、COM、User32 和 Advapi32；不联网安装工具。安装面板先构建，再进入注册事务。产物只在目标 Windows 工具链构建，MacOS 隔离核心夹具不等于 DLL 构建。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
