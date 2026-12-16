# 移除 zellij 模块

日期：2026-12-16
状态：设计稿 — 待评审

## 背景

用户已从 zellij 迁移到 Rex 终端。Rex 基于 libghostty 内核，**内置 multiplexer**（session、window、block 三层结构），不再需要外部的终端复用器。继续保留 zellij 模块只会让 `install.sh` 在一台不再使用它的机器上执行 `cargo install zellij`。

本改动独立于 [`2026-12-16-theme-auto-switching`](../2026-12-16-theme-auto-switching/design.md)：那份设计刻意把 zellij 排除在主题自适应范围之外，正是因为它的删除与本改动解耦。本改动完成后，主题自适应不再需要考虑 zellij 这一层。

## 影响范围

`lib/modules.sh` 是模块清单的唯一来源，`install.sh`、`uninstall.sh` 与 `--list` 都从它读取，因此这三处**不需要改动**。没有任何模块的 `MODULE_DEPS` 依赖 zellij。

共涉及 11 个文件：删除 3 个，修改 8 个。

### 删除的文件

| 文件 | 理由 |
|---|---|
| `modules/zellij.sh` | 模块本体（52 行）。`install()` 用 `cargo install --locked zellij` 安装并写 `~/.config/zellij/config.kdl`；`uninstall()` 删除该目录。 |
| `docs/modules/zellij.md` | 该模块的接口文档，模块不存在后无对应物。 |
| `.claude/rules/module-zellij.md` | 路径域规则，其 `paths: ["modules/zellij.sh"]` 将指向不存在的文件。 |

### 修改的文件

| 文件 | 位置 | 改动 |
|---|---|---|
| `lib/modules.sh` | 第 26 行 | 从 `DOTFILES_MODULES` 移除 `zellij` 条目 |
| `tests/test_install.sh` | 第 120 行 | 删除 `assert_command zellij` |
| `tests/test_install.sh` | 第 217–219 行 | 删除 `# zellij` 注释与其后两条 `config.kdl` 断言 |
| `tests/test_install.sh` | 第 280–281 行 | 删除 cleanup 阶段的 `assert_dir_missing ~/.config/zellij` |
| `docs/guide.md` | 第 880–989 行 | 删除整个 `### Zellij` 章节（至 `### Neovim` 之前），原位置留一行说明（见下） |
| `docs/guide.md` | 第 1183、1214 行 | 删除配置文件表中两处 zellij 行 |
| `docs/guide.md` | 第 1236 行 | `--only` 示例中移除 zellij |
| `docs/guide.md` | 第 1302 行 | 删除编号列表中 `17. zellij`，并将 `18. zsh-config` 改为 `17.` |
| `docs/guide.zh-CN.md` | 第 835–1010 行 | 删除整个 `### Zellij （终端复用器）` 章节（至 `### Neovim （编辑器）` 之前），原位置留一行说明 |
| `docs/guide.zh-CN.md` | 第 1169 行 | 删除配置文件表中的 zellij 行 |
| `docs/guide.zh-CN.md` | 第 1244 行 | `--only` 示例中移除 zellij |
| `docs/guide.zh-CN.md` | 第 1259 行 | 模块顺序串移除 `→ zellij` |
| `README.md` | 第 76 行 | 删除模块表中的 zellij 行 |
| `README.md` | 第 90、95 行 | 叙述性模块列举中移除 zellij |
| `README.md` | 第 144 行 | `--only` 示例中移除 zellij |
| `README.md` | 第 209 行 | 配置文件列举中移除 zellij |
| `README.zh-CN.md` | 第 73 行 | 删除模块表中的 zellij 行 |
| `README.zh-CN.md` | 第 83、86 行 | 叙述性列举中移除 zellij |
| `README.zh-CN.md` | 第 130 行 | `--only` 示例中移除 zellij |
| `README.zh-CN.md` | 第 188 行 | 配置文件列举中移除 zellij |
| `bootstrap-linux.sh` | 第 102 行 | 改写注释，见下 |
| `.claude/rules/shell-style.md` | 第 51 行 | 示意代码 `_MODULES=(ghostty git rust nvim zellij zsh)` 中移除 `zellij` |

