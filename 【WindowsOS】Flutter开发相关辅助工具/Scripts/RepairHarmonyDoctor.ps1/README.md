# RepairHarmonyDoctor.ps1

## 🔥 <span id="前言">前言</span>

> 当前总行数：9（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

鸿蒙体检在用户确认后调用[修复脚本](./RepairHarmonyDoctor.ps1)。脚本复用同包 Flutter 运行器的工具检测、SDK 绑定与平台生成函数。

## 一、<span id="修复参数">修复参数</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 参数 | 行为 |
| --- | --- |
| `-Project` | 当前 Flutter 工程根目录 |
| `-Categories` | 以逗号分隔。 `tools` 准备本轮 DevEco／CLT、SDK 编译组件和 Java，`sdk` 核对工程版本约束后发布项目绑定，`platform` 在暂存目录生成缺失的 `ohos/` |
| `-Receipt` | 调用方私有临时目录内的新文件路径。UTF-8 JSON 记录本轮工具路径，供同次体检复核 |

多套 CLT 由用户选择，许可沿用工具自身的确认流程。平台目录已存在时核对清单与 Hvigor 文件，保留已有源码。执行结果为 0 表示请求的步骤完成，取消返回 130，失败返回非零。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
