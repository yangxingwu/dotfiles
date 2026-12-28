# Rex 终端与 JetBrainsMono Nerd Font

日期：2026-12-28
状态：设计稿 — 待评审

## 背景

本仓库目前在 macOS 上安装并配置 Ghostty（`modules/ghostty.sh`）与 Hack Nerd Font（`modules/font-hack-nerd-font.sh`）。用户日常终端已换成 **Rex**（Superlogical，`com.superlogical.rex`），字体换成 **JetBrainsMono Nerd Font Mono**。这两项都不在 `install.sh` 的管理范围内。

2026-12-16 的两份设计刻意把 Rex 留在仓库之外：

- `docs/changes/2026-12-16-remove-zellij/design.md` 写明 Rex 的外观存在 `com.superlogical.rex` UserDefaults，与「模块写配置文件」的契约冲突，因此不管理 Rex。
- `docs/changes/2026-12-16-theme-auto-switching/design.md` 同样把 Rex 的亮/暗主题槽列为手动配置。

本次把上述缺口收进仓库，范围由用户确认如下。

## 已确认决策

1. **用 `rex` 替换 `ghostty`。** 新增 `modules/rex.sh` 与 `docs/modules/rex.md`，删除 `modules/ghostty.sh` 与 `docs/modules/ghostty.md`。
2. **用模块 `font-jetbrains-mono-nerd-font` 替换模块 `font-hack-nerd-font`。** 仓库惯例是模块名等于它安装的 Homebrew cask 名。因此新增 `modules/font-jetbrains-mono-nerd-font.sh` 与 `docs/modules/font-jetbrains-mono-nerd-font.md`，删除 `modules/font-hack-nerd-font.sh` 与 `docs/modules/font-hack-nerd-font.md`。不保留旧模块名、只改它内部安装的字体；也不把 JetBrainsMono 作为第二个字体模块与 Hack 并存。`lib/modules.sh`、`tests/test_install.sh`、`modules/git.sh` 注释、两份 README、两份 guide 里的现行引用一并改成新模块名。
3. **Rex 配置范围是标量 UserDefaults。** 安装 Homebrew cask `rex-app`，并用 `defaults write` 写入 `com.superlogical.rex` 的标量键。不管理 `Workspace.customThemes`（约 58 KB 的内部 JSON blob）。Catppuccin Mocha / Latte 的一次性导入写进文档。`uninstall()` 只 `defaults delete` 本模块写入的键，保留 session、hosts、`Workspace.customThemes` 与 `~/Library/Application Support/rex`。
4. **Rex 仅 macOS。** `MODULE_PLATFORM="mac"`（仓库契约是 `all | mac | linux`，不是 `macos`）。通过 Homebrew cask `rex-app` 安装。若 `/Applications/Rex.app` 已由 DMG 装好、且 Homebrew 未安装 `rex-app`，则跳过 `brew install rex-app`，打出警告与 summary，不让整个 `install.sh` 失败；一次性迁到 cask 的步骤写进文档。

## 技术核实

### `core::pkg_install` 与 Homebrew cask

`lib/core.sh` 的 `core::pkg_install` 在 brew 分支执行 `brew list "${package}"` 与 `brew install "${package}"`。Homebrew 对已安装的 cask 会让 `brew list <cask>` 成功，对未安装的 cask 会让 `brew install <cask>` 走 cask 安装路径。现有模块已经这样安装 `ghostty` 与 `font-hack-nerd-font`，集成测试再用 `brew list --cask` 断言。`font-jetbrains-mono-nerd-font` 与 `rex-app` 都是 homebrew-cask 里的官方 cask，无需改 `lib/core.sh`。

`uninstall()` 不得调用 `core::pkg_install`，也不得读 `DOTFILES_PKG_MANAGER`。字体模块与 Ghostty 模块都遵守这一点：字体卸载是 no-op，Ghostty 卸载只删配置文件。Rex 卸载同样只删本模块写入的 defaults 键。

### `rex-app` cask

官方 cask `rex-app`（`homebrew/homebrew-cask`，`Casks/r/rex-app.rb`）当前为 `1.0.2,2522`：

- `depends_on macos: :sequoia`（macOS 15 及以上）
- `auto_updates true`（应用内 Sparkle 更新；`brew upgrade` 不是 Rex 的升级路径）
- 安装 `/Applications/Rex.app`
- 把 `Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex` 链到 `$(brew --prefix)/bin/rex`
- 生成 bash / zsh / fish 补全

