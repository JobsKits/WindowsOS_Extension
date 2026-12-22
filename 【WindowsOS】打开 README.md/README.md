# 打开文件夹中的 `README.md`

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、安装、更新与卸载](#manage)
- [二、源码与验证](#implementation)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：19（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

右键一个文件夹、指向文件夹的 `.lnk` 快捷方式，或在文件夹的空白处右键，选择 **📖 打开 README.md**。Windows 11 可先选「显示更多选项」。系统用默认应用打开这一层的文件，菜单本身不会启动终端。

## 一、<span id="manage">安装、更新与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 右键目标 | 菜单行为 |
| --- | --- |
| `D:\项目\Demo` 中有 `README.md` | 打开 `D:\项目\Demo\README.md`，按文件系统的大小写规则匹配 |
| 只有 `Demo\docs\README.md` 或上级目录的 `README.md` | 隐藏入口，不搜索子目录或上级目录，也不新建文件 |
| 同名目录、符号链接或其它重解析点 | 隐藏入口 |
| 多选、普通文件、失效的快捷方式、桌面空白处 | 隐藏入口 |

展开菜单时解析真实目录。点击时再次核对注册状态、路径、文件类型、卷序列号和文件索引。文件已移除或身份发生变化时停止打开。关联应用不可用时按系统提示选择用于打开 Markdown 文件的应用。

1. 在 Windows 10 或 11 上准备系统 PowerShell 5.1 和 [**Visual Studio Build Tools**](https://visualstudio.microsoft.com/visual-cpp-build-tools/) 的 C++ 桌面开发组件、Windows SDK 及对应架构的编译工具。
2. 双击 [Manage.cmd](./Manage.cmd)，由 [Manage.vbs](./Manage.vbs/README.md) 打开本项管理面板。也可从 Windows 总管理面板勾选「📖 打开 README.md」。初始空选，确认前可直接关闭。
3. 选择安装或更新，按下主按钮后才开始构建。默认部署至当前用户目录 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\open-readme`。也可选择本包的 `work\WindowsExtension` 路线。缺少编译工具时先停止，错误和执行进度见面板日志。
4. 卸载时勾选此项并确认卸载。只撤销本包的右键处理器及 COM 登记，保留管理日志、备份和用户文档。卸载不会修改 Markdown 文件关联。

## 二、<span id="implementation">源码与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[源码和管理入口](./Scripts/README.md)随包提供。复制或改名时保留整个目录。Windows 原生安装和资源管理器实点需在目标系统验证。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
