# 主题自适应：跟随本地终端的亮/暗外观

日期：2026-12-16（2026-12-22 评审修订，2026-12-24 二次评审修订） 状态：已确认 — 待实施

## 问题

本 repo 中所有涉及主题的模块都写死了 Catppuccin 的某个暗色 flavor（Mocha，starship 是 Macchiato）。当操作系统切换到亮色外观时，终端背景变亮，而 bat、delta、fzf、starship 以及终端调色板本身仍停留在暗色，产生低对比度的不可读输出。

目标是让配色跟随用户**眼前那台机器**的外观。例如从 Mac 通过 SSH 登录一台 Linux 服务器时，这里说的「眼前那台机」是 Mac，不是远端服务器。

## 核心洞察：要问终端，不要问操作系统

直觉做法是查询本机操作系统：macOS 上用 `defaults read -g AppleInterfaceStyle`，Linux 上用 `darkman` 或 `org.freedesktop.appearance` portal。但这些 API 读的是**运行程序的那台机器**的配置。从 Mac 通过 SSH 登录 Linux 服务器后，程序跑在 Linux 上，读到的是 Linux 的外观设置——而那台机器通常根本没有「外观模式」这个概念，或者答的是某个与用户无关的默认值。用户盯着的是 Mac，问题却问错了人。`COLORFGBG` 环境变量同理：常见老方案，但数值陈旧、切换外观时不更新、跨终端不可靠。

正确的提问对象是**终端模拟器**——Rex、Ghostty 这类真正决定屏幕上是什么颜色、并握有「当前是亮还是暗」这一事实的程序。问题随之而来：命令行程序怎么和终端对话？它们之间没有 API、没有网络、没有共享内存。

---

**终端本质上是「假装成打字机的程序」。** 最早的计算机没有屏幕，用户面前是一台硬件终端——带键盘和打印机的机器，用串口线连到主机。主机只能发**字节**，终端把字节解释成动作：打印一个字母、换行、退格、移动打印头、响铃。现代终端模拟器完整保留了这套模型：它们不是「一个应用程序在画界面」，而是「一个忠实解释字节流的机器」。

**如何区分文本和命令。** 既然一切都是字节，就必须解决一个问题：这段字节是要显示的文本，还是命令？答案是用 `ESC` 字符（十六进制 `0x1B`，1970 年代定下的）作为命令前缀——字节是普通字符就画出来，字节以 `ESC` 开头就不画、当作指令执行。这称为**转义序列**（escape sequence）；「转义」的字面意思就是「我从文本模式切出去了，后面不是文本」。这是理解本节所有内容的基础：终端协议就是字节流，命令只是特殊格式的字节。

**`ESC` 后面的第一个字符决定命令属于哪一族。**

| 写法 | 名称 | 管什么 |
|---|---|---|
| `ESC [` | **CSI**（Control Sequence Introducer） | 光标、颜色、清屏等屏幕操作 |
| `ESC ]` | **OSC**（Operating System Command） | 窗口标题、剪贴板、颜色查询等交给终端本身办的事 |
| `ESC P` | DCS | 大块数据传输 |

OSC 叫「操作系统命令」是历史遗留命名——当年这些命令是发给终端背后那台机器去办的（改窗口标题、设置图标）。

**OSC 后面的数字只是编号。** `ESC ]` 之后跟一个数字，表示第几号命令，没有隐藏含义：

```
ESC ] 0 ; 标题   BEL     0 号：设置窗口标题
ESC ] 8 ;;; url  BEL     8 号：画超链接
ESC ] 10 ; ?     BEL    10 号：查询前景色
ESC ] 11 ; ?     BEL    11 号：查询背景色
ESC ] 52 ;c;数据  BEL    52 号：写入系统剪贴板
```

所以「**OSC 11**」就是「OSC 这一族里第 11 号命令」，11 号恰好被定义为「背景色」，仅此而已。（末尾的 `BEL` 是终止符，表示命令到此结束；也可用 `ESC \` 收尾。）

**一次完整交互长这样。** 执行 `printf '\033]11;?\007'; cat -v`，会看到：

```
^[]11;rgb:1e1e/1e1e/2e2e
```

即终端把「我的背景色是 `#1e1e2e`」写回了 stdin。注意这个**方向**：问题从 stdout 出去，答案从 stdin 回来，而且**伪装成好像是用户敲的键盘输入**。这解释了一类经典 bug——程序发问后如果没在读 stdin，答案就会混进输入流，变成屏幕上的乱码。

**「DEC 私有模式」同样是编号。** DEC（Digital Equipment Corporation）是制造 VT100 终端的公司，现代终端普遍在模仿 VT100 的行为，因此许多扩展至今挂着这个名字。标准命令不够用时，厂商会自行添加非标准开关，称为**私有模式**（private mode）——「私有」的含义是「不在公开标准里，由某家自定」。语法固定为 `ESC [ ?` + 数字 + `h`（打开）/ `l`（关闭）：

```
ESC [ ? 25   h     打开 25 号开关：显示光标
ESC [ ? 25   l     关闭 25 号开关：隐藏光标
ESC [ ? 1049 h     打开 1049 号开关：进入备用屏幕（vim 全屏靠它）
ESC [ ? 2031 h     打开 2031 号开关：订阅配色变化通知
```

`2031` 同样是随便挑的编号，由 Contour 终端在设计该协议时选定。

**术语：带内与带外。** 查询走的是与普通输出**同一条**字节流，这种设计称为**带内**（in-band）；相对地，走独立专用通道的称为**带外**（out-of-band）。终端协议选择带内，既是它能穿透 SSH 的原因，也是它必须小心处理 stdin 污染的原因。

**两套机制的分工。** 用一个类比：你在一间没有窗户的房间里，房外有位画家。你看不到天色，只能通过门缝传纸条。**方式 A——OSC 11：问一次，答一次。** 递纸条问「外面什么颜色？」，画家回「`#1e1e2e`」，你自己判断这个值很暗，得出「是夜晚」。适合 bat、delta 这类**跑完就退**的程序——每次启动问一次，天然跟随最新状态。**方式 B——模式 2031：先订阅，等它敲门。** 事先说一句「外面要是变了，敲一下门告诉我」，之后画家在天色变化时主动敲门：`997;1` 表示「变暗了」，`997;2` 表示「变亮了」。

nvim 这类常驻 TUI 必须用 B。它是长期运行的进程，屏幕已经画好了。若靠 A 轮询，每次询问都会有一个答案从 stdin 冒出来，与用户键盘输入争抢同一个通道；更关键的是，用户切换外观的那一刻，nvim 未必恰好在读 stdin，就漏掉了这次变化。两者不是二选一，而是配合使用：**敲门通知只说明方向，不携带颜色值**，所以 nvim 收到通知后通常还会再用 OSC 11 问一次新的具体颜色。2031 是门铃，OSC 11 是问颜色。另有两个编号容易混淆，顺带澄清：`996` 是「**我**问你现在的状态」，`997` 是「**我**（终端）告诉你状态」。一个问、一个答。

