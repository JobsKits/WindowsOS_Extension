# 🌱 新建Git本地仓并同步

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、安装与卸载](#manage)
- [二、首次提交和同步](#use)
- [三、推送进度与中断排查](#push-progress)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：41（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

业务首次调用 Git 前，运行随包的[Git 体检](./Scripts/GitHealth.psm1)。缺失时安装，旧版升级到官方最新稳定版，安装器可能请求授权。无法联网查版时仅警告并复用可运行的 Git。安装或复检失败则停止本项。

右键选中一个文件夹，点击 **🌱 新建Git本地仓并同步**。

## 一、<span id="manage">安装与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

Windows 11 可先点「显示更多选项」。终端在所选目录创建本地仓库和首次提交。准备好**已经创建、可以写入的远程仓库**，确认同步后会推送当前分支，成功后可选择打开仓库网页。

| 目标 | 菜单行为 |
| --- | --- |
| 普通文件夹或指向它的 `.lnk` 快捷方式 | 只检查真实文件夹本层。父目录已经入仓、子目录内另有仓库都不影响显示 |
| 本层有 `.git` 文件、目录或链接，或者不能确认它不存在 | 隐藏。点击时还会复核文件夹身份及 `.git`，防止使用过期菜单 |
| 多选、普通文件、`.git` 本身及其内部目录（忽略大小写）、驱动器根目录、文件夹或桌面空白处、失效快捷方式、目录重解析点 | 隐藏 |

- Windows 10 或 11 需要系统 Windows PowerShell 5.1，以及 [**Visual Studio Build Tools**](https://visualstudio.microsoft.com/visual-cpp-build-tools/) 的 C++ 桌面开发组件、Windows SDK 和与资源管理器架构相符的 MSVC。请提前设置好提交身份和远端凭据。
- 双击 [Manage.cmd](./Manage.cmd) 打开本项管理面板，或在总面板勾选「🌱 新建Git本地仓并同步」。初始空选，按下安装／更新或卸载按钮才会操作。确认前可关闭窗口。面板只管理菜单，安装时不会在任何目录执行 Git 命令。
- 默认安装到当前用户的 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\git-init`，也可选择包内 `work\WindowsExtension` 路线。管理日志在面板查看。生成的是本包的 `JobsGitInitializerContextMenu.dll`，缺编译工具时在注册前停止。
- 卸载只撤销本包菜单和 COM 注册，保留日志、备份、用户的本地仓库和远程内容。迁移源码时复制[整个功能目录](./Scripts/README.md)，不要只复制启动器。

## 二、<span id="use">首次提交和同步</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 终端提示 | 输入和结果 |
| --- | --- |
| 目标与风险 | 核对真实目录后直接回车。执行 `git init` 后暂存普通文件、`.gitignore` 和 `.github/`，包括工作流与其中的文档。跳过 Git 忽略项与其他顶层隐藏项。`.gitignore` 或 `.github/` 为链接时跳过该项，`.github/` 本身是仓库时也跳过。过滤器文件另计。普通子目录的点文件仍可能提交，请检查暂存清单 |
| Markdown 过滤器 | 命中独占行 `[toc]` 或前言已有「当前总行数」时，在首次暂存前用 [Node.js](https://nodejs.org/) 配置[本仓过滤器](./Scripts/MarkdownToc/README.md)。额外暂存 `.gitattributes`、`.jobs-markdown-toc/` 下的 `MarkdownToc.mjs`、`manifest.json` 和 `README.md`。工作区和首次提交的清单与属性一致，只登记本次可提交的文档，包含符合条件的 `.github/` 下的 Markdown。暂存后核对索引中的折叠目录和有效行数，工作区保留标签。校验失败时不提交、不推送，保留已完成的步骤 |
| 首次提交信息 | 直接回车用 `first commit`，也可输入自定义说明。只输入空白字符时重问 |
| 远程分支名 | 直接回车用 `main`。纯空白或不合法时重问。合法后将本地分支改为同名，不覆盖已有分支 |
| 远程地址 | 例如 `https://github.com/JobsKits/JobsRelayKits.git`。支持 HTTP(S)、`git@主机:路径` 或 `ssh://`。不要在地址中附密码或令牌。空输入、格式错误或 `git ls-remote` 读取失败都会重问，空的远程仓库也可通过 |
| 是否同步 | 按 `←` 可重填远端。输入任意字符（含空格）后回车只保存 `origin`。直接回车保存 `origin`、推送同名分支并设置上游 |
| 推送失败 | 推送失败或传输超时后，核对终端显示的错误。**直接回车重试推送**，每次回车只重试一次，可重复至成功。输入任意字符（含空格）再回车、输入结束或 `Ctrl+C` 均停止。重试前会核对原仓库、远端地址、分支和提交，发现变化就停止。不重复创建仓库或提交，不强推 |
| 是否打开远端 | 推送成功后，直接回车打开仓库主页，输入任意字符（含空格）再回车跳过。推送期间的按键不会代替这次确认 |

**GitHub HTTPS 地址**可输入 `https://github.com/JobsKits/JobsRelayKits` 或 `https://github.com/JobsKits/JobsRelayKits.git`，末尾也可带 `/`。这两种写法都会使用带 `.git` 的地址验证、保存 `origin` 和推送，选择打开网页时会进入不带后缀的仓库主页。其他主机及 SSH 地址保持原有格式。

`Ctrl+C` 或输入结束会停止，已经完成的本地步骤会保留。没有可暂存文件时停止，不创建空提交。远程可读取不代表有写入权限。推送被拒时不会强制覆盖，先核对权限和远端历史。已有 `.git` 后菜单自动隐藏，请在本地终端查看 `git status`、`git remote -v` 和 `git branch -vv` 再继续。功能运行目录中的 `logs` 按日保存操作状态。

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
