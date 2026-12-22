# 授予执行权限 · `Run.cmd`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行方式](#entry)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[Run.cmd](./Run.cmd) 从当前[功能包](../README.md)定位 [PowerShell 入口](../Scripts/ChangeRunPermission.ps1/README.md)。选择一个现有 NTFS 普通文件，仅授予当前用户对该文件的执行权限。操作不运行目标文件，不修改系统执行策略。

## 一、<span id="entry">运行方式</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在功能包根目录下使用 Windows PowerShell 5.1，向 `-Target` 传入一个完整文件路径。

```powershell
.\Run.cmd\Run.cmd -Target "C:\研发目录\example.exe"
```

先核对目标路径和快照位置，按空回车继续。输入大写 `YES` 才会修改权限。取消或输入结束时保留原有状态。卸载菜单不会撤销已修改的文件权限。

安装后的发布目录继续使用 `Run.cmd`。启动器按自身位置寻找脚本，并返回 PowerShell 退出码。

<a id="🔚" href="#前言" style="font-size:17px; color:green;"><b>🔼 返回前言</b></a>
