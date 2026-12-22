# 启动 创建GitHub仓库并同步终端

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、手动调用与确认步骤](#%E6%89%8B%E5%8A%A8%E8%B0%83%E7%94%A8%E4%B8%8E%E7%A1%AE%E8%AE%A4%E6%AD%A5%E9%AA%A4)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[Invoke.ps1](./Invoke.ps1) 接收必填的 `-Target` 绝对路径和可选的 `-ContextMenuTitle`。默认从资源管理器[右键菜单](../../README.md#use)启动。脚本核对本包启用状态并解析文件夹，随后由 [Action.psm1](../Action.psm1) 复核本层是否已有 `.git`。

## 一、<span id="手动调用与确认步骤">手动调用与确认步骤</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从**已安装的运行目录**进入 `Scripts`，在 Windows PowerShell 中也可手工指定目标。

```powershell
.\Invoke.ps1 -Target 'D:\项目\Demo'
```

在「GitHub 仓库名」处直接回车，用所选文件夹名创建公开空仓。可手填其他名称，文件夹名不合规时须手填。随后在本地创建首次提交，确认后推送。若存在受控 Markdown 文档，首次提交前用 Node.js 配置并核对折叠目录与前言行数。推送成功后，可在出现「是否打开远端？」时直接回车打开仓库网页，或输入任意字符再回车跳过。完成后不再重复等待回车。

首次暂存包含普通文件、`.gitignore`、`.github/` 和必要的过滤器文件，遵守 Git 忽略规则。推送失败后直接回车重试推送，输入任意字符再回车、输入结束或 `Ctrl+C` 则停止。停止重试不再额外等待回车。仓库、目标或提交已变时停止并显示原因。日志见首屏目录。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
