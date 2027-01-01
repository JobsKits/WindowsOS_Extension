# 🧰 配置 Git 过滤器

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、安装与卸载](#manage)
- [二、两项过滤规则](#use)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：24（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

业务首次调用 Git 前，运行随包的[Git 体检](./Scripts/GitHealth.psm1)。缺失时安装，旧版升级到官方最新稳定版，安装器可能请求授权。无法联网查版时仅警告并复用可运行的 Git。安装或复检失败则停止本项。

在资源管理器中右键单选文件夹，点击 **🧰 配置 Git 过滤器**。

## 一、<span id="manage">安装与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

Windows 11 可先点「显示更多选项」。核对真实目标和过滤规则后，直接回车开始检查。已有预置文件、受控属性或过滤器配置时，只有原样输入大写 `YES` 再回车，才会更新本工具的配置。直接回车、其他输入、输入结束或 `Ctrl+C` 均取消。已识别的旧版工具会升级到随包版本，文件仅有 LF 和 CRLF 换行差异时也能识别。若工具来源未知或配置冲突，操作会停止。操作只针对当前目录，不初始化仓库、不暂存、不提交、不推送。

| 目标 | 执行结果 |
| --- | --- |
| 尚未建仓的文件夹 | 预置根 `.gitattributes`、`.jobs-markdown-toc/` 中的转换工具、清单及说明。即使上级目录已建仓，也不修改父仓。自行执行 `git init` 后、首次暂存前，再运行一次本菜单 |
| 已建仓的工作树根目录，包括使用 `.git` 文件的工作树 | 只配置本仓 Git 过滤器，核对精确文档路径、工作区标签和有效行数，保留已有暂存内容。新增受控文档后可再次运行 |
| 指向目录的 `.lnk` 快捷方式 | 使用真实目标。普通文件、多选、驱动器根目录、目录重解析点、`.git` 元数据及其内部路径不提供入口 |

- Windows 10 或 11 需要系统 Windows PowerShell 5.1，以及 [**Visual Studio Build Tools**](https://visualstudio.microsoft.com/visual-cpp-build-tools/) 的 C++ 桌面开发组件、Windows SDK 和与资源管理器架构相符的 MSVC。请安装 [**Node.js**](https://nodejs.org/)，使 `node` 可从 `PATH` 运行。
- 双击 [Manage.cmd](./Manage.cmd) 打开本项管理面板，或在总面板勾选「🧰 配置 Git 过滤器」。初始空选，按下安装／更新或卸载按钮才会操作。确认前可关闭窗口。面板只管理菜单，安装时不会配置仓库。
- 默认安装到当前用户的 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\git-filter`，也可选择包内 `work\WindowsExtension` 路线。管理日志在面板查看。生成的是本包的 `JobsGitFilterContextMenu.dll`，缺编译工具时在注册前停止。
- 卸载只撤销本包菜单和 COM 注册，保留日志、备份、项目内的文件与已配置的仓库过滤器。迁移源码时复制[整个功能目录](./Scripts/README.md)，不要只复制启动器。

## 二、<span id="use">两项过滤规则</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 规则 | 整文件暂存时 | 检出或拉取实际写入文件时 |
| --- | --- | --- |
| Markdown 目录 | `git add` 把清单内独占行的 `[toc]` 转成默认折叠的章节目录。磁盘保留本地标签 | 把生成的目录还原为 `[toc]` |
| 前言有效行数 | 按本地标签形态更新已有「当前总行数」。不计空行、以 `#` 开头的行及代码围栏，代码正文计入 | 按相同规则更新。只有统计栏的文档不会新增目录 |

例如 `README.md` 写有独占行 `[toc]`，运行菜单后，手动整文件暂存，再用 `git show :README.md` 检查索引中的折叠目录。首次接入时一并核对、暂存属性文件与三份工具文件。普通推送只发送已有提交，不会重新生成目录。部分暂存、网页修改及没有实际写入文档的拉取不会完整触发上述转换。

找不到匹配文档时会提示跳过。若提示“无法识别现有转换工具”，请保留原文件，按终端给出的路径与按 LF 计算的 SHA-256 核对来源。清单或属性冲突时按提示核对原文件，日志位置见首屏。项目级安装、预览、撤销和校验命令见[过滤器说明](./Scripts/MarkdownToc/README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
