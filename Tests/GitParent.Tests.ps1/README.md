# `GitParent.Tests.ps1`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行测试](#run)
- [二、检查范围](#coverage)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：16（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[测试脚本](./GitParent.Tests.ps1)在临时 [**Git**](https://git-scm.com/) 仓库中调用[加入父仓库](../../【WindowsOS】加入父仓库/README.md)的 [Action.psm1](../../【WindowsOS】加入父仓库/Scripts/Action.psm1)，检查子模块的登记结果。不会安装右键扩展或访问远端。

## 一、<span id="run">运行测试</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在当前目录用 [**PowerShell**](https://learn.microsoft.com/powershell/) 5.1 或 7 运行。需要可写的临时目录和 `PATH` 中的 Git。

```powershell
.\GitParent.Tests.ps1
```

不需要参数和管理员权限。只在临时仓库内创建测试提交、工作树和子模块，运行日志保存在临时目录中。测试完成后恢复进程环境并清理测试目录。通过时显示 `PASS GitParent` 和断言数，失败时报告对应异常。

## 二、<span id="coverage">检查范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 场景 | 检查项 |
| --- | --- |
| 没有父仓 | 默认否、输入结束、明确同意后只初始化直属上级、子仓尚无提交、缺少地址和忽略规则 |
| 已有父仓 | 最近的有效祖先、中文和空格路径、预设回答、同一父仓连续登记、重复点击保留原指针 |
| 仓库状态 | 原清单与索引备份、已有暂存及工作区改动、已跟踪文件、暂存删除、未跟踪或未暂存的清单、失效指针、锁和共享元数据 |
| 克隆地址 | 唯一远端、同组织相对地址、跨站点端口、凭据拒绝、本地绝对路径。逐一核对父仓的默认远端、已失效的上游和本地上游对应的登记值及初始化结果 |

测试用预设回答驱动业务函数。资源管理器中的菜单、原生终端交互及目标机器安装需单独确认。其它测试见[测试目录](../README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
