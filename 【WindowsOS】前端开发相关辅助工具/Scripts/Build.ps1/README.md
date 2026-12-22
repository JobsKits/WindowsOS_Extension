# <span id="前言">前端项目右键扩展构建</span>

## 🔥 前言

> 当前总行数：3（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

管理面板调用 [Build.ps1](./Build.ps1)，从本包源目录编译 Windows 原生菜单 DLL。参数 `-OutputRoot` 指向隔离构建目录，`-SourceRoot` 默认从脚本实际位置定位。需要本机已有与目标 Explorer 架构匹配的 MSVC 和 Windows SDK。输出 `JobsFrontendToolsContextMenu.dll`，原生构建成功后由包安装事务处理部署及注册。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
