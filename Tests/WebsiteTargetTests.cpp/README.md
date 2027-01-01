# 项目官网菜单显示条件测试

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行与边界](#run)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

测试生产代码 `WebsiteTarget.h`，覆盖隐藏和普通目录、非直属目录、驱动器根目录、特殊字符、多次检查时的目录身份变化。仅使用内存数据。

## 一、<span id="run">运行与边界</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

在本目录使用 C++14 编译器执行：

```shell
clang++ -std=c++14 WebsiteTargetTests.cpp -o /tmp/jobs-website-target-tests
/tmp/jobs-website-target-tests
```

成功输出 `PASS: 12 website menu assertions`。[业务测试](../ActionModules.Tests.ps1/README.md)另行验证官网选择、远端地址和打开行为。注册与资源管理器点击需要在 Windows 实机验证。

<a id="🔚" href="#前言">返回前言</a>
