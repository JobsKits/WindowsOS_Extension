# 直接调用打开 README.md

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

[Invoke.ps1](./Invoke.ps1) 是随包运行入口。它检查 Windows 平台、已启用的安装状态和必填参数 `-Target`，解析文件夹快捷方式，再由 [Action.psm1](../Action.psm1) 检查当前层的 `README.md`。异常时显示原因并以非零状态退出。

在已安装的运行版本中，使用 Windows PowerShell 调用同目录下的脚本。

```powershell
.\Invoke.ps1 -Target 'D:\项目\Demo'
```

这条命令单次检查后直接打开文件。资源管理器的[原生菜单](../README.md)另在展开和点击两个时点复核同一文件的身份。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