**为什么跨 SSH 仍然问到本地机器。** 因为链路上每一环都只做**字节搬运**，不应该看懂这些序列：

```
bat  →  shell  →  sshd  →  网络  →  Mac 上的 Rex
```

bat 往 stdout 写的 `ESC ] 11 ; ? BEL` 就是几十个字节。shell 不解释、sshd 原样转发、网络原样传输，最终抵达 Rex 窗口。**只有 Rex 知道像素是什么颜色**，因此只有它会应答，答案再沿原路返回。远端那台 Linux 上并不存在「屏幕」，它只有一条通往 Mac 的管道，所以「问终端」必然问到 Mac——这正是本设计需要的语义：

```
macOS 外观变化  →  终端切换调色板  →  转义序列  →  CLI 工具
```

## 按程序生命周期分三层

上游项目已收敛出三种策略。适用哪一种取决于程序的生命周期，以及它是否拥有主题槽。

| 层 | 机制 | 本 repo 涉及的程序 | 上游状态 |
|---|---|---|---|
| 短生命周期 CLI | 每次运行探测 OSC 11 | bat、delta | 上游已实现 |
| 常驻 TUI | 订阅 Mode 2031 + OSC 11，在内存中重绘主题 | nvim、lazygit | 上游已实现（lazygit >= 0.66.0） |
| Prompt / 轻量 UI | 不探测 —— 只输出 ANSI 0–15，继承终端配色 | starship、fzf | 上游明确不做，属设计决策 |

第三层不是降级。两位维护者给出了同一个论证：