`rex-app@snapshot` 与 `rex-app` 互相冲突。本模块只装稳定通道 `rex-app`。

本机现状：`/Applications/Rex.app` 是 DMG 安装的 1.0.2（2522），`brew list --cask rex-app` 为未安装，`rex` 不在 PATH 上。这正是第 4 条决策要覆盖的情况。若此时直接 `core::pkg_install rex-app`，`brew install rex-app` 会因 `/Applications/Rex.app` 已存在而失败。

### macOS CI、`$HOME` 与 `defaults`

`.github/workflows/test.yml` 的 `test-macos` 使用 `macos-latest`，先跑 `./bootstrap-macos.sh`，再跑 `bash tests/test_install.sh`。测试脚本使用 runner 的真实 `$HOME`，没有隔离的 HOME。Linux 两个容器任务会跳过 `MODULE_PLATFORM="mac"` 的模块，因此不会安装 Rex 或字体。

GitHub 的 `macos-latest` 镜像目前是 macOS 15（Sequoia）或更新，满足 `rex-app` 的系统要求。若将来 runner 低于 macOS 15，cask 安装会失败，这是上游约束，不在模块里做版本绕过。

`defaults write` / `defaults read` / `defaults delete` 在无图形会话的 macOS CI 上对当前用户的 preference domain 可用。CI 不会启动 Rex GUI，因此测试只断言 defaults 键与 cask / App 是否存在，不断言 Rex 窗口里的实际字体或主题。

`defaults write` 在 Rex 正在运行时可能被 `cfprefsd` 或应用自身写回覆盖。模块不检测 Rex 是否在跑；文档要求改完配置后重启 Rex。CI 上 Rex 未运行，没有这个问题。

### 不改 `lib/core.sh`

`defaults` 只出现在 macOS 的 Rex 模块里，不是通用包管理能力。DMG 共存判断也只属于 Rex。把它们抽进 `core::` 会让 Linux 卸载路径多出无用分支。版本门控那次设计已经决定：平台特例留在模块内。

`modules/rex.sh` 需要一次 `brew list --cask rex-app` 存在性检查，用来区分「cask 已装」和「只有 DMG 的 Rex.app」。这是查询，不是安装。真正的安装仍走 `core::pkg_install rex-app`。`AGENTS.md` 禁止模块直接调用包管理器做安装；这次查询是 DMG 共存所必需的例外，写在模块注释里。`uninstall()` 不调用 brew。

## 架构

模块顺序保持现有分层：字体仍在 foundation，终端仍在 editor / terminal、位于 `nvim` 之前。

```
homebrew → font-jetbrains-mono-nerd-font → … → starship → rex → nvim → zsh-config
```

`rex` 不声明 `MODULE_DEPS`。Ghostty 也没有声明对字体模块的硬依赖，只靠 `lib/modules.sh` 的顺序保证字体先装。完整 `./install.sh` 仍然满足这个顺序。`--only rex` 不会自动带上字体模块，与今天 `--only ghostty` 的行为一致。

### 字体模块

这是模块替换，不是改旧模块的安装内容。`MODULE_NAME`、文件名、`lib/modules.sh` 条目和 Homebrew cask 名都是 `font-jetbrains-mono-nerd-font`。旧模块 `font-hack-nerd-font` 从仓库删除，安装器不再认识这个名字。

`modules/font-jetbrains-mono-nerd-font.sh` 沿用旧字体模块的形状：

- `MODULE_NAME="font-jetbrains-mono-nerd-font"`
- `MODULE_PLATFORM="mac"`
- `install()`：`core::pkg_install font-jetbrains-mono-nerd-font`
- `uninstall()`：no-op，避免卸掉其他工具仍在用的字体

cask 把 `.ttf` 装进 `~/Library/Fonts/`。Rex 配置引用的家族名是 `JetBrainsMono Nerd Font Mono`（等宽 Mono 变体，不是 `JetBrainsMono Nerd Font`）。

### Rex 模块

`install()`：

