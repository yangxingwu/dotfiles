# Rex 终端与 JetBrainsMono Nerd Font 实施计划

> **For agentic workers:** 按 Task 顺序实施。每步使用 checkbox（`- [ ]`）。先读同目录的 `design.md`。

**Goal:** 用 Rex 替换 Ghostty，用模块 `font-jetbrains-mono-nerd-font` 替换模块 `font-hack-nerd-font`，并让 macOS 安装器写入 Rex 的标量 UserDefaults。

**Architecture:** 模块名等于 Homebrew cask 名。字体改动是整模块替换：新增 `font-jetbrains-mono-nerd-font`，删除 `font-hack-nerd-font`，不保留旧模块名，也不让两套字体模块并存。新字体模块保持「cask 安装 + uninstall no-op」。Rex 模块安装 cask `rex-app`（DMG 已存在时跳过并警告），用 `defaults write` 写入五个标量键；不写 `Workspace.customThemes`，不写 `init.lua`。不修改 `lib/core.sh`。

**Tech Stack:** Bash、`core::pkg_install`、`defaults`、shellcheck、shfmt、GitHub Actions（macOS runner + Ubuntu/Fedora 容器）。

## 提交粒度

代码与文档分开提交。测试与对应代码放在同一 commit，避免中间 commit 的 CI 断言旧状态。

| # | 内容 | Task |
|---|---|---|
| 1 | `docs:` 本目录的 `design.md` 与 `tasks.md` | 评审通过后先提交 |
| 2 | `feat:` 新增 `font-jetbrains-mono-nerd-font` 并删除 `font-hack-nerd-font`，同步 `lib/modules.sh`、`modules/git.sh` 注释与测试中的字体断言 | Task 1–2 |
| 3 | `feat:` Rex 模块替换 Ghostty、`lib/modules.sh` 终端条目、测试中的终端断言 | Task 3–4 |
| 4 | `docs:` 模块文档、两份 README、两份 guide | Task 5–6 |

不要在 commit message 里加 `Co-authored-by`。

## Global Constraints

- 遵守 `AGENTS.md`：`printf` 而非 `echo`、`[[ ]]` 而非 `[ ]`、`command -v` 而非 `which`、`>/dev/null 2>&1` 而非 `&>/dev/null`、模块内不用 `readonly`、模块输出走 `core::log` / `core::summary`。
- `MODULE_PLATFORM` 的合法值是 `mac`，不是 `macos`。
- **不要在本机运行** `tests/test_install.sh`、`./install.sh`、`./uninstall.sh`。本地只做 `bash -n`、`shellcheck`、`shfmt -d` 与 grep。
- 不修改 `lib/core.sh`、`.github/workflows/test.yml`、`docs/changes/` 下的历史文档。
- 不在模块里写一次性迁移：不删除 `~/.config/ghostty/config`，不 `brew uninstall --cask font-hack-nerd-font`，不改 `~/.config/dotfiles/installed-modules`，不把 DMG 的 `Rex.app` 换成 cask。这些步骤只写在 `design.md`。
- 不要就地修改 `modules/font-hack-nerd-font.sh` 来改装另一个 cask。旧文件删除，新文件使用与 cask 相同的模块名。
- 代码、注释、`docs/modules/*.md`、`docs/guide.md`、`README.md` 用英文；`docs/guide.zh-CN.md` 与 `README.zh-CN.md` 保持中文。
- 行号以当前 `main`（`33ccda9`）为准。若 HEAD 已变，先用 grep 核对再改。

静态检查命令（每个改过 shell 的 Task 结束时跑）：

```bash
bash -n modules/font-jetbrains-mono-nerd-font.sh modules/rex.sh modules/git.sh tests/test_install.sh
shellcheck modules/*.sh tests/test_install.sh lib/modules.sh
shfmt -d modules/*.sh tests/test_install.sh lib/modules.sh
```

---

### Task 1: 用模块 `font-jetbrains-mono-nerd-font` 替换模块 `font-hack-nerd-font`

**Files:**
- Create: `modules/font-jetbrains-mono-nerd-font.sh`
- Delete: `modules/font-hack-nerd-font.sh`
- Modify: `lib/modules.sh`（`font-hack-nerd-font` 一行）
- Modify: `modules/git.sh`（lazygit 注释一行）
- Modify: `tests/test_install.sh`（`font-hack-nerd-font` 断言）

