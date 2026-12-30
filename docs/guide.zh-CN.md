# dotfiles 用户指南

> [English](guide.md) | **中文**

本指南面向已经运行过 `./install.sh` 的用户。你的开发环境已经配置完毕——本文档帮助你了解安装了什么、如何使用、以及配置文件在哪里。

---

## 目录

1. [Shell 环境](#1-shell-环境)
2. [模糊搜索与导航](#2-模糊搜索与导航)
3. [现代 CLI 工具](#3-现代-cli-工具)
4. [Git 与版本控制](#4-git-与版本控制)
5. [编程语言](#5-编程语言)
6. [终端与编辑器](#6-终端与编辑器)
7. [SSH](#7-ssh)
8. [主题](#8-主题)
9. [配置文件一览](#9-配置文件一览)
10. [日常使用](#10-日常使用)

---

## 1. Shell 环境

### zsh

**是什么**: zsh 是 macOS 的默认 shell，也是目前功能最丰富的交互式 shell。本项目以 zsh 为核心，所有模块的 shell 集成（init block、alias、函数）都写入 `~/.zshrc` 或 `~/.zshenv`。

**为什么选它**: macOS 默认 shell；插件生态成熟；补全系统强大；兼容 bash 大部分语法。

**配置文件位置**:

| 文件 | 用途 |
|---|---|
| `~/.zshrc` | 交互式 shell 配置（插件加载、别名、快捷键绑定） |
| `~/.zshenv` | 所有 shell 环境配置（PATH 环境变量） |

---

### Shell 环境与别名 (zsh-config)

`zsh-config` 模块配置基础 shell 环境，确保安装后开箱即用。它通过 managed block 向 `~/.zshrc` 写入环境变量、历史记录配置、zsh 选项和现代工具别名。

**环境变量**:

| 变量 | 值 | 用途 |
|---|---|---|
| `EDITOR` | `nvim` | 默认编辑器（git commit、crontab 等调用） |
| `VISUAL` | `nvim` | 可视编辑器 |
| `PAGER` | `less -R` | 分页器（-R 支持 ANSI 颜色） |
| `LANG` | `en_US.UTF-8` | 系统 locale |
| `LC_ALL` | `en_US.UTF-8` | 覆盖所有 locale 分类 |

**历史记录配置**:

| 设置 | 值 | 用途 |
|---|---|---|
| `HISTSIZE` | 100000 | 内存中保留的历史条目数 |
| `SAVEHIST` | 100000 | 写入文件的历史条目数 |
| `HISTFILE` | `~/.zsh_history` | 历史文件路径 |

历史选项：`share_history`（多终端共享）、`hist_ignore_all_dups`（自动去重）、`hist_reduce_blanks`（删除多余空格）、`hist_verify`（展开后确认再执行）、`extended_history`（记录时间戳）。

**别名**:

所有别名都有守卫检查——只在目标命令存在时才定义。部分安装（例如没装 cli-tools）时别名不会出现，不会报错。

| 别名 | 展开为 | 功能 |
|---|---|---|
| `ls` | `eza --icons --group-directories-first` | 彩色列表 + 图标 |
| `ll` | `eza -l --icons --git --group-directories-first` | 长格式 + Git 状态 |
| `la` | `eza -la --icons --git --group-directories-first` | 长格式含隐藏文件 |
| `lt` | `eza --tree --level=2 --icons` | 树形视图（2 层深度） |
| `cat` | `bat --paging=never` | 语法高亮文件查看 |

**提示**:

- 需要原始 `cat`（例如处理二进制文件）: `command cat` 或 `\cat`
- 需要原始 `ls`: `command ls` 或 `\ls`
- `auto_cd` 已启用——直接输入目录名即可进入，无需 `cd`（例如输入 `..` 代替 `cd ..`，输入 `~/projects` 代替 `cd ~/projects`）
- 虽然 atuin 接管了交互式历史搜索，`~/.zsh_history` 仍然正常写入，作为备份

**配置文件位置**:
- `~/.zshrc` 中的 `zsh-config` block

---

### sheldon （插件管理器）

**是什么**: [sheldon](https://github.com/rossmacarthur/sheldon) 是一个用 Rust 编写的 zsh 插件管理器，通过声明式 TOML 配置管理插件。

**为什么选它**: 启动速度快（Rust 实现）；配置简洁（单文件 TOML）；跨平台一致（通过 cargo 安装，不依赖系统包管理器）。

**已安装插件**:

| 插件 | 作用 |
|---|---|
| zsh-completions | 额外的补全定义（数百个命令的 tab 补全） |
| fzf-tab | 用 fzf 替代默认 tab 补全菜单（模糊搜索补全项） |
| zsh-safe-rm | `rm` 命令改为移至回收站，防止误删 |
| zsh-autosuggestions | 根据历史记录自动建议命令（灰色文字，按 → 接受） |
| zsh-syntax-highlighting | 输入时实时语法高亮（正确命令绿色，错误红色） |

**常用命令**:

```bash
# 查看当前插件列表
sheldon list

# 更新所有插件到最新版本
sheldon lock --update

# 插件配置文件
cat ~/.config/sheldon/plugins.toml
```

**配置文件位置**:
- `~/.config/sheldon/plugins.toml` — 插件声明
- `~/.local/share/sheldon/` — 插件下载缓存
- `~/.zshrc` 中的 `sheldon` block — `eval "$(sheldon source)"`（`compinit` 在 `plugins.toml` 中按序内联执行）

---

### atuin （历史搜索）

**是什么**: [atuin](https://github.com/atuinsh/atuin) 用 SQLite 数据库替代 zsh 的纯文本历史文件，提供全屏模糊搜索界面。

**为什么选它**: 搜索速度极快（SQLite 索引）；全屏 UI 比单行补全更直观；支持按目录、会话、时间过滤；可选同步（本项目默认关闭同步，纯本地使用）。

**常用操作**:

| 快捷键 | 动作 |
|---|---|
| `Ctrl+R` | 打开全屏历史搜索 |

在搜索界面中：

```
# 输入关键词即可模糊匹配历史命令
# Tab 选择，Enter 执行
# Esc 退出
```

```bash
# 搜索包含 "docker" 的历史命令
atuin search docker

# 查看统计信息
atuin stats
```

**配置文件位置**:
- `~/.config/atuin/config.toml` — 配置（每次运行都会覆盖，以保持配置同步）
- `~/.local/share/atuin/` — SQLite 历史数据库

---

### starship （提示符）

**是什么**: [starship](https://starship.rs/) 是用 Rust 编写的跨 shell 提示符，显示当前目录、Git 分支状态、编程语言版本等上下文信息。

**为什么选它**: 极快的渲染速度（Rust 实现）；信息密度高（只在相关时显示模块）。

**配置来源**: 本仓库不为它写任何配置。Starship 的内置默认配色本身就只用 ANSI 0–15 号色，因此提示符直接继承终端当前的调色板，随终端亮/暗切换而变，无需探测。

提示符会自动显示：
- 当前目录
- Git 分支 + 状态（modified/staged/untracked 等）
- 当前语言版本（进入含 `Cargo.toml` 的目录显示 Rust 版本，含 `go.mod` 显示 Go 版本，等等）
- 命令执行时间（超过 2 秒时显示）
- 上一条命令的退出状态

**配置文件位置**:
- `~/.zshrc` 中的 `starship` block — `eval "$(starship init zsh)"`
- 不生成 `~/.config/starship.toml`。若你自行创建该文件，本仓库既不覆盖也不删除；其中建议使用 `green` / `purple` / `bright-black` 这类 ANSI 色名而非 hex 色值，以保持跟随终端主题。

---

## 2. 模糊搜索与导航

### fzf （模糊搜索）

**是什么**: [fzf](https://github.com/junegunn/fzf) 是一个通用的命令行模糊搜索工具。它能对任何文本列表进行交互式过滤，并与 shell 深度集成。

**为什么选它**: 业界标准的模糊搜索工具；与 fd/bat/eza/ripgrep 完美配合；快捷键绑定开箱即用。

**核心快捷键**:

| 快捷键 | 功能 | 预览 |
|---|---|---|
| `Ctrl+T` | 模糊搜索文件，选中后插入路径到命令行 | bat 语法高亮预览 |
| `Alt+C` | 模糊搜索目录，选中后直接 cd 进入 | eza 树形目录预览 |
| `Ctrl+G` | 交互式 ripgrep 内容搜索，Enter 在 nvim 中打开对应行 | bat 高亮预览匹配行 |

`Ctrl+R`（历史搜索）由 atuin 接管，fzf 不处理。

**使用示例**:

```bash
# Ctrl+T: 搜索文件
vim <Ctrl+T>
# 输入文件名片段，fzf 模糊匹配，选中后自动填入路径

# Alt+C: 跳转目录
<Alt+C>
# 输入目录名片段，选中后立即 cd 进入

# Ctrl+G: 搜索文件内容
<Ctrl+G>
# 输入搜索词，ripgrep 实时搜索所有文件内容
# Enter 选中后，在 nvim 中打开文件并跳到匹配行

# 管道模式: 对任意列表进行模糊过滤
ps aux | fzf
cat /etc/hosts | fzf
git log --oneline | fzf
```

**搜索源**: 所有文件搜索使用 fd（而非默认的 find），自动遵守 `.gitignore`，包含隐藏文件，排除 `.git` 目录。

**配置文件位置**:
- `~/.config/dotfiles/fzf.zsh` — fzf 完整配置（环境变量 + Ctrl+G 组件）
- `~/.zshrc` 中的 `fzf` block — source fzf.zsh

---

### zoxide （智能目录跳转）

**是什么**: [zoxide](https://github.com/ajeetdsouza/zoxide) 是一个学习你访问频率的 `cd` 替代工具。它记录你去过的目录，之后只需输入目录名的片段就能跳转。

**为什么选它**: 比 `cd` 快得多（不需要输入完整路径）；比 autojump/z.sh 更快（Rust 实现）；数据库持久化，重启不丢失。

**常用命令**:

```bash
# z: 跳转到最匹配的目录
z dotfiles        # 跳转到包含 "dotfiles" 的最常访问目录
z proj rust       # 跳转到同时匹配 "proj" 和 "rust" 的目录

# zi: 交互式选择（使用 fzf 界面）
zi                # 列出所有记录的目录，fzf 模糊选择

# 正常的 cd 依然可用
cd /tmp           # 同时会被 zoxide 记录
```

**工作原理**: zoxide 维护一个数据库，记录每个目录的访问频率和最近访问时间。`z` 命令使用 "frecency"（频率 + 最近）算法排序候选项。使用越多，跳转越精准。

**配置文件位置**:
- `~/.local/share/zoxide/db.zo` — 目录数据库（自动维护，持久化）
- `~/.zshrc` 中的 `zoxide` block — `eval "$(zoxide init zsh)"`

---

## 3. 现代 CLI 工具

本项目用现代 Rust 工具替代传统 Unix 命令。这些工具更快、输出更美观、默认行为更合理。

### bat （cat 替代）

**是什么**: [bat](https://github.com/sharkdp/bat) 是带语法高亮和 Git 集成的 `cat` 替代品。

**为什么选它**: 自动语法高亮（支持数百种语言）；显示行号；标记 Git 修改行；内置 Catppuccin Mocha / Latte 主题，随终端亮暗自动切换。

**常用命令**:

```bash
# 查看文件（自动语法高亮 + 行号）
bat main.rs
bat config.toml

# 显示纯文本（无行号无装饰，用于管道）
bat --plain file.txt
bat -p file.txt

# 显示不可打印字符
bat --show-all file.txt

# 指定语言（当文件没有扩展名时）
bat --language json < api-response

# 对比两个文件的差异
bat --diff file1.txt file2.txt
```

**配置文件位置**:
- `~/.config/bat/config` — 设置 `--theme-dark="Catppuccin Mocha"` 与 `--theme-light="Catppuccin Latte"`；不写 `--theme` 行，让 bat 默认的 `auto` 通过 OSC 11 询问终端后二选一

---

### eza （ls 替代）

**是什么**: [eza](https://github.com/eza-community/eza) 是现代化的 `ls` 替代品，支持 Git 状态显示、文件图标、树形视图。

**为什么选它**: 默认彩色输出；Git 状态一目了然（M/N/I 标记）；Nerd Font 图标；树形视图内置。

**常用命令**:

```bash
# 基本列表（彩色 + 图标）
eza

# 长格式（类似 ls -la）
eza -la

# 显示 Git 状态
eza -la --git

# 树形视图
eza --tree
eza --tree --level=2

# 按修改时间排序（最新的在前）
eza -la --sort=modified

# 只显示目录
eza -D
```

---

### ripgrep / rg （grep 替代）

**是什么**: [ripgrep](https://github.com/BurntSushi/ripgrep) 是极快的文件内容搜索工具，默认递归搜索、遵守 `.gitignore`。

**为什么选它**: 比 grep 快一个数量级；自动跳过 `.git`、`node_modules` 等目录；支持正则；输出带颜色和行号。

**常用命令**:

```bash
# 递归搜索当前目录下所有文件
rg "TODO"
rg "fn main"

# 指定文件类型
rg "import" --type rust
rg "SELECT" --type sql
rg "class" -t py

# 忽略大小写
rg -i "error"

# 只显示文件名
rg -l "TODO"

# 显示上下文（前后各 3 行）
rg -C 3 "panic"

# 正则搜索
rg "fn \w+\(" --type rust

# 搜索隐藏文件和被 gitignore 的文件
rg --hidden --no-ignore "SECRET"

# 替换（预览，不实际修改文件）
rg "old_name" --replace "new_name"
```

---

### fd （find 替代）

**是什么**: [fd](https://github.com/sharkdp/fd) 是更友好的 `find` 替代品，语法简单、速度快、默认遵守 `.gitignore`。

**为什么选它**: 语法直观（不需要 `-name`、`-type` 等繁琐选项）；自动彩色输出；尊重 `.gitignore`；作为 fzf 的搜索后端使用。

**常用命令**:

```bash
# 按名称搜索文件（模糊匹配）
fd main
fd "\.rs$"

# 指定类型
fd -t f "config"     # 只搜文件
fd -t d "src"        # 只搜目录

# 指定扩展名
fd -e py
fd -e rs -e toml

# 搜索隐藏文件
fd --hidden "\.env"

# 执行命令（类似 find -exec）
fd -e jpg -x convert {} {.}.png

# 排除目录
fd --exclude node_modules "index"
```

---

### jq （JSON 处理器）

**是什么**: [jq](https://github.com/jqlang/jq) 是命令行 JSON 处理器，类似于 JSON 的 `sed`/`awk`。

**为什么选它**: 处理 API 响应、配置文件的标准工具；表达式语言强大；管道友好。

**常用命令**:

```bash
# 格式化 JSON
echo '{"name":"test","value":42}' | jq '.'

# 提取字段
curl -s https://api.github.com/users/octocat | jq '.login, .id'

# 提取数组元素
echo '[1,2,3]' | jq '.[0]'

# 过滤数组
cat data.json | jq '.items[] | select(.status == "active")'

# 构造新对象
cat users.json | jq '.[] | {name: .login, url: .html_url}'

# 获取数组长度
cat list.json | jq '. | length'
```

---

### tldr （命令速查）

**是什么**: [tealdeer](https://github.com/dbrgn/tealdeer) 是 tldr-pages 的 Rust 客户端，为常用命令提供简洁的用法示例（比 man page 实用得多）。

**为什么选它**: 几秒内找到命令用法；Rust 实现启动快；离线可用（本地缓存）。

**常用命令**:

```bash
# 查看命令用法
tldr tar
tldr git-rebase
tldr docker-compose

# 更新本地缓存
tldr --update

# 列出所有可用页面
tldr --list
```

---

### ast-grep （结构化搜索替换）

**是什么**: [ast-grep](https://ast-grep.github.io/) 是基于语法树（AST）的搜索替换工具。与 ripgrep 的纯文本匹配不同，它理解代码结构——知道什么是函数名、参数、变量。

**为什么选它**: 重构时精确匹配代码模式，不会误匹配注释或字符串里的内容；在 nvim 中通过 grug-far 插件（`<leader>sr`）使用，且已设为**默认**搜索引擎（在 grug-far 窗口内按 `<localleader>e`（`<localleader>` 默认是 `\`）可循环切换引擎：ripgrep / astgrep / astgrep-rules）。注意 ast-grep 不支持 grug-far 的 Sync 系列操作（`\s`、`\l` 等）——需要用 Sync 时切回 ripgrep。

**常用命令**:

```bash
# 搜索所有 fmt.Println 调用
ast-grep -p 'fmt.Println($$$)' -l go

# 把 fmt.Println(x) 替换为 log.Info(x)
ast-grep -p 'fmt.Println($ARG)' -r 'log.Info($ARG)' -l go

# 在 nvim 中使用：<leader>sr 打开 grug-far（默认引擎已是 ast-grep）
```

---

## 4. Git 与版本控制

### delta (diff pager)

**是什么**: [delta](https://github.com/dandavison/delta) 是 Git 的语法高亮 diff 查看器，替代默认的 less pager。

**为什么选它**: 语法高亮（diff 内容按语言着色）；行号显示；moved-code 检测（区分"代码移动"和"代码修改"）；与 Git 无缝集成（设置为 core.pager 后自动生效）。

安装后所有 git diff 输出自动使用 delta，无需额外操作：

```bash
# 以下命令自动使用 delta 渲染
git diff
git show
git log -p
git stash show -p
```

**配置**（写入 `~/.gitconfig`）:
- `core.pager = delta`
- `interactive.diffFilter = delta --color-only`
- `delta.navigate = true` — 按 `n`/`N` 跳转 diff hunk
- `delta.dark = true`

---

### lazygit (Git TUI)

**是什么**: [lazygit](https://github.com/jesseduffield/lazygit) 是终端中的 Git 图形界面，用键盘操作完成 stage、commit、push、rebase 等全部 Git 工作流。

**为什么选它**: 比纯命令行效率更高（批量 stage 文件、交互式 rebase、冲突解决）；自带亮/暗主题并随终端实时切换；Nerd Font 图标。

**启动**:

```bash
lazygit
```

**核心操作**:

| 面板 | 快捷键 | 动作 |
|---|---|---|
| Files | `空格` | stage/unstage 文件 |
| Files | `a` | stage all |
| Files | `c` | commit |
| Files | `p` | push |
| Files | `P` | pull |
| Commits | `s` | squash |
| Commits | `r` | reword |
| Branches | `n` | new branch |
| Branches | `空格` | checkout |
| 全局 | `?` | 查看所有快捷键 |
| 全局 | `q` | 退出 |

**配置文件位置**:
- `$(lazygit --print-config-dir)/config.yml` — Nerd Font 图标、`gui.colorScheme`、delta diff renderer。macOS 为 `~/Library/Application Support/lazygit/config.yml`，Linux 为 `~/.config/lazygit/config.yml`
- 自 0.66.0 起 lazygit 自行探测终端背景并实时切换配色，因此不覆写任何主题；diff renderer 中的 `{{colorScheme}}` 会把同一判断传给 delta

---

### SSH Commit Signing

**是什么**: 使用 SSH 密钥对 Git commit 和 tag 进行签名。GitHub 会在签名的 commit 旁显示 "Verified" 徽章。

**为什么用 SSH 而不是 GPG**: macOS 上 SSH 密钥已经存在（本项目自动生成）；配置更简单；GitHub 原生支持。

自动配置（git >= 2.34）：
- `commit.gpgsign = true` — 所有 commit 自动签名
- `tag.gpgsign = true` — 所有 tag 自动签名
- `gpg.format = ssh` — 使用 SSH 格式
- macOS：`user.signingkey = ~/.ssh/id_ed25519.pub`
- Linux：`user.signingkey = ~/.config/dotfiles/git-signing.pub`

Linux 安装时会从转发 agent 复制签名公钥。恰好一把 ed25519 就自动保存；
有多把时列出指纹供选择，没有 TTY 则安装失败。若 `git-signing.pub` 已存在，
安装只打 warning 并保留原文件。签名始终开启；公钥还没拷下来，或 agent
里没有对应私钥时，`git commit` 会失败。

macOS 上，只有本地公钥已经登记到 GitHub 后，才会把 GitHub HTTPS 改写成
SSH。Linux 保持 HTTPS：这台机器没有本地 GitHub 私钥，只有当前登录会话转发
了 macOS agent 时才能走 SSH。

签名密钥在 macOS 的 ssh 模块安装时上传到 GitHub（与认证密钥分开管理）。查看：

```bash
gh ssh-key list
# 输出中 type 为 "signing" 的就是签名密钥
```

---

### 全局 gitignore

位于 `~/.config/git/ignore`，自动忽略所有仓库中的 OS/编辑器临时文件：

- macOS: `.DS_Store`, `._*`, `.Spotlight-V100` 等
- Linux: `*~`, `.directory`
- Vim/Neovim: `*.swp`, `*.swo`, `Session.vim`, `tags`
- JetBrains: `.idea/`
- VS Code: `.vscode/`, `*.code-workspace`

---

### fsmonitor（按仓库启用的性能优化）

**是什么**: Git 的文件系统监控功能。利用操作系统的文件事件机制追踪变更文件，让 `git status` 只需检查有变动的文件，无需遍历整棵工作树。在大仓库（如 Linux 内核 8 万文件）上能将 `git status` 从数秒降至数十毫秒。

**平台支持：**

| 平台 | 方式 | 状态 |
|------|------|------|
| macOS | 内置 daemon（FSEvents） | 开箱即用 |
| Windows | 内置 daemon（ReadDirectoryChangesW） | 开箱即用 |
| Linux | 内置 daemon | **不支持**（大多数发行版） |
| Linux | Watchman + hook（见下文） | 需手动配置 |

**本项目不全局启用**。原因：在 macOS/Windows 上每个 daemon 占约 12 线程、5 MB 内存且永不退出。如果全局开启，Neovim lazy.nvim 同步 40+ 插件时会产生 40+ 个空闲 daemon。经过数小时不活动后，macOS 会压缩（memory compression）甚至换出（swap out）这些进程的页面。下次 `git status` 查询时需要解压/换入页面才能响应，延迟可能超过 Starship 的 500ms 超时阈值，导致终端启动时出现 `Executing command "/usr/bin/git" timed out` 警告。

**适合启用的场景**:

- 跟踪文件数 > 10k 的大仓库，且 `git status` 明显缓慢
- 正在活跃开发的仓库（不是只读克隆或插件目录）

**macOS 启用方式（内置 daemon）：**

```bash
# 在特定大仓库中启用
git -C /path/to/large-repo config core.fsmonitor true

# 检查 daemon 是否运行
git -C /path/to/large-repo fsmonitor--daemon status

# 停止某个仓库的 daemon
git -C /path/to/large-repo fsmonitor--daemon stop

# 杀掉所有 daemon（全系统清理）
pkill -f 'fsmonitor--daemon'
```

**Linux 启用方式（Watchman + hook）：**

Linux 上内置的 `fsmonitor--daemon` 不可用（会报 `not supported on this platform`）。
替代方案是使用 [Facebook Watchman](https://facebook.github.io/watchman/) 配合 Git
自带的示例钩子脚本（`fsmonitor-watchman.sample`，位于 `.git/hooks/`）：

```bash
# 1. 安装 Watchman — 参见 https://facebook.github.io/watchman/docs/install
#    Fedora/RHEL: dnf install watchman
#    Ubuntu/Debian: 从 GitHub Releases 安装或源码编译

# 2. 在仓库中激活 hook
cd /path/to/large-repo
cp .git/hooks/fsmonitor-watchman.sample .git/hooks/query-watchman
git config core.fsmonitor .git/hooks/query-watchman

# 3. 验证 Watchman 正在监控
watchman watch-list
```

> 该 hook 是一个 Perl 脚本（依赖 `JSON::PP` 或 `JSON::XS`），通过查询 Watchman
> daemon 获取自上次 token 以来变更的文件，提供与内置 daemon 相同的加速效果，
> 无需内核层面的特殊支持。

**不适合启用的场景**:

- 小仓库（< 1k 文件）— `git status` 本身已足够快
- 只读克隆（包管理器插件、vendor 依赖）
- 不常操作的仓库

**参考链接：**

- [git-config: core.fsmonitor](https://git-scm.com/docs/git-config#Documentation/git-config.txt-corefsmonitor)
- [githooks: fsmonitor-watchman](https://git-scm.com/docs/githooks#_fsmonitor_watchman)
- [Facebook Watchman](https://facebook.github.io/watchman/)

---

### 工作流默认值

以下配置写入 `~/.gitconfig`，优化日常 Git 工作流：

| 配置项 | 值 | 效果 |
|---|---|---|
| `init.defaultBranch` | `main` | 新仓库默认分支名为 main |
| `pull.rebase` | `true` | `git pull` 使用 rebase 而非 merge（保持线性历史） |
| `rebase.autoStash` | `true` | rebase 前自动 stash 未提交更改，完成后 pop |
| `push.autoSetupRemote` | `true` | 首次 push 新分支时自动设置 upstream（不需要 `-u origin branch`） |
| `rerere.enabled` | `true` | 记住冲突解决方式，下次遇到相同冲突自动应用 |
| `merge.conflictstyle` | `zdiff3` | 冲突标记中显示 base 版本（更容易理解冲突） |
| `diff.algorithm` | `histogram` | 更可读的 diff 输出（比默认 myers 算法更准确） |
| `diff.colorMoved` | `default` | 用不同颜色区分"代码移动"和"代码修改" |
| `core.editor` | `nvim` | 默认编辑器为 Neovim |

---

## 5. 编程语言

### Rust

**是什么**: [Rust](https://www.rust-lang.org/) 系统编程语言工具链，通过 rustup 管理。

**为什么安装**: 本项目的多个工具（sheldon、atuin、bat、eza、ripgrep、fd、delta、tealdeer）都通过 `cargo install` 安装。Rust 工具链是整个环境的基础依赖。

**安装方式**: 通过 rustup 官方安装器（`https://sh.rustup.rs`）。

**常用命令**:

```bash
# 查看已安装的工具链
rustup show

# 更新 Rust 到最新稳定版
rustup update

# 查看已安装的 cargo 工具
cargo install --list

# 安装新的 Rust CLI 工具
cargo install <crate-name>

# 创建新项目
cargo new my-project
cargo init
```

**二进制位置**: `~/.cargo/bin/`（已加入 PATH）

**配置文件位置**:
- `~/.rustup/` — rustup 数据（工具链）
- `~/.cargo/` — cargo 数据（注册表缓存、已安装二进制）
- `~/.zshenv` 中的 `rust` block — `. "${HOME}/.cargo/env"`

> **注意**: 仅支持通过官方安装器（`https://sh.rustup.rs`，会生成 `~/.cargo/env`）安装的 `rustup`。不支持通过 Homebrew 或系统包管理器安装的 `rustup`（如 `brew install rustup`）——运行 `./install.sh` 前请先卸载（如 `brew uninstall rustup`）。

---

### Go

**是什么**: [Go](https://go.dev/) 编程语言工具链，由 Google 开发，适合构建网络服务和 CLI 工具。

**为什么安装**: lazygit 通过 `go install` 安装；Go 也是后端开发的常用语言。

**安装方式**: 从 go.dev 下载官方 tarball，解压到 `/usr/local/go`。版本自动检测最新稳定版。

**常用命令**:

```bash
# 查看版本
go version

# 安装 Go 编写的工具
go install github.com/jesseduffield/lazygit@latest
go install golang.org/x/tools/gopls@latest

# 创建新模块
go mod init github.com/user/project

# 运行
go run main.go

# 构建
go build -o myapp .
```

**二进制位置**:
- Go 本身: `/usr/local/go/bin/go`
- `go install` 安装的工具: `~/go/bin/`

**配置文件位置**:
- `~/.zshenv` 中的 `golang` block — PATH 配置

---

### Python

**是什么**: Python 3 运行时 + pip 包管理器 + venv 虚拟环境 + pipx（隔离安装 CLI 工具）。

**为什么安装**: Python 是脚本编写、数据分析、Web 开发的基础语言。pipx 提供了安全安装全局 CLI 工具的方式（每个工具独立虚拟环境，不污染系统 Python）。

**常用命令**:

```bash
# pipx: 安装全局 CLI 工具（隔离环境，推荐方式）
pipx install httpie
pipx install ruff
pipx install black
pipx list           # 查看已安装工具
pipx upgrade-all    # 更新所有工具

# venv: 项目虚拟环境（项目依赖隔离）
python -m venv .venv
source .venv/bin/activate
pip install flask requests
deactivate

# pip: 包管理
pip install --user <package>   # 用户级安装（非项目）
pip list                       # 查看已安装包
```

**二进制位置**: `~/.local/bin/`（pipx 安装的工具 + pip --user 的二进制）

**配置文件位置**:
- `~/.zshenv` 中的 `python` block — `export PATH="${HOME}/.local/bin:${PATH}"`
- `~/.local/share/pipx/venvs/` — pipx 的隔离虚拟环境

---

### Node.js (fnm)

**是什么**: [fnm](https://github.com/Schniz/fnm)（Fast Node Manager）管理的 Node.js 运行时。fnm 是一个 Rust 编写的 Node.js 版本管理器，支持安装、切换和自动选择项目所需的 Node 版本。

**为什么选它**: Rust 实现速度快；支持 `.node-version` 和 `.nvmrc` 文件自动切换版本；用户空间安装，无需 sudo。

**安装内容**:

- `fnm` — Node.js 版本管理器
- `node` — JavaScript 运行时（默认安装 LTS 版本）
- `npm` — 包管理器（随 Node.js 附带）

**常用命令**:

```bash
# 安装最新 LTS 版本
fnm install --lts

# 安装特定版本
fnm install 20

# 切换到指定版本
fnm use 20

# 设置默认版本
fnm default 22

# 项目级版本固定（进入目录时自动切换）
echo "22" > .node-version

# 查看当前版本
node -v
npm -v

# 列出已安装版本
fnm list
```

**自动切换原理**: `~/.zshenv` 中的 shell block 包含 `--use-on-cd` 参数，当你进入包含 `.node-version` 或 `.nvmrc` 文件的目录时，fnm 会自动切换到对应版本。

**二进制位置**:
- fnm: `~/.cargo/bin/fnm`
- Node 版本和全局包: `~/.local/share/fnm/`

**配置文件位置**:
- `~/.zshenv` 中的 `nodejs` block — `eval "$(fnm env --use-on-cd)"`

---

## 6. 终端与编辑器

### Rex （终端模拟器，仅 macOS）

**是什么**: [Rex](https://www.superlogical.com/rex) 是带内置 multiplexer 的 macOS 终端模拟器。本模块安装 Homebrew cask `rex-app`，并写入标量 UserDefaults。

**为什么选它**: 原生终端基于 libghostty（与 Ghostty 同一套核心），并内置强大的 multiplexer；session 跑在 Rex server 上，断开或重启后 pane 与历史仍可恢复；`rex` CLI 与内置 agent skill 让脚本和 coding agent 能通过正式 API 开 pane、输入命令、读取屏幕。

**已配置**:
- 字体: JetBrainsMono Nerd Font Mono, 大小 13.5
- 光标: `bar`
- Option 键: 发送 Alt（`actsAsAlt`），对应 Ghostty 的 `macos-option-as-alt`

Catppuccin Mocha / Latte 不在 Rex 内置主题中，需要手动导入一次，并分别指定到暗色 / 亮色主题槽。步骤见 [`docs/modules/rex.md`](modules/rex.md)。

若机器上已有 DMG 安装的 `/Applications/Rex.app`、且尚未安装 `rex-app` cask，本模块会跳过 cask 安装并给出警告，但仍写入上述 defaults。一次性迁到 cask 的步骤见模块文档。

安装后请重启 Rex，使 defaults 生效。

**配置位置**:
- UserDefaults domain `com.superlogical.rex`

---

### 终端复用

**终端复用**由 Rex 内置的 multiplexer 承担。本 repo 管理 Rex 的安装与上一节所述标量 defaults；session、window 与 pane 的用法见其官方文档。

---

### Neovim （编辑器）

**是什么**: [Neovim](https://neovim.io/) 是 Vim 的现代分支，使用 [LazyVim](https://www.lazyvim.org/) 发行版配置，提供 IDE 级别的编辑体验。

**为什么选它**: 启动极快；Lua 配置灵活；LSP 原生支持；LazyVim 开箱即用。

**LazyVim 配置**: 使用 `yangxingwu/neovim-lua-config` 仓库。首次启动后 Mason LSP 服务器会在后台自动安装（约 10-20 秒）。

**常用操作**:

```bash
# 打开文件
nvim file.rs

# 打开目录（文件树）
nvim .
```

LazyVim 核心快捷键（Leader 键 = 空格）:

| 快捷键 | 动作 |
|---|---|
| `空格 空格` | 搜索文件（fzf） |
| `空格 f f` | 查找文件 |
| `空格 f g` | 全局搜索文本 (grep) |
| `空格 e` | 文件资源管理器 |
| `空格 b d` | 关闭当前 buffer |
| `空格 l` | Lazy 插件管理器 |
| `g d` | 跳转到定义 |
| `g r` | 查找引用 |
| `K` | 显示悬浮文档 |
| `空格 c a` | 代码操作 |
| `空格 c f` | 格式化代码 |

**配置文件位置**:
- `~/.config/nvim/` — Lua 配置仓库
- `~/.local/share/nvim/` — 插件数据（lazy.nvim 下载）
- `~/.local/state/nvim/` — 状态（undo 历史）
- `~/.cache/nvim/` — 缓存（treesitter 编译产物）

---

## 7. SSH

### 密钥管理

私钥只放在 macOS 上。安装时如果 `~/.ssh/id_ed25519` 不存在，会生成带密码的
ed25519 密钥对，把密码存进 Keychain，并把公钥上传到 GitHub（认证 + commit
签名）。若已有空密码钥匙，下一次交互式 `./install.sh --only ssh,git` 会要求补上密码。

Linux 不生成密钥，也不启动本地 agent。SSH 和 git 使用从 macOS 转发来的
agent。若旧安装在 Linux 上留下了 `~/.ssh/id_ed25519`，请自行删除，避免
OpenSSH 继续使用这把本地钥匙。

macOS 上会配置：
- `~/.ssh/id_ed25519` — 私钥（不存在则生成，必须设密码）
- `~/.ssh/id_ed25519.pub` — 公钥（上传到 GitHub）
- 密钥注释格式: `user@hostname-YYYYMMDD`
- `~/.config/dotfiles/ssh-agent.sh` — 登录时从 Keychain 加载密钥

安装提示会写可以用 `openssl rand -base64 32` 生成密码。先保存，再粘贴给
`ssh-keygen`。

### 连接复用 (ControlMaster)

已配置 SSH 连接复用，首次连接后后续连接复用同一 TCP 连接，大幅加快速度：

```
ControlMaster auto
ControlPath ~/.ssh/sockets/%r@%h-%p
ControlPersist 10m
```

效果：首次 SSH 连接后，10 分钟内对同一主机的后续连接（包括 git push/pull、scp）瞬间完成，无需重新认证。

这些默认值由 `~/.ssh/config` 末尾的受管理块加载。请把 Host 条目写在该块上方。追加到文件末尾的 Host 条目无法覆盖 defaults。

macOS 的 defaults 还会写入 `IdentityFile`、`IdentitiesOnly`、`AddKeysToAgent`、`UseKeychain`。Linux 不写 `IdentitiesOnly`，否则 OpenSSH 只会使用磁盘上的 identity 文件，转发 agent 里的钥匙不会被拿去认证。Linux 也不写 `IdentityFile`，因为这台机器不持有 `~/.ssh/id_ed25519`。`UseKeychain` 是 Apple 专用选项，Linux 上不会写入。

### Agent 转发到 Linux

安装器不会写入 `ForwardAgent`。安装结束后会打印提示；macOS 上受管理的 `~/.ssh/config` 块里也会再写一遍。请在 macOS 上为每台受信任的 Linux 开发机手动添加，并放在末尾受管理 Include 块上方：

```
Host my-linux-dev
    HostName 192.168.1.100
    User yourname
    ForwardAgent yes
```

然后 SSH 进去，用 `ssh-add -l` 确认。若刚改过 Host 块，先断开已复用的 master 连接（`ControlPersist` 会保留 10 分钟）。再在 Linux 上运行 `./install.sh --only ssh,git`，以便复制签名公钥。之后 commit 仍需要转发 agent，但不必再装一次，除非 Mac 更换了钥匙。

### sshpass wrapper

`ssh` 命令已被 shell 函数包装。如果 `~/.ssh/passwords/<hostname>` 文件存在，会自动使用 sshpass 传递密码，实现免交互登录。

```bash
# 为主机设置密码登录
echo "my-password" > ~/.ssh/passwords/server1.example.com
chmod 600 ~/.ssh/passwords/server1.example.com

# 之后直接 ssh 即可，密码自动填入
ssh server1.example.com
```

无密码文件时，`ssh` 行为不变（使用密钥或交互式密码提示）。

### 配置文件位置

| 路径 | 用途 |
|---|---|
| `~/.ssh/id_ed25519` | 私钥（macOS） |
| `~/.ssh/id_ed25519.pub` | 公钥（macOS） |
| `~/.ssh/config` | SSH 客户端配置（末尾受管理块加载 defaults；Host 写在该块上方） |
| `~/.ssh/config.d/dotfiles-defaults` | 受管理的默认配置 |
| `~/.ssh/passwords/` | 主机密码文件目录 |
| `~/.ssh/sockets/` | 连接复用 socket 文件目录 |
| `~/.config/dotfiles/ssh-wrapper.sh` | ssh() wrapper 函数 |
| `~/.config/dotfiles/ssh-agent.sh` | macOS Keychain agent 加载脚本 |

---

## 8. 主题

配色不再锁定在某一个暗色 flavor，而是跟随终端的亮/暗外观。调色板仍是
Catppuccin：终端为暗色时用 **Mocha**，为亮色时用 **Latte**。

要回答「当前背景是暗还是亮」，正确的提问对象是**终端模拟器**，不是操作系统。
命令行程序向 stdout 写一段转义序列 `OSC 11` 发问，终端把答案从 stdin 送回。
这些只是字节，因此问题能原样穿过 SSH，由**你眼前那台机器**上的终端回答，而不是
命令恰好运行在的那台服务器。若改问操作系统，一旦 SSH 到别处答案必然是错的。

按程序生命周期分三种机制：

| 机制 | 工具 | 原理 |
|---|---|---|
| 每次运行探测（`OSC 11`） | bat、delta | 短生命周期命令启动时问一次，于是每次运行都反映当前外观 |
| 订阅变化（DEC Mode 2031 + `OSC 11`） | lazygit（>= 0.66）、nvim | 常驻 TUI 请终端在变化时通知自己，收到后原地重绘 |
| 不探测，只输出 ANSI 0–15 | fzf、starship | 只发送颜色**索引**，具体颜色由终端调色板决定 |

第三种不是降级。两个项目的维护者都认为这才是更好的默认值
（[fzf#4489](https://github.com/junegunn/fzf/issues/4489)、
[starship#2388](https://github.com/starship/starship/issues/2388)），而且它能做到
探测方案做不到的事：scrollback 里的单元格存的本就是「颜色索引 4」而非某个 hex 值，
所以**切换外观时，已经打印出来的历史输出也会一起变色**。

| 工具 | 自适应方式 |
|---|---|
| Rex | 默认跟随系统外观；亮/暗主题槽需手动指定 Catppuccin Latte / Mocha |
| bat | `--theme-dark` / `--theme-light`，由默认的 `--theme=auto` 经 OSC 11 探测后选择 |
| delta | `[delta "dark"]` / `[delta "light"]` 两套语法主题，探测后选择（delta >= 0.24.0）|
| lazygit | 使用上游自带的亮/暗主题并实时切换（lazygit >= 0.66.0），并通过 `{{colorScheme}}` 把判断传给 delta |
| fzf | `--color=16`（上游 `Default16`），继承终端调色板 |
| starship | 上游默认配置，本身就是纯 ANSI 0–15 |

仓库不再克隆或拉取任何主题，因此没有「更新主题」这一步。唯一不会自动完成的是终端
本身：请把你的终端配成 Catppuccin Latte / Mocha 一亮一暗两套，并让它跟随系统外观。

---

## 9. 配置文件一览

### ~/.zshrc managed blocks

安装器通过 `core::ensure_block` 在 `~/.zshrc` 中插入受管理的代码块。每个 block 由注释标记分隔，可以安全地添加/删除/更新而不影响用户自己的配置。

| Block ID | 内容 |
|---|---|
| `homebrew` | Homebrew shellenv（仅 macOS） |
| `sheldon` | `eval "$(sheldon source)"`（含内联 `compinit`） |
| `fzf` | `source "${HOME}/.config/dotfiles/fzf.zsh"` |
| `zoxide` | `eval "$(zoxide init zsh)"` |
| `atuin` | atuin init zsh |
| `starship` | `eval "$(starship init zsh)"` |
| `ssh` | macOS：source ssh-agent.sh 与 ssh-wrapper.sh；Linux：只 source ssh-wrapper.sh |
| `zsh-config` | 环境变量、历史记录、选项、别名 |

### ~/.zshenv managed blocks

| Block ID | 内容 |
|---|---|
| `rust` | `. "${HOME}/.cargo/env"` |
| `golang` | Go PATH 配置 |
| `python` | `export PATH="${HOME}/.local/bin:${PATH}"` |
| `nodejs` | `eval "$(fnm env --use-on-cd)"` |

### ~/.config/ 文件

| 路径 | 模块 | 说明 |
|---|---|---|
| `~/.config/sheldon/plugins.toml` | sheldon | 插件声明 |
| `~/.config/atuin/config.toml` | atuin | atuin 配置（sync 关闭） |
| `~/.config/bat/config` | cli-tools | bat 亮/暗主题（Catppuccin Mocha / Latte） |
| `com.superlogical.rex`（UserDefaults） | rex | 字体、字号、光标（仅 macOS） |
| `$(lazygit --print-config-dir)/config.yml` | git | lazygit 配置（macOS 为 `~/Library/Application Support/lazygit/`） |
| `~/.config/git/ignore` | git | 全局 gitignore |
| `~/.config/nvim/` | nvim | Neovim 配置仓库 |
| `~/.config/dotfiles/fzf.zsh` | fzf | fzf 完整配置 |
| `~/.config/dotfiles/ssh-wrapper.sh` | ssh | ssh wrapper 函数 |
| `~/.config/dotfiles/ssh-agent.sh` | ssh | macOS Keychain agent 加载脚本 |
| `~/.config/dotfiles/git-signing.pub` | git | Linux 钉死的签名公钥 |

### ~/.gitconfig

由 git 模块写入，包含：identity、workflow defaults、delta integration、SSH signing、core.excludesFile。

### ~/.ssh/

| 路径 | 说明 |
|---|---|
| `~/.ssh/config` | 主机定义；末尾受管理块加载 defaults |
| `~/.ssh/config.d/dotfiles-defaults` | 受管理的 Host * 默认值 |
| `~/.ssh/id_ed25519` | 私钥（macOS） |
| `~/.ssh/id_ed25519.pub` | 公钥（macOS） |
| `~/.ssh/passwords/` | sshpass 密码文件 |
| `~/.ssh/sockets/` | ControlMaster socket |

---

## 10. 日常使用

### 更新环境

```bash
# 拉取最新配置并重新安装
cd ~/path/to/dotfiles
git pull
./install.sh
```

`install.sh` 是幂等的——可以安全地反复运行。它会：
- 跳过已安装的工具
- 更新配置文件到最新状态
- 重新同步 sheldon 插件和 Neovim 插件

### 选择性安装/跳过

```bash
# 只安装指定模块
./install.sh --only git,ssh,rust

# 跳过指定模块
./install.sh --skip nvim,rex

# 查看所有模块及安装状态
./install.sh --list
```

### 中国镜像 (`--mirror-cn`)

在中国大陆使用时，`--mirror-cn` 标志可为所有包源配置国内镜像，加速下载：

```bash
./install.sh --mirror-cn
```

配置的镜像包括：
- **Homebrew**: USTC 镜像（brew git remote + bottle 域名）
- **Rust**: rsproxy.cn（rustup 分发服务器 + cargo sparse 注册表）
- **Go**: golang.google.cn（tarball 下载）+ goproxy.cn（模块代理）
- **npm**: npmmirror.com（包注册表镜像）

详情参见项目 README。

### 卸载

```bash
# 卸载所有模块的配置（二进制保留）
./uninstall.sh

# 只卸载特定模块
./uninstall.sh --only nvim

# 跳过特定模块的卸载
./uninstall.sh --skip ssh,git
```

注意：`uninstall.sh` 只清理配置文件和 clone 的仓库，不删除通过包管理器/cargo/go 安装的二进制。

### 模块顺序

模块按依赖关系排列，顺序固定：

```
homebrew → font-jetbrains-mono-nerd-font → ssh → rust → golang → git →
cli-tools → python → nodejs → fzf → zoxide → sheldon → atuin →
starship → rex → nvim → zsh-config
```

`--only` 和 `--skip` 不改变执行顺序，只决定哪些模块参与运行。

### 常见问题

**Q: 更新后 shell 没有生效？**

```bash
# 重新加载 zsh 配置
exec zsh
```

**Q: 如何更新 cargo 安装的工具？**

```bash
# 更新单个工具
cargo install bat    # 重新编译到最新版

# 或者用 cargo-update (需要先安装)
cargo install cargo-update
cargo install-update -a
```

**Q: Neovim LSP 没有工作？**

首次打开 Neovim 时，Mason 会在后台自动安装 LSP 服务器（需要约 10-20 秒）。等待安装完成后重新打开文件即可。

```bash
# 在 nvim 中手动检查 Mason 状态
:Mason
```

**Q: fzf 的 Alt+C 在 macOS 默认终端不工作？**

macOS 默认终端不发送 Alt 键序列。Rex 模块会把 Option 键写成发送 Alt（`actsAsAlt`）。安装后请重启 Rex。也可使用 iTerm2（Preferences → Profiles → Keys → Option key → Esc+）。

**Q: 如何添加新的 SSH 密码文件？**

```bash
# 在 ~/.ssh/config 中配置用户名。把 Host 块写在文件末尾的受管理块上方，
# 不要追加到文件末尾，否则无法覆盖 defaults。
# Host myserver
#     HostName 192.168.1.100
#     User admin

# 创建密码文件
echo "the-password" > ~/.ssh/passwords/192.168.1.100
chmod 600 ~/.ssh/passwords/192.168.1.100

# 直接连接（密码自动填入）
ssh myserver
```
