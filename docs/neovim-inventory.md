# 这台 Mac 上的 Neovim

2026-12-17 在 Neovim 0.13.0 上核对。相对 `375b0df`，[插件锁文件](../nvim/lazy-lock.json)从 **40 项变成 25 项**。先用 `fzf-lua` 替换 Telescope、它的原生排序扩展和 actions-preview，从 40 项变成 38 项。下文的 13 项精简针对这 38 项。最终沿用原锁文件的 24 个插件版本，新增 1 个。另有 43 个 Mason 工具，其中 30 个属于新机默认清单。

空白启动时加载的插件从 14 个减到 11 个，普通模式下以 Space 开头的全局映射从 73 个减到 57 个，含新增的 `Space t` 和 `Space T`。这里不含打开文件后才生效的局部映射。在加入测试键之前，用独立的状态和缓存目录，预热两次后各跑十次 `nvim --headless -n -i NONE`，本机启动、读取统计并退出的耗时中位数从 64.1 ms 降至 53.6 ms。大仓库搜索另有[实测](interaction-latency.md)。

本机用[交互测试](../tests/neovim_workflow.py)核对按键，用[40 项语言检查](../tests/first_use.lua)核对补全、诊断和格式化等功能。语言检查复用本机已锁定的插件，从空的 Mason 和解析器目录开始安装。另用两个临时项目打开同名文件，分别用 `nvim` 和 `nvim .` 重启，两个分屏及各自的光标位置均已恢复。另一次用独立 Rex Server 重启，恢复了两个分屏，光标回到原文件第 46 行。验证范围限于这台 Mac。

| 你想做的事 | 设计记录 |
| --- | --- |
| 在网页、CLI、两张并行的票和常驻服务之间来回 | [Rex 会话与独立工作目录](adr/0001-isolate-parallel-ticket-work.md) |
| 从一个方法名或配置名找到代码，再按路径缩小范围 | [查代码的范围和结果呈现](adr/0002-look-up-code-across-the-worktree.md) · [两台 Mac 的延迟排查](interaction-latency.md) |
| 判断哪些工具常用、哪些只留命令、哪些不再默认装 | [快捷键、插件取舍与现场恢复](adr/0003-navigation-and-editor-scope.md) |
| 在测试文件和实现之间往返 | [测试当前位置与重跑上次](adr/0004-test-the-current-context.md) |
| 在两台 Mac 上一次配好常用语言 | [安装清单和验证方法](../LANGUAGE_TOOLS.md) · [选择依据](adr/0005-language-tooling.md) |

## 移出的 13 个插件

日常查代码仍然从 `Space Space` 找文件、`Space /` 搜原文开始。下面分开列出能直接替代的操作，和按使用习惯移出的专门功能。