**Interfaces:**
- Consumes: `core::pkg_install`、`core::summary`。
- Produces: 模块名、文件名与 cask 名都是 `font-jetbrains-mono-nerd-font`。仓库中不再有 `font-hack-nerd-font` 模块。不要修改旧模块文件后继续沿用旧名字。

- [ ] **Step 1: 新增字体模块**

`modules/font-jetbrains-mono-nerd-font.sh`：

```bash
#!/usr/bin/env bash
# modules/font-jetbrains-mono-nerd-font.sh — JetBrainsMono Nerd Font (Homebrew cask)
# Platform: mac
# shellcheck disable=SC2034  # module interface vars are read by the installer when sourced
set -euo pipefail
IFS=$'\n\t'

MODULE_NAME="font-jetbrains-mono-nerd-font"
MODULE_DESC="JetBrainsMono Nerd Font (patched with Nerd Font icons)"
MODULE_PLATFORM="mac"

# JetBrainsMono Nerd Font is a Homebrew cask — core::pkg_install handles cask
# detection transparently (brew list / brew install).
install() {
  core::pkg_install font-jetbrains-mono-nerd-font || return 1
}

uninstall() {
  core::summary "    — no-op (font not managed by uninstall)"
}
```

- [ ] **Step 2: 删除旧字体模块**

```bash
git rm modules/font-hack-nerd-font.sh
```

- [ ] **Step 3: 更新模块清单**

`lib/modules.sh` 中：

```bash
  font-hack-nerd-font
```

改为：

```bash
  font-jetbrains-mono-nerd-font
```

- [ ] **Step 4: 更新 lazygit 注释**

`modules/git.sh` 中：

```bash
  # Use Nerd Font v3 icons in lazygit UI (pairs with Hack Nerd Font installed by font module)
```

改为：

```bash
  # Use Nerd Font v3 icons in lazygit UI (pairs with JetBrainsMono Nerd Font installed by font module)
```

- [ ] **Step 5: 更新测试里的字体 cask 断言**

`tests/test_install.sh` 中：

```bash
  assert "font-hack-nerd-font installed" brew list --cask font-hack-nerd-font
```

改为：

```bash
  assert "font-jetbrains-mono-nerd-font installed" brew list --cask font-jetbrains-mono-nerd-font
```

- [ ] **Step 6: 静态检查**

```bash
bash -n modules/font-jetbrains-mono-nerd-font.sh modules/git.sh tests/test_install.sh
shellcheck modules/font-jetbrains-mono-nerd-font.sh modules/git.sh tests/test_install.sh
shfmt -d modules/font-jetbrains-mono-nerd-font.sh modules/git.sh tests/test_install.sh
grep -n 'font-hack-nerd-font\|Hack Nerd Font' lib/modules.sh modules/*.sh tests/test_install.sh || echo '(no remaining code references)'
```

预期：前三条无输出且退出码 0；grep 打印 `(no remaining code references)`。此时 README 与 guide 仍可含旧名字，那些在 Task 6 改。

本 Task 与 Task 2 的代码一起作为 commit 2 提交。模块文档在 Task 5。

---

### Task 2: 字体模块替换的提交前核对

**Files:**
- 无新文件。确认 Task 1 是整模块替换，而不是改旧模块内容或新增第二个字体模块。

**Interfaces:**
- Consumes: Task 1 的工作区。
- Produces: 可提交的字体 diff；Ghostty / Rex 仍保持原样，避免和 Task 3 混在一起。

- [ ] **Step 1: 确认旧字体模块已删除，新模块名等于 cask 名**

```bash
test ! -e modules/font-hack-nerd-font.sh && echo 'gone: modules/font-hack-nerd-font.sh'
test -f modules/font-jetbrains-mono-nerd-font.sh && echo 'present: modules/font-jetbrains-mono-nerd-font.sh'
grep -n 'MODULE_NAME="font-jetbrains-mono-nerd-font"' modules/font-jetbrains-mono-nerd-font.sh
grep -n 'font-hack-nerd-font' lib/modules.sh modules/*.sh || echo '(old font module removed from code)'
grep -n 'font-jetbrains-mono-nerd-font' lib/modules.sh
```

- [ ] **Step 2: 确认尚未改终端模块**

```bash
test -f modules/ghostty.sh && echo 'ghostty module still present'
test ! -e modules/rex.sh && echo 'rex module not added yet'
```

预期：两行都打印。Task 3 才替换终端。

---

### Task 3: 新增 `modules/rex.sh` 并删除 Ghostty 模块

