# Module: cli-tools

Modern CLI replacements installed via cargo (Rust tools) and package manager (jq).

## Module hooks

| Hook | Action |
|---|---|
| `install` | install bat, eza, ripgrep, fd-find, tealdeer, ast-grep via cargo; install jq via pkg manager; write bat config (dark/light catppuccin themes, enforcing bat >= 0.25.0); update tealdeer page cache |
| `uninstall` | remove bat config file (binaries are preserved) |

## Installed tools

| Tool | Binary | Replaces | Language |
|---|---|---|---|
| bat | `bat` | cat | Rust |
| eza | `eza` | ls | Rust |
| ripgrep | `rg` | grep | Rust |
| fd-find | `fd` | find | Rust |
| jq | `jq` | — (JSON processor) | C |
| tealdeer | `tldr` | man (concise examples) | Rust |
| ast-grep | `ast-grep` | — (AST structural search/replace) | Rust |

## Configuration

- `~/.config/bat/config` — sets `--theme-dark="Catppuccin Mocha"` and
  `--theme-light="Catppuccin Latte"` (both built-in since bat 0.25+, written to
  bat's native config file). No `--theme` line is written, so bat's default
  `auto` stays in effect: it asks the terminal for its background colour via
  OSC 11 and picks the matching theme on every run.

## Notes

- All Rust tools use `cargo install` — requires the `rust` module to run first.
- bat is version-gated at 0.25.0, the first release understanding
  `--theme-dark` / `--theme-light`; an older bat rejects them as unknown config
  options and then fails on every invocation. `_cli::install_bat()` therefore
  checks `bat --version` rather than mere presence, and upgrades via cargo when
  it is too old.
- One caveat on macOS: cargo installs into `~/.cargo/bin`, which comes after
  `/opt/homebrew/bin` on PATH, so a bat installed earlier via Homebrew keeps
  winning even after the upgrade. The module does not re-check for this — it is
  a one-off environment problem, not something worth re-verifying on every run.
  Remove the shadowing copy (`brew uninstall bat`) if `bat --version` disagrees
  with what cargo just installed.
- ripgrep and fd were previously installed by the nvim module; ownership moved
  here so they are available even with `--skip nvim`.
- tealdeer runs `tldr --update` on install to populate the page cache; network
  failure is non-fatal (logged as WARN, continues).
- This module runs before fzf in module order — fzf preview commands can use
  bat and fd once configured (separate task).

## Optional tools (not installed)

Listed in the module header comment for manual installation:

| Tool | Purpose | Install |
|---|---|---|
| dust | du replacement (tree visualization) | `cargo install du-dust` |
| duf | df replacement (colored tables) | brew/apt/dnf |
| hyperfine | command benchmarking | `cargo install hyperfine` |
| yazi | terminal file manager | `cargo install yazi-fm yazi-cli` |
| btop | htop replacement (system monitor) | brew/apt/dnf |
| tokei | code line counter | `cargo install tokei` |
| procs | ps replacement | `cargo install procs` |
| bandwhich | network bandwidth monitor | `cargo install bandwhich` |
| bottom | system monitor TUI | `cargo install bottom` |
