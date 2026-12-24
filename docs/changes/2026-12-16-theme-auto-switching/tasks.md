# 主题自适应（跟随本地终端亮/暗外观）实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 将仓库内五个模块从写死的 Catppuccin 暗色主题切换为跟随本地终端亮/暗外观（含跨 SSH 场景），并同步更新集成测试、模块文档、用户指南与 README。

**Architecture:** 按 `design.md` 的三层模型独立改造 5 个模块，坚持零自定义主题覆写、贴近上游默认：`ghostty` 配对 `dark:`/`light:` 内置主题；`bat`（`>= 0.25.0`）与 `delta`（`>= 0.24.0`）依赖 OSC 11 自动探测并配置亮/暗双主题槽；`lazygit`（`>= 0.66.0`）采用 Mode 2031 + OSC 11 原生 `gui.colorScheme: auto`（100% 上游默认、零主题覆写）+ `git.diffRenderers`（`delta --{{colorScheme}} --paging=never`），写入 `$(lazygit --print-config-dir)/config.yml` 并彻底省去 `~/.zshrc` 托管块；`fzf`（裸 `--color=16`，100% 上游 `Default16`）与 `starship`（零配置上游默认，不生成 `~/.config/starship.toml`）继承终端 ANSI-16 调色板并移除全部外部 Catppuccin 主题依赖。不在模块脚本内添加一次性旧版本兼容/迁移代码，已有机器的一次性清理以文档与提交信息形式提供。

**Tech Stack:** Bash 5、`core::check_installed` / `core::version_ge` / `core::run_cmd` / `core::ensure_block`、shellcheck、shfmt、GitHub Actions 集成测试（macOS runner + Ubuntu/Fedora 容器）。

## 提交粒度（共 3 个 commit）

单个 Task 不再各自提交。全部 Task 完成后按下表提交——使用者的约束是「代码与文档分开」，测试属于代码的一部分，因此与代码同一 commit，保证每个 commit 的 CI 都是绿的：

| # | 内容 | 涉及 Task |
|---|---|---|
| 1 | `docs:` 设计文档与实施计划（`docs/changes/2026-12-16-theme-auto-switching/`） | — （先提，见 Task 11 Step 1） |
| 2 | `feat:` 全部代码：5 个模块、`tests/test_install.sh` | Task 1–6 |
| 3 | `docs:` 全部用户文档：2 份 README、2 份 guide、5 份模块文档 | Task 7–9 |

代码合入后再建 4 个 GitHub issue（Task 12）。

## Global Constraints

- 所有 shell 脚本须通过 `bash -n`、`shellcheck` 与 `shfmt -d`（项目 PostToolUse hook 会在保存 `.sh` 时自动校验并格式化）。
- 严格遵守 `.claude/rules/shell-style.md`：`printf` 而非 `echo`、`[[ ]]` 而非 `[ ]`、`command -v` 而非 `which`、`>/dev/null 2>&1` 而非 `&>/dev/null`、模块内不用 `readonly`、不写原始 `printf` 输出信息日志（一律走 `core::log` / `core::summary`）。
- **`tests/test_install.sh` 不得在本机运行**——它会真实修改当前环境（`CLAUDE.md` 明确禁止）。本地只做静态检查；端到端安装/卸载由 CI 执行，亮/暗切换行为由文末手动验证清单在 Rex 中验证。
- 不在 `modules/git.sh`、`modules/fzf.sh` 或 `modules/starship.sh` 中写一次性旧版本迁移/兼容清理逻辑（例如 `install()` 中 `--unset` 旧 key、删除旧 fzf clone 或删除旧 `starship.toml`）；已有机器按文末手动清理步骤处理。
- 代码、注释、英文文档（`docs/modules/*.md`、`docs/guide.md`、`README.md`）一律英文；`docs/guide.zh-CN.md` 与 `README.zh-CN.md` 保持中文。
- 本计划所有行号基于 commit `5d7b9db`（`zellij` 已在 `b3f689d` 移除）。若工作区 HEAD 不同，先核对行号再修改。
- **不修改 `lib/core.sh`**。三个工具的版本门控各自留在模块内，形状为 `core::check_installed` → 取版本 → `core::version_ge`（对齐 `modules/git.sh` 的 `git_version`）。不抽通用 helper、不在安装后复检版本，理由见 `design.md` §0。
- 版本号提取必须**按字段精确匹配**，不要用贪婪正则或「取第一个 semver」这类启发式（`design.md` §0 记录了由此产生的 bug）。

---

### Task 1: `modules/ghostty.sh` — 亮暗主题配对

**Files:**
- Modify: `modules/ghostty.sh:19-24`

**Interfaces:**
- Consumes: Ghostty 内置主题 `Catppuccin Mocha` 与 `Catppuccin Latte`。
- Produces: `~/.config/ghostty/config` 写入 `theme = light:Catppuccin Latte,dark:Catppuccin Mocha`（官方文档给出的书写顺序），Ghostty 跟随系统外观自动切换调色板。

- [ ] **Step 1: 修改主题行**

将 `modules/ghostty.sh:19-24`：

```bash
  cat >"${_GHOSTTY_CONFIG}" <<'CONF'
theme = Catppuccin Mocha
font-family = "Hack Nerd Font Mono"
font-size = "15"
macos-option-as-alt = true
CONF
```

改为：

```bash
  cat >"${_GHOSTTY_CONFIG}" <<'CONF'
theme = light:Catppuccin Latte,dark:Catppuccin Mocha
font-family = "Hack Nerd Font Mono"
font-size = "15"
macos-option-as-alt = true
CONF
```

- [ ] **Step 2: 静态检查**

```bash
bash -n modules/ghostty.sh && shellcheck modules/ghostty.sh && shfmt -d modules/ghostty.sh
```

预期输出：无输出（退出码 0）。

---

### Task 2: `modules/cli-tools.sh` — bat 自适应与 `>= 0.25.0` 版本门控

**Files:**
- Modify: `modules/cli-tools.sh:34-72`

**Interfaces:**
- Consumes: `core::check_installed`、`core::version_ge`、`core::run_cmd`、`bat --config-dir`。
- Produces: `bat < 0.25.0` 时自动 `cargo install --locked bat`；`~/.config/bat/config` 写入 `--theme-dark="Catppuccin Mocha"` 与 `--theme-light="Catppuccin Latte"`，不写 `--theme=` 行以保留默认 `auto`。

- [ ] **Step 1: 更新模块常量（第 34 行）**

将：

```bash
_CLI_BAT_THEME="Catppuccin Mocha"
```

改为：

```bash
# Minimum bat version required for --theme-dark / --theme-light options.
_CLI_BAT_MIN_VERSION="0.25.0"
_CLI_BAT_THEME_DARK="Catppuccin Mocha"
_CLI_BAT_THEME_LIGHT="Catppuccin Latte"
```

- [ ] **Step 2: 在 `_cli::install_cargo_tools()` 中加入 `bat >= 0.25.0` 版本门控（第 42-55 行）**

`bat` 是唯一需要版本门控的 crate，其余沿用 `core::check_installed`。拆出 `_cli::install_bat()` 保持循环体简洁：