1. 若 `brew list --cask rex-app` 成功：视为已由 Homebrew 管理，跳过安装。
2. 否则若 `/Applications/Rex.app` 是目录：这是 DMG 安装。`core::log WARN` 说明跳过 `brew install rex-app`，`core::summary` 记一条跳过原因，然后继续写 defaults。不返回失败。
3. 否则：`core::pkg_install rex-app`。
4. 无论上面走哪条成功路径，都写入下表中的标量 defaults。DMG 安装的 Rex 同样读取 `com.superlogical.rex`，所以跳过 cask 安装不等于跳过配置。

`uninstall()`：对每个受管键执行 `defaults delete com.superlogical.rex <key>`。键不存在时 `defaults delete` 返回非零，必须先判断再删，否则 `set -e` 会让卸载失败。不删除整个 domain，不碰 `Workspace.customThemes`、`Workspace.darkThemeID`、`Workspace.lightThemeID`、窗口位置、Sparkle、server、sync、hosts。

不写 `~/.config/rex/init.lua`。当前 `init.lua` 只覆盖按键、自定义 action 与 Resume Rules；`rex.set` 的通用设置尚未对字体和主题生效。本机 `~/.config/rex/` 是空目录。

不调用 `rex do client.setting.*`。这些 action 需要正在运行的 Rex GUI，CI 与首次安装前都会失败。

不运行 `rex skill setup`。那会改用户主目录里的 agent skill，超出本次确认的范围。

## 受管 defaults 键

只管理决定终端字体、亮暗跟随和光标的标量键。布局键（`Workspace.tabStyle`、侧栏、activity grouping 等）是个人界面偏好，每次 `install.sh` 覆写它们会冲掉用户自己的布局，因此不纳入。

| 键 | `defaults` 类型 | 写入值 | 含义 |
|---|---|---|---|
| `Workspace.terminalFontName` | `-string` | `JetBrainsMono Nerd Font Mono` | 终端字体家族 |
| `Workspace.terminalFontPointSize` | `-float` | `13.5` | 字号（本机当前值；Ghostty 模块曾写 15） |
| `Workspace.appearance` | `-string` | `system` | Color Scheme = Auto，跟随 macOS 亮/暗 |
| `Workspace.interfaceStyle` | `-string` | `useTheme` | 界面材质跟随当前主题 |
| `Workspace.terminalCursorStyle` | `-string` | `bar` | 光标形状 |

不管理、但主题链路依赖的键：

| 键 | 原因 |
|---|---|
| `Workspace.customThemes` | 内部 JSON blob，含从 Ghostty 主题文件导入的 Catppuccin Mocha / Latte。schema 未公开，不由模块生成或合并。 |
| `Workspace.darkThemeID` / `Workspace.lightThemeID` | 值是自定义主题 UUID（本机为 `custom-1D5B5EB2-…` 与 `custom-146F26E9-…`）。UUID 在导入时生成，模块无法预先写出稳定值。 |
| Option 键 | 本机 plist 未覆盖，保持 Rex 默认。Ghostty 模块曾写 `macos-option-as-alt`；Rex 的对应项是 Settings → Terminal → Keyboard → Option key，本次不改。 |

Rex 内置主题列表（`Rex.app` 内 `themes.json`，41 个）不含 Catppuccin Mocha / Latte。只写 `appearance=system` 而不导入这两套主题时，亮/暗槽仍指向 Rex 默认主题，CLI 工具经 OSC 11 读到的就不是 Catppuccin。因此导入步骤必须写进用户文档，并作为手动验证的一部分。

## DMG 共存与迁移

已有机器（包括本机）可能已经用 DMG 装了 Rex。模块行为：

- Homebrew 已安装 `rex-app`：与其他 cask 一样跳过安装，仍刷新受管 defaults。
- 仅有 `/Applications/Rex.app`：跳过 cask 安装并警告。受管 defaults 仍写入。此时 `rex` 可能仍不在 PATH 上，因为 DMG 安装不会创建 Homebrew 的 `bin/rex` 链接。
- 两者都没有：`core::pkg_install rex-app`。

一次性迁到 cask（模块不自动做，避免在用户正在使用的 App 上执行替换）：

```bash
# Quit Rex first.
rm -rf /Applications/Rex.app
brew install --cask rex-app
```

迁移后重新运行 `./install.sh --only rex`，让 cask 补上 `rex` CLI 与 shell 补全。UserDefaults、`~/Library/Application Support/rex` 与已导入的自定义主题都在 App bundle 之外，删除 `/Applications/Rex.app` 不会清掉它们。

