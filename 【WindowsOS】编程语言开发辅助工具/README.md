# <span id="前言">WindowsOS 编程语言开发辅助工具</span>

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、哪些目录会显示菜单](#commands)
- [二、执行条件和结果](#safety)
- [三、排序与管理](#management)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：22（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

要在资源管理器检查 Rust 工程，双击 [Manage.cmd](./Manage.cmd)，在「🦀 Rust 开发辅助工具」勾选「🩺 工具链体检」和「🔍 检查代码」，点击「安装 / 更新」。选中含 `Cargo.toml` 的文件夹，右键展开 Rust 子菜单。Windows 11 可从「显示更多选项」进入。每次点击只打开一个终端。空回车继续，Ctrl+C 取消。

## 一、<span id="commands">哪些目录会显示菜单</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

只判断单选目录自身，支持指向本地工程目录的快捷方式。普通文件、目录空白处、多选、网络位置、缺少项目标记的目录不显示。多个标记可同时命中，未启用动作或未匹配的分组保持隐藏。展开菜单不探测工具版本、不启动脚本。

| 工程 | 根目录标记 | 可单独勾选的动作，另有每组独立的工具链体检 |
| --- | --- | --- |
| Rust | `Cargo.toml` | 拉取依赖、检查代码、调试构建、发布构建、运行项目、运行测试、检查格式、代码检查、生成文档、清理构建产物 |
| Java | `pom.xml` 优先，或含 Java 源目录或 Java、Application 插件的 Gradle 工程，排除 Android 插件 | 解析依赖、构建项目、运行项目、运行测试、清理构建产物 |
| Go | `go.mod` | 下载依赖、构建项目、运行项目、运行测试、检查代码、检查格式、整理依赖 |
| C++、C | `CMakeLists.txt` 和对应语言声明、源码引用或根目录、直属 `src/` 源文件。混合工程显示两组 | 各有配置构建、调试构建、发布构建、运行项目、运行测试、清理构建产物 |
| Ruby | `Gemfile` 或 `Rakefile` | 安装依赖、检查依赖、运行项目、运行测试、列出任务 |
| Python | `pyproject.toml`、`setup.py`、`requirements.txt` 或 `Pipfile` | 创建虚拟环境、安装依赖、检查依赖、运行项目、运行测试、构建分发包 |

## 二、<span id="safety">执行条件和结果</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 安装菜单需要系统 Windows PowerShell 5.1、MSVC 和 Windows SDK。独立体检报告所需工具状态。仅在可信工程中执行构建、运行和依赖维护，工程配置、插件或脚本可执行代码。
- 执行具体操作会先检查对应工具。部分缺项会通过 WinGet 或对应工具链补齐并复检。仍不可用时终端提示缺项并停止。选择多个入口之一时可能需要 fzf。Go 整理依赖会更新模块文件。Python 默认使用工程 `.venv`。CMake 使用 `build/jobs-debug` 和 `build/jobs-release`。清理构建产物须再输入大写 `YES`。
- 业务命令和返回值在终端展示。每次运行的日志位于 `%TEMP%\JobsLanguageTools-*.log`。原生菜单仅为已启用的动作打开本包的 [PowerShell 入口](./Scripts/Invoke.ps1/README.md)，管理和运行都不调用相邻工程。

## 三、<span id="management">排序与管理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 总面板与本包面板均提供七组共 52 个动作。各组标题「编辑」进入组内排序，点 ↑ 或 ↓ 一次移动一格，也可拖到同组的目标行上半区或下半区插入。点击「完成」后下次展开子菜单即按新顺序显示。顺序保存在 `%LOCALAPPDATA%\Jobs\WindowsExtension\language-<语言标识>-order.txt`。勾选、已安装状态、其它分组和系统菜单顺序保持原样。
- 默认空选。安装 / 更新只追加或更新所选项，卸载时只移除所选项，最后一项卸载后撤销当前用户的原生菜单登记。空选、关闭或取消不启动安装。默认路线在 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\language-tools` 保存状态、版本、备份和日志。选择本地临时构建路线后需保留原目录。卸载不会删除工程、语言环境或排序偏好。
- [源码和测试说明](./Scripts/README.md) · [命令说明](./Support/JobsLanguageTools.ps1/README.md) · [项目命令入口](./Support/JobsLanguageTools.ps1/JobsLanguageTools.ps1)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
