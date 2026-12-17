# 这台 Mac 上的 zsh

2026-12-17 核对本次改动，系统 zsh 5.9。按键在临时交互式 shell 中验证，使用本机安装的插件、模拟目录和独立历史。另一台 Mac 的安装和 Rex 对按键的转发还需单独核对。

## 现在就能用

| 手头的线索 | 怎么做 | 会发生什么 |
| --- | --- | --- |
| 记得路径开头 | `cd serv` 后按 Tab | 补成目录名。候选多时输入几个字筛选，回车填入，再回车执行 |
| 想回刚才的位置 | `cd -` | 回上一个工作目录，再执行一次可以切回来 |
| 确定只差几层 | `..`、`...`、`....` | 分别往上走一、二、三层 |
| 想跳到去过的项目 | `z payments` | 如果 `payments` 本身是可进入的路径，就直接进去。否则从访问记录里找 |
| 两张票的工作树里都有 `payments` | `zi payments` | 在 [zoxide](https://github.com/ajeetdsouza/zoxide#getting-started) 记住的目录里看路径再选。Esc 取消 |
| 想从深层目录回当前 Git 工作树根目录查代码 | 在 Git 工作树内运行 `cd -- "$(git rev-parse --show-toplevel)"`，然后 `v` | 路径里有空格也适用。退出 Neovim 后用 `cd -` 回原处 |

**补全和灰字可以同时用。** 假设历史里有 `git status --short`，现在输入了 `git stat`。

| 接下来的动作 | 命令行里得到什么 |
| --- | --- |
| 按 Tab | `git status`。只补当前这个词 |
| 灰字出现后在行尾按 → | `git status --short`。接受整条建议 |

两种操作都留给你检查，按回车才执行。另一个 Rex 标签刚用过的长命令，用 `Ctrl-R` 搜本机共享历史。只想找当前 shell 的旧命令，先打前缀再按 ↑ 或 ↓。

## 按上级目录名跳转

假设当前在 `shop/services/payments/src/main/java`。实测第一次直接进入 `java` 时，zoxide 没有记住途中经过的 `payments`。[`up`](../zsh/navigation.zsh) 直接读取当前路径，第一次来就能找到上级。

| 想做什么 | 现在的用法 |
| --- | --- |
| 运行同名程序 | 直接输入 `payments`。关闭 `AUTO_CD` 后，找不到命令也留在原地 |
| 进入同名子目录 | `cd payments` |
| 回到当前路径里的上级 | `up payments`，也可以输入 `up pay` 再按 Tab 补全 |
| 想不起上级名字 | 输入 `up` 并回车，看到从近到远的上级列表后输入几个字筛选。此时选中回车就跳转 |
| 路径里有两层 `src` | `up src` 只列出这两条路径，选一条或按 Esc 留在原地 |

单独输入名字会按命令处理。`..` 等明确写法仍然可用。跳转后用 `cd -` 返回。[目录导航决策](adr/0006-explicit-shell-navigation.md)记录了选择依据和迁移检查。

## 哪些东西在工作

[Brewfile](../Brewfile) 负责准备工具，加载顺序和按键由 [`.zshrc`](../.zshrc) 管理。下表把直接用到的插件和在背后工作的程序分开。版本来自这台 Mac。

| 插件或主题 | 负责什么 | 建议 |
| --- | --- | --- |
| `zsh-completions` 0.36.0 | 给 zsh 原生补全增加命令规则。一些程序也自带规则 | 保留。具体某个 CLI 补不出来时先查它有没有注册规则 |
| `fzf-tab` 1.3.0 | 把 Tab 给出的候选做成可筛选的菜单 | 保留。它负责选，候选由 zsh 和对应命令提供 |
| `zsh-autosuggestions` 0.7.1 | 根据历史显示行尾灰字 | 保留。优先试减少每次显示提示符时重复绑定按键的开销 |
| `zsh-syntax-highlighting` 0.8.0 | 给命令、未知名称和路径上色 | 保留这层视觉提示，无需记键 |
| `powerlevel10k` 1.21.0 | 提示符、所在目录、Git 状态和 Node 版本警告 | 保留。配色来自仓库的 [Rosé Pine 主题](../zsh/theme.zsh) |

| 外部程序 | 什么时候工作 |
| --- | --- |
| `fzf` 0.76.0 和 `fd` 10.5.2 | fzf 显示搜索菜单。按 `Ctrl-T` 时用 fd 找文件并插入路径，按 `Alt-C` 时找下级目录，切过去后保留未执行的命令。查历史用 `Ctrl-R` |
| `zoxide` 0.11.0 | 切换目录时更新访问记录，提供 `z` 和 `zi`。本机没有让它在每次空回车时记录路径 |
| `fnm` 1.39.0 | [切目录和显示提示符前](../zsh/node.zsh)检查项目要求的 Node 版本。只自动使用已安装的版本 |
| `direnv` 2.38.2 | 切目录和显示提示符前检查项目环境，加载已授权的配置 |

**可以少记的名字**

- ↑ 和 ↓ 用的是 zsh 原生前缀搜索。已从这台 Mac 卸载闲置的 `zsh-history-substring-search`，并移走旧 Oh My Zsh 目录里单独下载的 Powerlevel10k。当前提示符继续使用 Homebrew 版本。
- `v` 和 `lg` 是两个别名，分别打开 [Neovim](neovim-inventory.md) 和 LazyGit。
- 本机 Git 和 AWS CLI 自带 `_git`、`_aws` 规则。npm 脚本候选由仓库里的小段适配代码向 npm 查询。只核对了 AWS 的补全注册，未调用云服务，也没有验证工作机的 `assume`。

## 大仓库里的 Git 提示

[Powerlevel10k](../.p10k.zsh) 在 Git 索引超过 10,000 条时跳过工作区改动扫描。小仓库照常显示 `*`。大仓库保留分支名和领先、落后箭头，`…` 表示没有检查全部改动，`*…` 表示已知有暂存改动。用 `git status` 或 `lg` 确认未暂存、未跟踪或冲突文件。

本机模拟大仓库的空回车中位耗时从 54 ms 降到 32 ms。工作机的一两秒延迟仍需按[分段计时方法](interaction-latency.md)定位。在当前标签运行 `typeset -g POWERLEVEL9K_VCS_MAX_INDEX_SIZE_DIRTY=-1 && p10k reload` 可临时恢复全量检查。用 `source ~/.p10k.zsh` 恢复仓库默认值。
