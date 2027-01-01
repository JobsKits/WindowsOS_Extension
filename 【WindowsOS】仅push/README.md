# ⏫ 仅push

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、安装与卸载](#manage)
- [二、选择并推送分支](#use)
- [三、推送进度与中断排查](#push-progress)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：37（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

业务首次调用 Git 前，运行随包的[Git 体检](./Scripts/GitHealth.psm1)。缺失时安装，旧版升级到官方最新稳定版，安装器可能请求授权。无法联网查版时仅警告并复用可运行的 Git。安装或复检失败则停止本项。

单选本机 [**Git**](https://git-scm.com/) 工作树根文件夹，选择 **🌿 Git操作 → ⏫ 仅push**。

## 一、<span id="manage">安装与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

Windows 11 可先选「显示更多选项」。程序只查询 `origin` 的实时远程分支。选中哪个分支，就推送同名的本地分支并设置上游。

「仅add」「add+commit」「add+commit+push」「commit+push」「仅push」[「加入父仓库」](../【WindowsOS】加入父仓库/README.md)与「Git 提交回退」共用一个「🌿 Git操作」分组。Windows 的「拉取 Git 到最新」仍是独立菜单，位置由资源管理器决定。

| 所选目标 | 右键菜单 |
| --- | --- |
| 本层为有效 `.git` 目录或 `gitdir: …` 指针的工作树根，或指向该文件夹的 `.lnk` | 显示，支持子模块、独立嵌套仓库及链接工作树 |
| 仅上级目录有仓库、标记或指针无效、元数据内部、裸仓、文件、多选、目录背景和桌面空白处 | 隐藏，不向上寻找父仓 |
| 目标被替换、不能核实身份，或点击前仓库标记已失效 | 停止启动，保留当前工作区 |

- Windows 10 或 11 需要系统 Windows PowerShell 5.1，以及 [**Visual Studio Build Tools**](https://visualstudio.microsoft.com/visual-cpp-build-tools/) 的 C++ 桌面开发组件、Windows SDK 和与资源管理器架构相符的 MSVC。请提前配置好 `origin` 和访问凭据。
- 双击 [Manage.cmd](./Manage.cmd) 打开本项管理面板，或在总面板勾选「⏫ 仅push」。初始空选，按下安装／更新或卸载按钮才会操作。确认前可关闭窗口。面板只管理菜单，安装时不会在任何目录执行 Git 命令。
- 默认安装到当前用户的 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\git-push`，也可选择包内 `work\WindowsExtension` 路线。管理日志在面板查看。生成的是本包的 `JobsGitPusherContextMenu.dll`，缺编译工具时在注册前停止。
- 卸载只撤销本包菜单和 COM 注册，保留日志、备份、用户的本地仓库和远程内容。迁移源码时复制[整个功能目录](./Scripts/README.md)，不要只复制启动器。

## 二、<span id="use">选择并推送分支</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 确认终端中显示的仓库和风险后直接回车。通过 `git ls-remote --heads origin` 读取远端。只列出分支，不使用标签、本地缓存或其他远端。查询失败时直接回车重试查询，输入任意字符再回车或按 `Ctrl+C` 停止。查询失败不会进入空仓库流程。
- 有远程分支时，即使只有一个，也用 [**fzf**](https://github.com/junegunn/fzf) 单选。按 `↑` 或 `↓` 移动并回车确认，`Esc` 或 `Ctrl+C` 取消。缺少 fzf 时用 WinGet 安装或修复。网络失败会重试，`Ctrl+C` 可中止。
- 只有远端查询成功且没有分支时才手工输入分支名，直接回车用 `main`。按 `←` 可回到首屏，重新确认后刷新列表。输入结束会停止。
- 例如选择 `release/v1`，即使当前检出 `main`，也只把本地 `release/v1` 推送到 `origin/release/v1`。回车确认后即执行推送。缺少同名本地分支时提示并停止，不切换、创建或改名，不暂存或提交工作区内容。
- 推送失败或传输超时后，核对终端显示的错误。**直接回车重试推送**，每次回车只重试一次，可重复至成功。输入任意字符（含空格）再回车、输入结束或 `Ctrl+C` 均停止。重试前会核对原仓库、远端地址、分支和提交，发现变化就停止。无需重新选分支。
- 推送成功后设置上游。不强推、不自动合并。请核对显示的推送地址。若 origin 配了多个推送地址，Git 可能部分成功，失败后应先核对各处状态。
- 成功后终端会提示「是否打开远端？直接回车打开，输入任意字符再回车跳过。」空格也算输入，推送期间的按键不会代替这次确认。

网页根据实际推送地址生成，移除凭据、查询串、片段和末尾的 `.git`。SSH 地址转为 HTTPS，不沿用 SSH 端口。遇到本地路径、多个推送地址或无法安全转换的地址时，终端会提示并跳过。取消或输入结束时不打开网页。完成网页选择或停止重试后，无需再次按回车关闭窗口。

## 三、<span id="push-progress">推送进度与中断排查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

推送前用 `git ls-tree` 清点目标提交中的文件。上传时用 `git push --progress` 的实时输出刷新进度。

| 字段 | 如何理解 |
| --- | --- |
| 已检查文件 | 统计目标提交中每个文件条目（`blob`），不把子模块指针当成文件。Git 会压缩和复用对象，文件数与网络传输的对象数不一定相等 |
| LFS 对象 | [**Git LFS**](https://git-lfs.com/) 报告上传进度时，单独显示其对象数、累计量和 LFS 上传速率。大文件上传后仍要等待 Git 推送 |
| 写入对象、百分比、累计量和 Git 写入速率 | 数值来自 `Writing objects`，反映 Git 写入对象包的速率，不能据此判断网卡带宽。暂时没有速率数据时显示「等待采样」，不同推送地址分别计量 |
| 等待更新 | 交互终端显示距上次收到数据的秒数。连续 180 秒无输出时停止本次推送，请先核对远端状态 |
| 等待远端确认 | 本地已写完对象，仍需服务器确认。命令成功后才显示「推送完成 100%」 |

出现 `Empty reply from server` 时，服务器未返回完整响应。先在所选目录用 `git rev-parse refs/heads/main` 和 `git ls-remote --heads origin refs/heads/main` 比较提交号，按实际分支替换 `main`。若已一致，检查上游跟踪状态。若不一致，先核对网络、代理和服务端回应。脚本不会自动修改代理或再次推送。

首屏给出本功能的 `logs` 目录。运行日志按日保留脱敏故障提示或成功摘要，实时进度只在终端显示。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
