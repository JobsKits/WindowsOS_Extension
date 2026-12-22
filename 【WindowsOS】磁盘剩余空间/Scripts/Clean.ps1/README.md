# `Clean.ps1` 独立 Windows 清理

## 🔥 <span id="前言">前言</span>

> 当前总行数：32（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本脚本是当前包内完整自包含的 Windows 实现，不读取环境配置仓库中的 `clean.command`、macOS 源码或其它功能包。需要 Windows PowerShell Desktop 5.1 与交互控制台，不提权，不下载工具，不注册菜单，不修改全局执行策略。

## 一、<span id="启动方式与交互确认">启动方式与交互确认</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从磁盘容量菜单点击后，系统 PowerShell 在独立控制台打开本脚本，结束后控制台保留供查看结果。也可从本目录运行 `powershell.exe -NoLogo -NoProfile -STA -File ./Clean.ps1`。`-Mode Plan -Category cache/history/build-apps/avd/android-cache/harmony-logs/shortcuts` 只预览；涉及工程时显式传入 `-ProjectRoot`。默认模式为 `Interactive`，非交互执行被拒绝；加载函数供隔离测试时不执行业务。

交互启动先用绿色说明清理对象，按空回车继续。输入文字或空格后重新等待，输入结束或按 `Ctrl+C` 在目录检查和扫描前取消。确认启动后，单独询问是否进入开发分组。只按回车进入，输入任意内容后回车跳过；输入结束取消整轮。进入后先在终端选择开发组，再用已有健康的 `fzf` 选择来源或清理候选。开发组菜单按 `←` 回到进入提示。无健康 `fzf` 时保留整个开发阶段。

**移植**　`Get-CleanPrivateEmulator` 仅补充当前用户 `%LOCALAPPDATA%/Jobs/HarmonySimulator/tools` 下的候选，目录缺失或路径校验失败时跳过。注释唯一调用即可关闭，保留显式路径、系统安装位置和 PATH 查找。

在明确支持虚拟终端的交互 ConsoleHost 中，询问正文、所有选项和分隔符一并用红色粗体显示，读取前复位。`NO_COLOR` 存在（含空值）、输入／输出重定向、纯文本模式、Sourcetree 或终端能力未知时显示纯文本。日志只保存纯文本，Windows 原生对话框继续使用系统外观。

