# <span id="前言">编程语言菜单源码与安装事务</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、菜单和分发](#source)
- [二、安装与验证](#deployment)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：11（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

由 [Manage.cmd](../Manage.cmd) 打开[管理面板](./Manage.ps1/README.md)。独立复制时保留整个功能目录。

## 一、<span id="source">菜单和分发</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- [动作表](./LanguageActionCatalog.h) 由 [管理清单模块](./FeatureActions.psm1) 和[原生菜单](./LanguageMenu.h) 同时读取。面板标识以 `language-` 开头，终端只接收去掉该前缀的动作，如 `rust-run`。菜单和面板使用同一组十种[语言标签](./LanguageLabels.h)。
- [项目识别](./LanguageProject.h) 不向上查找。Gradle 和 CMake 声明最多读前 128 KiB，CMake 最多再枚举根目录和直接 `src/` 各 4096 个普通文件。仅在选择的语言需要时读取对应标志。更深层项目、较大文件内超出范围的声明、动态生成配置可能需要直接选中对应工程。
- [Explorer 入口](./ContextMenu.cpp) 复核安装版本和动作白名单，再按语言显示和派发。排序只改变已显示动作的相对次序。[运行入口](./Invoke.ps1/README.md) 再核对状态后交给 [Action.psm1](./Action.psm1) 和[业务脚本](../Support/JobsLanguageTools.ps1/JobsLanguageTools.ps1)。

## 二、<span id="deployment">安装与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[安装器](./PackageInstaller.psm1) 在管理锁内合并选择，按文件校验副本，调用[构建入口](./Build.ps1/README.md) 生成 DLL。仅登记当前用户的目录、快捷方式处理器和本包 CLSID。配置和原生白名单与注册表变更一并提交或回滚。后台执行见[管理事务](./ManagementWorker.ps1/README.md)。

配套[隔离测试](../../Tests/LanguageManagement.Tests.ps1/README.md)验证清单、语言、组内排序、独立发布、调用参数和退出码。Windows 实际菜单及交互仍需系统验收。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
