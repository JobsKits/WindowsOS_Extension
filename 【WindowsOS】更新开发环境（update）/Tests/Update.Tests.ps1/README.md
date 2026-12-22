# `Update.Tests.ps1` 开发环境更新隔离检查

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行](#entry)
- [二、检查范围](#scope)
- [三、退出和清理](#output)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：15（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[测试脚本](./Update.Tests.ps1) 只加载[更新入口](../../Scripts/Update.ps1/README.md)的函数。真实子进程仅使用当前 PowerShell 解释器执行测试生成的输出夹具。WinGet 和 npm 使用内存模拟，不联网、不安装、不操作真实菜单。

## 一、<span id="entry">运行</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录执行，保留同模块的 `Scripts` 目录。测试无参数，不需要管理员权限。要求 [**Windows PowerShell 5.1**](https://learn.microsoft.com/powershell/scripting/windows-powershell/overview) 或兼容的 `pwsh`，宿主策略须允许执行本地测试脚本。

```powershell
powershell.exe -NoProfile -NonInteractive -File ".\Update.Tests.ps1"
```

## 二、<span id="scope">检查范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 首屏绿色标题、正文及复位，重定向输入停止升级。
- 单行进度、窄终端、真实下载量、暂停输出期间的指示符、末行无换行、日志脱敏和控制符隔离。
- 子进程双流读取、模拟成功退出码与明确错误冲突、取消停止、警告保留。
- WinGet 精确 ID、锁定与锁定查询失败、复查版本不符、非目标应用跳过。验证退出码数字着色与纯文本日志。
- npm 全局包过滤、链接排除、显式配置、镜像摘要冲突及安装后复查。记录模拟请求清单，分别验证中国大陆优先镜像，境外、港澳台、未知或空地区在官方源正常、低速和不可用时均不探测大陆镜像。核对重试的实际地址、并发上限、请求超时及失败码。
- 工具缺失和不可执行路径的结果汇总。测试会故意打印错误示例，判断结果以最后的通过数及进程退出码为准。

## 三、<span id="output">退出和清理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

脚本会创建名称含中文、空格、方括号及唯一编号的临时目录，结束时仅清理本次目录。全部断言通过时退出码为 `0`，任一失败抛出异常并返回非零。已在 macOS 的 `pwsh` 上验证隔离用例，未执行真实升级。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
