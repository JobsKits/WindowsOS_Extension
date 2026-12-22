# <span id="前言">编程语言菜单隔离测试</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、本地验证](#test)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：7（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## 一、<span id="test">本地验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在仓库根运行 `pwsh -NoProfile -File Tests/LanguageManagement.Tests.ps1/LanguageManagement.Tests.ps1`。脚本在临时目录复核 52 个动作、逐项启停、排序、语言标签和独立发布，使用返回指定退出码的替身脚本，不注册菜单。Windows PowerShell 5.1 的 STA 会话还会构造原生面板，检查编辑与完成时的控件状态。

[原生目录和排序夹具](../LanguageProjectProbe.cpp) 用 C++14 编译后直接运行。识别和排序只使用内存夹具，覆盖空目录、同名普通文件、混合语言、Android 排除、白名单变化与排序偏好损坏。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
