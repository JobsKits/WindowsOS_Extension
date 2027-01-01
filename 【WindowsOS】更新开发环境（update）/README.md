# 🔄 更新开发环境（update）

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、添加或移除菜单](#install)
- [二、更新范围与进度](#scope)
- [三、菜单状态与验证](#state)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：18（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

回车确认后，独立于 WinGet 版本锁定，运行随包的[Git 体检](./Scripts/GitHealth.psm1)。缺失时安装，旧版升级到官方最新稳定版，安装器可能请求授权。无法联网查版时仅警告并复用可运行的 Git。安装或复检失败计入汇总，继续处理其它工具。

在 [**Windows**](https://www.microsoft.com/windows) 桌面空白处右键，选择「🔄 更新开发环境（update）」后按回车，先体检 Git，再检查指定的已安装开发工具，可能联网、下载、写入软件目录或触发安装器授权。

## 一、<span id="install">添加或移除菜单</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

1. 在 Windows 10 / 11 x64 使用系统 [**Windows PowerShell 5.1**](https://learn.microsoft.com/powershell/scripting/windows-powershell/overview)，双击[总管理入口](../【Windows】🧩管理资源管理器扩展.cmd)或本包的 [Manage.cmd](./Manage.cmd)。单独使用时复制整个功能目录。
2. 勾选「🔄 更新开发环境（update）」并安装菜单。管理面板内安装、更新、卸载该菜单均不会运行工具升级。
3. 在桌面空白处打开右键菜单。Windows 11 可从「显示更多选项」查找。普通文件、文件夹及文件夹背景没有这个入口。
4. 需要移除时用原面板卸载。已升级的软件及历史日志保留，回退版本请使用对应工具自己的恢复方式。

## 二、<span id="scope">更新范围与进度</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[执行脚本](./Scripts/Update.ps1/README.md) 按已安装清单和允许的 ID 更新 [**WinGet**](https://learn.microsoft.com/windows/package-manager/winget/) 开发工具，以及已安装的 [**npm**](https://docs.npmjs.com/cli/commands/npm-update) 全局工具。WinGet 尊重锁定，不主动提权或代接受协议。npm 保留显式配置。自动选源时，只有明确识别为中国大陆才会探测大陆镜像。境外和地区未知时只用官方源，低速时降低并发。终端支持颜色时退出码 `0` 显示绿色，非零显示红色，日志始终为纯文本。不运行 Windows Update。

终端在同一行刷新工具报告的下载量或百分比，行尾 `| / - \` 轮换。无可信总量时不估算百分比。警告、错误和结果单独展示。按 `Ctrl+C` 停止后续操作，已完成的升级保留。

启动时先显示绿色自述，按回车开始，输入文字或空格后重问。取消、输入结束或输入被重定向时停止，保留现有工具。

桌面右键启动的交互窗口会保留结果，按回车关闭。每次执行的日志保存在 `%TEMP%\Jobs-Update-<GUID>.log`。退出码 `0` 表示完成或无适用更新，`1` 表示有失败，`130` 表示捕获到取消。

## 三、<span id="state">菜单状态与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

当前用户菜单使用 `HKCU\Software\Classes\DesktopBackground\shell\Jobs.WindowsExtension.environment-update`。默认部署根目录为 `%LOCALAPPDATA%\Jobs\WindowsExtension`，源码构建目录部署使用本包的 `work\WindowsExtension`。菜单状态位于相应根目录的 `extensions\environment-update` 下。详见[脚本说明](./Scripts/README.md)。

[隔离测试](./Tests/README.md) 只验证模拟输出和发布内容。Windows 原生面板、注册表、桌面菜单和真实升级须在目标系统单独核验。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