**Files:**
- Create: `modules/rex.sh`
- Delete: `modules/ghostty.sh`
- Modify: `lib/modules.sh`（`ghostty` 一行）

**Interfaces:**
- Consumes: `core::pkg_install`、`core::log`、`core::summary`、`defaults`。
- Produces: macOS 上的 Rex 安装（或 DMG 跳过）以及五个受管 defaults 键；`uninstall()` 只删除这五个键。

- [ ] **Step 1: 新增 Rex 模块**

`modules/rex.sh`：

```bash
#!/usr/bin/env bash
# modules/rex.sh — Rex terminal emulator
# https://www.superlogical.com/rex
# Platform: mac
# shellcheck disable=SC2034  # module interface vars are read by the installer when sourced
set -euo pipefail
IFS=$'\n\t'

MODULE_NAME="rex"
MODULE_DESC="Rex terminal emulator"
MODULE_PLATFORM="mac"

_REX_DEFAULTS_DOMAIN="com.superlogical.rex"
_REX_APP="/Applications/Rex.app"

# Scalar defaults managed by this module. Workspace.customThemes and the
# light/dark theme IDs stay unmanaged: Catppuccin Mocha/Latte are imported
# once by hand (see docs/modules/rex.md).
_rex::write_defaults() {
  defaults write "${_REX_DEFAULTS_DOMAIN}" Workspace.terminalFontName -string "JetBrainsMono Nerd Font Mono"
  defaults write "${_REX_DEFAULTS_DOMAIN}" Workspace.terminalFontPointSize -float 13.5
  defaults write "${_REX_DEFAULTS_DOMAIN}" Workspace.appearance -string "system"
  defaults write "${_REX_DEFAULTS_DOMAIN}" Workspace.interfaceStyle -string "useTheme"
  defaults write "${_REX_DEFAULTS_DOMAIN}" Workspace.terminalCursorStyle -string "bar"
  core::log INFO "Wrote Rex defaults"
  core::summary "    ✓ defaults → ${_REX_DEFAULTS_DOMAIN}"
}

_rex::delete_default() {
  local key="${1}"
  if defaults read "${_REX_DEFAULTS_DOMAIN}" "${key}" >/dev/null 2>&1; then
    defaults delete "${_REX_DEFAULTS_DOMAIN}" "${key}"
  fi
}

install() {
  # brew list is a presence check only. A DMG install leaves Rex.app in
  # /Applications without registering the rex-app cask; brew install would
  # then fail because the app bundle already exists.
  if brew list --cask rex-app >/dev/null 2>&1; then
    core::log INFO "Already installed: rex-app"
    core::summary "    ✓ rex-app already installed"
  elif [[ -d "${_REX_APP}" ]]; then
    core::log WARN "Rex.app is already installed outside Homebrew; skipping brew install rex-app"
    core::summary "    — skipped rex-app install (Rex.app present, cask not installed)"
  else
    core::pkg_install rex-app || return 1
  fi

  _rex::write_defaults
}

uninstall() {
  _rex::delete_default Workspace.terminalFontName
  _rex::delete_default Workspace.terminalFontPointSize
  _rex::delete_default Workspace.appearance
  _rex::delete_default Workspace.interfaceStyle
  _rex::delete_default Workspace.terminalCursorStyle
  core::summary "    ✓ removed managed Rex defaults"
}
```

- [ ] **Step 2: 删除 Ghostty 模块**

```bash
git rm modules/ghostty.sh
```

- [ ] **Step 3: 更新模块清单**

`lib/modules.sh` 中：

```bash
  ghostty    # after font/sheldon/zoxide/starship: config assumes these are installed
```

改为：

```bash
  rex        # after font/sheldon/zoxide/starship: defaults assume the font is installed
```

- [ ] **Step 4: 静态检查**

```bash
bash -n modules/rex.sh
shellcheck modules/rex.sh
shfmt -d modules/rex.sh
grep -n 'ghostty' lib/modules.sh modules/*.sh || echo '(no ghostty left in modules or module list)'
```

预期：静态检查通过；grep 打印 `(no ghostty left in modules or module list)`。

---

### Task 4: 更新集成测试中的终端断言

**Files:**
- Modify: `tests/test_install.sh`（macOS 安装断言、Ghostty 配置断言、卸载断言）

**Interfaces:**
- Consumes: Task 3 写入的 defaults 键。
- Produces: macOS CI 断言 `rex-app` 与五个 defaults 键；卸载后断言这些键已删除。Linux 路径不变。

