# `GitHubCreation.Tests.ps1`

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

[测试脚本](./GitHubCreation.Tests.ps1)覆盖[仅创建GitHub远程仓库](../../【WindowsOS】仅创建GitHub远程仓库/README.md)和[创建GitHub仓库并同步](../../【WindowsOS】创建GitHub仓库并同步/README.md)。脚本模拟 [**GitHub CLI**](https://cli.github.com/) 请求和浏览器启动，使用真实 [**Git**](https://git-scm.com/) 在临时目录创建工作树和裸仓库。

## 一、<span id="run">运行测试</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在此目录中执行以下命令。需要 [**PowerShell**](https://learn.microsoft.com/powershell/) 5.1 或 7、可写临时目录和 `PATH` 中的 Git 和 Node.js，无须登录 GitHub 或安装菜单。

```powershell
.\GitHubCreation.Tests.ps1
```

脚本限制 Git 使用本地文件协议。通过时打印 `PASS` 和断言数，失败时报告错误。结束后恢复进程环境并清理临时目录。

## 二、<span id="coverage">验证范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 场景 | 核对内容 |
| --- | --- |
| 两个入口 | 首屏、返回、账号登录、实际目录名提示、空回车使用默认名、手填覆盖、空格及非法目录名重问、输入结束不建仓、重名重填、公开空仓请求、公开回执成功、拒绝私有或内部仓库、可见性缺失、类型异常、字段矛盾与错误地址、权限不足、限流和超时后停止 |
| 仅创建远程仓库 | 保留所选文件夹的现有内容，单独确认打开网页 |
| 创建仓库并同步 | 首次提交生成折叠目录与有效行数，保留工作区标签。验证分支、自动设置 `origin`、默认推送、跳过、推送失败时输入结束停止、连续两次回车重试后恢复，核对只建一次仓、只提交一次、只打开一次网页。首次提交包含 `.github/` 和 `.gitignore`，排除忽略项，工作区过滤器清单与提交一致 |
| 推送后打开远端 | 本地地址不打开。模拟网络地址后，只在成功后的空回车打开网页，空格或输入结束跳过。放弃推送和推送失败不询问 |

真实网络、账号权限、浏览器和资源管理器菜单需另行验证。其他测试见[测试目录](../README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
