# `Update.ps1` 更新开发环境

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、入口与影响](#entry)
- [二、升级范围](#scope)
- [三、进度、取消与日志](#results)
- [四、验证范围](#checks)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：29（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

从 [**Windows**](https://www.microsoft.com/windows) 桌面空白处右键选择「🔄 更新开发环境（update）」后，[Update.ps1](./Update.ps1) 先体检 Git，再检查已安装的开发工具。每个工具单独升级并复查版本，某项失败后继续处理其它项。安装和卸载菜单见[模块说明](../../README.md)。

## 一、<span id="entry">入口与影响</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

支持 [**Windows PowerShell 5.1**](https://learn.microsoft.com/powershell/scripting/windows-powershell/overview)。直接运行与右键菜单执行同一套更新，无需参数。以下命令在本目录执行，会真实联网、下载并修改符合条件的工具。只做隔离检查请用[测试脚本](../../Tests/Update.Tests.ps1/README.md)。

```powershell
powershell.exe -NoProfile -File ".\Update.ps1"
```

启动时先显示绿色自述，按回车开始，输入文字或空格后重问。取消、输入结束或输入被重定向时停止，保留现有工具。

WinGet 与 npm 保留显式软件源和版本锁定，不替用户接受协议，不主动提权。安装器可能触发系统授权。除 Git 外只处理已安装工具，所需依赖、缓存、安装位置和回滚能力由包管理器及安装器决定。脚本不执行 Windows Update、不更改项目依赖文件或切换项目 SDK。

## 二、<span id="scope">升级范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 路径 | 处理范围 |
| --- | --- |
| [Git 体检](../GitHealth.psm1) | 独立于 WinGet 和它的版本锁定，缺失时安装，旧版本升级，复检通过后使用。失败计入汇总，继续检查其它工具。 |
| [**WinGet**](https://learn.microsoft.com/windows/package-manager/winget/list) 开发工具 | `GitHub.GitLFS`、`GitHub.cli`、`Nushell.Nushell`、`Microsoft.VisualStudioCode`、`Kitware.CMake`、`Task.Task`、`Hugo.Hugo.Extended` |
| WinGet 语言环境 | `OpenJS.NodeJS.LTS`、`OpenJS.NodeJS`、`GoLang.Go`、已安装分支对应的 `Python.Python.3.<次版本>`、`Microsoft.OpenJDK.<主版本>` |
| WinGet 命令行工具 | `7zip.7zip`、`cURL.cURL`、`jqlang.jq`、`junegunn.fzf`、`JesseDuffield.lazygit`、`astral-sh.uv`、`yt-dlp.yt-dlp`、`Gyan.FFmpeg` |
| [**npm**](https://docs.npmjs.com/cli/commands/npm-update) 全局命令 | `quicktype`、`@jackwener/opencli`、`@colbymchenry/codegraph`、`@openai/codex` |

- WinGet 读取 `winget` 源可升级列表与[版本锁定](https://learn.microsoft.com/windows/package-manager/winget/pinning)，要求完整 ID 及可识别的当前版本和目标版本。跳过锁定项、重复记录和不完整的表格行。无法读取锁定清单时中止 WinGet 阶段。使用[精确 ID 和目标版本升级](https://learn.microsoft.com/windows/package-manager/winget/upgrade)，再按同一 ID 核实安装版本。
- npm 从当前 [**Node.js**](https://nodejs.org/) 对应目录查找 `npm-cli.js`，读取全局清单，只对已登记的目标运行 `npm update --global --engine-strict`。跳过清单标注的链接、覆盖和异常条目。复查实装版本，版本未变单独显示。

仅当有受管全局包、无显式设置且系统 curl 可用时，脚本才自动选源。默认通过 [Cloudflare](https://www.cloudflare.com/cdn-cgi/trace) 查询出口地区，不记录 IP。`JOBS_DOWNLOAD_REGION=CN` 和 `JOBS_DOWNLOAD_REGION=OVERSEAS` 可指定本次地区。测速使用目标包的公开元数据，检查包名、版本和 SHA-512 格式。

- 明确为中国大陆（`CN`）时，先探测[阿里镜像](https://developer.aliyun.com/mirror/npm)，再核对 [npm 官方源](https://registry.npmjs.org/)。镜像低于 128 KiB/s 且官方更快时，优先用官方源。版本或摘要不一致时只用官方源。只有镜像可访问时无法与官方元数据对照，由 npm 按该源的完整性信息下载。
- 境外、港澳台、地区未知或地区查询失败时，不探测也不自动使用大陆镜像。仅对官方源测速。低于 128 KiB/s 或未取得有效样本时，首次下载把每个主机的连接上限降至 2。
- 自动选源时首轮 npm 请求超时为 30 秒。只有明确遇到网络故障且离线复查已安装版本未变时才重试一次。大陆双源可用时切到另一源。仅允许官方源时仍使用官方源，每个主机最多 1 个连接，请求超时延长至 60 秒。再次失败保留失败结果。
- 显式 `npm_config_*`、身份令牌、用户或全局 `.npmrc` 等沿用已有设置，不追加选源参数。WinGet 继续使用已登记的 `winget` 源。以上设置不写入系统或 npm 配置。
- 缺少 WinGet 或 npm 时继续检查另一项。两项均不可用时返回失败。命令行工具版本过旧、不支持相应查询参数、源协议未确认、权限或网络故障会保留诊断。处理后可再次运行。

## 三、<span id="results">进度、取消与日志</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在支持的交互终端中，进度在一行刷新，末尾 `| / - \` 轮换表示进程仍在执行。优先显示工具报告的百分比。只收到有效的下载量和总量时，按 [WinGet 的 1024 进位规则](https://github.com/microsoft/winget-cli/blob/master/src/AppInstallerCLICore/ExecutionProgress.cpp#L23-L50) 换算，例如 `512 KB / 1 MB` 显示为 `50% 512 KB / 1 MB`。静默期间只延续指示符。警告和错误会先清行再显示。重定向、`NO_COLOR`、`TERM=dumb` 或 `PLAIN_OUTPUT=1` 时使用纯文本。

每次运行生成独立的 `%TEMP%\Jobs-Update-<GUID>.log`，保留阶段、版本、最后收到的进度、警告、失败及汇总。打开本次终端显示的日志路径即可排查。脚本不自动清理历史日志。

按 `Ctrl+C` 停止后续更新，已完成的升级不会回滚。外部安装器若已接管，请先确认安装结果。支持彩色输出时只有退出码数字按 `0` 绿色、非零红色显示，重定向与日志为纯文本。退出码 `0` 表示所有适用项均已处理或没有匹配更新，`1` 表示存在未完成项，`130` 表示捕获到取消。

## 四、<span id="checks">验证范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

已在 macOS 的 `pwsh` 上执行隔离回归。真实 Windows PowerShell 5.1、桌面菜单、WinGet 源、系统授权及实际升级仍需在目标机器核验。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