## 两处需要说明的细节

### guide 章节的替代内容

两份 guide 的 Zellij 章节各有约 100 行（英文）与约 170 行（中文），包含模式系统、复制粘贴、session 管理与 tmux 命令对照表。这些内容在模块删除后不再描述这个 repo 实际安装的东西，整章删除。

原位置保留一句说明，英文版：

> **Terminal multiplexing** is provided by Rex's built-in multiplexer. Rex is not
> managed by this repo — see its documentation for session, window and pane usage.

中文版：

> **终端复用**由 Rex 内置的 multiplexer 承担。Rex 不由本 repo 管理，session、window 与 pane 的用法见其官方文档。

Rex 的配置存放于 macOS `com.superlogical.rex` user defaults 而非配置文件，与模块契约冲突，因此本 repo 不对它做任何管理——这一行只是指引，不暗示任何自动化。

### `bootstrap-linux.sh` 的注释

第 102 行的注释把 zellij 当作需要 OpenSSL 构建依赖的示例：

```bash
# Crates like zellij vendor OpenSSL (openssl-sys with features = ["vendored"])
```

`perl-core` 等包**保持不动**。删除它们有可能影响 Fedora 上的其他构建（cargo 生态中 vendor OpenSSL 的 crate 不止一个），而保留它们的代价仅是多装几个包。只把注释改为不指名具体模块的表述：

```bash
# Some cargo-built crates vendor OpenSSL (openssl-sys with features = ["vendored"])
```

## 遗留状态

已经运行过 `install.sh` 的机器上会残留两样东西：

- `~/.config/zellij/config.kdl`（及其所在目录）
- `~/.cargo/bin/zellij` 二进制

模块删除后，`uninstall.sh` 不再知晓它们的存在，无法清理。这是接受的行为：在 `uninstall.sh` 之外增加一次性清理逻辑，对一个个人 dotfiles 仓库而言不值得。手动清理命令写入 change 文档：

```bash
rm -rf ~/.config/zellij && cargo uninstall zellij
```

## 本地清理（不属于仓库改动）

`.claude/settings.local.json` 中存在三条 zellij 相关的权限条目：

```
"WebFetch(domain:zellij.dev)"
"Bash(zellij *)"
"Bash(~/.cargo/bin/zellij --version)"
```

该文件**未被 git 跟踪**：它被全局 gitignore（`~/.config/git/ignore` 中的 `**/.claude/settings.local.json`）忽略，`git ls-files` 与 `git log` 均查不到它，因此它不属于本仓库的改动范围，也不会出现在任何 commit 中。

这些权限条目在 zellij 删除后成为无效残留。已在本机清理（`allow` 数组 194 → 191 项），记录于此仅备查。其他人的克隆不会有这个文件，无需处理。

## 验证

### 自动化

`tests/test_install.sh` 在修改后应完整通过。CI 的三个环境（macOS runner、Ubuntu 容器、Fedora 容器）都会执行：

1. `install.sh` —— 不再安装 zellij，其余模块不受影响。
2. 断言阶段 —— 删除的三组 zellij 断言不再执行。
3. `uninstall.sh` —— 不再有 zellij 的 `uninstall()` 被调用。

由于 `lib/modules.sh` 是唯一清单来源，无需同步其他位置的模块列表。

### 手动

1. `./install.sh --list` —— zellij 不再出现，且不报错。
2. `./install.sh --only git,zellij` —— 应输出 `error: unknown module: zellij` 并提示运行 `--list`，随后中止。该行为由 `lib/modules.sh:117-121` 的 `modules::filter` 保证：它先对每个 token 校验是否存在于 `DOTFILES_MODULES`，未知即返回 1。删除 zellij 后这条路径的行为自然成立，无需额外代码。
3. `grep -ri zellij` 全仓库（排除 `docs/changes/` 历史记录）—— 应无任何输出。

## 文档

除上表中的 guide 与 README 修改外，本改动本身通过 `docs/changes/2026-12-16-remove-zellij/` 记录，无需额外文档。
