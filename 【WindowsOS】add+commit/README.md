# 📝 add+commit

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、使用方法](#use)
- [二、安装与卸载](#manage)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：21（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

业务首次调用 Git 前，运行随包的[Git 体检](./Scripts/GitHealth.psm1)。缺失时安装，旧版升级到官方最新稳定版，安装器可能请求授权。无法联网查版时仅警告并复用可运行的 Git。安装或复检失败则停止本项。

暂存整个工作树，输入提交说明后提交。

## 一、<span id="use">使用方法</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

单选 [**Git**](https://git-scm.com/) 工作树中的文件夹，在资源管理器的「🌿 Git操作」中选择「📝 add+commit」。Windows 11 可先点「显示更多选项」。终端会显示最近的工作树根，按回车开始或用 `Ctrl+C` 取消。

从工作树根执行 `git add -A -- .`，包括新增、修改、删除和未忽略的隐藏项。已跟踪文件即使随后被列入 `.gitignore` 也会暂存。请先检查暂存范围，尤其是本地配置和密钥。

终端显示暂存摘要后询问提交说明。输入 `修复登录` 并回车使用该说明，直接回车就用空说明。即使暂存区没有变化，也可创建空提交。中途取消会保留已经完成的暂存。本项不推送。

```mermaid
flowchart TD
    A["单选工作树目录"] --> B["确认工作树根和操作范围"]
    B -->|取消| Z["停止并保留已完成的步骤"]
    B -->|回车| C["暂存整个工作树"]
    C --> D["输入提交说明，可直接回车留空"]
    D --> E["提交暂存区，允许空提交"]
```

## 二、<span id="manage">安装与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- Windows 10 或 11 需要系统 Windows PowerShell 5.1，以及 [**Visual Studio Build Tools**](https://visualstudio.microsoft.com/visual-cpp-build-tools/) 的 C++ 桌面开发组件、Windows SDK 和与资源管理器架构相符的 MSVC。本地操作不要求配置远端。
- 双击 [Manage.cmd](./Manage.cmd) 打开本项管理面板，或在总面板勾选「📝 add+commit」。初始空选，按下安装／更新或卸载按钮才会操作。确认前可关闭窗口。面板只管理菜单，安装时不会在任何目录执行 Git 命令。
- 默认安装到当前用户的 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\git-add-commit`，也可选择包内 `work\WindowsExtension` 路线。管理日志在面板查看。生成的是本包的 `JobsGitAddCommitterContextMenu.dll`，缺编译工具时在注册前停止。
- 卸载只撤销本包菜单和 COM 注册，保留日志、备份、用户的本地仓库和远程内容。迁移源码时复制[整个功能目录](./Scripts/README.md)，不要只复制启动器。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
