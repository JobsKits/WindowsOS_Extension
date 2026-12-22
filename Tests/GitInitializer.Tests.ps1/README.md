# `GitInitializer.Tests.ps1`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行测试](#run)
- [二、验证范围](#coverage)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：16（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[测试脚本](./GitInitializer.Tests.ps1)在临时目录中调用[新建Git本地仓并同步](../../【WindowsOS】新建Git本地仓并同步/README.md)的 [Action.psm1](../../【WindowsOS】新建Git本地仓并同步/Scripts/Action.psm1)。测试用真实 [**Git**](https://git-scm.com/) 创建提交并推送到本地裸仓库，捕获浏览器打开请求。

## 一、<span id="run">运行测试</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在此目录中运行，无须参数和管理员权限。需要 [**PowerShell**](https://learn.microsoft.com/powershell/) 5.1 或 7、可写临时目录和能从 `PATH` 找到的 Git 与 Node.js。保留当前测试包和功能目录的相对位置。

```powershell
.\GitInitializer.Tests.ps1
```

脚本把示例仓库地址改写到临时裸仓库，限定 Git 仅允许 `file` 协议。脚本结束时恢复进程环境并清理临时目录。终端输出 `PASS` 和断言数表示全部通过。断言失败时抛出异常并指出对应场景。

## 二、<span id="coverage">验证范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 场景 | 核对结果 |
| --- | --- |
| 目标与暂存 | 拒绝已有 `.git` 的目标及元数据目录内部，允许父仓中的普通子目录。隔离外部索引，检查顶层点文件、点目录、嵌套点文件、忽略项和空目录。验证裸仓中的折叠目录、仅统计行数的文档、工作区标签、额外的四份工具文件、`.github/` 与 `.gitignore`、清单与工作区一致、忽略项与嵌套仓库排除、缺少 Node.js 时也会检查 `.github/` 中的标记 |
| 输入与远端 | 验证默认和自定义提交、分支、空白重问、地址纠错、远端不可读、返回重填、跳过、输入结束和 HTTP(S)／SSH 网页地址。[**GitHub**](https://github.com/) 示例覆盖有无 `.git` 后缀及尾部斜线的四种组合 |
| 推送与失败 | 核对提交编号、上游分支和最终暂停状态。非快进推送被拒后回车重试，空格结束。保留本地提交和远端原分支 |
| 打开远端 | 推送完成后按实际推送目标转换地址。本地裸仓跳过。模拟网络地址后，空回车打开，空格、其他字符和输入结束均跳过。失败或放弃推送不询问 |

脚本模拟最终按键选择，不启动真实浏览器，不安装扩展。资源管理器菜单、原生控制台输入、远端身份认证及真实网络访问需要另行验证。其他测试见[测试目录](../README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
