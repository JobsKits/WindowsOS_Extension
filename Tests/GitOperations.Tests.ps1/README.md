# Git 操作与补齐远端回归

![Platform Windows](https://img.shields.io/badge/platform-Windows-2563eb) ![Integration Explorer](https://img.shields.io/badge/integration-Explorer-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：15（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在本目录用 Windows PowerShell 5.1 或 PowerShell 7 运行 [GitOperations.Tests.ps1](./GitOperations.Tests.ps1)。

```powershell
.\GitOperations.Tests.ps1
```

脚本使用临时目录、隔离 Git 配置及仅允许本地文件协议的裸仓库。使用模拟 GitHub 回执，浏览器和剪贴板均由测试替身接管。不会访问业务远端或写入安装状态。

| 范围 | 检查内容 |
| --- | --- |
| 面板 | 六项独立安装和卸载计划，旧标识对应新标题 |
| 打开、复制 | 无远端转入终端，粘贴、取消、拒绝凭据、默认名称建仓、异常回执停止、核对地址写回 |
| 暂存、提交 | 工作树根、忽略规则、空说明、空提交、只提交暂存部分 |
| 推送 | 确认与跳过、失败重试不重复提交、同名初次关联、已有异名上游 |

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
