# Windows SDK网络分发隔离回归

## 🔥 <span id="前言">前言</span>

> 当前总行数：4（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

运行 `pwsh -NoProfile -File ./SdkNetworkIntegration.Tests.ps1`。

## 一、<span id="验证范围与隔离条件">验证范围与隔离条件</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

检查三个仓的 44 个公共副本。每仓的路由及输出适配器对照仓内模板逐字节比较，跨仓另核对路由主体与文档，同时覆盖目录包装和直放脚本。另验独立包和聚合包中的同名模块、指定发布通道的安装选择，以及 CLI 的机器可读标准输出。发布清单夹具同时包含 x64 和 ARM64，按宿主架构验证唯一归档及其 SHA-256。网络、解压均使用临时假数据，不安装 SDK，不改代理或注册表。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
