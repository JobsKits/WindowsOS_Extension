# Git 建仓菜单目标测试

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、测试方法与验证边界](#%E6%B5%8B%E8%AF%95%E6%96%B9%E6%B3%95%E4%B8%8E%E9%AA%8C%E8%AF%81%E8%BE%B9%E7%95%8C)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：11（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[GitInitializerMenuTests.cpp](./GitInitializerMenuTests.cpp) 通过内存目录调用[生产目标判断](../../【WindowsOS】新建Git本地仓并同步/Scripts/GitInitTarget.h)，覆盖单层检查、无效目标、Git 元数据目录、已有 `.git` 与点击前状态变化。

## 一、<span id="测试方法与验证边界">测试方法与验证边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[🐙 仅创建GitHub远程仓库](../../【WindowsOS】仅创建GitHub远程仓库/README.md)、[🚀 创建GitHub仓库并同步](../../【WindowsOS】创建GitHub仓库并同步/README.md) 也使用此判断。[发布回归](../Architecture.Tests.ps1/README.md)会逐包比对目标判断头文件的内容。

在此目录执行，不写注册表，不运行 Git。

```shell
clang++ -std=c++14 -Wall -Wextra -Werror GitInitializerMenuTests.cpp -o "$TMPDIR/GitInitializerMenuTests"
"$TMPDIR/GitInitializerMenuTests"
```

原生 COM 接口、系统路径读取和实际菜单显示需在 Windows 验收。返回[测试入口](../README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
