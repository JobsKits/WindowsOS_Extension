# `FlutterTools extract Scripts`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、文件与能力](#jobs-toc-heading-2)
- [二、调用、依赖与参数](#jobs-toc-heading-3)
- [三、副作用、日志与验证](#jobs-toc-heading-4)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：15（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

统一 Flutter 菜单中“Pub 依赖提取”的自包含业务核心，功能范围和菜单显示条件见 [统一包说明](../../../../README.md)。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、文件与能力 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 文件 | 职责 |
| --- | --- |
| [Action.psm1](./Action.psm1) | 根据已有 lock/package_config 读取第三方源码及许可证；输出父目录回车默认桌面，不自动 pub get。 |
| [Common.psm1](./Common.psm1) | 本模块随包运行路径、目标、进程调用和日志辅助。 |
| [ExtractFlutterDependencies.dart](./ExtractFlutterDependencies.dart) | Pub 源码提取与版本清单引擎。 |

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、调用、依赖与参数 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

由统一包 [Scripts 调度](../../../README.md) 选择此 Action，再以明确 Target 调用 `Invoke-JobsFeature`；此目录不单独注册菜单或作为安装包。读取目标已有解析记录，选择健康 Dart 引擎，不自动获取项目依赖。默认直接回车只提取 Git、path、非公共 hosted 的私库候选；输入任意字符（包括空格）再回车才全提取，明确的私库菜单固定私库模式；项目 FVM Dart 优先，缺失时继续探测现有原生 Flutter/Dart SDK。提取成功后回车打包 ZIP，非空保留提取目录。ZIP 校验通过后再次询问，回车保留原目录，非空才删除本次目录。检测到内容变化、链接或同名 ZIP 时保留原目录。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、副作用、日志与验证 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

根据已有 lock/package_config 读取第三方源码及许可证；输出父目录回车默认桌面，不自动 pub get。

有效包内链接物化；失效、包外、循环及指向缓存 / 生成目录的链接跳过，并在终端与 `manifest.json` 的 `warnings` 记录路径和原因。真实包根、普通源码读取 / 复制错误与特殊文件仍失败。桌面平台 Flutter `ephemeral` 排除规则见 `excludedGeneratedDirectorySuffixes`，旧字段 `excludedRelativePaths` 作为等值别名保留。

业务输出、临时会话、配置快照及产物按该 Action 与统一包说明保存，实际日志位置由终端显示。项目路径作为数据传递，先校验目标再执行；取消不自动进入其它动作。本文按源码静态核对，未操作真实 SDK、项目、模拟器、菜单或注册表。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
