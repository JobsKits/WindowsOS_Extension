# 更新开发环境脚本

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、管理面板](#panel)
- [二、右键入口](#launch)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：9（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[GitHealth.psm1](./GitHealth.psm1) 随本包部署。依赖 Git 的执行分支调用 `Invoke-JobsWindowsGitHealth` 检查官方版本，按需安装或升级，复检通过后继续。

[本包](../README.md) 使用 `environment-update` 作为安装身份。安装器、右键入口和业务脚本分别负责部署、状态核验和更新。

## 一、<span id="panel">管理面板</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[Manage.ps1](./Manage.ps1/README.md) 打开面板，[ManagementWorker.ps1](./ManagementWorker.ps1/README.md) 执行确认后的菜单变更。[PackageInstaller.psm1](./PackageInstaller.psm1) 只登记当前用户桌面背景，按清单复制并校验运行文件。缺失更新脚本时停止发布。

## 二、<span id="launch">右键入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[Invoke.ps1](./Invoke.ps1/README.md) 核实启用状态和当前版本位置，[Action.psm1](./Action.psm1) 核对桌面目录后调用 [Update.ps1](./Update.ps1/README.md)。发布副本将同名脚本包解析成单个脚本文件，使用当前可见终端，共用退出码。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