## 二、<span id="开发清理项目对照">开发清理项目对照</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 原 macOS 开发组 | Windows 对应项与边界 |
| --- | --- |
| Device Support | 不适用，不查找或删除 Apple / Android SDK。 |
| Simulators · 失效 Android AVD 登记 | 当前用户默认 `.android/avd` 中实体 `.avd` 目录确实缺失的精确 `.ini` 登记，保留完整模拟器及共享资源。 |
| Android 模拟器缓存 | 当前用户默认 `.android/avd` 中登记与配置匹配且无已保存快照的 AVD，仅列 `cache.img.qcow2` 或 `cache.img`。如存在覆盖层，先处理覆盖层，再次选择本组检查剩余底层。运行中的 Emulator / QEMU、设备锁、未知镜像文件头及自定义设备集或缓存路径均会保留对应项目。 |
| 鸿蒙模拟器日志 | 使用现有 DevEco Emulator 的 `-list -details` 核对实例名称、UUID、配置与已停止状态。仅列 DevEco 报告且位于实例自身直属 `log` / `logs` 目录的 `.log` / `.log.N` 文件。全局、共享、链接及自定义日志目录均保留。 |
| SwiftUI Previews | 不适用，不伪造 Apple API 或扫描同名目录。 |
| DerivedData | 用户明确选择的 Flutter 根工程中 `build/windows/{x64,arm64,x86}/runner/{Debug,Profile,Release}` 且含实际 EXE 的标准输出。先完整备份，不清理任意 `build`、`.gradle`、`node_modules` 或依赖目录。 |
| Archives | 用户明确选择的 Flutter 工程 `build/app/outputs/apk` / `bundle` 内实际 APK / AAB 文件，逐文件列出、选择、备份，不删除整个 outputs 或把交付包自动视为缓存。 |
| Caches | 当前用户 `D3DSCache`、`pip/Cache`、`npm-cache/_cacache`、`NuGet/v3-cache` 下直属候选。不是整个 LocalAppData，不清理浏览器配置或持久数据库。 |
| [**Dart**](https://dart.dev) 依赖保护 | 保留 `.dart_tool`、`.pub-cache`、`Pub/Cache`、`hosted/pub.dev`、`hosted/pub.dartlang.org` 和 `hosted-hashes`。Windows 不提供 Pub 深度删除入口。 |

## 三、<span id="缓存、依赖与模拟器保护">缓存、依赖与模拟器保护</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

常规缓存、开发缓存和工程输出都在生成清单与执行复检时检查依赖路径。候选含受保护目录或位于其中时，整项保留。自定义 `PUB_CACHE` 请使用本机绝对路径，脚本会额外保护该路径、其子项及包含它的候选。即便缓存只剩哈希文件，选择“全部”也不会删除它们。

处理 [**npm**](https://docs.npmjs.com/cli/v11/commands/npm-cache/) 暂存残留时，在开发分组选择「Caches · 下载与着色器缓存」，搜索 `.JobsClean-`，勾选需要移除的路径并按空格提交，再核对最终清单。只识别 `%LOCALAPPDATA%\npm-cache\_cacache` 直属的 `.JobsClean-<32 位小写十六进制>` 目录。整棵树须符合 `content-v2` 的 SHA-512 分层或 `index-v5` 的索引分层，且至少有一个符合命名规则的文件。空目录、混合布局、未知文件和重解析点都保留。此处核对路径结构，不校验下载内容的哈希值。

Windows 按当前用户权限执行，不调用 `sudo` 或改写访问控制。若删除失败，脚本尝试将剩余内容改回原名。原名已被占用时保留新目录，终端和日志会显示暂存路径及失败原因。下次运行需重新选择，常规清理不会代为处理。

## 四、<span id="候选选择与清理顺序">候选选择与清理顺序</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

每个适用组的 `fzf` 首行是“清理当前组全部”，其后为真实直属候选。用 `↑` / `↓` / `Tab` 移动。在全选行按回车或空格提交本轮完整候选。单项回车只勾选或取消，空格只提交已勾选项，未勾选时确认当前行。搜索后排在第一位的普通项仍按单项处理。搜索无匹配且无勾选时留在菜单。左方向键 `←` 返回实际上一页，Esc 取消本次选择。选择完成仍会展示准确最终清单，从确认页按 `←` 回候选列表，回车确认执行；输入任意非空内容（包括空格）后回车取消整个开发阶段并进入常规清理，输入结束或 Ctrl+C 取消整轮。首次显示首行不代表已授权删除。

退出分组后进入常规 clean；开发阶段普通异常或执行失败也会结束该阶段并继续常规清理，最后仍汇总开发阶段未完成结果，常规成功不会覆盖此前失败。EOF / Ctrl+C 立即停止整轮。常规只包含：用户 `Temp` 中至少七天未改动的直属项目；标准 PSReadLine 持久历史文件；目标实体已缺失且目标严格属于上述 Windows runner 开发输出的当前用户 Start Menu 快捷方式。开发缓存、AVD、构建输出和归档只在前置分组处理，跳过、取消和未选项不会由常规阶段补清。PSReadLine 历史先备份后移除，已打开的其它终端内存历史可能随后写回，本脚本不接管其它会话。常规清理确认页仅按空格执行。回车不会清理，← 返回重选，Esc 取消。

常规用户缓存先用已有健康 fzf 明确选择：初始光标在首行“全选用户缓存”，第二行是“跳过用户缓存清理”，下方可逐项勾选。在全选行按回车或空格会清空此前的勾选并提交全部，即使勾选过“跳过”或搜索隐藏了部分选项。单项按回车只切换勾选状态，按空格只提交已勾选项。未勾选时按空格取当前行，在第二行按空格可跳过。搜索无匹配且无勾选时留在菜单。全选展开本轮完整候选。若选择器异常地同时返回全选和跳过，按跳过处理。取消或失败不清理。选择后仍展示准确范围，左方向键返回缓存列表重选，选中确认项后按空格执行；无健康 fzf 时保留缓存且不自动安装。Windows 原生 fzf 控制台按键仍待目标机验收。

缓存直接删除，不经过回收站；请先关闭使用缓存的程序和构建。历史、AVD 登记、快捷方式和构建 / 归档输出先保存完整备份并校验内容，再移除原件；备份仍占空间，可按 `.restore.json` 中记录的原路径恢复，核对无覆盖风险后再处理备份。备份位于当前用户 LocalAppData 的 `Jobs/WindowsExtension/extensions/disk-space-info/clean-backups/<编号>`。

## 五、<span id="执行前复检与恢复">执行前复检与恢复</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

Android 缓存镜像与鸿蒙宿主日志按明确选择直接删除。执行前及暂存后再核对实例状态、文件与登记。DevEco 从 `HARMONY_EMULATOR_BIN`、`DEVECO_STUDIO_HOME`、`TOOL_HOME` 或已安装位置查找，工具不可识别或详情不可靠时保留日志。唯一的兼容 Emulator 直接用于扫描。发现多个兼容项时，来源页初始焦点为“全选兼容的 DevEco Emulator”，第二行可跳过，下方逐条列出路径。在全选行按回车或空格替换原勾选并提交全部来源。单项回车只勾选或取消，空格提交已选，未勾选时取当前行。逐个扫描所选来源，同一文件只列一次并保留原核验来源。来源页按 `←` 返回开发分组，日志页按 `←` 回来源列表，有且只有一个来源时回开发分组。最终逐文件确认，执行前用每个文件对应的原 Emulator 复检。只读 `Plan` 在多个兼容项时可用 `HARMONY_EMULATOR_BIN` 指定。两个新增组均保留应用数据、快照和系统镜像，实际目录及原生菜单仍需 Windows 实机验收。[Android Emulator 文件说明](https://developer.android.com/studio/run/emulator-commandline) · [DevEco Emulator 命令行](https://developer.huawei.com/consumer/en/doc/harmonyos-guides/ide-emulator-command-line/)

候选按内容通用识别保护，不依赖用户名、个人目录名或本机环境路径。标准工程／依赖目录（如 `.git`、`node_modules`、`Pods`、`.venv`、`site-packages`）、源码／SDK清单标记（如 `go.mod`、`package.json`、`Cargo.toml`、`pyvenv.cfg`、`package.xml`、`SDKSettings.plist`）或任意只读内容，都会使整项保留并说明原因，不自动提权或修改属性。每个候选流式扫描最多10,000个文件系统项、64层，扫描检查时间预算为5秒；超限或读取失败不生成不完整清理计划。该检查同时用于预览、执行前与暂存后复检。Windows目录挂载点／junction沿重解析点规则拒绝；不把MacOS设备号判断直接移植到Windows。

确认后重新发现候选。父路径、目标及子树中的重解析点、越界、权限失败、内容或清单变化都会保留或停止对应项目；缺失登记目标在备份前后再次核验。删除前先在原父目录暂存并复检；失败尽力移回原位置，无法移回时报告准确暂存路径，已删缓存不能因此恢复。受控错误汇总为未完成结果，其它已完成结果和备份保留，不以部分成功冒充全成功。

常规类别执行后若有失败，会列出剩余失败路径、类别、轮次与日志，并询问 `是否继续清理以上失败项？[回车 = 继续 / 输入任意字符后回车 = 停止]`。计划复检、备份或删除失败的具体异常原因直接显示在终端，执行中的错误同步追加到本轮日志，前置开发分组也沿用这一错误输出。回车只重试原确认清单中仍失败的项目，每轮仍检查路径、原快照、备份和暂存。新候选不会加入。用户缓存从首轮起逐项核对。原清单复检不通过、删除前快照变化或暂存后发现变化的项目都会保留，计入未完成，不进入重试。需重新选择和确认才能再处理。其他类别仍在首轮整组复检，重试时逐项核对。其余失败项继续处理。终端和日志分别报告成功、仍可重试及保护保留数量，只有仍可重试时才再次询问。非空输入或输入结束停止重试并保留未完成结果，Ctrl+C 中断。前置开发分组沿用其精确选择和确认。

首次确认真实清理后才创建本轮日志，位置为当前用户 LocalAppData 的 `Jobs/WindowsExtension/extensions/disk-space-info/logs/clean-<编号>.log`。所有重试轮次、剩余路径和结果追加到同一份日志，恢复成功后按最终结果汇总。预览 / 取消不创建日志或备份。终端临时配色保护内嵌随包，支持能力检测、纯文本降级及结束恢复，不修改全局主题或 Profile。

## 六、<span id="实现与验证">实现与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

原 `clean.command` 的历史 / 缓存 / 开发输出 / 失效登记 / 包管理清理 / 模拟器能力增删时，必须在同一维护任务同步本独立 Windows 实现及 [功能对照](../../README.md)。只对目标平台存在且能精确识别的能力做等价实现；Homebrew、LaunchServices、CoreSimulator 与 Spotlight 没有 Windows 同名能力，不为对齐清空注册表或正常设备。运行时始终不依赖原脚本。

隔离验证见 [CleanTests.ps1](../../Tests/CleanTests.ps1/README.md)。Windows 原生控制台按键、fzf、COM 快捷方式与 Explorer 点击仍需目标机验收。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
