# <span id="前言">语言菜单后台事务</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、调用方式](#entry)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：6（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## 一、<span id="entry">调用方式</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

面板以 `-RequestPath` 传入本轮计划，[ManagementWorker.ps1](./ManagementWorker.ps1) 核对包身份、操作及选择方式，向 [安装器](../PackageInstaller.psm1) 转交所选动作并反馈每步状态。管理锁内再计算差量，防止覆盖先前选择。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
