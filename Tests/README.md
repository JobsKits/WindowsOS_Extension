# 回归测试入口

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、脚本导航](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：25（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[Dart 导入回归](./RepairPackageImports.Tests.dart/README.md) 用临时工程检查预览、备份、并发修改和再次执行。

[编程语言菜单回归](./LanguageManagement.Tests.ps1/README.md) 提供 PowerShell 独立发布验证与 C++14 工程判定、动作过滤、排序夹具。[命令隔离测试](./LanguageCommands.Tests.ps1/README.md) 验证实际执行脚本。

每项测试保存在完整同名脚本包内；进入对应说明检查依赖和实际影响后运行。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、脚本导航 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- [构建产物清理隔离回归](./BuildArtifactCleaner.Tests.ps1/README.md)
- [前端项目动作回归](./FrontendActions.Tests.ps1/README.md)
- [前端安装与菜单回归](./FrontendManagement.Tests.ps1/README.md)
- [鸿蒙模拟器依赖回归](./HarmonySimulatorBootstrap.Tests.ps1/README.md)
- [MarkdownToc.Tests.mjs](./MarkdownToc.Tests.mjs/README.md)
- Git 建仓的[原生菜单判断](./GitInitializerMenuTests.cpp/README.md)与[首次提交和推送测试](./GitInitializer.Tests.ps1/README.md)使用隔离目标。
- [Git 过滤器](./GitFilter.Tests.ps1/README.md) 在独立发布副本上验证目录预置、本仓配置、既有暂存保护和整文件转换。
- [GitHub 两种建仓流程](./GitHubCreation.Tests.ps1/README.md)使用隔离目标和模拟 API。菜单与 `git-init` 使用相同的[目录判断](./GitInitializerMenuTests.cpp/README.md)。
- Git 推送的[工作树根判断](./GitPusherMenuTests.cpp/README.md)和[推送业务测试](./GitPusher.Tests.ps1/README.md)使用隔离目标。
- [加入父仓库](./GitParent.Tests.ps1/README.md)用临时仓库验证父仓识别、默认拒绝创建和子模块登记。与「仅push」共用[菜单和目标回归](./GitPusherMenuTests.cpp/README.md)。
- [Dart 文件菜单包边界 C++ 夹具](./FlutterDartTargetTests.cpp/README.md)：9 项内存目录断言，不注册菜单。
- [项目官网 C++ 显示条件测试](./WebsiteTargetTests.cpp/README.md)用 12 项内存断言检查直属目录与点击复核。
- [桌面和项目模拟器菜单 C++ 回归](./DesktopMenuOrderTests.cpp/README.md)：编译六份生产 handler，覆盖功能子集、回调排列、项目识别、点击复核、命令归属和菜单失败，不注册菜单。


<!-- JOBS_SOURCE_SCRIPT_PACKAGES -->
[更新开发环境隔离测试](../【WindowsOS】更新开发环境（update）/Tests/README.md) 覆盖桌面注册计划、独立发布、取消状态和模拟下载进度。业务夹具不调用真实包管理器升级工具。

**同名脚本包：** [ActionModules.Tests.ps1](./ActionModules.Tests.ps1/README.md)、[AndroidSimulatorBootstrap.Tests.ps1](./AndroidSimulatorBootstrap.Tests.ps1/README.md)、[AndroidSimulatorCreator.Tests.ps1](./AndroidSimulatorCreator.Tests.ps1/README.md)、[AndroidSimulatorRepair.Tests.ps1](./AndroidSimulatorRepair.Tests.ps1/README.md)、[AndroidSimulatorRepairer.Tests.ps1](./AndroidSimulatorRepairer.Tests.ps1/README.md)、[Architecture.Tests.ps1](./Architecture.Tests.ps1/README.md)、[Catalog.Tests.ps1](./Catalog.Tests.ps1/README.md)、[Core.Tests.ps1](./Core.Tests.ps1/README.md)、[FileContentViewer.Tests.ps1](./FileContentViewer.Tests.ps1/README.md)、[FileHash.Tests.ps1](./FileHash.Tests.ps1/README.md)、[FileVolumes.Tests.ps1](./FileVolumes.Tests.ps1/README.md)、[FlutterDependencyArchiveEndToEnd.Tests.ps1](./FlutterDependencyArchiveEndToEnd.Tests.ps1/README.md)、[FlutterDependencyArchiveShell.Tests.ps1](./FlutterDependencyArchiveShell.Tests.ps1/README.md)、[FlutterDependencyExtractor.Tests.ps1](./FlutterDependencyExtractor.Tests.ps1/README.md)、[FlutterDependencyImporter.Tests.ps1](./FlutterDependencyImporter.Tests.ps1/README.md)、[FlutterDependencyIntros.Tests.ps1](./FlutterDependencyIntros.Tests.ps1/README.md)、[FlutterDoctorCodegen.Tests.ps1](./FlutterDoctorCodegen.Tests.ps1/README.md)、[FlutterFeatureSelection.Tests.ps1](./FlutterFeatureSelection.Tests.ps1/README.md)、[FlutterHarmonyPackage.Tests.ps1](./FlutterHarmonyPackage.Tests.ps1/README.md)、[FlutterPackager.Tests.ps1](./FlutterPackager.Tests.ps1/README.md)、[FlutterProjectDependencies.Tests.ps1](./FlutterProjectDependencies.Tests.ps1/README.md)、[FlutterProjectSetup.Tests.ps1](./FlutterProjectSetup.Tests.ps1/README.md)、[FlutterProjectSetupDashboard.Tests.ps1](./FlutterProjectSetupDashboard.Tests.ps1/README.md)、[FlutterProjectSetupLogTail.Tests.ps1](./FlutterProjectSetupLogTail.Tests.ps1/README.md)、[FlutterProjectSetupVersion.Tests.ps1](./FlutterProjectSetupVersion.Tests.ps1/README.md)、[FlutterProjectToolchains.Tests.ps1](./FlutterProjectToolchains.Tests.ps1/README.md)、[FlutterRunner.Tests.ps1](./FlutterRunner.Tests.ps1/README.md)、[FlutterRunnerAndroid.Tests.ps1](./FlutterRunnerAndroid.Tests.ps1/README.md)、[FlutterSdkDownloadProgress.Tests.ps1](./FlutterSdkDownloadProgress.Tests.ps1/README.md)、[FlutterSdkInspector.Tests.ps1](./FlutterSdkInspector.Tests.ps1/README.md)、[FlutterTools.Tests.ps1](./FlutterTools.Tests.ps1/README.md)、[FlutterVersionMgr.Tests.ps1](./FlutterVersionMgr.Tests.ps1/README.md)、[GitProxyConfigurator.Tests.ps1](./GitProxyConfigurator.Tests.ps1/README.md)、[GitPuller.Tests.ps1](./GitPuller.Tests.ps1/README.md)、[GitRollback.Tests.ps1](./GitRollback.Tests.ps1/README.md)、[HarmonyFlutterSdk.Tests.ps1](./HarmonyFlutterSdk.Tests.ps1/README.md)、[HarmonySimulatorCreator.Tests.ps1](./HarmonySimulatorCreator.Tests.ps1/README.md)、[HarmonySimulatorImages.Tests.ps1](./HarmonySimulatorImages.Tests.ps1/README.md)、[HarmonySimulatorRepairer.Tests.ps1](./HarmonySimulatorRepairer.Tests.ps1/README.md)、[HiddenFiles.Tests.ps1](./HiddenFiles.Tests.ps1/README.md)、[IDEProject.Tests.ps1](./IDEProject.Tests.ps1/README.md)、[Installer.Tests.ps1](./Installer.Tests.ps1/README.md)、[ManagementExecution.Tests.ps1](./ManagementExecution.Tests.ps1/README.md)、[ManagementLogTerminal.Tests.ps1](./ManagementLogTerminal.Tests.ps1/README.md)、[NativeFixtures.ps1](./NativeFixtures.ps1/README.md)、[PackageInstaller.Tests.ps1](./PackageInstaller.Tests.ps1/README.md)、[RunPermissions.Tests.ps1](./RunPermissions.Tests.ps1/README.md)、[SelectionPanel.Tests.ps1](./SelectionPanel.Tests.ps1/README.md)、[SourcetreeOpener.Tests.ps1](./SourcetreeOpener.Tests.ps1/README.md)、[Worker.Tests.ps1](./Worker.Tests.ps1/README.md)。源码路径与发布目录的 flat 资源名分开维护。
<!-- /JOBS_SOURCE_SCRIPT_PACKAGES -->

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
