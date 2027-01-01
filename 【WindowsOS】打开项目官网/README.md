# 🏠 打开项目官网

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、显示条件与操作](#usage)
- [二、安装、更新与卸载](#manage)
- [三、源码与验证](#implementation)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：23（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

需要从 Git 远端解析官网时，运行随包的[Git 体检](./Scripts/GitHealth.psm1)。缺失时安装，旧版升级到官方最新稳定版，安装器可能请求授权。无法联网查版时仅警告并复用可运行的 Git。安装或复检失败则停止本项。

在资源管理器中右键单个项目文件夹或其快捷方式，选择 **🏠 打开项目官网**。Windows 11 可先选择「显示更多选项」。直接按回车打开本地首页，也可选择已部署的 [**GitHub Pages**](https://pages.github.com/) 官网。

## 一、<span id="usage">显示条件与操作</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 选中的文件夹 | 结果 |
| --- | --- |
| `D:\项目\Demo` 下有 `官网\index.html` | 显示菜单。选择本地后，用默认 HTTPS 浏览器打开这一页，无需 Git |
| 同时有 `.官网\index.html` 和 `官网\index.html` | 优先选择 `.官网` 中的首页 |
| 有 `官网` 或 `.官网` 子目录，但两边都缺少普通首页文件 | 显示菜单，点击后退出 |
| 只有 `docs\官网`、同名文件或目录联接 | 隐藏菜单，不向上或递归查找 |
| 多选、普通文件、无效快捷方式或空白处 | 隐藏菜单 |

终端优先使用 [**fzf**](https://github.com/junegunn/fzf)。用 ↑ / ↓ 或 Tab 选择，按回车确认，按 Esc 或 ← 取消。未安装该工具时，按回车打开本地首页，按 R 选择远程官网。

本地首页通过 [**Windows HTTPS 协议关联**](https://learn.microsoft.com/en-us/windows/win32/shell/assocf_str) 查找当前用户的浏览器，即使 `.html` 关联到编辑器也交给浏览器。若找不到浏览器的可执行文件，会提示并停止，不改动系统关联。

只有选择远程才需要 Git 和系统 curl。程序读取所选目录自己的 `README.md`，核对所属 GitHub 仓库的账户与项目路径。仓库根目录优先采用明确标注的官网，例如 `JobsGenesis/portal/`。子目录必须有与自己匹配的官网链接，例如 `OS@Extension 官网`、`组件官网`、`汇总官网` 或 `GitHub Pages`。缺少有效链接时不打开父仓官网。候选不明确、站点跳转、超时或响应不是 HTTP 200 的 HTML 时均不打开浏览器。

## 二、<span id="manage">安装、更新与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

1. 在 Windows 10 或 11 上准备系统 PowerShell 5.1 和 [**Visual Studio Build Tools**](https://visualstudio.microsoft.com/visual-cpp-build-tools/) 的 C++ 桌面开发组件、Windows SDK 及对应架构的编译工具。
2. 双击 [Manage.cmd](./Manage.cmd)，由 [Manage.vbs](./Manage.vbs/README.md) 打开本项管理面板。也可从 Windows 总管理面板勾选「🏠 打开项目官网」。初始空选，确认前可直接关闭。
3. 选择安装或更新，按下主按钮后才开始构建。默认部署至当前用户目录 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\project-website`。也可选择本包的 `work\WindowsExtension` 路线。缺少编译工具时先停止，错误和执行进度见面板日志。
4. 卸载时勾选此项并确认卸载。只撤销本包的右键处理器及 COM 登记，保留管理日志、备份和用户文档。卸载不会改动项目或系统文件关联。

## 三、<span id="implementation">源码与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[源码和管理入口](./Scripts/README.md)随包提供。复制或改名时保留整个目录。Windows 原生安装和资源管理器实点需在目标系统验证。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