```bash
# Install Rust-based CLI tools via cargo.
_cli::install_cargo_tools() {
  local i

  for i in "${!_CLI_CARGO_CRATES[@]}"; do
    # bat needs a version gate rather than a plain presence check: a bat older
    # than _CLI_BAT_MIN_VERSION rejects the options _cli::configure_bat writes.
    if [[ "${_CLI_CARGO_BINARIES[${i}]}" == "bat" ]]; then
      _cli::install_bat || return 1
      continue
    fi

    if core::check_installed "${_CLI_CARGO_BINARIES[${i}]}"; then
      core::log INFO "Already installed: ${_CLI_CARGO_BINARIES[${i}]}"
      core::summary "    ✓ ${_CLI_CARGO_BINARIES[${i}]} already installed"
    else
      core::run_cmd "Installing ${_CLI_CARGO_CRATES[${i}]}" cargo install --locked "${_CLI_CARGO_CRATES[${i}]}" || return 1
      core::summary "    ✓ ${_CLI_CARGO_BINARIES[${i}]} installed via cargo"
    fi
  done
}

# Install bat, upgrading it when the installed version predates the
# --theme-dark / --theme-light options written by _cli::configure_bat.
_cli::install_bat() {
  local bat_version=""
  if core::check_installed bat; then
    bat_version="$(bat --version | awk '{print $2}')"
  fi

  if [[ -n "${bat_version}" ]] && core::version_ge "${bat_version}" "${_CLI_BAT_MIN_VERSION}"; then
    core::log INFO "Already installed: bat (${bat_version})"
    core::summary "    ✓ bat already installed"
  else
    core::run_cmd "Installing bat" cargo install --locked bat || return 1
    core::summary "    ✓ bat installed via cargo"
  fi
}
```

- [ ] **Step 3: 更新 `_cli::configure_bat()`（第 62-72 行）**

将：

```bash
# Write bat config file with catppuccin-mocha theme (built-in since bat 0.25+).
_cli::configure_bat() {
  local config_dir
  config_dir="$(bat --config-dir)"
  local config_file="${config_dir}/config"

  mkdir -p "${config_dir}"
  printf '%s\n' "--theme=\"${_CLI_BAT_THEME}\"" >"${config_file}"
  core::log INFO "Wrote bat config: ${config_file}"
  core::summary "    ✓ bat config → ${config_file} (${_CLI_BAT_THEME})"
}
```

改为（注意不写 `--theme=` 行，同步更新注释和 summary 文案）：

```bash
# Write bat config with dark/light Catppuccin themes (built-in since bat 0.25+).
# Omit --theme so bat's default "auto" probes the terminal via OSC 11.
_cli::configure_bat() {
  local config_dir
  config_dir="$(bat --config-dir)"
  local config_file="${config_dir}/config"

  mkdir -p "${config_dir}"
  printf '%s\n' \
    "--theme-dark=\"${_CLI_BAT_THEME_DARK}\"" \
    "--theme-light=\"${_CLI_BAT_THEME_LIGHT}\"" >"${config_file}"
  core::log INFO "Wrote bat config: ${config_file}"
  core::summary "    ✓ bat config → ${config_file} (auto: ${_CLI_BAT_THEME_DARK} / ${_CLI_BAT_THEME_LIGHT})"
}
```

- [ ] **Step 4: 静态检查**

```bash
bash -n modules/cli-tools.sh && shellcheck modules/cli-tools.sh && shfmt -d modules/cli-tools.sh
```

预期输出：无输出（退出码 0）。

---

### Task 3: `modules/git.sh` — delta（`>= 0.24.0`）与 lazygit（`>= 0.66.0`）原生亮/暗自适应

**Files:**
- Modify: `modules/git.sh:12`（头部注释）
- Modify: `modules/git.sh:23-28`（常量）
- Modify: `modules/git.sh:67-84`（`_git::install_tools`：`delta >= 0.24.0` 与 `lazygit >= 0.66.0` 版本门控）
- Modify: `modules/git.sh:86-140`（删除 `_git::latest_theme_tag`，重写 `_git::configure_lazygit`）
- Modify: `modules/git.sh:210-224`（`_git::configure_workflow`）
- Modify: `modules/git.sh:379-414`（`uninstall`）

**Interfaces:**
- Consumes: `core::check_installed`、`core::version_ge`、`core::run_cmd`、`lazygit --print-config-dir`、`git config --global`。
- Produces: `delta < 0.24.0` 时自动 `cargo install --locked git-delta`；`lazygit < 0.66.0` 时自动 `go install github.com/jesseduffield/lazygit@latest`；`~/.gitconfig` 写入 `[delta "dark"]` / `[delta "light"]` 语法主题且不写 `delta.dark`；`"$(lazygit --print-config-dir)/config.yml"` 写入极简配置（`gui.nerdFontsVersion: "3"`、`gui.colorScheme: auto`、`git.diffRenderers` `delta --{{colorScheme}} --paging=never`，零主题覆写），不再克隆 `catppuccin/lazygit` 也不再向 `~/.zshrc` 写块；`uninstall()` 清理 `[delta]` / `[delta "dark"]` / `[delta "light"]` 及 `lazygit` 配置文件。

- [ ] **Step 1: 更新头部注释与常量（第 12、23-28 行）**

1. 将第 12 行 `#   - lazygit catppuccin-mocha theme via --use-config-file merge` 改为：

```bash
#   - lazygit config (Nerd Font v3 icons, colorScheme=auto, delta diffRenderer)
```

2. 将第 23-27 行常量：

```bash
_GIT_GLOBAL_IGNORE="${HOME}/.config/git/ignore"
_GIT_LAZYGIT_CONFIG="${HOME}/.config/lazygit/config.yml"
_GIT_LAZYGIT_THEME_REPO="https://github.com/catppuccin/lazygit.git"
_GIT_LAZYGIT_THEME_DIR="${HOME}/.local/share/lazygit/catppuccin"
_GIT_LAZYGIT_THEME_FILE="${_GIT_LAZYGIT_THEME_DIR}/themes-mergable/mocha/blue.yml"
```

改为（移除 `catppuccin/lazygit` 相关常量与写死的路径，新增 delta 与 lazygit 最低版本常量）：

```bash
_GIT_GLOBAL_IGNORE="${HOME}/.config/git/ignore"
# Minimum delta version supporting [delta "dark"] / [delta "light"] subsections.
_GIT_DELTA_MIN_VERSION="0.24.0"
# Minimum lazygit version supporting gui.colorScheme=auto and diffRenderers {{colorScheme}}.
_GIT_LAZYGIT_MIN_VERSION="0.66.0"
```

- [ ] **Step 2: 在 `_git::install_tools()` 中加入 `delta >= 0.24.0` 与 `lazygit >= 0.66.0` 版本门控（第 67-84 行）**

将 `_git::install_tools()` 改为（两者各自 `core::check_installed` → 取版本 → `core::version_ge`）：

```bash
# Install delta (diff pager) and lazygit (git TUI), both version-gated.
# A plain presence check is not enough: delta below _GIT_DELTA_MIN_VERSION
# silently ignores the [delta "dark"] / [delta "light"] sections, and lazygit
# below _GIT_LAZYGIT_MIN_VERSION silently ignores every key in the config
# written here (it skips unknown YAML fields rather than erroring).
_git::install_tools() {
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

  local lazygit_version=""
  if core::check_installed lazygit; then
    # lazygit --version prints comma-separated fields and ends with git's own
    # version, e.g. "commit=, build source=Homebrew, version=0.68.0, os=darwin,
    # arch=arm64, git version=2.39.5". Split on commas and match the version
    # field exactly, so "git version=" cannot be picked up instead. A source
    # build without ldflags reports "unversioned" and yields an empty string.
    lazygit_version="$(lazygit --version | tr ',' '\n' | sed -nE 's/^ *version=v?([0-9.]+)$/\1/p')"
  fi

  if [[ -n "${lazygit_version}" ]] && core::version_ge "${lazygit_version}" "${_GIT_LAZYGIT_MIN_VERSION}"; then
    core::log INFO "Already installed: lazygit (${lazygit_version})"
    core::summary "    ✓ lazygit already installed"
  else
    core::run_cmd "Installing lazygit" go install github.com/jesseduffield/lazygit@latest || return 1
    core::summary "    ✓ lazygit installed via go"
  fi
}
```

