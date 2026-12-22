# 修复 Dart 相对导入

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、只读预览](#preview)
- [二、写入与恢复](#backup)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在已安装的 Flutter 项目菜单中选择「修复 Dart 相对 import 为 package 引用」。预览会列出文件、原路径和目标 URI。全大写 `YES` 才提交，其他输入取消。此操作与「修复 Flutter 项目中文路径」分别勾选。

## <span id="preview">一、只读预览</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从此目录调用 [Dart 脚本](./RepairPackageImports.dart)，传入已有 Flutter 项目根路径。需要可用的 Dart、普通 `pubspec.yaml` 和 `lib`。随包保留上层目录中的依赖解析和项目工具模块。

```powershell
dart ./RepairPackageImports.dart repair-package-imports 'D:\项目\demo' --dry-run
```

## <span id="backup">二、写入与恢复</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

省略 `--dry-run` 进入交互确认。仅替换能解析到本包 `lib` 中实际文件的相对 import，含可识别的条件导入。遇到无法确认的指令就停止解析该文件后续内容。保留 export、part、生成文件、第三方、链接与嵌套包。

提交前复核计划，在工程 `.jobs_flutter_backups` 下保存原文与 `manifest.json`，路径显示在终端。失败时只回退仍是此次写入内容的文件。若用户又做了修改，可依据清单核对原文再手工合并。不会拉取依赖或执行项目代码。见[临时工程测试](../../../Tests/RepairPackageImports.Tests.dart/README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