## Catppuccin 一次性导入

模块不导入主题。首次安装或新机器上，在 Rex 里手动做一次：

1. 取得 Ghostty 主题文件 `Catppuccin Mocha` 与 `Catppuccin Latte`（Ghostty 内置主题，或 catppuccin/ghostty 仓库中的同名文件）。
2. Rex → Settings → Themes → Import Theme，分别导入这两个文件。导入后它们出现在 `Workspace.customThemes` 中。
3. Settings → Themes → Dark Mode 选 Catppuccin Mocha；Light Mode 选 Catppuccin Latte。
4. Settings → Interface → Appearance → Color scheme 保持 Auto（模块已写入 `Workspace.appearance=system`）。
5. 重启 Rex，使 defaults 与主题选择生效。

本机已经完成上述导入，因此本机重跑安装器时主题槽保持不变。

## 文件变更

| 文件 | 改动 |
|---|---|
| `modules/font-jetbrains-mono-nerd-font.sh` | 新增 |
| `docs/modules/font-jetbrains-mono-nerd-font.md` | 新增 |
| `modules/rex.sh` | 新增 |
| `docs/modules/rex.md` | 新增 |
| `modules/font-hack-nerd-font.sh` | 删除 |
| `docs/modules/font-hack-nerd-font.md` | 删除 |
| `modules/ghostty.sh` | 删除 |
| `docs/modules/ghostty.md` | 删除 |
| `lib/modules.sh` | `font-hack-nerd-font` → `font-jetbrains-mono-nerd-font`；`ghostty` → `rex` |
| `modules/git.sh` | lazygit 注释中的 Hack Nerd Font 改为 JetBrainsMono Nerd Font |
| `tests/test_install.sh` | 替换 cask、字体与 Ghostty 配置断言；增加 Rex defaults 断言与卸载断言 |
| `README.md`、`README.zh-CN.md` | 模块表、顺序说明、`--skip` 示例、配置文件列举 |
| `docs/guide.md`、`docs/guide.zh-CN.md` | 终端章节、主题表、配置文件表、模块顺序、`--skip` 示例、Alt 键说明 |

`docs/changes/` 下的历史文档保留原文，不改写。`.github/workflows/test.yml` 不改：它已经跑完整的 `tests/test_install.sh`。

## 已有机器一次性手动清理

模块脚本不卸载旧字体、不删除 Ghostty、不删除 `~/.config/ghostty/config`。这些留给已有机器手动做。

状态文件路径是 `~/.config/dotfiles/installed-modules`（`lib/core.sh` 里 `_CORE_STATUS_FILE="${DOTFILES_CONFIG_DIR}/installed-modules"`，而 `DOTFILES_CONFIG_DIR` 是 `${HOME}/.config/dotfiles`）。每行格式是 `<module-name> <timestamp>`。本机当前就有 `font-hack-nerd-font 2026-05-22T19:24:33` 与 `ghostty 2026-12-24T14:28:03`。

`uninstall.sh` 只遍历当时的 `DOTFILES_MODULES`。旧字体模块从清单删除之后，`./uninstall.sh` 与 `./uninstall.sh --only font-hack-nerd-font` 都不会再处理它：后者在参数解析阶段报 `unknown module`。即便旧模块还在，它的 `uninstall()` 也是 no-op，只让编排器调用 `core::module_uninstalled` 删掉状态行，并不会执行 `brew uninstall`。因此已经装过旧模块的机器必须自己做下面两步：

```bash
# Required on machines that previously installed the old font module.
brew uninstall --cask font-hack-nerd-font

# Drop the stale status line. uninstall.sh no longer knows this module name.
status_file="${HOME}/.config/dotfiles/installed-modules"
if [[ -f "${status_file}" ]]; then
  grep -v '^font-hack-nerd-font ' "${status_file}" >"${status_file}.tmp" || true
  mv "${status_file}.tmp" "${status_file}"
fi
```

`grep -v` 在删掉最后一行匹配后可能以 1 退出；状态文件若只剩这一行，需要 `|| true`，否则管道失败。删行之后再跑 `./install.sh`，新模块会写入 `font-jetbrains-mono-nerd-font` 的状态行。`--list` 只显示当前 `DOTFILES_MODULES`，残留的旧行本来就不会出现在列表里，但状态文件仍应清掉，避免留下安装器已经不认识的模块名。

