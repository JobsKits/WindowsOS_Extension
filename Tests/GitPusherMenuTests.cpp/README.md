# 仅push 与加入父仓库的工作树验证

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

同时核验「仅add」向上定位最近仓库，确保无效子仓标记阻止回落父仓。枚举六个子项全部 720 种加载顺序，检查四个写操作、「仅push」和[「加入父仓库」](../../【WindowsOS】加入父仓库/README.md)的顺序，确认「Git 提交回退」仍在最后。另核对独立安装时创建分组、跨语言去重和目录身份变化。

[GitPusherMenuTests.cpp](./GitPusherMenuTests.cpp) 在内存中模拟目录和元数据，调用[工作树根判断](<../../【WindowsOS】仅push/Scripts/GitRepository.h>)。覆盖普通目录、仅父级有仓库、工作树根、子模块指针、链接工作树、无效标记、元数据目录与菜单过期。另用模拟菜单复核「🌿 Git操作」复用、组内位置和防重复插入。

## 一、<span id="测试方法与验证边界">测试方法与验证边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从此目录执行以下命令。

```shell
clang++ -std=c++14 -Wall -Wextra -Werror GitPusherMenuTests.cpp -o "$TMPDIR/GitPusherMenuTests"
"$TMPDIR/GitPusherMenuTests"
```

测试不会注册菜单，也不会调用 Git。真实资源管理器与原生 Windows 文件属性需在目标系统验证。返回[测试入口](../README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
