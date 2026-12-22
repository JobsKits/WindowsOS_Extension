# 永久删除 · 源码与运行资源

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、文件职责与运行入口](#%E6%96%87%E4%BB%B6%E8%81%8C%E8%B4%A3%E4%B8%8E%E8%BF%90%E8%A1%8C%E5%85%A5%E5%8F%A3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：16（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

源码 [**PowerShell**](https://learn.microsoft.com/powershell/) 脚本使用同名包装，发布时按显式标记压平；原生源、资源、入口与成品在同一独立包内，以实际脚本位置解析。每次调用只在明确确认后对所选对象执行本轮操作。安装／卸载、日志与验证边界见[功能说明](../README.md)。

## 一、<span id="文件职责与运行入口">文件职责与运行入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 文件／目录 | 职责 |
| --- | --- |
| `ContextMenu.cpp` / `ContextMenu.def` | 原生 COM 菜单、完整多选数据及同一删除确认门禁；不拼接 Shell 命令。 |
| `PermanentDelete.h` | 路径与真实句柄路径校验、祖先固定、全树预检和按句柄后序删除。 |
| `DeleteDialog.h` / `DeleteText.h` | 左红确认右蓝取消。确认框读取已保存的语言和主题，标题栏隐藏系统按钮。错误对话框显示失败详情。 |
| `Build.ps1/` / `Prebuilt.psm1` | 核对源摘要／产物摘要／架构，复用成品或本机 MSVC 构建。 |
| `PackageInstaller.psm1` | 本包 release、事务登记、精确卸载及构建清理；包含固定成品和回执。 |
| `SelectionPanel.psm1` / `ManagementWorker.ps1/` / `Manage.ps1/` | 独立管理 GUI、后台任务、托盘、十语、日志及状态。 |
| `Invoke.ps1/` / `Action.psm1` | 维护 CLI，仍调用原生二次确认框，没有 force／quiet 删除参数。 |
| `Common.psm1` | 本包路径与通用环境；不包含其它功能业务。 |

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
