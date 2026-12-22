# 更新开发环境隔离测试

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、验证范围](#scope)
- [二、目标系统验收](#windows)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：8（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[业务回归](./Update.Tests.ps1/README.md) 提供模拟命令与临时日志。运行测试无需安装菜单或升级真实工具。

## 一、<span id="scope">验证范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从仓库运行[独立发布测试](../../Tests/Architecture.Tests.ps1/README.md)时可指定 `-PackageId environment-update`，检查发布内容、脚本完整性与缺件拒绝。[安装计划测试](../../Tests/Installer.Tests.ps1/README.md) 核对桌面背景注册命令。

## 二、<span id="windows">目标系统验收</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

实际桌面菜单、终端旋转显示、系统授权与版本升级需在 Windows 环境核验。执行前请核对[升级范围](../Scripts/Update.ps1/README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
