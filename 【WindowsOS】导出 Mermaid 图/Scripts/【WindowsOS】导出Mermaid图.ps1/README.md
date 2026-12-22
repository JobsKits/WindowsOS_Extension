# 🧜 导出 Mermaid 图

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、选择源文件和输出文件夹](#start)
- [二、命令行与本地依赖](#cli)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：21（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

直接从 Markdown 渲染完整图形。需要放大查看长流程时选 SVG，需要粘贴进聊天窗口时选 PNG，打印或分享可选单页 PDF。

## 一、<span id="start">选择源文件和输出文件夹</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**[`export.cjs`](./export.cjs) 是导出核心。** [`.cmd` 入口](<./【WindowsOS】导出Mermaid图.cmd/【WindowsOS】导出Mermaid图.cmd>)转交给 [`.ps1` 启动器](<./【WindowsOS】导出Mermaid图.ps1>)，后者负责检查 Node.js 和 fzf，再用 Node.js 运行这个 CommonJS 脚本。它负责询问并校验路径、扫描 Markdown、提取 Mermaid 代码块，然后通过 Playwright 调用本机浏览器渲染并保存图形。无需单独打开它。复制工具时请保留整个目录，缺少这个文件或改名会导致启动失败。

1. 双击 [【WindowsOS】导出Mermaid图.cmd](<./【WindowsOS】导出Mermaid图.cmd/【WindowsOS】导出Mermaid图.cmd>)，或安装对应的 Jobs 右键功能后，在系统桌面空白处选择「🧜 导出 Mermaid 图」。输入或拖入一个或多个 `.md` 文件或目录。目录递归查找 Markdown 文件，忽略大小写、符号链接、版本库及常见的构建和依赖目录。
2. 也可以在 `.md` 文件上右键选择该功能。终端直接读取选中的文件，跳过数据源输入。
3. 输入或拖入一个输出文件夹，直接回车使用系统桌面。不存在的文件夹会在确认后创建。目录无效或创建失败时只重问保存位置，更换后重新确认。
4. 选择 SVG、PNG、PDF 或全部格式。PNG 可选 1× 至 4×，默认 3×。主题可选浅色、深色、透明。透明适用于 SVG 和 PNG，PDF 使用白纸背景。选择菜单中按左箭头返回，Esc 取消。核对输出目录并输入 `y` 确认。

**保存位置按本次成功导出的文件数决定。** 只有一个文件时直接保存在所选目录。两个及以上文件放进同一个新建的 `Mermaid 导出` 子文件夹。例如，11 张图各导出一份 PNG 会得到一个装有 11 个文件的文件夹，一张图选「全部格式」也会把三份文件放在一起。部分失败后只剩一份时仍直接保存，全部失败不留空的分组文件夹。

文件按「文档名-章节-序号」命名。已有同名文件或文件夹会保留，新结果依次加 `-2`、`-3`。终端显示实际保存路径。

**来源不能为空。** 直接回车、只输入空格、路径引号未闭合、任一指定路径无效或整批没有可导出的图时，终端会说明原因并反复询问。多选时重新拖入整组路径。按 Ctrl+C 可主动停止。批量模式 `-Yes` 不等待键盘输入。

支持反引号或波浪号围栏标记的 `mermaid` 图。空图、未闭合的代码块或渲染失败会报告源文件和所在行，继续处理其余图。超大位图请降低倍率或改选 SVG。

## 二、<span id="cli">命令行与本地依赖</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

只有实际需要下载且已锁定 SHA-256 的公开归档才会选路。系统 curl 查询 [Cloudflare](https://www.cloudflare.com/cdn-cgi/trace) 出口地区，仅使用地区码。境外、港澳台和地区未知时只测官方源。确认在中国大陆时，才对官方源及 Node.js 的[npmmirror 镜像](https://developer.aliyun.com/mirror/npm) 读取 64 KiB 样本。大陆优先使用可用镜像。若首选低于 128 KiB/s 且另一条更快，改用快线。有备选时，首次传输持续 20 秒低速或遇到可重试的网络故障会切换线路。重试前重新核对地区，境外和地区未知时不会沿用大陆镜像。完整归档仍按原有摘要核验，校验失败不执行。 终端支持颜色时导出退出码 `0` 显示绿色，非零显示红色，日志保留纯文本。

在功能包目录运行下列命令。第一行只读检查启动条件，第二行跳过交互，处理指定目录。

```powershell
& .\【WindowsOS】导出Mermaid图.ps1 -Check
& .\【WindowsOS】导出Mermaid图.ps1 -Yes -Format all -Scale 3 -Theme light -Output "$HOME\图表" ".\部署"
```

保留本文件夹的完整内容，启动器从自身目录加载 `export.cjs`。需要 Windows PowerShell 5.1 或 PowerShell 7，以及系统自带的 curl.exe 和 tar.exe。首次运行按需准备 [Node.js](https://nodejs.org/)、[fzf](https://github.com/junegunn/fzf)、[Mermaid](https://github.com/mermaid-js/mermaid) 和 [Playwright](https://github.com/microsoft/playwright)。自动下载的 Node、fzf、Mermaid 和 Playwright 文件会校验固定摘要。优先使用本机 Chrome 或 Edge，缺少浏览器时由 Playwright 准备独立 Chromium。工具缓存位于 `%LOCALAPPDATA%\JobsMermaidExporter`。

依赖就绪后可离线使用。Markdown 在本机读取，渲染页面禁用网络访问，引用的远程图片不会下载。源文档保持原样。遇到部分失败时保留已成功的图并返回非零退出码。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
