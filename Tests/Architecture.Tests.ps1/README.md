# `Architecture.Tests.ps1`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、入口与参数](#entry)
- [二、路径、输出与恢复](#paths)
- [三、验证范围](#verification)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：21（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本次「🌿 Git操作」支持分别管理[➕ 仅add](../../【WindowsOS】仅add/README.md)（`git-add`）、[📝 add+commit](../../【WindowsOS】add+commit/README.md)（`git-add-commit`）、[🚀 add+commit+push](../../【WindowsOS】add+commit+push/README.md)（`git-add-commit-push`）、[📤 commit+push](../../【WindowsOS】commit+push/README.md)（`git-empty-commit-push`）。其中 `commit+push` 沿用旧标识。打开和复制 Git 远程地址支持在终端补齐 `origin` 或确认新建公开仓库。安装或卸载本身不执行 Git 操作。

本包保存真正脚本 [Architecture.Tests.ps1](./Architecture.Tests.ps1)。完整功能、依赖及操作入口见[所属目录说明](../README.md)；本说明补充该脚本的实际参数、路径和运行边界。

## 一、<span id="entry">入口与参数</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 文件夹与真正脚本完整同名，整体复制时保留上级功能目录的资源与模块；本内部脚本包不等于脱离功能目录后的独立软件。
- 当前项目最低系统目标为 Windows 10 64 位（x64）；解释器、宿主与 SDK 依赖继续服从脚本原有要求，跨端运行结果另行验证。VBS 使用系统 WScript，CMD 使用系统命令解释器，PowerShell 入口延续原宿主和版本约束。
- 交互入口沿用原自述、确认与取消；后台 worker／source 模块沿用调用方已确认的请求，不因为包装增加重复等待。取消、空选、EOF 和失败按原业务协议处理。

## 二、<span id="paths">路径、输出与恢复</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 源码入口位于本同名包；资源从实际脚本位置定位，不依赖启动工作目录。上级公开管理 CMD 仍直接放置，可从功能目录启动原管理面板。
- 源包装与已发布运行目录分别处理：安装器读取源包装后，继续发布原 flat 资源文件名，保留旧收据、菜单、后台进程和资源名约定。已有 SDK 资源包的层级保留，不统一压平。
- 参数、输出、日志位置与持久状态由原实现及所属功能管理；本次包装不新增全局配置、代理、服务或额外解释器。恢复／卸载仍使用原功能入口，不手工删除共享工具、用户数据或未知归属对象。
- 原业务可能涉及的文件、进程、网络或菜单副作用，以首屏说明、计划与原确认门禁为准；查询参数不等于授权执行安装、构建、下载、清理或卸载。

## 三、<span id="verification">验证范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

用 `-PackageId github-create` 和 `-PackageId github-init-push` 分别验证[🐙 仅创建GitHub远程仓库](../../【WindowsOS】仅创建GitHub远程仓库/README.md)、[🚀 创建GitHub仓库并同步](../../【WindowsOS】创建GitHub仓库并同步/README.md)的独立注册和分发，比较发布包的 `GitInitTarget.h` 与 `git-init` 的源文件是否完全相同。`-PackageId git-filter` 检查[配置 Git 过滤器](<../../【WindowsOS】配置 Git 过滤器/README.md>)的独立安装与十种语言。两种本地建仓入口和过滤器菜单还会核对随包发布的三份目录资源。

用 `-PackageId git-push` 核对[仅push](<../../【WindowsOS】仅push/README.md>)的独立部署、原生菜单和安装／卸载计划。用 `-PackageId git-add-to-parent` 核对[加入父仓库](../../【WindowsOS】加入父仓库/README.md)的目录门禁、独立注册与卸载计划。各项均核对专用入口覆盖清单，检查发布版 `Invoke.ps1`、`Action.psm1` 与源码逐字节一致，并按十种语言对照原生菜单与面板标题。

用 `-PackageId git-init` 验证[新建Git本地仓并同步](../../【WindowsOS】新建Git本地仓并同步/README.md)的独立发布、终端入口、文件夹与快捷方式注册、安装和卸载计划。

用 `-PackageId open-readme` 验证[打开 README.md](<../../【WindowsOS】打开 README.md/README.md>)的独立发布、安装与卸载计划、三种菜单位置和原生 DLL 路径。

用 `-PackageId mermaid-export` 可隔离验证[Mermaid 导出](<../../【WindowsOS】导出 Mermaid 图/README.md>)的独立发布、四项资源摘要、桌面与文档参数、特殊文件名和取消。测试只替换临时目录内的导出器，不注册菜单。

Architecture.Tests.ps1 | WindowsOS@Extension 独立包架构回归

源路径包装、原参数声明、双布局寻址与语法在本机隔离目录核对；42 个功能包的发布构造、独立安装计划与覆盖白名单已通过隔离检查。该结果不代表 Windows 原生 CMD／VBS、GUI、注册表、UAC、真实 SDK 下载、构建、安装或卸载已验收。修改后的脚本尚未替换用户已安装资源。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