| 原插件 | 现在怎么做 | 使用上的变化 |
| --- | --- | --- |
| `ts-comments.nvim` | 用 [Neovim 的 `gcc` 和 `gc`](https://neovim.io/doc/user/various/#gc) | 仍然按光标处的语言注释。14 组单行样例逐项对比一致，包括 JSX、TSX、HTML 内的脚本和样式、Markdown 代码块。需要对应的解析器和查询文件。 |
| `undotree` | `Space uu` 或 `:UndotreeToggle` 打开[内置撤销树](https://neovim.io/doc/user/plugins/#package-undotree) | `j/k` 会立即切换修改状态，`q` 关闭。原来的独立差异窗改用 [`:FzfLua undotree`](https://github.com/ibhagwan/fzf-lua/blob/eabc3960f3b6748f4d799ab7d5774538b5150f4c/lua/fzf-lua/providers/undotree.lua#L410-L445) 预览，Esc 取消。 |
| `neo-tree.nvim` | `Space e` 或 `-` 在当前窗口显示[所在目录](https://neovim.io/doc/user/plugins/#dir-mappings) | Enter 进入目录时原地刷新，顶部只列文件。选中 `../` 回车或按 `-` 上一级，再按 `Space e` 返回原文件。 |
| `mason-lspconfig.nvim` | [从 Mason 注册表读取包名](../nvim/lua/config/tools.lua)，Neovim 启动服务 | 这个插件原本只用来查名。安装仍用同一份 30 项清单，`:ToolingInfo` 仍可查缺项。注册表更新后自动重建对应关系。 |
| `nvim-metals` | Scala 项目由 `nvim-lspconfig` 复用已有的 Metals | 不再下载专用启动器或提供 Metals 专属命令。普通 Java 项目继续由 jdtls 处理。 |
| `plenary.nvim` | 随目录树和专用 Scala 插件一起移出 | 保留的功能不再依赖这个公共库。 |
| `nvim-dap`、`nvim-dap-view`、`nvim-dap-go`、`nvim-dap-python` | 保留运行任务、查看报错和跳转到源码 | 按[工作流决定](adr/0003-navigation-and-editor-scope.md)移出断点、单步和变量面板，删去 `Space D…`。本机已有的外部调试工具仍在。 |
| `vim-dadbod`、`vim-dadbod-ui`、`vim-dadbod-completion` | SQL 用 `Ctrl Space` 请求 sqls 离线补全，SQLFluff 检查和格式化 | 移出数据库浏览、执行查询和按在线表结构补全，保留机器上的连接资料。`Space rr` 在 SQL 里只提示，不保存草稿。 |

**目录里的安全操作**　Neovim 0.13 自带的目录视图只读。[本地映射](../nvim/lua/config/autocmds.lua)加回 `d` 移到废纸篓，确认框默认取消，`U` 在 Finder 里打开废纸篓。没有永久删除的 `D` 快捷键。另一台 Mac 如果低于 0.13，目录会回退到 `:Explore`，按键不同。低于 0.12 时撤销入口回退到 fzf-lua。两台要用相同操作可先用 `nvim --version` 核对版本。

**回到原生键位**　`[d` 和 `]d` 跳到上一个和下一个诊断，保留[跳转后的浮窗](https://neovim.io/doc/user/diagnostic/#vim.diagnostic.config())。`[q` 和 `]q` 在 quickfix 结果间跳转。现在也能用 `2]d` 跳两条。复制高亮使用 `vim.hl.hl_op`，旧版沿用 `vim.hl.on_yank`。

## 保留的 25 个插件

`Shift ←/→` 切 Rex 标签，`Ctrl H/L` 切 Neovim 文件。`Ctrl J/K` 直接交给当前应用。更新后用 `rex config reload` 重新加载终端快捷键。

### 从一个名字找到代码

| 插件 | 它做什么 | 现在怎么用 |
| --- | --- | --- |
| `fzf-lua` | 查文件、搜原文、跳到代码位置、预览修复 | `Space Space` 找文件，`Space fb` 找已打开的文件，`Space /` 搜原文，`Space ca` 预览修复 |
| `bufferline.nvim` | 顶部显示文件顺序、固定项和诊断 | `Ctrl H/L` 左右切文件，`Space bd` 关闭当前文件 |
| `persistence.nvim` | 按目录自动保存和恢复文件、分屏，接入 Rex | 从原目录运行 `v`，或 `Space sl` 恢复。未保存内容的崩溃恢复另由交换文件负责 |
| `gitsigns.nvim` | 在行号旁标出 Git 改动 | `]h` 和 `[h` 在改动间跳转，`Space hp` 预览当前改动 |

知道文件名就按 `Space Space`，这里也能搜到隐藏文件。只看 Git 跟踪的文件用 `Space fg`，最近打开过的文件用 `Space fr`。在候选列表用 `Ctrl-N/P` 切换，`Ctrl-U/D` 滚动预览。打开文件时 `Ctrl-X` 横向分屏，`Ctrl-V` 纵向分屏，`Ctrl-T` 开新标签。

只知道一段原文就按 `Space /`。从当前文件所属的 Git 工作树根目录开始搜。没有对应的工作树时，使用当前目录所属的工作树或当前目录。默认跳过隐藏文件和被忽略的文件。

1. 输入 `cache.ttl = "a[b]"`，标点、空格和引号都按原文匹配。全小写时忽略大小写，含大写字母时区分大小写。左边每个文件只占一行，`README.md: ×40` 表示出现了 40 次，同一行出现两次也算两次。
2. 按 `Ctrl-G` 再输入 `billing`，只筛路径，已开始的搜索会继续返回文件。用 `.java$` 筛出以 `.java` 结尾的文件。再按 `Ctrl-G` 回去编辑原文。
3. 选中文件就能预览前 200 个命中行和上下文。按 Enter 跳到第一处，用 `n` 和 `N` 逐次前后跳转。也可以按 `Ctrl-O` 列出这个文件的全部命中行，选中一行后回车。
4. 偶尔需要正则或文件通配符时，在目标目录执行 `:FzfLua live_grep`，输入 `Cache -- *.java` 就只搜 Java 文件。在 `Space /` 里这整串都是搜索文本。要同时把 `services/billing/src/main/java/Cache.java` 显示成 `s/b/s/m/j/Cache.java`，用 `:FzfLua live_grep path_shorten=1`。

[按文件搜索](../nvim/lua/config/search.lua)由 `fzf-lua` 的 `fzf_live` 直接调用 `rg --count-matches`。新 Mac 在仓库根目录执行 `./bootstrap.sh --install`，会安装 `fzf`、`ripgrep` 和锁定的插件。长路径筛选时保留文件名和次数需要 fzf 0.67 或更新版。已有的 Mac 可用 `./bootstrap.sh --check` 检查，版本过旧时运行 `brew upgrade fzf`。需要单独恢复插件时用 `:Lazy restore fzf-lua`。

忘了命令、帮助条目或快捷键时，分别用 `Space fc`、`Space fh`、`Space fk`。完整列表见[快捷键表](../KEYBINDINGS.md#neovim-workflow-shortcuts)。

### 理解一段代码，做一次小修改

语言服务就绪后，`gr` 查引用并排除声明，`gI` 找实现，`gy` 找类型定义。`Space cs` 列出当前文件的符号，`Space cS` 边输入边查整个工作区。要看修复效果，把光标放到报错处或选中几行，按 `Space ca`。语言服务提供编辑内容时，会显示改动差异。Enter 应用选中的操作，Esc 取消。

| 插件 | 它做什么 | 现在怎么用 |
| --- | --- | --- |
| `nvim-lspconfig` | 给 Neovim 内置语言客户端提供各语言的启动配置 | 语言服务就绪后，`gd` 去定义，`gr` 查引用，`K` 看说明，`Ctrl O` 跳回 |
| `blink.cmp` | 分开控制自动、手动和项目内补全，显示参数 | `Ctrl Space` 主动请求，`Tab` 选中，回车接受，`Ctrl E` 关闭 |
| `conform.nvim` | 按项目约定格式化 | `Space cf` 手动格式化，`:ConformInfo` 查看使用的工具 |
| `nvim-lint` | 运行额外的代码检查 | 用于 Java、Kotlin、SQL、Zsh、YAML、Markdown 和已有的 Terraform。提示进入普通诊断列表 |
| `trouble.nvim` | 保持诊断列表打开，按文件分组查看项目报错 | `:Trouble diagnostics` 或 `Space xx` 看项目问题，`Space xX` 只看当前文件 |
| `nvim-treesitter` | 批量准备解析器和查询，改善高亮及缩进 | 打开支持的文件时生效 |
| `nvim-treesitter-textobjects` | 把函数和类变成可选中的文本范围 | `vif` 选函数体，`vaf` 连函数声明一起选，`]m` 跳到下一个函数开头 |
| `mini.pairs` | 手打时配对括号和引号，独立于补全菜单 | 插入模式下输入左括号时生效 |
| `nvim-ts-autotag` | 自动闭合并联动修改 HTML 一类的标签 | 进入 HTML、JSX、TSX 等相应文件类型才加载 |
| `schemastore.nvim` | 给 JSON 和 YAML 配置提供结构规则 | 由语言服务使用，无需专门记键 |
| `nvim-jdtls` | 连接 Java 语言服务，提供 Java 重构 | 在 Java 项目里用 `gd`、`Space ca` 等常规操作 |

### 看得舒服，记得住

| 插件 | 它做什么 | 现在怎么用 |
| --- | --- | --- |
| `rose-pine` | 编辑器明暗主题 | 随 macOS 外观切换 |
| `nvim-web-devicons` | 标识文件类型 | 在顶部文件栏、搜索和 Markdown 中显示图标 |
| `render-markdown.nvim` | 改善 Markdown 标题、表格、代码块的显示 | 打开 Markdown 自动启用 |
| `which-key.nvim` | 告诉你按完一个前缀后能接什么键 | 普通模式按下 `Space` 后稍等 |
| `hardtime.nvim` | 快速连按同一移动键时，从第 4 次开始拦截并提示替代动作 | `Space vt` 临时开关，`Space vr` 查看习惯报告。目录和撤销树里可自由移动 |

### 运行任务

| 插件 | 它做什么 | 现在怎么用 |
| --- | --- | --- |
| `overseer.nvim` | 运行和测试，共用输出面板 | `Space t` [测试当前位置](adr/0004-test-the-current-context.md)，`Space T` 重跑本工作树的上次测试。`Space rr` 运行，`Space rt` 选任务，`Space rl` 重跑最近结束的任务，`Space ro` 切换面板 |

### 不需要背快捷键的底层依赖

| 插件 | 作用 |
| --- | --- |
| `lazy.nvim` | 锁定版本，按文件类型、命令和快捷键加载，`:Lazy` 查看 |
| `nui.nvim` | [Hardtime 习惯报告](https://github.com/m4xshen/hardtime.nvim)用它显示浮窗 |
| `mason.nvim` | 管理编辑器使用的外部工具，`:Mason` 查看 |
| `mason-tool-installer.nvim` | 按同一份清单批量安装，单独检查会过期的 Kotlin LSP，平常按需加载 |

## 容易混淆的几个名字

- 在 Rex 的 zsh 里，[`v` 是 `nvim`，`lg` 是 `lazygit`](../.zshrc)。本机装有独立的 LazyGit 0.68.0。进入项目后运行 `lg`，用方向键浏览文件和差异，按 `?` 看操作，按 `q` 退出。[LazyGit 快捷键](https://github.com/jesseduffield/lazygit/blob/master/docs/keybindings/Keybindings_en.md)
- 现有的 `Space gg` 从 Neovim 打开同一个 LazyGit 程序。它是独立程序，不计入这 25 个插件。
- 文件搜索、代码跳转和修复预览已统一到 `fzf-lua`。原来的 `telescope.nvim`、`telescope-fzf-native.nvim` 和 `actions-preview.nvim` 已移出默认安装。手动调用选择器可用 `:FzfLua` 查看列表。

### 为什么没有继续合并

- [`vim.pack`](https://neovim.io/doc/user/pack/) 能安装插件和锁定版本。换掉 lazy.nvim 还要改写按文件类型、命令和快捷键加载的规则，以及两台 Mac 共用的恢复流程。少装一个插件会多出一套自己维护的加载逻辑。
- Neovim 自带 LSP 客户端。nvim-lspconfig 提供各服务的启动参数和项目识别，nvim-jdtls 提供 Java 提取变量、提取方法和整理 import。Blink 另管候选筛选、参数和片段占位符。
- quickfix 适合逐条跳结果，fzf-lua 适合搜完选一项，Trouble 可以留在屏幕上看分组诊断。Git 行内标记与完整的 LazyGit 界面也分别保留。
- WhichKey 负责发现快捷键，Hardtime 帮助练习移动和编辑。连续按 `j` 被拦时可以看左侧相对行号，用 `8j` 向下移动八行，或用 `Ctrl d` 下翻半屏。用 `:Hardtime report` 查看报告仍需要 nui.nvim。

## 新机器自动安装的 30 个 Mason 工具

在仓库根目录运行 `./bootstrap.sh --install`，安装结束后用 `./bootstrap.sh --check` 核对。安装和检查共用[同一份清单](../nvim/lua/config/toolchain.lua)。Java 的 jdtls 和 ShellCheck 由 [Homebrew](../Brewfile) 安装，另计。

| 用途 | 默认 Mason 包 |
| --- | --- |
| Python 和 Go | `pyright`、`ruff`、`gopls`。Go 自带 `gofmt` |
| Java 和 Kotlin | `checkstyle`、`google-java-format`、`kotlin-lsp`、`ktlint`、`detekt` |
| C 和 C++ | `clangd`、`clang-format` |
| SQL | `sqls`、`sqlfluff` |
| Shell | `bash-language-server`、`shfmt`。Zsh 用系统的 `zsh -n` 检查语法 |
| 前端 | `vtsls`、`eslint-lsp`、`biome`、`html-lsp`、`css-lsp`、`emmet-language-server`、`tailwindcss-language-server` |
| 配置和文档 | `json-lsp`、`yaml-language-server`、`yamllint`、`taplo`、`marksman`、`markdownlint-cli2`、`prettier` |
| 构建语法解析器、检查本仓库 | `tree-sitter-cli`、`stylua` |

打开文件后用 `:ToolingInfo` 查看已连接的服务和缺失工具。`Space cf` 格式化，`Space co` 整理 import，`Space ca` 预览修复，`Space cA` 请求批量修复。

### 什么时候保存会重排文件

没有明确的格式配置时，保存不会启动整份文件的格式化。项目的 EditorConfig 仍可控制缩进、行尾空格和末尾换行。[完整规则和参考项目](../LANGUAGE_TOOLS.md#saving-and-formatting)

| 文件 | 保存时自动格式化的条件 | 按 `Space cf` |
| --- | --- | --- |
| Python | Ruff 有 `[tool.ruff.format]` 或 `[format]`。仅有包信息或 lint 规则不会触发 | Ruff 排版，保留未使用的 import 和原有顺序 |
| Go | 手动，即使有 `go.mod` 或 `go.work` | 用 `gofmt`，补齐或清理 import 交给 `Space co` |
| Java | Maven 或 Gradle 明确声明支持的 Google Java Format 步骤，单独写版本号不会触发 | 默认 Google 两空格。项目有缩进或 Eclipse 格式约定时交给 JDT |
| Kotlin、Shell | 手动 | ktlint 或 shfmt，按文件路径查找项目设置 |
| C 和 C++ | 有 `.clang-format` 或 `_clang-format` | 项目优先，个人默认 Google |
| SQL | 有 SQLFluff 项目设置 | 按项目方言，缺省 ANSI。默认不连数据库 |

### 前端文件怎么保存

| 场景 | 保存 | 按 `Space cf` |
| --- | --- | --- |
| 没有格式化配置，或只把 Prettier 列在依赖里 | 保留自己的改动 | JS、TS、JSX 和 TSX 使用个人默认值 |
| 有 Prettier 配置 | 按项目规则格式化，尊重忽略文件 | 同一套规则，优先用项目自己的 Prettier |
| 有 Biome 配置 | 支持的文件交给 Biome 格式化 | 同样交给 Biome |
| 只有 ESLint 配置 | 显示诊断，保留原文 | 按个人默认值格式化。修复另用 `Space ca` |

[个人默认值](../nvim/lua/config/web.lua)采用 Prettier 3 的 80 列目标、两空格、分号、尾逗号和 LF。脚本优先用单引号，JSX 属性保持双引号，对象花括号内不留空格。例子是 `const item = {name: 'demo'};`。项目哪怕只设置了 `semi`，其他选项也回到项目所用的 Prettier 默认值。[选择依据和公开配置对照](../LANGUAGE_TOOLS.md#frontend-defaults)

没有项目检查规则时，JS 和 TS 保存后由 Biome 提示问题。Tailwind 只在有对应依赖或配置的目录启动。项目使用的 ESLint 规则、插件和框架依赖仍由项目的包管理器安装。

### 另外保留的 13 个 Mason 工具

本机有旧版安装留下的工具。打开文件不会触发新安装。已移走未配置的 `bash-debug-adapter`。旧机器按[迁移步骤](../LANGUAGE_TOOLS.md#updates-and-migration)核对工具来源。避免用 `:MasonToolsClean` 一次删除所有清单外的包。

| 用途 | 已安装，未列入新机器默认清单 |
| --- | --- |
| 旧安装来源 | `jdtls`、`shellcheck`。Java 先找 Homebrew 的 jdtls。终端的 PATH 可能先找到 Mason 的两个旧版本 |
| 可单独使用的 Go 工具 | `goimports`、`gofumpt`。日常格式化和 import 操作由 Go 自带工具与 gopls 负责 |
| Lua 和 Terraform | `lua-language-server`、`terraform-ls`、`tflint` |
| 调试 | `codelldb`、`debugpy`、`delve`、`java-debug-adapter`、`js-debug-adapter`、`kotlin-debug-adapter` |