- [ ] **Step 1: 替换 macOS cask 断言**

将：

```bash
  assert "ghostty installed" brew list --cask ghostty
  assert "font-jetbrains-mono-nerd-font installed" brew list --cask font-jetbrains-mono-nerd-font
```

改为：

```bash
  assert "rex-app installed" brew list --cask rex-app
  assert "font-jetbrains-mono-nerd-font installed" brew list --cask font-jetbrains-mono-nerd-font
```

字体那一行若 Task 1 已改过，这里只改 ghostty 行。

- [ ] **Step 2: 替换 Ghostty 配置断言**

将：

```bash
# Ghostty config (macOS only)
if [[ "${OS}" == "mac" ]]; then
  assert_file_exists "${HOME}/.config/ghostty/config"
  assert_file_contains "${HOME}/.config/ghostty/config" "Hack Nerd Font Mono"
  assert_file_contains "${HOME}/.config/ghostty/config" "theme = light:Catppuccin Latte,dark:Catppuccin Mocha"
fi
```

改为：

```bash
# Rex defaults (macOS only)
if [[ "${OS}" == "mac" ]]; then
  assert "rex font name" test "$(defaults read com.superlogical.rex Workspace.terminalFontName)" = "JetBrainsMono Nerd Font Mono"
  assert "rex font size" test "$(defaults read com.superlogical.rex Workspace.terminalFontPointSize)" = "13.5"
  assert "rex appearance" test "$(defaults read com.superlogical.rex Workspace.appearance)" = "system"
  assert "rex interface style" test "$(defaults read com.superlogical.rex Workspace.interfaceStyle)" = "useTheme"
  assert "rex cursor style" test "$(defaults read com.superlogical.rex Workspace.terminalCursorStyle)" = "bar"
fi
```

`defaults read` 对 float 打印 `13.5`。若 CI 打出 `13.50` 一类差异，再按实际输出改断言，不要在模块里改写入类型。

- [ ] **Step 3: 替换卸载断言**

将：

```bash
if [[ "${OS}" == "mac" ]]; then
  assert_file_missing "${HOME}/.config/ghostty/config"
fi
```

改为：

```bash
if [[ "${OS}" == "mac" ]]; then
  assert "rex font name removed" bash -c '! defaults read com.superlogical.rex Workspace.terminalFontName >/dev/null 2>&1'
  assert "rex font size removed" bash -c '! defaults read com.superlogical.rex Workspace.terminalFontPointSize >/dev/null 2>&1'
  assert "rex appearance removed" bash -c '! defaults read com.superlogical.rex Workspace.appearance >/dev/null 2>&1'
  assert "rex interface style removed" bash -c '! defaults read com.superlogical.rex Workspace.interfaceStyle >/dev/null 2>&1'
  assert "rex cursor style removed" bash -c '! defaults read com.superlogical.rex Workspace.terminalCursorStyle >/dev/null 2>&1'
fi
```

- [ ] **Step 4: 静态检查**

```bash
bash -n tests/test_install.sh
shellcheck tests/test_install.sh
shfmt -d tests/test_install.sh
grep -n 'ghostty\|Hack Nerd Font\|font-hack-nerd-font' tests/test_install.sh || echo '(no old terminal or font assertions left)'
```

不要运行 `tests/test_install.sh`。

Task 3 与 Task 4 的代码一起作为 commit 3 提交。模块文档与用户文档在 commit 4。

---

### Task 5: 模块文档

**Files:**
- Create: `docs/modules/font-jetbrains-mono-nerd-font.md`
- Create: `docs/modules/rex.md`
- Delete: `docs/modules/font-hack-nerd-font.md`
- Delete: `docs/modules/ghostty.md`

**Interfaces:**
- Consumes: Task 1 与 Task 3 的模块行为。
- Produces: 与 `AGENTS.md`「模块文档与模块脚本同步」一致的两份英文模块文档。

- [ ] **Step 1: 写字体模块文档**

`docs/modules/font-jetbrains-mono-nerd-font.md` 按旧字体文档的结构写：链接到 nerd-fonts 的 JetBrainsMono 目录、hooks 表、`~/Library/Fonts/`、终端需另行选用该字体、Linux 不支持。注明 Rex 模块引用的家族名是 `JetBrainsMono Nerd Font Mono`。

- [ ] **Step 2: 写 Rex 模块文档**

