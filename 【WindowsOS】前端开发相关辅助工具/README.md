# <span id="前言">WindowsOS 前端开发辅助工具</span>

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、安装和使用](#use)
- [二、工程类型和动作](#project-types)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：46（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

实际清理有候选文件、需要检查 Git 跟踪状态时，运行随包的[Git 体检](./Scripts/GitHealth.psm1)。缺失时安装，旧版升级到官方最新稳定版，安装器可能请求授权。无法联网查版时仅警告并复用可运行的 Git。安装或复检失败则停止本项。

## 一、<span id="use">安装和使用</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 双击 [Manage.cmd](./Manage.cmd)，选择「安装 / 更新」。总管理面板也分别列出 RN、Android、鸿蒙、Web、uni-app 五组。每组均可独立勾选动作，支持组内全选和全不选。各组共用一个安装包，卸载最后一项时移除本包的登记。

- 在资源管理器只选中一个实际工程根目录再右键。Windows 11 在「显示更多选项」里展开对应菜单。普通目录、普通文件、多选和空白位置隐藏菜单。指向有效工程根目录的本地目录快捷方式支持同样的操作。

- 在 RN 分组独立启用「🚀 一键配置 RN 项目」。右键 RN 或 Expo 工程根目录即可在顶层打开进度窗口。点击「开始配置」后，先在独立终端阅读说明。按空回车继续，输入其它内容后重新等待。确认前不安装依赖，也不开始阶段计时。

- 默认勾选 Android，可在 Windows 上多选 Android、WindowsOS、Web、HarmonyOS。取消全部勾选只准备公共依赖。点击开始、等待回车及进行其它平台配置期间都可调整尚未开始的平台。某个平台开始执行时才锁定该项。iOS、macOS 工具链请在 Mac 上配置。

| 进度行 | 按本轮选择执行的操作 |
| --- | --- |
| 公共 | 识别包管理器，按工程锁文件安装 JS 依赖，Expo 项目复核本地 CLI |
| Android | 核对 JDK 与 Android SDK，准备可从工程声明识别的 SDK 组件 |
| WindowsOS | 复核 `react-native-windows`、`windows` 下唯一的 `.sln` 或 `.slnx` 以及 [**Visual Studio、MSVC 和 Windows SDK**](https://microsoft.github.io/react-native-windows/docs/rnw-dependencies/)。仅执行 [**MSBuild 的 NuGet 还原**](https://learn.microsoft.com/en-us/nuget/consume-packages/package-restore) |
| Web | 仅补充缺少的 `react-native-web` 和 `react-dom`。普通 RN 项目为待安装的 React DOM 匹配本地 React 版本。[**Expo 工程**](https://docs.expo.dev/workflow/web/)还检查 `@expo/metro-runtime`，由本地 Expo CLI 选择配套版本 |
| HarmonyOS | 从 `harmony` 或 `ohos` 识别已接入的原生工程，按 RN 版本、工程约束、可识别的 SDK 版本和 npm、OHPM 的共同版本选择[**最高兼容稳定版**](https://gitcode.com/CPF-RN/ohos_react_native/blob/main/docs/en/05-operations/stable-version-identification-and-installation.md)。检查 OHPM 和 Hvigor，回车确认候选版本后同步依赖并复核安装结果 |

- 跨端工程可在根 `package.json` 的 `jobsRNPlatforms` 中声明 `windows`、`ohos`。键名与目录对应，例如 `"ohos": "Platforms/ohos"`。仅在选中该平台后，配置工具才会用该目录的 `package-lock.json` 安装依赖，随后恢复根工程环境。未声明的平台继续使用原目录。私有鸿蒙子工程可通过 [版本策略](./Support/ResolveRNOH.cjs/README.md)跟随当前 RN 版本线的最高兼容稳定版。

- Web 和鸿蒙可能更新项目清单及锁文件。缺少 Windows 或鸿蒙原生工程，或鸿蒙没有兼容稳定版时，相应平台显示「待处理」。工具不自动生成原生工程或降级 RN。公共依赖失败时停止本轮。单个平台失败后会继续处理其余已选项。

- 各平台按行显示，下一站尚未开始时使用灰色虚线，进入该站时整段变为实线。任务进行时关闭进度窗口会将它最小化，输入和取消仍在终端完成。结束后保留结果及各阶段耗时，可点「打开日志」查看本轮记录。

- 一键配置复用「配置开发环境」的流程。请仅对可信工程操作，依赖安装可能执行工程脚本。此入口不构建或运行应用。原「配置开发环境」「拉取项目依赖」仍可分别启用，无需另装 Flutter 工具包。

- 单选原生 Android 或鸿蒙项目根目录时，主菜单可同时显示对应平台的模拟器新建、检测与修复。请在[总面板](../README.md)安装或更新相应模拟器包。各项与桌面入口共用开关，独立于本工具的运行项目子菜单。

- 命令执行前会再次检查工程类型。`package.json` 需为不超过 1 MiB 的普通文件，依赖版本需要是字符串。Android 识别会跳过注释、备份脚本和通过目录联接引入的清单。空的 `settings.gradle` 搭配本项目内的真实 Android 清单仍可识别。

- 在鸿蒙分组启用「用 DevEco-Studio 打开」后，对原生鸿蒙工程根目录右键，入口与「鸿蒙开发相关辅助工具」并列。点击直接打开已安装的 [**DevEco Studio**](https://developer.huawei.com/consumer/cn/deveco-studio/)，缺失时显示安装提示。非标准安装可用 `DEVECO_STUDIO_HOME` 指定安装目录。

- 终端自述首行使用所点击的资源管理器菜单名。运行操作紧接着突出显示「运行项目」与实际工程目录名，日志开头也记录工程名称和完整路径。RN Android、原生 Android 和鸿蒙运行时使用中文菜单选择「真机」或「模拟器」。两种详情都可在原页选择「刷新设备」。模拟器清单包含尚未启动的设备，最后提供「新建模拟器…」。启动使用选定设备的连接标识。

- 从菜单选择动作，终端显示本次操作说明和确认步骤。退出终端可中止正在运行的开发任务。若仅需先核对识别结果、候选入口和确认信息，可以从源码包根目录运行[只读计划](./Support/JobsFrontendTools.ps1/README.md)。发布版沿用 `Support\JobsFrontendTools.ps1`。

```powershell
powershell.exe -NoProfile -File .\Support\JobsFrontendTools.ps1\JobsFrontendTools.ps1 -Kind rn -Action run -Project 'D:\Projects\MyRNApp' -Plan
```

安装需要 Windows PowerShell 5.1 Desktop、现有 Visual Studio Build Tools 的 MSVC 和 Windows SDK。默认沿用管理面板的构建位置，可选程序位置。安装事务仅登记当前用户的独立原生菜单。卸载所选动作后，右键菜单继续显示本工程类型其余已启用的动作。 旧版已安装且未保存动作清单时，管理面板按五组全部已启用读取。更新后保存具体动作。已生成的工程文件和工具链按各自生命周期管理。安装状态、历史版本和安装事务日志由管理面板管理。业务终端输出执行过程，单次日志路径在启动后打印。

## 二、<span id="project-types">工程类型和动作</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 类别 | 工程识别与运行目标 |
| --- | --- |
| RN | 工程声明 `react-native` 或 `expo`。Windows 宿主的一键配置支持 Android、WindowsOS、Web 和 HarmonyOS。原有运行和打包入口仍面向 Android |
| Android | 根 Gradle 配置具有 Android 插件或工程模块具有 Android Manifest。使用项目 Gradle Wrapper 和可用的 Android SDK/JDK |
| 鸿蒙 | 根目录有 Hvigor 工程的 `build-profile.json5` 和 `oh-package.json5`。使用对应 DevEco/Hvigor、OHPM 和 HDC |
| Web | 通过前端工具或框架声明、支持的前端配置或静态 `index.html` 识别。使用工程已有的包管理器、脚本或静态入口 |
| uni-app | 工程声明 `@dcloudio/uni-app`，或根目录/同一个 `src` 目录同时包含 `manifest.json` 和 `pages.json`。运行、构建目标按工程实际声明 |

一处同时命中多个类别时，依次采用 uni-app、RN、鸿蒙、Android、Web。Flutter 工程继续使用独立的 Flutter 子菜单。

每种工程的子菜单提供配置开发环境、运行、构建与打包、拉取依赖、提取和导入依赖快照、升级、自动化、体检、清理。终端按所选项目展示实际可用的任务。快照用于工程依赖声明和锁版本迁移。导入、升级及清理按终端展示的准确范围确认。平台工具缺失或工程未声明可执行动作时，终端提示具体位置。

- Android 工程没有自动升级任务或依赖锁时，直接按回车刷新当前版本的依赖解析，输入其它内容后按回车取消。Gradle 任务读取和依赖刷新期间，终端显示阶段、等待耗时及完成或失败结果。
- npm 首先使用当前工程配置的缓存。缓存权限异常时，本次进程使用 `%LOCALAPPDATA%\JobsFrontendTools\npm-cache` 重试一次。RN 的 Expo 工程运行前会验证本地 Expo CLI，缺失时按锁文件补齐依赖。
- 声明 `@dcloudio/vite-plugin-uni` 的 uni-app 工程在运行和构建前实测项目本地 `uni`。CLI 缺失或损坏时按当前锁文件安装依赖，复检通过后才执行所选脚本。npm 修复包含开发依赖。
- 用「从终端运行项目」直接启动 uni-app H5 开发脚本时，Vite 就绪后用默认浏览器打开实际服务地址。端口冲突时使用 Vite 重新分配的端口。终端继续运行开发服务，脚本已声明的浏览器选项仍由工程控制。
- JavaScript、Vue 3 等 Web 工程和 uni-app H5 启动开发服务前，终端会显示「温馨提示」。开发服务在当前终端前台运行，继续使用页面时可最小化终端，关闭窗口会停止服务。需要结束时，在终端按 `Ctrl+C`。
- 鸿蒙缺少工具时，可从镜像目录准备匹配 Windows 的工具链，用 `JOBS_HARMONY_CLT_HOME` 指向解压目录。[命令行工具镜像目录](https://libsdl.org/harmonyos-devtools/) · [华为工具说明](https://developer.huawei.com/consumer/cn/deveco-studio/resources/)
- 鸿蒙模拟器启动进程以 `137` 退出时，脚本在本轮时限内核对 DevEco 是否恢复了所选实例。HDC 确认同一设备后继续构建，恢复失败时显示原退出码和诊断日志。

实现入口、发布资源和验证范围见 [Scripts/README.md](./Scripts/README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