**不要**写成 `sed -nE 's/.*version=v?([0-9]+\.[0-9]+\.[0-9]+).*/\1/p'`：`.*` 贪婪会取到输出结尾的 `git version=2.39.5`（实测返回 `2.39.5`），门控恒真、lazygit 永不升级，而旧版 lazygit 对未知 YAML 键静默忽略，于是 CI 全绿、功能全失。也**不要**改成「取第一个 semver」那类启发式（见 `design.md` §0）。

- [ ] **Step 3: 删除 `_git::latest_theme_tag()` 并重写 `_git::configure_lazygit()`（第 86-140 行）**

删除整个 `_git::latest_theme_tag()`，将 `_git::configure_lazygit()` 改为（使用 `lazygit --print-config-dir`，零主题覆写、100% 沿用上游默认，仅配置 `nerdFontsVersion`、`gui.colorScheme: auto` 与 `git.diffRenderers`，不再克隆外部主题仓库也不再触碰 `~/.zshrc`）：

```bash
# Write minimal lazygit config: Nerd Font v3 icons, native dark/light auto-switching
# (lazygit >= 0.66.0 upstream defaults, zero theme overrides), and delta diffRenderer.
_git::configure_lazygit() {
  local config_dir
  config_dir="$(lazygit --print-config-dir)"
  local config_file="${config_dir}/config.yml"

  mkdir -p "${config_dir}"
  cat >"${config_file}" <<'YAML'
gui:
  # Use Nerd Font v3 icons in lazygit UI (pairs with Hack Nerd Font installed by font module)
  nerdFontsVersion: "3"
  # Already lazygit's default (>= 0.66.0): detect the terminal's dark/light
  # background via OSC 11 + DEC Mode 2031. Stated here as documentation only.
  colorScheme: auto
git:
  # Verbatim from lazygit's docs/Custom_DiffRenderers.md; --{{colorScheme}}
  # expands to --dark or --light so delta matches the terminal.
  diffRenderers:
    - command: delta --{{colorScheme}} --paging=never
YAML
  core::log INFO "Wrote lazygit config: ${config_file}"
  core::summary "    ✓ config → ${config_file} (colorScheme=auto + delta diffRenderer)"
}
```

- [ ] **Step 4: 更新 `_git::configure_workflow()` 中的 delta 配置与注释（第 210-224 行）**

将：

```bash
  # Enable n/N navigation between diff hunks in delta
  git config --global delta.navigate true
  # Tell delta we use a dark terminal background (affects syntax theme selection)
  git config --global delta.dark true
  # Show line numbers with colored +/- markers in the gutter
  git config --global delta.line-numbers true
  # Consistent catppuccin-mocha syntax theme (shared with bat via built-in themes)
  git config --global delta.syntax-theme "Catppuccin Mocha"
```

改为（刻意不在 `install()` 中加旧 key `--unset` 兼容代码；已有机器按手动清理步骤处理）：

```bash
  # Enable n/N navigation between diff hunks in delta
  git config --global delta.navigate true
  # Show line numbers with colored +/- markers in the gutter
  git config --global delta.line-numbers true
  # Per-mode syntax themes (delta >= 0.24.0): omit delta.dark so delta probes
  # terminal background via OSC 11 (detect-dark-light defaults to auto).
  git config --global delta.dark.syntax-theme "Catppuccin Mocha"
  git config --global delta.light.syntax-theme "Catppuccin Latte"
```

- [ ] **Step 5: 更新 `uninstall()` 中的 delta 子节与 lazygit 清理（第 379-410 行）**

1. 在 Delta 清理处补充子节移除（`--remove-section delta` 不会删除 `[delta "dark"]` / `[delta "light"]`）：

```bash
  # Delta
  git config --global --unset core.pager 2>/dev/null || true
  git config --global --unset interactive.diffFilter 2>/dev/null || true
  git config --global --remove-section delta 2>/dev/null || true
  git config --global --remove-section delta.dark 2>/dev/null || true
  git config --global --remove-section delta.light 2>/dev/null || true
```

2. 将第 400-410 行 Lazygit 清理与日志改为（按 `lazygit --print-config-dir` 定位，失败时按 `DOTFILES_OS` 回退；不再操作 `~/.local/share/lazygit/catppuccin` 或 `~/.zshrc`）：

```bash
  # Lazygit config
  local lazygit_dir
  lazygit_dir="$(lazygit --print-config-dir 2>/dev/null)" || {
    case "${DOTFILES_OS}" in
    mac) lazygit_dir="${HOME}/Library/Application Support/lazygit" ;;
    *) lazygit_dir="${HOME}/.config/lazygit" ;;
    esac
  }
  rm -f "${lazygit_dir}/config.yml"

  core::log INFO "Removed git config, lazygit config, global gitignore"
  core::summary "    ✓ removed git config entries"
  core::summary "    ✓ removed ${lazygit_dir}/config.yml"
  core::summary "    ✓ removed ~/.config/git/ignore"
```

- [ ] **Step 6: 静态检查**

```bash
bash -n modules/git.sh && shellcheck modules/git.sh && shfmt -d modules/git.sh
```

预期输出：无输出（退出码 0）。

---

### Task 4: `modules/fzf.sh` — 切换裸 `--color=16`（上游 `Default16`）并移除 `catppuccin/fzf` 依赖

**Files:**
- Modify: `modules/fzf.sh:5-137`

**Interfaces:**
- Consumes: `core::pkg_install`、`core::ensure_block`、`core::remove_block`。
- Produces: `~/.config/dotfiles/fzf.zsh` 使用裸 `--color=16`（100% 上游 `Default16`，继承终端调色板）；不再克隆外部 `catppuccin/fzf` 仓库，移除网络依赖。

- [ ] **Step 1: 更新头部注释（第 5-14 行）**

将第 7 行 `#   - Catppuccin Mocha theme (cloned from https://github.com/catppuccin/fzf)` 改为：

```bash
#   - ANSI 16-color mode (--color=16, upstream Default16, inherits terminal palette)
```

- [ ] **Step 2: 删除 `_FZF_THEME_REPO`、`_FZF_THEME_DIR` 与 `_fzf::clone_theme()`（第 24-39 行）**

保留 `_FZF_INIT_SCRIPT="${DOTFILES_CONFIG_DIR}/fzf.zsh"`，删除 `_FZF_THEME_REPO`、`_FZF_THEME_DIR` 与整个 `_fzf::clone_theme()` 函数。

- [ ] **Step 3: 更新 `_fzf::write_config()` 中生成的 `fzf.zsh`（第 48-55 行）**

将：

