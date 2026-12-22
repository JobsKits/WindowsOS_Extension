# Windows 快捷方式目标解析回归

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行回归](#shortcut-tests)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：15（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[ShortcutTargetNativeTests.cpp](./ShortcutTargetNativeTests.cpp)直接调用[生产解析器](../../Infrastructure/ShortcutTarget.h)。可移植夹具覆盖普通文件和目录、大小写、多跳、自指、循环、失效以及跳数上限。原生夹具使用 [**Windows Shell Link**](https://learn.microsoft.com/en-us/windows/win32/api/shobjidl_core/nn-shobjidl_core-ishelllinkw) 在系统临时目录创建文件、文件夹及 `.lnk`，验证中文和特殊字符路径、文件夹名以 `.lnk` 结尾、两跳链、循环、损坏、目标缺失及虚拟 Shell 目标。测试会核对解析前后的文件和快捷方式内容。

## 一、<span id="shortcut-tests">运行回归</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录运行以下命令，在 [**MacOS**](https://www.apple.com/macos/) 验证路径链和失败分支。

```shell
clang++ -std=c++14 -Wall -Wextra -Werror \
  -fsanitize=address,undefined -fno-omit-frame-pointer \
  ShortcutTargetNativeTests.cpp -o "${TMPDIR:-/tmp}/jobs-shortcut-target-tests"
"${TMPDIR:-/tmp}/jobs-shortcut-target-tests"
```

在 [**Windows**](https://www.microsoft.com/windows) 的 [**Visual Studio**](https://visualstudio.microsoft.com/) 开发人员命令提示符中，从本目录运行以下命令，复核系统 COM 读取行为。

```bat
cl /nologo /std:c++17 /EHsc /W4 /utf-8 /Fo"%TEMP%\jobs-shortcut-target-tests.obj" /Fe"%TEMP%\jobs-shortcut-target-tests.exe" ShortcutTargetNativeTests.cpp ole32.lib shell32.lib uuid.lib
"%TEMP%\jobs-shortcut-target-tests.exe"
```

原生夹具只操作新建的临时测试目录，使用独立进程运行。已在 MacOS 验证 12 项可移植断言，并使用 [**Zig**](https://ziglang.org/) 交叉编译及链接 Windows x64／ARM64 测试程序。Windows COM 实际执行与资源管理器菜单仍需在目标机验收。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