`docs/modules/rex.md` 包含：

- hooks 表：安装 `rex-app`（DMG 共存时跳过并警告）、写入五个 defaults 键；卸载只删除这些键。
- 受管键与取值，与 `design.md` 的表一致。
- 明确不管理 `Workspace.customThemes`。
- Catppuccin Mocha / Latte 的一次性导入步骤。
- DMG 迁到 `brew install --cask rex-app` 的一次性步骤，并写明先退出 Rex。
- 改完 defaults 后需要重启 Rex。
- 不管理 `~/.config/rex/init.lua`、session、hosts。

- [ ] **Step 3: 删除旧模块文档**

```bash
git rm docs/modules/font-hack-nerd-font.md docs/modules/ghostty.md
```

- [ ] **Step 4: 确认模块文档目录**

```bash
test -f docs/modules/rex.md && test -f docs/modules/font-jetbrains-mono-nerd-font.md
test ! -e docs/modules/ghostty.md && test ! -e docs/modules/font-hack-nerd-font.md
```

---

### Task 6: README 与用户指南

**Files:**
- Modify: `README.md`
- Modify: `README.zh-CN.md`
- Modify: `docs/guide.md`
- Modify: `docs/guide.zh-CN.md`

**Interfaces:**
- Consumes: 新模块名、Rex defaults、手动导入与 DMG 迁移说明。
- Produces: 用户文档不再把 Ghostty / Hack Nerd Font 写成当前安装内容。

- [ ] **Step 1: 更新 `README.md`**

替换这些现行引用：

- 模块表：`font-hack-nerd-font` → `font-jetbrains-mono-nerd-font`；`ghostty` → `rex`（Rex terminal emulator + scalar defaults）。
- 「Editor / terminal」一句中的 `ghostty` → `rex`。
- `--skip ghostty,font-hack-nerd-font` → `--skip rex,font-jetbrains-mono-nerd-font`。
- 「Config files (... ghostty ...)」改为同时提到 Rex defaults，不再把 ghostty 列为受管配置文件。

- [ ] **Step 2: 更新 `README.zh-CN.md`**

对应替换第 58、71、85、107、187 行附近的模块名与说明，保持中文。

- [ ] **Step 3: 更新 `docs/guide.md`**

- 将 `### Ghostty (macOS only)` 整节换成 Rex：Homebrew cask `rex-app`、字体 `JetBrainsMono Nerd Font Mono` 13.5、`appearance=system`、光标 bar、配置在 `com.superlogical.rex`、Catppuccin 需手动导入、DMG 共存时跳过 cask 安装。
- 「Terminal multiplexing」一节删掉「Rex is not managed by this repo」，改为指向本节与官方文档。
- 主题表中 Ghostty 一行改为 Rex：`Workspace.appearance=system`，亮/暗主题槽需手动指定 Catppuccin Latte / Mocha。
- 配置文件表中 `~/.config/ghostty/config` 改为 Rex 的 defaults domain。
- `--skip ghostty,font-hack-nerd-font`、模块顺序第 2 与第 15 项同步改名。
- 故障排查里 Ghostty Option-as-Alt 的句子改为：Rex 的 Option 键在 Settings → Terminal → Keyboard；本模块不改该项。

- [ ] **Step 4: 更新 `docs/guide.zh-CN.md`**

对应替换 Ghostty 章节、终端复用说明、主题表、配置文件表、`--skip`、模块顺序、Alt 键问答。保持中文。

- [ ] **Step 5: 确认现行文档不再引用旧模块**

```bash
grep -nE 'ghostty|font-hack-nerd-font|Hack Nerd Font' \
  README.md README.zh-CN.md docs/guide.md docs/guide.zh-CN.md \
  docs/modules/*.md modules/*.sh lib/modules.sh tests/test_install.sh \
  || echo '(no active references left)'
```

预期：`(no active references left)`。`docs/changes/` 历史文档不在这次 grep 范围内。

- [ ] **Step 6: 按 4 个 commit 提交**

提交顺序与上文「提交粒度」表一致，不要把 Task 1–4 合成一个代码 commit：

1. `docs:` 本目录的 `design.md` 与 `tasks.md`
2. `feat:` 字体模块替换（Task 1–2）
3. `feat:` Rex 替换 Ghostty（Task 3–4）
4. `docs:` 模块文档与用户文档（Task 5–6）

提交前再跑一遍 Global Constraints 里的静态检查。集成测试交给 CI，不在本机运行。
