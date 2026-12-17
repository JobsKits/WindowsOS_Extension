# 检查直属文件范围与身份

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

在此目录使用支持 C++14 的编译器执行 [ReadmeTargetTests.cpp](./ReadmeTargetTests.cpp)。程序使用模拟路径和文件身份，无需 Windows 桌面。

```sh
clang++ -std=c++14 ReadmeTargetTests.cpp -o "$TMPDIR/ReadmeTargetTests"
"$TMPDIR/ReadmeTargetTests"
```

12 项断言覆盖无效目标、特殊字符、末尾分隔符、固定文件名、遗漏或同名替换等情况。实际资源管理器操作见[测试说明](../README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
