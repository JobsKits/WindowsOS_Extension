# `GitPusher.Tests.ps1`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行测试](#run)
- [二、测试范围](#coverage)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：16（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[测试脚本](./GitPusher.Tests.ps1)直接调用[仅push](../../【WindowsOS】仅push/README.md)的 [Action.psm1](../../【WindowsOS】仅push/Scripts/Action.psm1)。提交、推送和上游检查都在临时 [**Git**](https://git-scm.com/) 仓库内执行，限制使用本地文件协议。

## 一、<span id="run">运行测试</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在此目录中运行以下命令。需要 [**PowerShell**](https://learn.microsoft.com/powershell/) 5.1 或 7、可写临时目录、`PATH` 中的 Git 和 [**fzf**](https://formulae.brew.sh/formula/fzf)。不需要参数、管理员权限或已安装的菜单。

```powershell
.\GitPusher.Tests.ps1
```

本脚本使用临时配置和本地裸仓库，结束后恢复当前进程环境并清理临时目录。通过时输出 `PASS` 和断言数。失败时报告异常和对应场景。

## 二、<span id="coverage">测试范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 场景 | 检查内容 |
| --- | --- |
| 工作树与远端 | 本层仓库根、指针文件、缺少 `origin`、读取失败、空远端、单分支、多分支、独立推送地址 |
| 交互与结果 | 空回车、非法重问、取消、返回、同名本地分支、上游设置和未提交内容保留。查询和推送各连续失败两次，回车重试至成功，核对不重选分支，目标变化后停止 |
| 进度与诊断 | 子模块指针不计入文件数。回放标准输出中的 [**Git LFS**](https://git-lfs.com/) 进度和另一条流中的诊断，核对回车、换行、Git 写入速率、LFS 上传速率、等待远端确认、敏感信息过滤及连接中断提示 |
| 打开远端 | 模拟浏览器请求，验证仅空回车打开。非空输入、输入结束、本地路径和多个地址均跳过。检查 HTTP(S)、SSH、SCP 地址转换及凭据、查询、片段过滤 |

脚本用真实 fzf 做探针，菜单选择按预设输入回放。资源管理器菜单、交互终端按键及真实网络认证需另行验证。其他测试见[测试目录](../README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
