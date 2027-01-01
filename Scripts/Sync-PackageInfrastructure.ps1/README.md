# `Sync-PackageInfrastructure.ps1`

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

> 当前总行数：23（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[仅add](../../【WindowsOS】仅add/README.md)、[add+commit](../../【WindowsOS】add+commit/README.md)、[add+commit+push](../../【WindowsOS】add+commit+push/README.md) 和 [commit+push](../../【WindowsOS】commit+push/README.md) 各自保留原生安装器、终端入口和面板词库。打开与复制 Git 远程地址均保留本包终端入口，用于补齐缺少的远端。

本包保存真正脚本 [Sync-PackageInfrastructure.ps1](./Sync-PackageInfrastructure.ps1)。完整功能、依赖及操作入口见[所属目录说明](../README.md)；本说明补充该脚本的实际参数、路径和运行边界。

## 一、<span id="entry">入口与参数</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[编程语言包](../../【WindowsOS】编程语言开发辅助工具/README.md) 在覆盖白名单保留专用安装器、运行入口、管理面板、管理入口与后台事务。其余模板和快捷方式解析器继续校验字节一致性。

[新建Git本地仓并同步](../../【WindowsOS】新建Git本地仓并同步/README.md)、[🐙 仅创建GitHub远程仓库](../../【WindowsOS】仅创建GitHub远程仓库/README.md)、[🚀 创建GitHub仓库并同步](../../【WindowsOS】创建GitHub仓库并同步/README.md)、[配置 Git 过滤器](<../../【WindowsOS】配置 Git 过滤器/README.md>)、[仅push](../../【WindowsOS】仅push/README.md)与[打开 README.md](<../../【WindowsOS】打开 README.md/README.md>) 单独维护原生安装器 `PackageInstaller.psm1` 和十语面板 `SelectionPanel.psm1`。其中 `git-init`、`github-init-push` 和 `git-push` 还覆盖 `Invoke.ps1`，确保回答是否打开远端后无需再次按回车关闭窗口。

[加入父仓库](../../【WindowsOS】加入父仓库/README.md) 保留 `PackageInstaller.psm1`、`Invoke.ps1` 和 `SelectionPanel.psm1`，独立注册本项，取消创建父仓库后无需再按回车。

[Mermaid 导出](<../../【WindowsOS】导出 Mermaid 图/README.md>)在清单中明确覆盖 `PackageInstaller.psm1`、`Invoke.ps1` 和 `SelectionPanel.psm1`。同步保留其两处菜单、文档可选参数以及本包的十语言词库。

Sync-PackageInfrastructure.ps1 | WindowsOS@Extension 基础设施副本检查 默认只验证；-Write 更新包内六份通用机制、依赖 Git 的包及 Flutter 内层动作使用的[体检模块](../../Infrastructure/GitHealth.psm1)和 GUI 转交入口，不覆盖 Action 或功能清单。

- 文件夹与真正脚本完整同名，整体复制时保留上级功能目录的资源与模块；本内部脚本包不等于脱离功能目录后的独立软件。
- 当前项目最低系统目标为 Windows 10 64 位（x64）；解释器、宿主与 SDK 依赖继续服从脚本原有要求，跨端运行结果另行验证。VBS 使用系统 WScript，CMD 使用系统命令解释器，PowerShell 入口延续原宿主和版本约束。
- 交互入口沿用原自述、确认与取消；后台 worker／source 模块沿用调用方已确认的请求，不因为包装增加重复等待。取消、空选、EOF 和失败按原业务协议处理。

| 参数 | 类型／约束 | 默认值 |
| --- | --- | --- |
| `Write` | `[switch]` | `未显式设置；是否必需由原参数约束决定` |

## 二、<span id="paths">路径、输出与恢复</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 源码入口位于本同名包；资源从实际脚本位置定位，不依赖启动工作目录。上级公开管理 CMD 仍直接放置，可从功能目录启动原管理面板。
- 源包装与已发布运行目录分别处理：安装器读取源包装后，继续发布原 flat 资源文件名，保留旧收据、菜单、后台进程和资源名约定。已有 SDK 资源包的层级保留，不统一压平。
- 参数、输出、日志位置与持久状态由原实现及所属功能管理；本次包装不新增全局配置、代理、服务或额外解释器。恢复／卸载仍使用原功能入口，不手工删除共享工具、用户数据或未知归属对象。
- 原业务可能涉及的文件、进程、网络或菜单副作用，以首屏说明、计划与原确认门禁为准；查询参数不等于授权执行安装、构建、下载、清理或卸载。

## 三、<span id="verification">验证范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

源路径包装、原参数声明、双布局寻址与语法在本机隔离目录核对；34 个功能包的只读发布构造前后文件清单一致。该结果不代表 Windows 原生 CMD／VBS、GUI、注册表、UAC、真实 SDK 下载、构建、安装或卸载已验收。修改后的脚本尚未替换用户已安装资源。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
