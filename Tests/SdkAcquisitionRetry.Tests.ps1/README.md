# SDK 获取持续重试隔离回归

## 🔥 <span id="前言">前言</span>

> 当前总行数：5（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

使用临时目录、假命令、回环 HTTP 与本机已有 PowerShell，验证超出固定重试次数后仍继续、成功后停止、退避封顶、权限错误、主动取消、持续下载进度、安全续传、摘要失败重取与独立包资源一致性。

## 一、<span id="运行命令与验证范围">运行命令与验证范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

也覆盖 Windows SDK 安装失败／退出零但缺组件的持续获取、UAC 取消、重启要求，以及 FVM 返回零但实际缺少 SDK 文件的继续准备。不下载真实 SDK、不修改系统环境或菜单。

```powershell
pwsh -NoLogo -NoProfile -File ./SdkAcquisitionRetry.Tests.ps1
```

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