Ghostty 仍按原来的手动清理处理，与字体模块替换分开：

```bash
# Ghostty config written by the old module. The Ghostty app itself is left installed.
rm -f ~/.config/ghostty/config

# Optional. Only if Ghostty is no longer used.
brew uninstall --cask ghostty
```

`ghostty` 的状态行同样不会被新的 `uninstall.sh` 删掉。需要的话用与上面相同的方式去掉 `^ghostty ` 那一行。

DMG 安装的 Rex 按上一节迁到 `rex-app`。Catppuccin 主题按再上一节导入。

## 遗留问题

- **`init.lua` 的 `rex.set` 尚不支持通用设置。** 上游文档写明 `rex.set` 目前只用于 Resume Rules，通用设置将在后续版本走同一接口。在那之前，字体、字号、外观与光标只能写 UserDefaults。上游支持后，应改为写 `~/.config/rex/init.lua`，并停止用 `defaults write` 管理这些键。
- **Catppuccin 仍依赖自定义主题导入。** Rex 没有内置 Catppuccin Mocha / Latte，也没有受支持的主题文件格式可供模块写入。`Workspace.customThemes` 继续留在模块之外。若上游加入内置 Catppuccin，或提供稳定的主题文件 / `rex.set` 主题键，再把亮/暗主题槽收进模块，并删除手动导入步骤。
- **Linux 尚无 Rex GUI。** 官方下载页写明 Linux 客户端仍在开发，Linux 目前只有 Rex Server。本模块保持 macOS only，与仓库「Linux 不装 GUI 终端」的范围一致。Linux GUI 可用后，再单独设计 Linux 模块；不要把 macOS 的 `defaults` 路径套到 Linux。
- **DMG 安装不会自动变成 cask。** 跳过安装是为了让 `install.sh` 在已有机器上成功结束。在用户完成上面的一次性迁移之前，这台机器上的 Rex 仍由 Sparkle 更新，且 `rex` CLI 可能不在 PATH 上。

## 验证

### 自动化（CI）

`tests/test_install.sh` 仍只在 CI 运行。macOS 阶段预期：

- `brew list --cask font-jetbrains-mono-nerd-font` 成功
- `brew list --cask rex-app` 成功（干净 runner 上没有预装的 `/Applications/Rex.app`，因此走 cask 安装，而不是 DMG 跳过路径）
- `defaults read com.superlogical.rex` 的五个受管键等于上表中的值
- 不再断言 `ghostty`、`font-hack-nerd-font`、`~/.config/ghostty/config`

卸载阶段预期：五个受管键 `defaults read` 失败；不要求删除 `Rex.app` 或字体（与其他模块一样，二进制和 cask 留给用户）。

Linux 阶段继续跳过这两个 macOS 模块，断言集合不变。

DMG 跳过路径无法在干净的 GitHub runner 上覆盖，列入下面的手动验证。

### 手动

1. 在已用 DMG 安装 Rex、且未安装 `rex-app` cask 的机器上运行 `./install.sh --only rex`：命令成功，日志含跳过警告，五个 defaults 键被写成上表的值，`Workspace.customThemes` 仍在。
2. 重启 Rex，确认字体为 JetBrainsMono Nerd Font Mono、字号 13.5、光标为 bar。
3. 若 Catppuccin 尚未导入，按上文导入并指定亮/暗槽；切换 macOS 外观，确认 Rex 在 Latte 与 Mocha 之间切换，且 `bat` / delta 跟随。
4. `./uninstall.sh --only rex` 之后，五个受管键消失，自定义主题、session 与 `~/Library/Application Support/rex` 仍在。
5. 在装过旧字体模块的机器上执行 `brew uninstall --cask font-hack-nerd-font`，并从 `~/.config/dotfiles/installed-modules` 去掉 `font-hack-nerd-font` 那一行。再按「已有机器一次性手动清理」处理 Ghostty 配置；需要时再迁移 DMG 到 cask。

## 文档

用户文档在代码之后单独提交：两份 README、两份 guide、两份新模块文档，并删除两份旧模块文档。guide 里「Rex 不由本 repo 管理」的句子改为描述本模块实际管理的安装与 defaults，并保留「session / window / pane 见官方文档」。