```bash
# Catppuccin Mocha theme
# Source: https://github.com/catppuccin/fzf/blob/main/themes/catppuccin-fzf-mocha.sh
[[ -f "${HOME}/.local/share/fzf/catppuccin/themes/catppuccin-fzf-mocha.sh" ]] && \
  source "${HOME}/.local/share/fzf/catppuccin/themes/catppuccin-fzf-mocha.sh"

# Layout and behavior defaults
export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS} --height=60% --layout=reverse --border --info=inline"
```

改为（该行只插入 `--color=16` 这一个参数，其余保持原样；同时为 `FZF_CTRL_T_OPTS` 与 `fzf-grep-widget` 中的两处 `bat` 预览命令补充 `--theme=ansi`，使亮/暗模式预览均清晰可读）：

```bash
# Layout and behavior defaults (--color=16 uses upstream Default16 and inherits terminal palette)
export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS} --color=16 --height=60% --layout=reverse --border --info=inline"
```

并将两处 `bat` 预览分别改为：

```bash
export FZF_CTRL_T_OPTS="--preview 'bat --color=always --theme=ansi --style=numbers --line-range :300 {}' --select-1 --exit-0"
```

```bash
        --preview 'bat --color=always --theme=ansi {1} --highlight-line {2}' \
```

- [ ] **Step 4: 精简 `install()` 与 `uninstall()`（第 120-137 行）**

将：

```bash
install() {
  core::pkg_install fzf || return 1
  _fzf::clone_theme || return 1
  _fzf::write_config || return 1
}

uninstall() {
  core::remove_block "${HOME}/.zshrc" "fzf"
  core::summary "    ✓ removed fzf block from ~/.zshrc"

  rm -f "${_FZF_INIT_SCRIPT}"
  core::log INFO "Removed ${_FZF_INIT_SCRIPT}"
  core::summary "    ✓ removed ~/.config/dotfiles/fzf.zsh"

  rm -rf "${_FZF_THEME_DIR}"
  core::log INFO "Removed catppuccin theme: ${_FZF_THEME_DIR}"
  core::summary "    ✓ removed catppuccin theme clone"
}
```

改为（不保留旧目录的兼容删除代码；已有机器按手动清理步骤处理）：

```bash
install() {
  core::pkg_install fzf || return 1
  _fzf::write_config || return 1
}

uninstall() {
  core::remove_block "${HOME}/.zshrc" "fzf"
  core::summary "    ✓ removed fzf block from ~/.zshrc"

  rm -f "${_FZF_INIT_SCRIPT}"
  core::log INFO "Removed ${_FZF_INIT_SCRIPT}"
  core::summary "    ✓ removed ~/.config/dotfiles/fzf.zsh"
}
```

- [ ] **Step 5: 静态检查**

```bash
bash -n modules/fzf.sh && shellcheck modules/fzf.sh && shfmt -d modules/fzf.sh
```

预期输出：无输出（退出码 0）。

---

### Task 5: `modules/starship.sh` — 零配置上游默认（不再生成 `starship.toml`）

**Files:**
- Modify: `modules/starship.sh:1-49`

**Interfaces:**
- Consumes: `core::check_installed`、`core::run_cmd`、`core::ensure_block`、`core::remove_block`。
- Produces: 仅安装 `starship` 二进制并管理 `~/.zshrc` 中的 `eval "$(starship init zsh)"` 块；不生成也不删除 `~/.config/starship.toml`（使用 Starship 内置 ANSI-16 上游默认）。

- [ ] **Step 1: 精简重写 `modules/starship.sh`**

将文件内容更新为：

```bash
#!/usr/bin/env bash
# modules/starship.sh — Starship prompt (upstream ANSI-16 defaults, zero config)
# https://github.com/starship/starship
# Platform: all
# shellcheck disable=SC2034  # module interface vars are read by the installer when sourced
set -euo pipefail
IFS=$'\n\t'

MODULE_NAME="starship"
MODULE_DESC="Starship prompt (upstream ANSI-16 defaults)"
MODULE_PLATFORM="all"
MODULE_DEPS=("rust")

# Install starship via cargo (avoids official curl installer's /usr/local/bin
# assumption which fails on Apple Silicon Macs where that directory doesn't exist).
# Intentionally writes no ~/.config/starship.toml: Starship's built-in defaults
# already use pure ANSI-16 across core modules, automatically inheriting the
# local terminal's active light/dark palette with zero maintenance.
install() {
  if ! core::check_installed starship; then
    core::run_cmd "Installing starship" cargo install --locked starship || return 1
    core::summary "    ✓ installed via cargo"
  else
    core::log INFO "starship already installed"
    core::summary "    ✓ starship already installed"
  fi

  # shellcheck disable=SC2016
  core::ensure_block "${HOME}/.zshrc" "starship" 'eval "$(starship init zsh)"'
  core::summary "    ✓ config → ~/.zshrc (starship init zsh; upstream defaults)"
}

uninstall() {
  core::remove_block "${HOME}/.zshrc" "starship"
  core::summary "    ✓ removed block from ~/.zshrc"
}
```

- [ ] **Step 2: 静态检查**

```bash
bash -n modules/starship.sh && shellcheck modules/starship.sh && shfmt -d modules/starship.sh
```

预期输出：无输出（退出码 0）。

> **2026-12-24 评审确认：** 此处维持「零配置、不生成 `starship.toml`」。已评估的替代方案是写一份 ~16 行、只用 ANSI 色名的 `starship.toml`（实测 starship 1.25.0 的 palette 值接受 `yellow` / `purple` / `blue` / `bright-black` 等 ANSI 名，输出为纯 SGR、零 `38;2;` 真彩序列），用以保留现有的 󰄛 图标与 `directory.truncation_length = 4`。经使用者确认后选择零配置：代价是提示符外观回归上游默认（上游默认本身也是纯 ANSI-16，形状与 git/状态显示一致，差别仅在 󰄛 图标、目录截断长度与目录色由蓝变青），收益是模块彻底不托管任何配置文件。

---

### Task 6: `tests/test_install.sh` — 修复 grep `--` 参数并更新安装/卸载断言

**Files:**
- Modify: `tests/test_install.sh:45-56`（`assert_file_contains` / `assert_file_not_contains`）
- Modify: `tests/test_install.sh:92`（`.zshrc` 重复块校验列表移除 `lazygit`）
- Modify: `tests/test_install.sh:120-140`（fzf 与 bat 安装断言）
- Modify: `tests/test_install.sh:164-175`（lazygit 与 delta 安装断言）
- Modify: `tests/test_install.sh:200-208`（ghostty 与 starship 安装断言）
- Modify: `tests/test_install.sh:272,277`（移除 starship.toml 与 fzf 主题目录卸载断言）
- Modify: `tests/test_install.sh:296-300`（更新 lazygit 卸载断言并补充 delta 子节卸载断言）

**Interfaces:**
- Consumes: Task 1–5 写入的配置文件与卸载清理行为。
- Produces: CI 三环境完整覆盖新配置内容（含 `lazygit --print-config-dir` 跨平台路径）与 `delta.dark`/`delta.light` 卸载清理的断言。

- [ ] **Step 1: 为 `assert_file_contains` 与 `assert_file_not_contains` 补 `--`（第 45-56 行）**

将：

```bash
assert_file_contains() {
  assert "file ${1} contains '${2}'" grep -q "${2}" "${1}"
}

assert_file_not_contains() {
  if grep -q "${2}" "${1}"; then
```

改为：

