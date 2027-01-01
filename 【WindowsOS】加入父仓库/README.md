# 🪆 加入父仓库

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、确认父仓库](#use)
- [二、安装与卸载](#manage)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：25（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

业务首次调用 Git 前，运行随包的[Git 体检](./Scripts/GitHealth.psm1)。缺失时安装，旧版升级到官方最新稳定版，安装器可能请求授权。无法联网查版时仅警告并复用可运行的 Git。安装或复检失败则停止本项。

在资源管理器里，右键单个本机 [**Git**](https://git-scm.com/) 工作树根目录，选择 **🌿 Git操作 → 🪆 加入父仓库**。Windows 11 可先选「显示更多选项」。例如 `D:\项目` 和 `D:\项目\工具\日历` 各有仓库，右键「日历」后，工具会跳过普通目录「工具」，将 `工具/日历` 登记为「项目」的子模块。

## 一、<span id="use">确认父仓库</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

只在所选目录本层有有效 `.git` 目录或 `gitdir:` 指针时显示，也支持指向该目录的快捷方式。普通子目录、损坏的标记、Git 元数据内部、裸仓库、文件、多选和空白处都不显示。点击时重新核对目标，保持同一窗口交互。

| 情况 | 如何操作 |
| --- | --- |
| 上层已有工作树 | 核对最近的父仓库与子仓库路径。空回车确认加入，非空输入会等待重新确认。 |
| 上层没有工作树 | 只询问是否初始化直属上级并加入。**默认否**。仅输入 `y`、`yes`（不区分大小写）或「是」才创建。直接回车或其他输入取消。 |
| 子仓库缺少提交 | 先在子仓库完成首次提交，再重新打开菜单。 |
| 没有唯一可用的克隆地址 | 输入不含凭据的 HTTP(S)、SSH、SCP、Git 克隆地址或本地绝对路径，空回车取消。 |
| 已登记为子模块 | 保留原有登记和提交指针。无需重复操作。 |
| 父仓库已跟踪子仓库中的普通文件或存在不完整登记 | 停止操作。请先核对父仓库索引和 `.gitmodules`。 |

确认时可按 `Ctrl+C` 或结束输入取消。写入前请核对子仓库当前提交。工具优先读取 `origin`，否则采用唯一远端。父子仓库各有唯一远端且协议、站点、端口、命名空间一致时，再核对父仓当前分支使用的远端（缺省取 `origin`）。与父仓唯一远端匹配才采用相对地址。例如父仓库是 `https://example.org/team/main.git`，子仓库是 `https://example.org/team/calendar.git`，则登记 `../calendar.git`。其它情况保留明确地址。本地路径仅适用于能访问该路径的电脑。

登记时，父仓库实际 Git 目录下的 `JobsGitParent.<随机串>` 会保留已有的 `index` 与 `.gitmodules` 备份。终端显示本次备份路径。

父仓库只暂存 `.gitmodules` 和指向子仓库当前提交的记录。子仓库保留自己的历史与未提交改动。工具执行本地子模块初始化，在满足迁移条件时由 `git submodule absorbgitdirs` 归集元数据。子模块登记不访问仓库远端、不提交、不推送，不验证远端能否取回该提交。请在父仓库用 `git diff --cached --submodule` 检查，再决定是否提交。

父仓已有未暂存的 `.gitmodules` 修改、目标路径被忽略、存在未解决冲突等情况会停止。保护盘根和用户主目录，不在这两处创建父仓库。若提示已经暂存但初始化或元数据归集失败，请按提示核对仓库，保留已完成的步骤。

## 二、<span id="manage">安装与卸载</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

双击 [Manage.cmd](./Manage.cmd) 打开单项面板，也可在总面板勾选「🪆 加入父仓库」。初始空选，按安装／更新或卸载才执行，开始前可关窗取消。安装时只管理本项菜单，卸载保留现有仓库、子模块关系、日志和备份。

- Windows 10 或 11 需要 Windows PowerShell 5.1、Visual Studio Build Tools 的 C++ 桌面开发组件、Windows SDK 和匹配资源管理器架构的 MSVC。
- 默认安装到 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\git-add-to-parent`，也可选择包内 `work\WindowsExtension` 路线。安装进度和结果见面板日志。运行错误请查看终端和本包 `logs` 目录。
- 分发请保留[完整功能目录](./Scripts/README.md)，无需其它 Git 功能包。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
