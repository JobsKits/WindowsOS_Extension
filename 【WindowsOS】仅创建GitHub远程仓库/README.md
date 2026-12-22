# 🐙 仅创建GitHub远程仓库

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、安装与卸载](#manage)
- [二、创建公开空仓](#use)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：23（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

右键选中一个文件夹，点击 **🐙 仅创建GitHub远程仓库**。Windows 11 可先点「显示更多选项」。在当前账号新建 GitHub 公开空仓。选中的文件夹不会写入任何文件，也不会初始化仓库或上传内容。

## 一、<span id="manage">安装与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 目标 | 菜单行为 |
| --- | --- |
| 普通文件夹或指向它的 `.lnk` 快捷方式 | 只检查真实文件夹本层。父目录已经入仓、子目录内另有仓库都不影响显示 |
| 本层有 `.git` 文件、目录或链接，或者不能确认它不存在 | 隐藏。点击时还会复核文件夹身份及 `.git`，防止使用过期菜单 |
| 多选、普通文件、`.git` 本身及其内部目录（忽略大小写）、驱动器根目录、文件夹或桌面空白处、失效快捷方式、目录重解析点 | 隐藏 |

- Windows 10 或 11 需要系统 Windows PowerShell 5.1，以及 [**Visual Studio Build Tools**](https://visualstudio.microsoft.com/visual-cpp-build-tools/) 的 C++ 桌面开发组件、Windows SDK 和与资源管理器架构相符的 MSVC。运行前请安装 [**GitHub CLI**](https://cli.github.com/)，通过 `gh auth login --hostname github.com` 登录具备建仓权限的账号。
- 双击 [Manage.cmd](./Manage.cmd) 打开本项管理面板，或在总面板勾选「🐙 仅创建GitHub远程仓库」。初始空选，按下安装／更新或卸载按钮才会操作。确认前可关闭窗口。面板只管理菜单，安装菜单不会创建仓库或调用 GitHub。
- 默认安装到当前用户的 `%LOCALAPPDATA%\Jobs\WindowsExtension\extensions\github-create`，也可选择包内 `work\WindowsExtension` 路线。管理日志在面板查看。生成的是本包的 `JobsGitHubCreatorContextMenu.dll`，缺编译工具时在注册前停止。
- 卸载只撤销本包菜单和 COM 注册，保留日志、备份、用户的本地仓库和远程内容。迁移源码时复制[整个功能目录](./Scripts/README.md)，不要只复制启动器。

## 二、<span id="use">创建公开空仓</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 终端提示 | 输入和结果 |
| --- | --- |
| 核对目录和账号 | 首屏直接回车继续。用 `gh` 查询当前登录的 `github.com` 账号。若账号不符，请在创建前按 `Ctrl+C` 退出 |
| GitHub 仓库名 | **直接回车用所选文件夹名创建**。例如选中 `JobsIM` 时，直接回车创建 `JobsIM`，输入 `JobsIM-Demo` 再回车则创建 `JobsIM-Demo`。快捷方式取真实目标的文件夹名。名称限 1 至 100 个英文字母、数字、下划线、短横线或点，排除 `.`、`..` 及以 `.git` 结尾的名称。目录名不合规时需手填，输入空格会重问。按 `←` 返回首屏。远端创建时不会自动添加 README、许可证或首次提交 |
| 创建结果 | 当前账号固定创建**公开仓库（public）**，任何人均可查看。回执中 `private` 必须为布尔值 `false`，`visibility` 必须为 `public`，且网页与克隆地址均须匹配当前账号和仓库名。缺字段或不一致时立即停止。名称无效或已占用时可重填，不会接管同名仓库 |
| 打开网页 | 直接回车用默认浏览器打开新仓库。输入任意字符（含空格）后回车跳过，已创建的仓库仍保留 |

权限不足、限流、超时或回执无法确认时会停止。创建请求已发出时，请先登录 [**GitHub**](https://github.com/) 核对仓库状态，脚本不会自动重试。`Ctrl+C` 取消后，不会删除已经创建的仓库。运行日志位于首屏提示的 `logs` 目录。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