```bash
assert_file_contains() {
  assert "file ${1} contains '${2}'" grep -q -- "${2}" "${1}"
}

assert_file_not_contains() {
  if grep -q -- "${2}" "${1}"; then
```

- [ ] **Step 2: 从 `.zshrc` 重复块校验列表中移除 `lazygit`（第 92 行）**

将：

```bash
for block_id in fzf zoxide sheldon atuin starship ssh lazygit; do
```

改为：

```bash
for block_id in fzf zoxide sheldon atuin starship ssh; do
```

- [ ] **Step 3: 更新 Phase 2 中 fzf 与 bat 断言（第 120-140 行）**

1. 删除第 121 行 `assert_dir_exists "${HOME}/.local/share/fzf/catppuccin"`。
2. 将第 124 行 `assert_file_contains "${HOME}/.config/dotfiles/fzf.zsh" "catppuccin-fzf-mocha"` 改为（同时断言两处 `bat` 预览含 `--theme=ansi`）：

```bash
assert_file_contains "${HOME}/.config/dotfiles/fzf.zsh" "--color=16"
assert_file_contains "${HOME}/.config/dotfiles/fzf.zsh" "bat --color=always --theme=ansi --style=numbers"
assert_file_contains "${HOME}/.config/dotfiles/fzf.zsh" "bat --color=always --theme=ansi {1} --highlight-line {2}"
```

3. 将第 139 行 `assert_file_contains "${HOME}/.config/bat/config" "Catppuccin Mocha"` 改为：

```bash
assert_file_contains "${HOME}/.config/bat/config" '--theme-dark="Catppuccin Mocha"'
assert_file_contains "${HOME}/.config/bat/config" '--theme-light="Catppuccin Latte"'
assert_file_not_contains "${HOME}/.config/bat/config" "^--theme="
```

- [ ] **Step 4: 更新 Phase 2 中 lazygit、delta、ghostty 与 starship 断言（第 164-175、200-208 行）**

1. 将第 164-168 行 lazygit 断言：

```bash
assert_command lazygit
assert_file_exists "${HOME}/.config/lazygit/config.yml"
assert_file_contains "${HOME}/.config/lazygit/config.yml" "nerdFontsVersion"
assert_dir_exists "${HOME}/.local/share/lazygit/catppuccin"
assert_file_contains "${HOME}/.zshrc" "BEGIN dotfiles:lazygit"
```

改为（局部变量，Phase 4 自行重算一次——不要跨 Phase 复用全局变量，那会让断言依赖 Phase 执行顺序）：

```bash
assert_command lazygit
lazygit_config="$(lazygit --print-config-dir)/config.yml"
assert_file_exists "${lazygit_config}"
assert_file_contains "${lazygit_config}" "nerdFontsVersion"
assert_file_contains "${lazygit_config}" "colorScheme: auto"
assert_file_contains "${lazygit_config}" "diffRenderers:"
assert_file_contains "${lazygit_config}" "delta --{{colorScheme}}"
```

2. 在第 171 行 `assert "git core.pager is delta" ...` 下方新增：

```bash
assert "git delta.dark.syntax-theme is Catppuccin Mocha" test "$(git config --global delta.dark.syntax-theme)" = "Catppuccin Mocha"
assert "git delta.light.syntax-theme is Catppuccin Latte" test "$(git config --global delta.light.syntax-theme)" = "Catppuccin Latte"
assert "git delta.dark is unset" test -z "$(git config --global delta.dark 2>/dev/null || true)"
```

3. 在第 203 行 `assert_file_contains "${HOME}/.config/ghostty/config" "Hack Nerd Font Mono"` 下方新增：

```bash
  assert_file_contains "${HOME}/.config/ghostty/config" "theme = light:Catppuccin Latte,dark:Catppuccin Mocha"
```

4. 将第 206-207 行 Starship 断言 `assert_file_exists "${HOME}/.config/starship.toml"` 改为（断言 `install()` 不生成 `starship.toml`，走上游默认）：

```bash
# Starship (zero-config upstream defaults — must not create starship.toml)
assert_file_missing "${HOME}/.config/starship.toml"
```

- [ ] **Step 5: 更新 Phase 4 卸载断言（第 272、277、296-300 行）**

1. 删除第 272 行 `assert_file_missing "${HOME}/.config/starship.toml"`（`uninstall()` 不再管理该文件，Phase 2 已断言未创建）。
2. 删除第 277 行 `assert_dir_missing "${HOME}/.local/share/fzf/catppuccin"`。
3. 将第 296-300 行 Git / lazygit 卸载断言：

```bash
assert_file_not_contains "${HOME}/.gitconfig" "defaultBranch"
assert_file_missing "${HOME}/.config/lazygit/config.yml"
assert_dir_missing "${HOME}/.local/share/lazygit/catppuccin"
assert_file_not_contains "${HOME}/.zshrc" "BEGIN dotfiles:lazygit"
assert_file_missing "${HOME}/.config/git/ignore"
```

改为：

```bash
assert_file_not_contains "${HOME}/.gitconfig" "defaultBranch"
assert "git delta.dark.syntax-theme unset" test -z "$(git config --global delta.dark.syntax-theme 2>/dev/null || true)"
assert "git delta.light.syntax-theme unset" test -z "$(git config --global delta.light.syntax-theme 2>/dev/null || true)"
assert_file_not_contains "${HOME}/.gitconfig" '\[delta "dark"\]'
assert_file_not_contains "${HOME}/.gitconfig" '\[delta "light"\]'
assert_file_missing "$(lazygit --print-config-dir)/config.yml"
assert_file_missing "${HOME}/.config/git/ignore"
```

（`uninstall()` 刻意保留 `lazygit` 二进制，因此此处 `lazygit --print-config-dir` 仍可用。）

- [ ] **Step 6: 静态检查（严禁执行脚本）**

```bash
bash -n tests/test_install.sh && shellcheck tests/test_install.sh && shfmt -d tests/test_install.sh
```

预期输出：无输出（退出码 0）。

---

### Task 7: 更新 5 份模块文档

**Files:**
- Modify: `docs/modules/ghostty.md:17`
- Modify: `docs/modules/cli-tools.md:9,25-26`
- Modify: `docs/modules/git.md:22-23,37-40,49-50,152-154`
- Modify: `docs/modules/fzf.md:3-51`
- Modify: `docs/modules/starship.md:1-20`

**Interfaces:**
- Consumes: Task 1–5 最终实现。
- Produces: 五份模块文档与代码完全一致（英文），并顺带修复 `starship.md` 与 `fzf.md` 中既有漂移。

- [ ] **Step 1: 更新 `docs/modules/ghostty.md`**

第 17 行 `- **Theme**: Catppuccin Mocha` 改为 `- **Theme**: light:Catppuccin Latte,dark:Catppuccin Mocha (follows macOS appearance)`。

- [ ] **Step 2: 更新 `docs/modules/cli-tools.md`**

