# 运行前体检隔离回归

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行与覆盖](#usage)
- [二、验证边界](#limits)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：13（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

以临时工程、SDK 文件和假工具验证独立及聚合运行器，并核对项目配置不再进入应用启动流程。不联网、不安装 SDK、不创建真实设备、不注册菜单或运行用户工程。

## 一、<span id="usage">运行与覆盖</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录运行现有 [**PowerShell**](https://learn.microsoft.com/powershell/)：

```powershell
pwsh -NoProfile -File ./FlutterRunnerPreflight.Tests.ps1
```

双版本夹具在独立和聚合入口模拟 `stable launcher` 与 `ohos launcher`，核对普通设备、鸿蒙真机、USB 诊断项、虚拟设备、返回重选、中文 Demo 映射、主工程绑定和会话保持。另测同名文件但包名不匹配、启动器失败、无效 JSON、返回原目录、约束不匹配与平台体检失败。测试替换了 Ruby 进程和设备边界。还覆盖 `JobsRefreshByPub/example` 的两个中文目录入口及 `JobsRunnersByPub/example` 的 `lib/main.dart`，核对 `--package`、共享普通版 SDK、鸿蒙示例目录和入口映射。缺失专版清单、主工程身份改变或刷新示例未点选具体文件时，验证不会误走主工程。

覆盖 HDC 目标 / 原生 USB 证据、可运行目标去重、无 HDC 工具仍可见、授权未就绪、HDC 超时、普通华为外设 / ADB / 非 USB / 断开记录排除，以及三端状态、iOS 不适用、普通 SDK 无 HAP、缺少 HDC / 鸿蒙清单 / 插件适配、doctor 警告和畸形输出、版本不符、超时、健康目标与其它平台失败并存、取消、目标复检失败，以及运行前失败时缓存准备和应用启动均不执行。已有分组回归继续验证创建及精确设备承接。

## 二、<span id="limits">验证边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

跨平台隔离测试不代表 Windows PowerShell 5.1、原生控制台、Explorer 菜单和真实设备已验收；SDK 自身诊断行为、构建及签名仍须目标环境核对。

所选平台准备与后台隔离夹具覆盖：Android / Harmony 缺项直接准备、其它缺失平台仅回车启动私有后台任务、非空输入跳过、工程与 SDK 副本及私有 Pub / Gradle / Android / FVM 缓存、原文件保全、重复任务锁及待应用说明。展示夹具覆盖逐条✅／❌、错误正文颜色、URL绿色下划线与尾部标点、结构标签图标、纯文本无ANSI及分块输出。外部安装与后台进程边界使用隔离函数，不启动真实下载、安装或业务。

报告展示夹具覆盖首份全量、相同结果静默、同一对象的插件详情变化、失败恢复、SDK原路径身份变化、FVM声明变化、工程与SDK切换、新一轮重置及无scope调用。展示去重后仍把完整报告交给原运行门禁，失败平台继续阻断；这些用例只读取临时元数据，不执行Flutter／SDK／设备或安装。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