> "I believe `--color=16` is the better default for those who care a lot about
> the colors, because it uses the colors defined by the **user's** theme."
> —— junegunn，[fzf#4489](https://github.com/junegunn/fzf/issues/4489)

starship 维护者在 [starship#2388](https://github.com/starship/starship/issues/2388) 给出相同回答，且该 issue 的标签已从 `enhancement` 降级为 `documentation` ——项目方认为这是既定结论，而非功能缺口。

ANSI-16 还有一个任何探测方案都做不到的性质：终端切换调色板时，**已经打印到 scrollback 里的输出也会一起变色**，因为那些单元格存储的本来就只是「颜色索引 4」。

### ANSI-16 并不等于离开 Catppuccin

`fzf`（`--color=16`）与 `starship`（零配置上游默认）**不写任何 24-bit `#rrggbb` 十六进制色值或 256 色编号**，只输出 ANSI 0–15 号索引。真正决定像素颜色的是**本地终端模拟器**在渲染时的活动调色板——这就是它无需 OSC 11 探测就能跨 SSH 生效、且切换外观时已输出到 scrollback 的历史内容也能实时变色的原因。

Catppuccin 自己的终端主题已经把 0–15 号槽映射到对应 flavor 的色板上，且 Latte 会主动反转 0/7/8/15 等中性槽以保证浅色背景下的对比度。以 Ghostty 内置 `Catppuccin Mocha`（背景 `#1e1e2e`，前景 `#cdd6f4`）与 `Catppuccin Latte`（背景 `#eff1f5`，前景 `#4c4f69`）为例：

| ANSI 索引 | 色名 | Catppuccin Mocha | Catppuccin Latte |
|---|---|---|---|
| `0` | `black`（`surface1`） | `#45475a` | `#bcc0cc` |
| `1` | `red` | `#f38ba8` | `#d20f39` |
| `2` | `green` | `#a6e3a1` | `#40a02b` |
| `3` | `yellow` | `#f9e2af` | `#df8e1d` |
| `4` | `blue` | `#89b4fa` | `#1e66f5` |
| `5` | `purple`（`pink`） | `#f5c2e7` | `#ea76cb` |
| `7` | `white`（`subtext1`） | `#bac2de` | `#5c5f77` |
| `12` | `bright-blue` | `#aeccfc` | `#3878f6` |
| `15` | `bright-white`（`subtext0`） | `#a6adc8` | `#6c6f85` |

所以 `fg:red` 在 Mocha 下渲染为 Mocha 的红，在 Latte 下渲染为 Latte 的红。调色板仍然是 Catppuccin，消失的只是「写死哪个 flavor」这件事。

## 改动范围

涉及五个模块，彼此独立（已全量审计 `lib/modules.sh` 全部 17 个模块：其余 10 个模块无主题/配色配置；`sheldon` 插件与 `eza`/`fd`/`rg`/`jq` 默认使用 ANSI-16 已自动适配；仅外部仓库的 `nvim` 需在彼处改动——无任何遗漏模块或工具）。

### 0. 版本门控：不动 `lib/core.sh`，每个模块自己取版本

`bat`、`delta`、`lazygit` 三者都需要「装了但太旧」这一判断。形状沿用本 repo 既有写法（`modules/git.sh` 的 `git_version`、`modules/nvim.sh`）：**先用 `core::check_installed` 确认装了，再取版本号，最后交给 `core::version_ge` 比较。**

```bash
local delta_version=""
if core::check_installed delta; then
  delta_version="$(delta --version | awk '{print $2}')"
fi

if [[ -n "${delta_version}" ]] && core::version_ge "${delta_version}" "${_GIT_DELTA_MIN_VERSION}"; then
  core::log INFO "Already installed: delta (${delta_version})"
  core::summary "    ✓ delta already installed"
else
  core::run_cmd "Installing git-delta" cargo install --locked git-delta || return 1
  core::summary "    ✓ delta installed via cargo"
fi
```

**不在 `lib/core.sh` 里加通用 helper。** 2026-12-24 评审一度提议加一个 `core::tool_version_ge`，用 `grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1` 取「第一个 semver」。它对这三个工具确实都取对了，但那是**字段顺序的巧合**而非通用规律：lazygit 恰好把自己的版本印在 git 的版本之前，换个把构建日期或 commit 描述印在前面的工具就会取错。把一个靠巧合成立的启发式放进 `core::` 当通用函数，是在向调用者承诺它不具备的通用性。版本号格式本就是每个工具自己的事，解析就留在各自模块里，并在注释里写明该工具的实际输出形状。

**不做装后复检。** 同一次评审还提议在 `cargo install` / `go install` 之后再查一次版本，用来发现「升级成功但 `PATH` 上跑的仍是旧 Homebrew 副本」（本机 `/opt/homebrew/bin` 确实排在 `~/.cargo/bin`、`~/go/bin` 之前）。已否决：这个场景只在使用者早先自行用 Homebrew 装过时出现，属于一次性的环境清理问题，不值得让每一次 `install.sh` 都反复自查。检测逻辑归到升级清理脚本里一次性完成即可。

**版本号提取必须按字段精确匹配。** 2026-12-22 评审稿给 `lazygit` 写的

```bash
sed -nE 's/.*version=v?([0-9]+\.[0-9]+\.[0-9]+).*/\1/p'
```

因 `.*` 贪婪会匹配到**最后一个** `version=`，而 `lazygit --version` 的输出结尾是 `..., git version=2.39.5 (Apple Git-154)`，实测返回 `2.39.5` —— 门控恒为真、`lazygit` 永不升级。更隐蔽的是 `lazygit` 用 `gopkg.in/yaml.v3` 的普通 `Unmarshal`（未知键静默忽略），旧版读到新 `config.yml` 不报错，只是既无 `diffRenderers` 也无自动配色：CI 全绿、使用者无感、功能全失。

正确写法是按逗号切开字段后精确匹配 `version=` 这一项：

```bash
lazygit_version="$(lazygit --version | tr ',' '\n' | sed -nE 's/^ *version=v?([0-9.]+)$/\1/p')"
```

三种输入已实测：Homebrew 构建 → `0.59.0`；`go install` 构建（`version=0.68.0, ..., git version=2.39.5`）→ `0.68.0`；无 ldflags 的本地源码构建（`version=unversioned`）→ 空字符串，安全落入升级分支。`bat` 与 `delta` 的 `--version` 都是单行 `<name> <semver>`，用 `awk '{print $2}'` 即可。

### 1. `modules/ghostty.sh` —— 亮暗主题配对

```diff
-theme = Catppuccin Mocha
+theme = light:Catppuccin Latte,dark:Catppuccin Mocha
```

键值对的顺序对解析无影响，但这里采用 Ghostty 官方文档给出的书写顺序（`light:theme-name,dark:theme-name`），省去一次无从本地验证的猜测——本机未安装 Ghostty（主力终端是 Rex），无法用 `ghostty +validate-config` 预先核实。

Ghostty 会依据系统外观在两者间自动切换。Ghostty 已不再是主力终端（见「范围之外→ Rex」），但仍保持安装，此改动让 repo 至少完整表达了一次链路。

### 2. `modules/cli-tools.sh` —— bat

bat 0.25+ 的 `--theme` 默认值即为 `auto`，会探测终端。当前配置写了显式的 `--theme`，优先级更高，从而使默认探测失效。

```diff
-_CLI_BAT_THEME="Catppuccin Mocha"
+_CLI_BAT_THEME_DARK="Catppuccin Mocha"
+_CLI_BAT_THEME_LIGHT="Catppuccin Latte"
```

`~/.config/bat/config` 变为：

```
--theme-dark="Catppuccin Mocha"
--theme-light="Catppuccin Latte"
```

**不写 `--theme` 行** —— 必须让默认的 `auto` 保持生效。两个主题均为 bat 0.26.1 内置（已通过 `bat --list-themes` 核实）。

**最低版本门控（`bat >= 0.25.0`）：** `bat < 0.25.0` 不认识 `--theme-dark` / `--theme-light` 选项，**写入配置文件后 `bat` 每次调用都会直接报错**。由于 `_cli::install_cargo_tools` 在二进制已存在时默认跳过安装，需按「§0 版本门控」的形状拆出 `_cli::install_bat()`：`core::check_installed bat` → `bat --version | awk '{print $2}'` → `core::version_ge`，低于 `0.25.0` 时走原有的 `cargo install --locked bat` 分支自动升级。同步更新 `modules/cli-tools.sh:62,71` 中仍引用单一 `_CLI_BAT_THEME` 的注释与 summary 文案。

已通过本机 `bat --help`（0.26.1）核实 `--theme` 的默认值确为 `auto`：`* auto: Picks a dark or light theme depending on the terminal's colors (default).`

### 3. `modules/git.sh` —— delta 与 lazygit

#### delta（OSC 11 分模式配色）

delta 自 `0.17.0` 起支持 `--detect-dark-light` 探测终端背景色，而 `[delta "dark"]` / `[delta "light"]` 分模式配置节是在 **`0.24.0`** 才引入的（低于 `0.24.0` 会静默忽略这两个分节并回退到 `Monokai Extended` / `GitHub`）。当前有两行配置挡住了它：

```diff
-git config --global delta.dark true
-git config --global delta.syntax-theme "Catppuccin Mocha"
+git config --global delta.dark.syntax-theme "Catppuccin Mocha"
+git config --global delta.light.syntax-theme "Catppuccin Latte"
```

`delta.dark = true` 是显式覆盖，会完全禁用探测。`[delta "dark"]` / `[delta "light"]` 分节是 delta 0.24+ 官方文档给出的分模式配色机制。同步更新 `modules/git.sh:218-223` 中写死暗色背景的注释。

该机制已核实到上游一手材料。delta `manual/src/custom-themes.md` 原文：

> To use different settings or themes on dark and light backgrounds, put them in `[delta "dark"]` and `[delta "light"]` sections. […] Options directly in the active mode section rank above `[delta]` and builtin feature sections […] **Any delta option or feature can go in these sections, not only a theme.**

即在分节里直接写 `syntax-theme`（而非只能写 `features = ...`）是受支持的，且其优先级高于 `[delta]`，因此与模块写进 `[delta]` 的 `navigate` / `line-numbers` 不冲突。

**最低版本门控（`delta >= 0.24.0`）：** 按「§0 版本门控」处理——`_git::install_tools` 不能仅凭 `core::check_installed delta` 就跳过，而要继续取 `delta --version | awk '{print $2}'` 再交给 `core::version_ge`，低于下限则走原有的 `cargo install --locked git-delta` 分支自动升级，保证已有机器与带缓存的 CI 环境都能用到分模式节。

这道门控还有一个比「分模式节」更硬的理由：**delta `0.20.0` 才加入 OSC1717 diff-line metadata 支持**（[spec](https://github.com/stefanhaller/diff-line-metadata-spec)），而 `lazygit 0.66` 新的主视图内 hunk 暂存正依赖它（见 v0.66.0 release notes：「Delta and Diff-so-fancy already do, so if you use one of these, be sure to update them to the latest version」）。本机当前 `delta` 为 `0.19.2`，若只升 `lazygit` 不升 `delta`，hunk 暂存会退化。`>= 0.24.0` 覆盖了这一要求。

**delta 0.25.0 已于 2026-12-18 发布**（晚于本设计初稿）：`cargo install --locked git-delta` 现在会拉到 `0.25.0`。两点需留意，但均不改变下限取值：其一，`delta` 不带参数运行现在会打开 TUI（本 repo 不以这种方式调用 delta，无影响）；其二，0.25 起 delta 自带 TUI 与 SQLite 依赖，**CI 中的 cargo 构建时间与构建依赖是新的风险点**，首次 CI 运行需关注。

**风险评估 —— 这是唯一一处动到现有可用行为的改动。** delta 文档警告探测在「lazygit 或终端复用器这类上下文」中会失效。但 `--detect-dark-light` 的默认值是 `auto`，其文档化的逻辑是：**输出被重定向时跳过查询** —— 而 lazygit 正属此类。跳过探测时 delta 的回退值是 **dark**，恰好等于今天写死的值。因此最坏情况是与现状持平，而非倒退。残留风险在 `interactive.diffFilter`：该路径带 `--color-only`，会强制查询；但它运行在真实 TTY 下（`git add -p`），应当能正确探测。本机 `delta --help` 已核实这是上游**明确设计**而非偶然行为：

> The `--color-only` option is treated as an indicator that delta is used as `interactive.diffFilter`. In this case the color is queried from the terminal even though the output is redirected.

因此该风险比初稿估计的更低，但仍须手动验证（见「验证」）。

#### lazygit（Mode 2031 + OSC 11 原生自适应，`>= 0.66.0` —— 100% 上游默认）

`lazygit` 自 **`0.66.0`** 起原生支持自动亮/暗主题切换：通过 OSC 11 与 DEC Mode 2031 探测并动态跟随终端外观，提供 `gui.colorScheme: auto`，且 `git.diffRenderers`（v0.64+ 替代旧 `git.pagers`）支持 `{{colorScheme}}` 模板变量，可向内置 `delta` 实时传入 `--dark` 或 `--light`。

因此 `lazygit` 归入第二层（与 `nvim` 同层），**零主题覆写、100% 沿用上游默认配色**，同时去掉所有外部主题仓库依赖：

- 删除 `_GIT_LAZYGIT_THEME_REPO`、`_GIT_LAZYGIT_THEME_DIR`、`_GIT_LAZYGIT_THEME_FILE` 与 `_git::latest_theme_tag()`。
- `_git::configure_lazygit()` 不再克隆 `catppuccin/lazygit`，也不再向 `~/.zshrc` 写入 `lazygit` alias block（`modules/git.sh` 从此不再触碰 `~/.zshrc`；本 repo 至此不再克隆任何第三方 Catppuccin 主题仓库）。
- 改用 `lazygit --print-config-dir` 定位配置目录（与 `modules/cli-tools.sh` 的 `bat --config-dir` 同构）：未设置 `XDG_CONFIG_HOME` 的 macOS 默认读取 `~/Library/Application Support/lazygit/config.yml`，Linux 读取 `~/.config/lazygit/config.yml`——从 shell 与 Neovim `<Space>gg` 启动均可原生生效。
- 写入极简的 `config.yml`（零主题覆写）：

```yaml
gui:
  nerdFontsVersion: "3"
  colorScheme: auto
git:
  diffRenderers:
    - command: delta --{{colorScheme}} --paging=never
```

该 `diffRenderers` 条目与上游 `docs/Custom_DiffRenderers.md` 的 delta 示例**逐字一致**，零自定义。另需注意：**`gui.colorScheme: auto` 本来就是 lazygit 的默认值**（`docs/Config.md`：`One of: 'auto' (default) | 'dark' | 'light'`），写出来纯为自文档，不承担任何功能——注释必须写明这一点，以免日后有人误以为它是关键开关而不敢动。

- **暗色模式选中行对比度问题（不在此处绕过，记录于「遗留问题」）：** `lazygit v0.66+` 在暗色模式下默认选中行仍为 ANSI `blue`，与 Catppuccin Mocha 的亮粉蓝冲突；为坚持零自定义主题覆写，刻意不在 `modules/git.sh` 中打补丁，详见下方「遗留问题」。
- **最低版本门控（`lazygit >= 0.66.0`）：** 与 `bat >= 0.25.0`、`delta >= 0.24.0` 一致，按「§0 版本门控」的形状处理，版本号用那里给出的按字段精确匹配写法提取，低于 `0.66.0` 时执行 `go install github.com/jesseduffield/lazygit@latest` 自动升级。（`go install ...@latest` 产出的二进制能正确报告版本：lazygit 会从 `debug.ReadBuildInfo()` 的主模块版本回填，`unversioned` 只出现在无 ldflags 的本地源码构建上。）
- **PATH 遮蔽（macOS）：** `modules/golang.sh` 将 `~/go/bin` 写入 `~/.zshenv`，而 `modules/homebrew.sh` 在 `~/.zshrc` 中将 `/opt/homebrew/bin` 置前。若已有 Mac 通过 Homebrew 装过旧版 `lazygit`（如 `0.59.0`），`/opt/homebrew/bin/lazygit` 会遮蔽 `go install` 写入的 `~/go/bin/lazygit`——需按「已有机器一次性手动清理」执行 `brew uninstall lazygit`。模块侧对此**不做任何处理**——不比对 `${HOME}/go/bin` 这类具体路径，也不在安装后复查（理由见 §0：一次性的环境问题不该让每次 `install.sh` 反复自查）。检测归清理脚本负责。
- 同步更新 `modules/git.sh:12` 头部注释，以及 `uninstall()` 中的日志与 summary 文案。

**`uninstall()` 清理：**

- `git config --global --remove-section delta` 只会删除 `[delta]` 节，**不会**删除 `[delta "dark"]` 和 `[delta "light"]` 子节（已用隔离的 `GIT_CONFIG_GLOBAL` 实测确认，同时确认 `--remove-section delta.dark` 这一写法对子节有效）。`uninstall()` 必须补充：

```bash
git config --global --remove-section delta.dark 2>/dev/null || true
git config --global --remove-section delta.light 2>/dev/null || true
```

- `lazygit` 配置通过 `lazygit --print-config-dir`（失败时按 `DOTFILES_OS` 回退到 macOS `~/Library/Application Support/lazygit` / Linux `~/.config/lazygit`）定位并 `rm -f "${config_dir}/config.yml"`；删除原有的 `rm -rf "${_GIT_LAZYGIT_THEME_DIR}"` 与 `core::remove_block "${HOME}/.zshrc" "lazygit"`。

`install()` 与 `uninstall()` 中刻意**不**加入清理旧版 `delta.dark`、`delta.syntax-theme`、`~/.local/share/lazygit/catppuccin` 或旧 `~/.zshrc` `lazygit` block 的一次性迁移代码，保持模块脚本干净；已有机器的升级步骤见「已有机器一次性手动清理」。

### 4. `modules/fzf.sh` —— 裸 `--color=16`（100% 上游 `Default16`），净删除外部主题

此改动是减法而非加法：

- 删除 `_fzf::clone_theme()` 及其调用。
- 删除 `_FZF_THEME_REPO` 与 `_FZF_THEME_DIR`。
- 删除生成的 `fzf.zsh` 中 source 主题的那两行。
- 删除 `uninstall()` 中的 `rm -rf "${_FZF_THEME_DIR}"`（模块不再管理该目录；不保留旧版兼容清理代码，已有机器手动删除，见下文）。
- 更新 `modules/fzf.sh:7` 头部注释（移除 Catppuccin Mocha 主题说明）。
- 在 `FZF_DEFAULT_OPTS` 中直接使用裸 `--color=16`，该行其余部分保持不变（只插入一个参数）：

```diff
-export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS} --height=60% --layout=reverse --border --info=inline"
+export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS} --color=16 --height=60% --layout=reverse --border --info=inline"
```

**`--color=16` 不是冗余的。** 乍看「`FZF_DEFAULT_OPTS` 既然是默认值、fzf 本身又有默认配色」，这个参数像是多余，但 `man fzf` 写得很清楚：

> BASE SCHEME: (default: **dark on 256-color terminal**, otherwise base16; If NO_COLOR is set, bw)

也就是说，只有在**非** 256 色终端上 fzf 才默认 `base16`；在 256 色终端上它默认的是自带的 `dark` 方案——一套写死的暗色配色，正是本次要消除的东西。本机 `TERM=xterm-256color`、`tput colors` 为 `256`，落在前一种情况，因此必须显式要 `--color=16`。

**上游同步说明：** 裸 `--color=16` 与上游 `Default16` 100% 同步，零自定义色槽漂移。写 `16` 而非 `base16` 是刻意的：`man fzf` 列出的是 `base16  Color scheme using base 16 colors (alias: 16)`，`16` 是存在已久的旧名，老版本 fzf（如 Ubuntu 22.04 的 `0.29.0`）只认它。已在本机 fzf 0.71.0 上实跑确认 `--color=16` 合法（`--color=bogus` 会报 `invalid color specification`，故这不是被静默忽略）。若后续在 Rex 中手动验证亮色模式（Catppuccin Latte）时感觉选中行高亮偏柔和，可按需追加 `,bg+:0,fg+:-1` 提高选中行对比度。

减少一个外部仓库依赖，并从 `install()` 中去掉一次网络拉取。此前社区反馈的「`--color=16` 下边框不可见」问题，上游已通过将边框默认色从 black 改为 `dim` 修复（[fzf#4501](https://github.com/junegunn/fzf/issues/4501)）。

- 在 `Ctrl+T`（`FZF_CTRL_T_OPTS`）与 `Ctrl+G`（`fzf-grep-widget`）的两处 `bat` 预览命令中均显式传入 `--theme=ansi`（不影响独立运行的 `bat`，后者继续沿用 `~/.config/bat/config` 中的 24-bit Catppuccin Mocha / Latte）：

```diff
-export FZF_CTRL_T_OPTS="--preview 'bat --color=always --style=numbers --line-range :300 {}' --select-1 --exit-0"
+export FZF_CTRL_T_OPTS="--preview 'bat --color=always --theme=ansi --style=numbers --line-range :300 {}' --select-1 --exit-0"
```

```diff
-        --preview 'bat --color=always {1} --highlight-line {2}' \
+        --preview 'bat --color=always --theme=ansi {1} --highlight-line {2}' \
```

**已知边界情况：**

- **旧版 Linux 发行版上的 `fzf`：** Ubuntu 22.04（`tests/Dockerfile.ubuntu`）apt 源提供的是 `fzf 0.29.0`，早于 `fzf#4501` 修复；macOS（Homebrew）与较新 Fedora 已包含该修复，但 SSH 到较老 Ubuntu 服务器时 `--color=16` 下边框仍可能偏暗。
- **`fzf --preview` 中的 `bat --theme=ansi`：** 因 `fzf` 独占 `/dev/tty` 且未向预览子进程传递终端亮/暗状态，预览窗口内的 `bat` 无法安全地做 OSC 11 探测；通过 `--theme=ansi` 继承终端 ANSI 调色板，保证在 macOS、Linux 与 SSH 下的亮/暗模式均可读（详见「遗留问题」）。

### 5. `modules/starship.sh` —— 零配置上游默认（不生成 `starship.toml`）

Starship 不做 OSC 11 探测（且上游已定调不做）；ANSI-16 是唯一能实现亮/暗自动切换的机制——在跨 SSH 场景下直接继承本地终端的 Catppuccin 调色板，且切换外观时已打印到 scrollback 中的历史 prompt 也会随之变色。

更重要的是，**Starship 的内置默认配置本身在所有核心模块（`character`、`directory`、`git_branch`、`git_status`、`rust`/`golang`/`python`/`nodejs` 等）上就已经全部使用纯 ANSI-16 色名**。因此完全不需要手写或拉取 `starship.toml`：零配置即可原生跟随终端亮/暗切换，实现 100% 上游同步与零维护成本。

具体改动（纯减法）：

- 删除 `_STARSHIP_CONFIG` 与 `_STARSHIP_THEME_URL`。
- `install()` 不再 `curl` 拉取 `catppuccin/starship`，也**不再生成 `~/.config/starship.toml`**；仅安装 `starship` 二进制并管理 `~/.zshrc` 中的 `eval "$(starship init zsh)"` 块。
- `uninstall()` 移除 `rm -f "${_STARSHIP_CONFIG}"`（不触碰用户日后自行创建的 `~/.config/starship.toml`），仅移除 `~/.zshrc` 中的 `starship` 托管块。
- 同步更新 `modules/starship.sh` 的头部注释、`MODULE_DESC`、日志与 summary 文案。

## 已有机器一次性手动清理

为保持模块脚本简洁，不在 `modules/git.sh`、`modules/fzf.sh` 与 `modules/starship.sh` 中保留一次性旧版本兼容/迁移代码。在**已经运行过旧版 `install.sh` 的机器**上原地升级时（若未先运行旧版 `uninstall.sh`），需手动执行一次：

```bash
# 1. 移除旧版写死的 delta 暗色配置。
#    不清理时，残留的 delta.dark = true 会完全禁用亮/暗自动探测，
#    残留的 delta.syntax-theme 会与 [delta "dark"] / [delta "light"] 冲突。
git config --global --unset delta.dark
git config --global --unset delta.syntax-theme

# 2. 删除旧版 fzf 与 lazygit 遗留的主题仓库克隆目录。
rm -rf ~/.local/share/fzf/catppuccin
rm -rf ~/.local/share/lazygit/catppuccin

# 3. 删除旧版 starship 硬编码 Catppuccin Macchiato 的配置文件（新版不管理该文件，走上游默认）。
rm -f ~/.config/starship.toml

# 4. 仅 macOS（未设置 XDG_CONFIG_HOME 时）：删除旧路径下的 lazygit 配置
#    （新版写入 ~/Library/Application Support/lazygit/config.yml）。
rm -f ~/.config/lazygit/config.yml

# 5. 仅 macOS：若此前通过 Homebrew 安装过 lazygit（如 0.59.0），卸载它。
#    ~/.zshrc 中 brew shellenv 将 /opt/homebrew/bin 置于 ~/go/bin 之前，
#    会遮蔽 modules/git.sh 通过 go install 安装的 lazygit >= 0.66.0。
brew list lazygit >/dev/null 2>&1 && brew uninstall lazygit
```

`bat` 与 `delta` 只在 Homebrew 版本低于下限时才需要同样处理，**不要无条件卸载**（本机 brew `bat 0.26.1` 已满足 `>= 0.25.0`）。清理脚本会逐个报出哪一个需要卸载、哪一个该留着。

此外，从 `~/.zshrc` 中删除旧版 `modules/git.sh` 写入的 `lazygit` 托管块（包含其起止标记）：

```zsh
# BEGIN dotfiles:lazygit
# Merge catppuccin mocha theme at launch via --use-config-file.
# See: https://github.com/catppuccin/lazygit#usage
alias lazygit='lazygit --use-config-file="$HOME/.config/lazygit/config.yml,$HOME/.local/share/lazygit/catppuccin/themes-mergable/mocha/blue.yml"'
# END dotfiles:lazygit
```

（若机器上原有的 `delta < 0.24.0`、`bat < 0.25.0` 或 `lazygit < 0.66.0`，重跑 `./install.sh` 会由模块内的版本门控自动升级，无需手动重装。本仓库无 `CHANGELOG.md`，上述一次性清理步骤将按 commit `b3f689d` 的惯例写入提交信息，并在后续打 `v1.x` tag 发布时列入 GitHub Release notes。）

## 范围之外与后续跟进

**nvim（独立仓库，1 行即可完成）** —— `modules/nvim.sh` 将 `yangxingwu/neovim-lua-config` clone 到 `~/.config/nvim`，因此改动归属于彼处。具体方案已核实：Neovim 0.11+（`modules/nvim.sh:237` 已要求 `>= 0.11.2`，本机 `0.12.3`）原生支持启动时 OSC 11 探测与运行期 DEC Mode 2031 实时更新 `vim.o.background`，且 `catppuccin.nvim` 默认已是 `flavour = "auto"`（`background = { light = "latte", dark = "mocha" }`）。只需在 `yangxingwu/neovim-lua-config` 的 `lua/plugins/colorscheme.lua` 中将 `colorscheme = "catppuccin-mocha"` 改为 `colorscheme = "catppuccin"`，无需额外插件即可实现亮/暗实时切换。

**Rex** —— 当前使用的终端（libghostty 内核 + 内置 multiplexer）。其 `Settings → Interface → Appearance → Color Scheme = auto` 加上亮/暗两个主题槽已原生实现本需求，且其 `set_theme` API 暴露了可供程序查询的 `scheme` 字段，因此上述三层链路成立。但 Rex 将外观存储在 macOS 的 `com.superlogical.rex` user defaults 而非配置文件中，只能通过 `rex -C <client> client.setting.*` action 访问，而该命令在无 app 连接时会失败。这与模块契约（`install()` 写配置文件、幂等、裸机可跑）冲突，需要独立设计。目前手动配置一次即可。

此前独立的 `zellij` 模块已于 commit `b3f689d` 移除（见 `docs/changes/2026-12-16-remove-zellij/design.md`），日常路径中不再存在夹在中间、需要转发 2031 通知且不能缓存 OSC 11 应答的复用器层，本设计直接受益于这一简化。

## 遗留问题

本次改造中有四处是「因上游尚不支持而暂时离开 Catppuccin 配色」，它们不是本设计的缺陷，而是等待上游演进的待办。**代码合入后，这四条各建一个 GitHub issue 跟踪**（`yangxingwu/dotfiles`，已确认 Issues 已启用），以免只躺在设计文档里被遗忘：

| # | 工具 | 现状 | 等待的上游条件 |
|---|---|---|---|
| 1 | `lazygit` | 用官方默认暗/亮主题，无 Catppuccin | `catppuccin/lazygit` 提供 `darkTheme` / `lightTheme` 拆分文件 |
| 2 | `fzf` | 裸 `--color=16`（上游 `Default16`），无 Catppuccin | 无（这是上游的既定设计决策，issue 仅作记录与观察） |
| 3 | `bat`（仅 `fzf --preview` 内） | `--theme=ansi`，非 24-bit Catppuccin | `fzf` 能向预览子进程传递亮/暗状态或安全转发 OSC 11 |
| 4 | `starship` | 上游默认配色，不再拉取 `catppuccin/starship` | `starship` 支持按亮/暗模式选择 `palette`（或支持背景探测） |

每个 issue 应包含：当前取舍与原因、上游链接、恢复 Catppuccin 的具体改法、以及验证方式。详情见下列各条。

- **`catppuccin/starship` 无法跟随亮暗（上游缺能力，本次直接弃用该主题）：** 该主题的 `starship.toml` 把四个 flavor 全部以 24-bit hex 写进 `[palettes.*]`，再用一个**静态**键 `palette = "catppuccin_macchiato"` 选中其一。值得注意的是——**亮色的 latte flavor 就在同一个文件里**，紧挨着暗色那份；缺的不是色值，而是让 starship 在运行期二选一的机制。starship 既不探测终端背景（[starship#2388](https://github.com/starship/starship/issues/2388) 已由 `enhancement` 降级为 `documentation`，即上游视其为既定结论），也没有任何按模式生效的钩子：没有 lazygit 那样的 `{{colorScheme}}` 模板，也没有 delta 0.24+ 那样的 `[delta "dark"]` / `[delta "light"]` 分节。于是无论钉死哪个 flavor 都有一半时间是错的（macchiato 的浅色前景在亮色背景上不可读）。该主题在结构上就做不到跟随终端，因此本次是**弃用**而非换一个 flavor 钉死。恢复条件见上表第 4 行：一旦 starship 支持按模式选 `palette`，`catppuccin/starship` 无需改动即可接回（它本来就自带两个 flavor）。

- **`lazygit v0.66+` 暗色模式选中行低对比度（上游问题，暂不在 dotfiles 中覆写）：** `lazygit v0.66+` 在亮色模式下会根据 OSC 11 背景色自动算出高对比度的选中行背景（约 `5.4:1`），开箱可读；但暗色模式仍默认将选中行背景设为 ANSI `blue` —— 与 Catppuccin Mocha 的亮粉蓝（`#89b4fa`）叠加浅色文字时对比度仅约 `1.6:1`。为保持 dotfiles 零主题覆写、100% 跟随上游默认，刻意不在 `modules/git.sh` 中做 workaround，作为上游暗色默认问题记录并在手动验证时重点观察（仅作参考：若后续确需本地缓解，可选配置为 `gui.darkTheme.selectedLineBgColor: [black]`）。
- **`catppuccin/lazygit` 尚未适配 `lazygit v0.66+` 的 `gui.darkTheme` / `gui.lightTheme` 格式：** 目前 `catppuccin/lazygit` 仓库中的所有主题文件（包括 `mocha/blue.yml` 和 `latte/blue.yml`）仍写在单一 `gui.theme` 键下，无法直接同时引入暗/亮两套配置。为避免在 `config.yml` 内联维护 ~35 行手抄色值导致与上游脱节，本次先采用 `lazygit` 官方默认暗/亮主题；待 `catppuccin/lazygit` 上游提供 `darkTheme`/`lightTheme` 拆分文件后再评估接回（届时也将顺带消除上述暗色默认 ANSI `blue` 选中行对比度问题）。
- **`fzf --preview` 中的 `bat` 预览暂用 `--theme=ansi`（8 色 ANSI，色彩层次弱于独立 24-bit Catppuccin）：** 因 `fzf` 独占 `/dev/tty` 且不会将终端亮/暗状态传递给预览子进程（见 [sharkdp/bat#3433](https://github.com/sharkdp/bat/issues/3433)、[junegunn/fzf#4317](https://github.com/junegunn/fzf/issues/4317)、[junegunn/fzf#4151](https://github.com/junegunn/fzf/issues/4151)），`bat --theme=auto` 在管道预览中会跳过 OSC 11 探测并停留在暗色主题。为保证 macOS、Linux 与 SSH 下的亮/暗预览均清晰可读，目前在 `Ctrl+T` 与 `Ctrl+G` 的 `bat` 预览命令中显式加了 `--theme=ansi`（独立 `bat` 仍维持 24-bit Catppuccin Mocha / Latte）。其代价是预览高亮的色阶少于 24-bit Catppuccin；待上游 `fzf` 支持向预览子进程传递亮/暗状态或安全转发 OSC 11 后，再移除这两处 `--theme=ansi`。

  **已评估并否决的替代方案：`bat --theme=auto:system`。** `bat 0.26` 提供该值（「Detect the color scheme from the system-wide preference (macOS only)」），它能在预览窗口里拿回 24-bit Catppuccin。否决理由是它违背本设计的核心前提——**问终端，不问操作系统**：它读的是运行 `bat` 的那台机器的系统偏好，跨 SSH 登录 Linux 服务器时必然答错，且在 Linux 上根本不可用（平台不对称）。为一个预览窗口的色阶引入「本地对、远端错」的行为不划算，维持 `--theme=ansi`。
- **旧版 Linux 发行版上的 `fzf` 边框偏暗：** Ubuntu 22.04（`tests/Dockerfile.ubuntu`）apt 源提供的是 `fzf 0.29.0`，早于 [fzf#4501](https://github.com/junegunn/fzf/issues/4501) 的 `dim` 边框修复；SSH 到较老 Ubuntu 服务器时 `--color=16` 下边框可能偏暗，暂不为此引入额外版本安装逻辑。
- **macOS 上 Homebrew 旧版工具遮蔽 cargo/go 安装结果：** `~/.zshrc` 中 `brew shellenv` 将 `/opt/homebrew/bin` 置于 `~/.cargo/bin`、`~/go/bin` 之前；若已有 Mac 曾通过 Homebrew 安装过 `bat` / `delta` / `lazygit`，重跑 `cargo install` / `go install` 后 `PATH` 上生效的仍是旧版本。模块不为此做任何检测（见 §0），由升级清理脚本一次性报出需要 `brew uninstall` 的那一个；模块不自动卸载 brew 包——卸载他人装的包不属于本模块职责。
- **外部仓库与主力终端尚未联动改造：**
  - `yangxingwu/neovim-lua-config` 需单独将 `lua/plugins/colorscheme.lua` 中的 `colorscheme = "catppuccin-mocha"` 改为 `"catppuccin"`。
  - Rex 终端外观存储在 `com.superlogical.rex` user defaults 且配置命令依赖运行中的 app，暂未纳入 dotfiles 模块，需手动配置 `Color Scheme = auto` 与 Mocha/Latte 主题槽。
- **真机手动验证尚未执行（CI 无法覆盖 OSC 11 / Mode 2031）：** 实施完成后需在 Rex 中切换亮/暗外观实测「验证 → 手动」清单，重点确认 `git add -p`（`interactive.diffFilter`）无游离转义字符或卡顿，以及 `fzf` 亮色模式下选中行是否需要追加 `,bg+:0,fg+:-1`。
- **实施与评审约束（2026-12-24 二次评审结论，取代 2026-12-22 的对应条目）：**
  - **不修改 `lib/core.sh`**（维持 2026-12-22 的约束）。版本门控沿用 repo 既有写法，在各自模块内 `core::check_installed` → 取版本 → `core::version_ge`，不抽通用 helper，也不在安装后复检；理由见 §0。最低版本常量仍必须加注释说明原因。
  - 只修改与本次主题自动切换直接相关的点，不要顺带修改无关代码或历史文档漂移（`docs/modules/starship.md`、`docs/modules/fzf.md` 两处既有漂移例外——它们描述的正是本次改动的对象）。
  - **提交粒度：共 3 个 commit**，取代 2026-12-22「按模块分批」的建议（10 个 commit 过细，且会让 Task 1–5 的每个 commit 都处于「测试断言旧状态」的红灯态）：
    1. `docs:` 设计文档与实施计划（`docs/changes/2026-12-16-theme-auto-switching/`）
    2. `feat:` 全部代码（`lib/core.sh`、5 个模块、`tests/test_install.sh`）—— 测试与代码同一 commit，保证每个 commit 的 CI 都是绿的
    3. `docs:` 全部用户文档（2 份 README、2 份 guide、5 份模块文档）
  - 使用者的约束是「代码与文档分开」，测试属于代码的一部分，单独拆出反而破坏每个 commit 的自洽性。
  - 代码合入后，为「遗留问题」中三处离开 Catppuccin 的取舍各建一个 GitHub issue（见「遗留问题」开头的表格）。

## 验证

### 自动化（CI）

`tests/test_install.sh` 运行于 Docker（Ubuntu、Fedora）和 macOS runner。**这些环境都没有会应答 OSC 11 的终端**，因此 CI 无法验证自适应行为，只能断言配置文件内容与卸载清理。

**前置修复：** `tests/test_install.sh:45-56` 的 `assert_file_contains` 与 `assert_file_not_contains` 目前调用 `grep -q "${2}" "${1}"`，缺少 `--` 分隔符；当匹配模式以 `--` 开头（如 `--color=16`、`--theme-dark=`）时会被 `grep` 误解析为选项。需先将两处均改为 `grep -q -- "${2}" "${1}"`。

需更新的断言：

| 行号 | 当前 | 改为 |
|---|---|---|
| `tests/test_install.sh:92` | `for block_id in fzf ... ssh lazygit; do` | 移除 `lazygit`（不再向 `~/.zshrc` 写块） |
| `tests/test_install.sh:121` | `assert_dir_exists ~/.local/share/fzf/catppuccin` | 删除 |
| `tests/test_install.sh:124` | `assert_file_contains fzf.zsh "catppuccin-fzf-mocha"` | `assert_file_contains "${HOME}/.config/dotfiles/fzf.zsh" "--color=16"`，并补充断言 `Ctrl+T` 与 `Ctrl+G` 两处 `bat` 预览均包含 `--theme=ansi` |
| `tests/test_install.sh:139` | `assert_file_contains bat/config "Catppuccin Mocha"` | 断言同时含 `--theme-dark=` 与 `--theme-light=`，并用 `assert_file_not_contains "${HOME}/.config/bat/config" "^--theme="` 断言不存在裸 `--theme=` 行（用行首锚定避免误匹配 `--theme-dark=`） |
| `tests/test_install.sh:165-168` | 固定 `~/.config/lazygit/config.yml`、`lazygit/catppuccin` 目录、`BEGIN dotfiles:lazygit` | 改为检查 `"$(lazygit --print-config-dir)/config.yml"` 存在且含 `nerdFontsVersion`、`colorScheme: auto`、`diffRenderers:` 与 `delta --{{colorScheme}}`；删除主题目录与 `.zshrc` block 两条断言 |
| `tests/test_install.sh:207` | `assert_file_exists "${HOME}/.config/starship.toml"` | 改为 `assert_file_missing "${HOME}/.config/starship.toml"`（断言 `install()` 不生成 `starship.toml`，使用上游默认） |
| `tests/test_install.sh:272` | `assert_file_missing "${HOME}/.config/starship.toml"` | 删除（`uninstall()` 不再管理该文件，Phase 2 已断言未创建） |
| `tests/test_install.sh:277` | `assert_dir_missing ~/.local/share/fzf/catppuccin` | 删除 |
| `tests/test_install.sh:297-299` | 固定 `~/.config/lazygit/config.yml`、`lazygit/catppuccin`、`BEGIN dotfiles:lazygit` | 改为检查 `"${lazygit_config}"` 已删除；删除主题目录与 `.zshrc` block 两条断言 |

新增断言：

- **安装阶段：** `~/.config/ghostty/config` 含 `theme = light:Catppuccin Latte,dark:Catppuccin Mocha`；`git config --global delta.dark.syntax-theme` 与 `delta.light.syntax-theme` 已设置且 `delta.dark` 未设置。
- **卸载阶段（`tests/test_install.sh:296-300` 附近）：** `~/.gitconfig` 中不再包含 `[delta "dark"]` / `[delta "light"]`（且 `git config --global delta.dark.syntax-theme` / `delta.light.syntax-theme` 均为空）。

### 手动（必需 —— CI 无法覆盖）

在 Rex 中运行，切换 macOS 系统设置 → 外观，确认：

1. `bat <file>` —— 两次运行之间语法高亮主题随之翻转。
2. 真实 TTY 下的 `git diff` —— delta 随之翻转（确认升级后的 `delta >= 0.24.0` 在暗/亮模式下分别应用 `Catppuccin Mocha` 与 `Catppuccin Latte`）。
3. `git add -p` —— delta 的 `interactive.diffFilter` 路径没有吐出游离的转义字符、也没有卡顿。**这是主要的回归风险点。**
4. `lazygit` —— 升级至 `>= 0.66.0` 后，运行期间切换外观时 UI 随 `colorScheme: auto`（100% 上游默认）实时切换，内置 `delta` diff 同步随 `{{colorScheme}}` 翻转，Nerd Font 图标正常显示（含从 Neovim `<Space>gg` 启动），无延迟或乱码；同时留意暗色模式选中行对比度这一已知上游问题（见「遗留问题」）。
5. `fzf` —— **两种模式下**边框和当前选中行均清晰可见（若亮色模式选中行偏柔和，可按需补 `,bg+:0,fg+:-1`）；确认 `Ctrl+T` / `Ctrl+G` 中 `bat --theme=ansi` 预览在亮/暗模式下均清晰可读、无卡顿或乱码。
6. 新开 shell —— Starship 上游默认 prompt 在两种模式下均可读；切换时 scrollback 随之变色。

## 文档

两份 guide 与两份 README 都是围绕「全套 Catppuccin Mocha」组织的，需按三层模型同步更新（且全仓库不再有任何克隆/拉取的 Catppuccin 主题，相应「Updating themes / 更新主题」小节可整体精简）：

- `docs/guide.md` —— 第 174–175、191–192（starship 改为零配置上游默认，不再生成 `~/.config/starship.toml`）、310、543、558–559（lazygit 配置路径与移除 alias/主题仓库）、868、874（Ghostty 主题表）、1012–1037（Theme 章节，移除已无外部主题的 Updating themes 块）、1056（删除 `.zshrc` `lazygit` block 行）、1076、1079（lazygit 跨平台配置路径）、1082（删除 `~/.config/starship.toml` 行）、1110–1111（删除 `fzf`/`lazygit` catppuccin 克隆目录行）、1176（移除 `catppuccin themes`）行
- `docs/guide.zh-CN.md` —— 第 163–175（starship 零配置上游默认）、224、265、289、499、507、526–528（lazygit 章节移除主题克隆与 alias）、829（Ghostty 主题行）、937–959（主题章节，移除已无外部主题的更新主题块）、977（删除 `.zshrc` `lazygit` block 行）、999、1036 行
- `README.md` —— 第 66、69、73、208、210 行（移除 `catppuccin themes`）
- `README.zh-CN.md` —— 第 63、66、70、187、188 行（移除 `catppuccin 主题`）

需更新的模块文档：`docs/modules/ghostty.md`、`starship.md`、`git.md`（同步移除 `catppuccin/lazygit` 克隆、`.zshrc` `lazygit` block 与更新说明，改为说明 `lazygit >= 0.66.0` 零主题覆写 `gui.colorScheme: auto` 上游默认 + `delta --{{colorScheme}}` diffRenderer 以及 `lazygit --print-config-dir` 配置路径）、`cli-tools.md`、`fzf.md`。更新时顺带修正两处既有的文档漂移：

- `docs/modules/starship.md`（第 3–4、10、18 行）仍写着旧的 `catppuccin-powerline` preset，改为描述零配置上游默认（不生成 `~/.config/starship.toml`，仅管理 `~/.zshrc` 初始化块）。
- `docs/modules/fzf.md`（第 10–11、16 行）仍写着把环境变量直接写进 `~/.zshrc` block，改为描述 `~/.config/dotfiles/fzf.zsh` + `~/.zshrc` source block。