- 第 9 行 hook 说明改为 `write bat config (auto dark/light Catppuccin themes; enforces bat >= 0.25.0)`。
- 第 25-26 行配置说明改为：`~/.config/bat/config` sets `--theme-dark="Catppuccin Mocha"` and `--theme-light="Catppuccin Latte"` (omitting `--theme` so `bat`'s default `auto` probes the terminal via OSC 11).

- [ ] **Step 3: 更新 `docs/modules/git.md`**

- 第 22-23 行 hooks 表：移除 `clone catppuccin theme`、`shell alias` 与 `theme clone + alias`；改为写入极简 lazygit config（Nerd Font v3 icons、`gui.colorScheme: auto` 上游默认零主题覆写、`git.diffRenderers` `delta --{{colorScheme}}`；要求 `delta >= 0.24.0` 与 `lazygit >= 0.66.0`）。
- 第 37-40 行 Configuration files 表：将 lazygit config 路径写为 `$(lazygit --print-config-dir)/config.yml`（macOS `~/Library/Application Support/lazygit/config.yml`，Linux `~/.config/lazygit/config.yml`），删除 `~/.local/share/lazygit/catppuccin/` 与 `~/.zshrc` block `lazygit` 两行。
- 第 49-50 行 **Delta** 摘要改为：`core.pager=delta, interactive.diffFilter, delta.navigate=true, delta.line-numbers=true, delta.dark.syntax-theme="Catppuccin Mocha", delta.light.syntax-theme="Catppuccin Latte"`（说明 `delta >= 0.24.0` 自动升级、省略 `delta.dark` 以启用 OSC 11 自动探测，以及 `uninstall` 清理 `delta` / `delta.dark` / `delta.light`）。
- 第 152-154 行 Notes：删除 `catppuccin/lazygit` alias 与 `git pull` 说明，改为说明 `lazygit >= 0.66.0` 通过 OSC 11 + Mode 2031 使用 100% 上游自适应默认（零主题覆写），并通过 `diffRenderers` 将 `--{{colorScheme}}` 传给 `delta`。

- [ ] **Step 4: 更新 `docs/modules/fzf.md`（同步修正既有漂移）**

- 移除 catppuccin 主题克隆、更新命令与卸载说明；改为裸 `--color=16`（上游 `Default16`，继承终端 ANSI-16 调色板）。
- 顺带修正第 10-11、16 行漂移：配置写入 `~/.config/dotfiles/fzf.zsh`，`~/.zshrc` 的 `fzf` block 仅 `source` 该文件。
- 在 Notes 中注明 `Ctrl+T` / `Ctrl+G` 的 `bat` 预览使用 `--theme=ansi` 以在亮/暗模式与 SSH 下均保持可读（独立 `bat` 仍使用 24-bit Catppuccin），以及旧版 Ubuntu `fzf 0.29.0` 早于 `fzf#4501` 边框修复。

- [ ] **Step 5: 更新 `docs/modules/starship.md`（同步修正既有漂移）**

- 替换旧的 `catppuccin-powerline` preset 描述（第 3-4、10、18 行），准确描述模块零配置使用 Starship 上游默认（不生成 `~/.config/starship.toml`，仅管理 `~/.zshrc` 的 `starship init zsh` 块；内置纯 ANSI-16 跟随本地终端调色板，跨 SSH 生效、scrollback 随切变色）。

（本 Task 不单独提交，与 Task 8–9 合并为「提交 3」。）

---

### Task 8: 更新两份用户指南（`docs/guide.md` 与 `docs/guide.zh-CN.md`）

**Files:**
- Modify: `docs/guide.md:174-175,191-192,310,543,558-559,868,874,1012-1037,1056,1076,1079,1082,1110-1111,1176`
- Modify: `docs/guide.zh-CN.md:163-175,224,265,289,499,507,526-528,829,937-959,977,999,1036`

**Interfaces:**
- Consumes: `design.md` 的三层主题模型与 Task 1–5 最终行为。
- Produces: 中英文用户指南完整反映三层自适应方案、工具说明与配置文件一览（全仓库不再存在任何外部主题克隆或 `lazygit` `.zshrc` block）。

- [ ] **Step 1: 更新 `docs/guide.md`**

- `174–175, 191–192`（starship）：不再提及从 `catppuccin/starship` 拉取 macchiato 或写入 `~/.config/starship.toml`；改为零配置使用 Starship 上游 ANSI-16 默认。
- `310`（bat）：改为 `--theme-dark="Catppuccin Mocha"` / `--theme-light="Catppuccin Latte"`（`--theme` 默认 `auto`）。
- `543, 558–559`（lazygit）：去掉 alias 加载 catppuccin 主题注释，改为说明 `lazygit >= 0.66.0` 使用 `gui.colorScheme: auto` 100% 上游默认（零主题覆写）与 `git.diffRenderers`（`delta --{{colorScheme}}`）自适应切换；配置路径改为 `$(lazygit --print-config-dir)/config.yml`（macOS `~/Library/Application Support/lazygit/config.yml`，Linux `~/.config/lazygit/config.yml`），删除 `~/.local/share/lazygit/catppuccin/` 行。
- `868, 874`（Ghostty）：Theme 表项改为 `light:Catppuccin Latte,dark:Catppuccin Mocha`（跟随系统外观）。
- `1012–1037`（`## Theme`）：按三层模型重写（OSC 11: bat/delta；Mode 2031 + OSC 11: nvim/lazygit >= 0.66；ANSI-16: starship/fzf）；删除已不再适用的 `Updating themes` 代码块（仓库已无外部主题克隆或 curl）。
- `1056`（`~/.zshrc` managed blocks 表）：删除 `lazygit` 行。
- `1076`（`~/.config/bat/config`）、`1079`（lazygit 跨平台配置路径）、`1082`（删除 `~/.config/starship.toml` 行）、`1110–1111`（删除 `~/.local/share/fzf/catppuccin/` 与 `~/.local/share/lazygit/catppuccin/` 两行）、`1176`（`catppuccin themes, nvim config` → `nvim config`）。

- [ ] **Step 2: 更新 `docs/guide.zh-CN.md`**

- `163–175`（starship）：更新为零配置上游默认（不再生成 `~/.config/starship.toml`，仅管理 `~/.zshrc` 初始化块）。
- `224`（fzf）：删除 `~/.local/share/fzf/catppuccin/` 行，注明裸 `--color=16`（上游 `Default16`）。
- `265, 289`（bat）：改为内置 Catppuccin Mocha / Latte，自动探测终端亮/暗模式。
- `499, 507, 526–528`（lazygit）：移除外部「Catppuccin Mocha 主题」克隆与 alias 说明，改为说明 `lazygit >= 0.66.0` 使用 `gui.colorScheme: auto` 100% 上游默认（零主题覆写）与 `git.diffRenderers`（`delta --{{colorScheme}}`）；配置路径改为 `$(lazygit --print-config-dir)/config.yml`（macOS `~/Library/Application Support/lazygit/config.yml`，Linux `~/.config/lazygit/config.yml`），删除 `~/.local/share/lazygit/catppuccin/` 与 `~/.zshrc` `lazygit` block 两行。
- `829`（Ghostty）：`- 主题: light:Catppuccin Latte,dark:Catppuccin Mocha`（跟随 macOS 外观）。
- `937–959`（`## 8. 主题`）：按三层模型重写，对照表涵盖 Ghostty / bat / delta / fzf / starship / lazygit；删除「更新主题」代码块（仓库已无外部主题克隆）。
- `977`（`~/.zshrc` managed blocks 表）：删除 `lazygit` 行；`999` 更新 lazygit 跨平台路径说明；`1036` 删除「更新 git clone 的主题仓库」。

- [ ] **Step 3: 核对两份指南中不再有已废弃的静态引用**

```bash
grep -nE 'catppuccin-fzf-mocha|catppuccin/starship|catppuccin/lazygit|catppuccin_macchiato|--theme="Catppuccin|lazygit/catppuccin|BEGIN dotfiles:lazygit' \
  docs/guide.md docs/guide.zh-CN.md || echo '(guides clean)'
```

预期输出：`(guides clean)`

（本 Task 不单独提交，与 Task 7、9 合并为「提交 3」。）

---

### Task 9: 更新两份 README（`README.md` 与 `README.zh-CN.md`）

**Files:**
- Modify: `README.md:66,69,73,210`
- Modify: `README.zh-CN.md:63,66,70,188`

**Interfaces:**
- Consumes: Task 1–5 模块职责变更。
- Produces: 模块表与「Updating / 更新」章节描述与实际模块一致。

- [ ] **Step 1: 更新 `README.md`**

- 第 66 行 `cli-tools`：`(catppuccin theme)` → `(auto dark/light bat theme)`。
- 第 69 行 `fzf`：`(catppuccin theme)` → `(ANSI-16 theme)`。
- 第 73 行 `starship`：`(catppuccin macchiato)` → `(upstream ANSI-16 defaults)`。
- 第 210 行：移除 `catppuccin themes, `（改为 `the Neovim config repo and sheldon plugins`）。

- [ ] **Step 2: 更新 `README.zh-CN.md`**

- 第 63 行 `cli-tools`：`（catppuccin 主题）` → `（bat 自动亮/暗主题）`。
- 第 66 行 `fzf`：`（catppuccin 主题）` → `（ANSI-16 配色）`。
- 第 70 行 `starship`：`（catppuccin macchiato）` → `（上游 ANSI-16 默认）`。
- 第 188 行：移除 `catppuccin 主题、`（改为 `Neovim 配置仓库、sheldon 插件`）。

- [ ] **Step 3: 核对两份 README**

```bash
grep -nE 'catppuccin macchiato|catppuccin themes|catppuccin 主题' README.md README.zh-CN.md || echo '(READMEs clean)'
```

预期输出：`(READMEs clean)`

（本 Task 不单独提交，与 Task 7–8 合并为「提交 3」。）

---

### Task 10: 全仓库静态终检

**Files:**
- Verify: 全仓库 shell 脚本与文档

**Interfaces:**
- Consumes: Task 1–9 全部产出。
- Produces: 全部静态校验通过。

- [ ] **Step 1: 全量语法检查、shellcheck 与 shfmt 检查**

```bash
for f in lib/*.sh modules/*.sh install.sh uninstall.sh bootstrap-macos.sh bootstrap-linux.sh tests/test_install.sh .claude/hooks/*.sh; do
  bash -n "$f"
done
shellcheck lib/*.sh modules/*.sh install.sh uninstall.sh bootstrap-macos.sh bootstrap-linux.sh tests/test_install.sh .claude/hooks/*.sh
shfmt -d lib modules tests install.sh uninstall.sh bootstrap-macos.sh bootstrap-linux.sh .claude/hooks
```

预期输出：无输出（退出码 0）。

- [ ] **Step 2: 核对仓库中不再残留废弃的 fzf/lazygit/starship/bat/delta 硬编码引用（排除 `docs/changes/` 历史文档）**

```bash
grep -rnE 'catppuccin/fzf|catppuccin-fzf-mocha|catppuccin/lazygit|themes-mergable/mocha|BEGIN dotfiles:lazygit|catppuccin/starship|_STARSHIP_THEME_URL|delta\.dark true|--theme="Catppuccin Mocha"' \
  --exclude-dir=.git --exclude-dir=changes . || echo '(repository clean)'
```

预期输出：`(repository clean)`

- [ ] **Step 3: 只读验证 `./install.sh --list`**

```bash
./install.sh --list
```

预期输出：17 个模块正常列出，退出码 0，且 `starship` 描述已更新。

---

### Task 11: 三个提交

**Files:**
- Commit: 见「提交粒度」表。

**Interfaces:**
- Consumes: Task 1–10 全部产出。
- Produces: 3 个 commit —— 设计文档、代码（含测试）、用户文档。一次性手动清理命令写入代码提交的正文（与 commit `b3f689d` 的惯例一致；后续打 `v1.x` tag 时同步列入 GitHub Release notes）。

- [ ] **Step 1: 提交 1 —— 设计文档与实施计划（最先提，Task 1 开工前即可执行）**

```bash
git add docs/changes/2026-12-16-theme-auto-switching/
git commit -m "docs: add design and implementation plan for theme auto-switching"
```

- [ ] **Step 2: 提交 2 —— 全部代码（含测试）**

```bash
git add modules/ghostty.sh modules/cli-tools.sh modules/git.sh \
  modules/fzf.sh modules/starship.sh tests/test_install.sh
git commit -m "$(cat <<'EOF'
feat: follow the terminal's light/dark appearance across themed modules

Themed tools no longer hardcode a dark Catppuccin flavor. Each follows the
local terminal's appearance, which keeps working over SSH because the probe
travels in-band to the terminal that actually owns the pixels:

- ghostty: theme = light:Catppuccin Latte,dark:Catppuccin Mocha
- bat (>= 0.25.0): --theme-dark / --theme-light, no --theme so the default
  "auto" probes via OSC 11
- delta (>= 0.24.0): [delta "dark"] / [delta "light"] syntax themes, dropping
  delta.dark=true so detection is no longer disabled
- lazygit (>= 0.66.0): upstream gui.colorScheme + git.diffRenderers passing
  --{{colorScheme}} to delta, with zero theme overrides; drops the
  catppuccin/lazygit clone and the ~/.zshrc alias
- fzf: --color=16 (upstream Default16), dropping the catppuccin/fzf clone
- starship: upstream ANSI-16 defaults, no generated starship.toml

Existing machines upgrading in place (without uninstalling first) should run:
  git config --global --unset delta.dark
  git config --global --unset delta.syntax-theme
  rm -rf ~/.local/share/fzf/catppuccin
  rm -rf ~/.local/share/lazygit/catppuccin
  rm -f ~/.config/starship.toml
  # macOS without XDG_CONFIG_HOME (new path is ~/Library/Application Support):
  rm -f ~/.config/lazygit/config.yml
  # macOS, if an older Homebrew build shadows ~/go/bin or ~/.cargo/bin
  # (install.sh reports which one):
  brew uninstall lazygit
  # And delete the `# BEGIN dotfiles:lazygit` .. `# END dotfiles:lazygit` block from ~/.zshrc
EOF
)"
```

- [ ] **Step 3: 提交 3 —— 全部用户文档**

```bash
git add README.md README.zh-CN.md docs/guide.md docs/guide.zh-CN.md docs/modules/
git commit -m "docs: document adaptive light/dark theming"
```

---

### Task 12: 建 4 个 GitHub issue（代码合入后）

**Files:**
- 无（`yangxingwu/dotfiles` 的 GitHub Issues，已确认启用）

**Interfaces:**
- Consumes: `design.md`「遗留问题」。
- Produces: 四条「因上游尚不支持而暂时离开 Catppuccin 配色」的待办各有一个可追踪的 issue，不只躺在设计文档里。

每个 issue 需写明：当前取舍与原因、上游链接、恢复 Catppuccin 的具体改法、验证方式。

- [ ] **Step 1: lazygit —— 无 Catppuccin 主题**

现状：`lazygit >= 0.66.0` 用官方默认暗/亮主题。原因：`catppuccin/lazygit` 的主题文件仍写在单一 `gui.theme` 键下，未适配 `gui.darkTheme` / `gui.lightTheme` 拆分，无法同时引入两套。恢复条件：上游提供拆分文件后，在 `_git::configure_lazygit()` 中引入（届时顺带解决暗色模式选中行对比度问题——默认 ANSI `blue` 与 Mocha `#89b4fa` 叠浅色文字仅约 `1.6:1`）。

