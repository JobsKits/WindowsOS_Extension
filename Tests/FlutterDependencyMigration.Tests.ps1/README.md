# 一键依赖迁移终端与 ZIP 隔离回归

## 🔥 <span id="前言">前言</span>

> 当前总行数：12（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在系统临时目录创建独立项目、产物和原始缓存夹具，使用替身引擎核对参数与交互，并真实生成、读取和哈希校验 ZIP。

## 一、<span id="运行命令与隔离范围">运行命令与隔离范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```powershell
pwsh -NoProfile -File ./FlutterDependencyMigration.Tests.ps1
```

覆盖默认私库、空格确认全提取、不打包、保留/删除本次产物、源文件变动拒绝删除、空输入重问、YES 导入门禁、最终确认连续空回车重复询问、空回车后 EOF / 输入中断退出，以及不可恢复预检失败。另覆盖冲突 fzf 默认推荐导入源 / 保留本机二选一、空选 / Esc / 错误拒绝、用户 fzf 环境恢复、编号回退、默认备份 / 空格不备份 / 中文引号拖入路径、备份输入结束取消、重算后的计划指纹，以及实际菜单 `import-all-dependencies` 到迁移模块的分发。

不注册菜单、不安装 SDK、不写入真实 Pub/Gradle 缓存。缓存结构识别与真实 Dart 融合另由共享引擎测试验证。PowerShell 7 在 MacOS 的结果不能替代 Windows PowerShell 5.1、CMD 拖入及 Explorer 实机验收。

等待反馈使用真实隔离子进程验证：静默时开始立即提示和交互逐秒刷新、超过一天的小时累计、纯文本十秒心跳与无控制序列、结束后不再输出、双流大输出和非零退出原样返回、启动失败、超时及 PowerShell 管道取消后子进程消失。计时输出与日志不混入计划结果，不为验收执行真实缓存导入。

## 二、<span id="终端配色与恢复">终端配色与恢复</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

<!-- JOBS_TERMINAL_STYLE_V1:BEGIN -->

> Windows 终端配色保护：支持完整颜色查询的交互控制台会先保存当前会话默认前景、背景与16色色表，再临时使用黑底白字和统一强调色；正常结束、业务失败及可捕获中断后恢复。用户运行中自行改动的颜色保留并提示，不修改用户主题、共享 Profile、注册表或全局策略。快照不包含进入前任意叠加的临时文字样式。非控制台、重定向、`NO_COLOR`、Sourcetree 及无法可靠保存／恢复颜色的环境保持原状态或降级为纯文本。

> 强制结束进程或终端崩溃无法保证自动恢复。恢复失败时保留并提示本轮 `%TEMP%\JobsTerminalStyle-<PID>-*.ps1` 恢复脚本，需在原控制台核对后运行；不要通过重置用户配置恢复。`-ExecutionPolicy Bypass` 如被入口使用，仅作用于本次子进程，不持久修改策略。

> 验证范围：已完成 PowerShell 语法、参数／退出与隔离生命周期核验；Windows 原生控制台的显示、按键与 `Ctrl+C` 实机验证尚未完成。

<!-- JOBS_TERMINAL_STYLE_V1:END -->

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