- [ ] **Step 2: fzf —— 走上游 `Default16` 而非 Catppuccin**

现状：裸 `--color=16`。原因：这是 fzf 上游的既定设计决策（[fzf#4489](https://github.com/junegunn/fzf/issues/4489)，维护者明确不做 OSC 11 探测），且 ANSI-16 能让 scrollback 中的历史输出一起变色——探测方案做不到。此 issue 以记录与观察为主，附带记录旧版 Ubuntu（`fzf 0.29.0`，早于 [fzf#4501](https://github.com/junegunn/fzf/issues/4501) 的 `dim` 边框修复）下边框偏暗的现象。

- [ ] **Step 3: bat in `fzf --preview` —— `--theme=ansi` 而非 24-bit Catppuccin**

现状：`Ctrl+T` / `Ctrl+G` 的预览命令显式传 `--theme=ansi`（独立运行的 `bat` 仍是 24-bit Catppuccin Mocha / Latte）。原因：`fzf` 独占 `/dev/tty` 且不向预览子进程传递亮/暗状态（[sharkdp/bat#3433](https://github.com/sharkdp/bat/issues/3433)、[junegunn/fzf#4317](https://github.com/junegunn/fzf/issues/4317)、[junegunn/fzf#4151](https://github.com/junegunn/fzf/issues/4151)）。恢复条件：上游支持传递亮/暗状态或安全转发 OSC 11 后移除这两处 `--theme=ansi`。需注明 `--theme=auto:system` 已评估并否决（它读操作系统而非终端，跨 SSH 必错且仅 macOS 可用）。

- [ ] **Step 4: starship —— `catppuccin/starship` 无法跟随亮暗**

现状：弃用 `catppuccin/starship`，改用上游默认配色（本身即纯 ANSI-16，跟随终端调色板）。原因：该主题把四个 flavor 全以 24-bit hex 写进 `[palettes.*]`，再用静态键 `palette = ` 选中其一——亮色 latte 就在同一文件里，缺的是运行期二选一的机制；而 starship 既不探测背景（[starship#2388](https://github.com/starship/starship/issues/2388) 已降级为 `documentation`），也没有按模式生效的钩子。恢复条件：starship 支持按亮/暗选择 `palette`（届时该主题无需改动即可接回）。issue 里需附上「若想要回 `󰄛` 图标与 `truncation_length = 4`」的 ANSI palette 过渡方案，并注明刻意未采用。

---

## 已有机器一次性手动清理

代码合入并在**此前安装过旧版 dotfiles 的机器**上原地升级时（若未先运行旧版 `uninstall.sh`），执行一次：

```bash
git config --global --unset delta.dark
git config --global --unset delta.syntax-theme
rm -rf ~/.local/share/fzf/catppuccin
rm -rf ~/.local/share/lazygit/catppuccin
# 删除旧版硬编码 Macchiato 的 starship 配置（新版零配置走上游默认）：
rm -f ~/.config/starship.toml
# 仅 macOS（未设置 XDG_CONFIG_HOME 时，新版写入 ~/Library/Application Support/lazygit/config.yml）：
rm -f ~/.config/lazygit/config.yml
# 仅 macOS：Homebrew 装过的旧版 lazygit 会遮蔽 go install 写入的 ~/go/bin/lazygit
# （本机实测 /opt/homebrew/bin 在 ~/go/bin、~/.cargo/bin 之前）：
brew list lazygit >/dev/null 2>&1 && brew uninstall lazygit
```

`bat` 与 `delta` 只在 Homebrew 版本**低于下限**时才需要同样处理——不要无条件卸载（例如本机 brew `bat 0.26.1` 已满足 `>= 0.25.0`，卸载反而多此一举）。判断方式见清理脚本：它会逐个报出哪一个版本过低需要 `brew uninstall`、哪一个该留着。

并从 `~/.zshrc` 中删除旧版 `modules/git.sh` 写入的 `lazygit` 托管块（含 `# BEGIN dotfiles:lazygit` 至 `# END dotfiles:lazygit`）。再执行 `./install.sh --only ghostty,cli-tools,git,fzf,starship`（或完整 `./install.sh`）；若本机 `delta < 0.24.0`、`bat < 0.25.0` 或 `lazygit < 0.66.0`，版本门控会自动升级。

---

## 手动验证清单（必需 —— CI 无法覆盖）

在 Rex 中运行，反复切换 macOS「系统设置 → 外观（浅色 / 深色）」，逐项确认：

- [ ] `bat <file>`：两次运行间语法高亮在 Catppuccin Mocha 与 Latte 间翻转。
- [ ] 真实 TTY 下的 `git diff`：升级至 `delta >= 0.24.0` 后，暗/亮模式分别应用 `Catppuccin Mocha` 与 `Catppuccin Latte`。
- [ ] `git add -p`：`interactive.diffFilter = delta --color-only` 无游离转义字符、无卡顿（主要回归风险点）。
- [ ] `lazygit`：升级至 `>= 0.66.0` 后，运行期间切换外观时 UI 随 `colorScheme: auto`（100% 上游默认、零主题覆写）实时切换，内置 `delta` diff 随 `{{colorScheme}}` 同步翻转，Nerd Font 图标正常显示（含从 Neovim `<Space>gg` 启动），无延迟或乱码；同时留意暗色模式选中行对比度这一已知上游遗留问题（`design.md`「遗留问题」：暗色默认 ANSI `blue` 与 Mocha `#89b4fa` 冲突，仅作观察，必要时可参考 `gui.darkTheme.selectedLineBgColor: [black]`）。
- [ ] `fzf`：浅色与深色模式下边框和当前选中行均清晰可见（若亮色模式选中行偏柔和，可按需补 `,bg+:0,fg+:-1`）；`Ctrl+T` / `Ctrl+G` 中 `bat --theme=ansi` 预览在亮/暗模式下均清晰可读、无卡顿或乱码（见 `design.md`「遗留问题」）。
- [ ] 新开 shell：Starship 上游默认 prompt 在浅色与深色模式下均清晰可读；切换外观时历史 scrollback 中的 prompt 同步变色。
- [ ] （可选）跨 SSH 登录 Linux 服务器：验证远端 `bat`、`git diff`、`lazygit`、`fzf`、`starship` 均跟随本地 Mac 外观切换。

---

## 完成标准

1. Task 1–12 全部 checkbox 勾选，无未跟踪临时文件。
2. `bash -n`、`shellcheck`、`shfmt -d` 对全仓库脚本零报错。
3. 排除 `docs/changes/` 后，全仓库无废弃的 `catppuccin/fzf`、`catppuccin/lazygit`、`BEGIN dotfiles:lazygit`、`catppuccin/starship`、`delta.dark true`、`--theme="Catppuccin Mocha"` 残留。
4. GitHub Actions CI（macOS / Ubuntu / Fedora 三环境）全部通过。
5. 共 3 个 commit：设计文档、代码（含测试）、用户文档。
6. Rex 中的手动验证清单逐项通过。
7. 四个「暂时离开 Catppuccin」的遗留问题各有一个 GitHub issue（Task 12）。
