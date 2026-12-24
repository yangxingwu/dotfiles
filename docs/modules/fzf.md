# Module: fzf

[fzf](https://github.com/junegunn/fzf) fuzzy finder with fd/bat/eza integration,
using ANSI 16-colour mode so it follows the terminal's light/dark theme.

## Module hooks

| Hook | Action |
|---|---|
| `install` | install fzf via `go install github.com/junegunn/fzf@latest` (enforcing >= 0.48.0); write `~/.config/dotfiles/fzf.zsh` (fd source, bat/eza previews, `--color=16`, layout defaults, Ctrl+G widget) and a managed `fzf` block in `~/.zshrc` that sources it |
| `uninstall` | remove `~/.config/dotfiles/fzf.zsh` and the `fzf` block from `~/.zshrc` (fzf binary is preserved) |

## Configuration

Settings live in `~/.config/dotfiles/fzf.zsh`; the managed `fzf` block in
`~/.zshrc` only sources that file. It configures:

| Variable | Value | Purpose |
|---|---|---|
| `FZF_DEFAULT_COMMAND` | `fd --type f --hidden --follow --exclude .git` | Fast file search respecting .gitignore |
| `FZF_CTRL_T_COMMAND` | same as above | File picker source |
| `FZF_CTRL_T_OPTS` | bat preview (`--theme=ansi`) + --select-1 --exit-0 | Syntax-highlighted file preview |
| `FZF_CTRL_R_COMMAND` | `""` (disabled) | Atuin handles history search |
| `FZF_ALT_C_COMMAND` | `fd --type d --hidden --follow --exclude .git` | Directory search |
| `FZF_ALT_C_OPTS` | eza tree preview | Directory tree preview |
| `FZF_DEFAULT_OPTS` | `--color=16` + height/reverse/border/info | Terminal palette + layout |

## Key bindings

- **Ctrl+T**: fuzzy file picker (with bat syntax-highlighted preview)
- **Ctrl+R**: handled by atuin (fzf Ctrl+R is disabled)
- **Alt+C**: fuzzy directory jump (with eza tree preview)
- **Ctrl+G**: interactive ripgrep content search (rg + fzf + bat preview, opens nvim at match)

## Dependencies

- `golang` module provides `go install` for building fzf (must run before fzf)
- `cli-tools` module provides fd, bat, eza (must run before fzf)
- `atuin` module handles Ctrl+R history search (runs after fzf)
- No external theme repository — nothing to clone or update.

## Notes

- The fzf package must be installed before the sheldon module runs because
  sheldon's `fzf-tab` plugin requires the `fzf` binary on PATH.
- `--preview` is NOT in FZF_DEFAULT_OPTS (fzf official recommendation: preview
  commands fail with non-file inputs like `ps -ef | fzf`).
- `--color=16` selects upstream's `Default16` scheme (`16` is the long-standing
  alias of `base16`; older fzf builds only accept `16`). It emits ANSI colours
  0–15 only, so the terminal's palette decides the pixels: colours follow a
  light/dark switch with no probing, work over SSH, and repaint output already
  in the scrollback. fzf deliberately does not probe the terminal itself
  ([fzf#4489](https://github.com/junegunn/fzf/issues/4489)).
- Passing it is **not** redundant: per `man fzf` the default base scheme is
  `dark` on a 256-color terminal — a hardcoded dark palette — and `base16` only
  elsewhere. Dropping the flag puts the hardcoded dark colours back.
- The bat previews for **Ctrl+T** and **Ctrl+G** pass `--theme=ansi` for the
  same reason, but out of necessity rather than preference: fzf owns `/dev/tty`
  and does not tell preview subprocesses whether the terminal is light or dark
  ([bat#3433](https://github.com/sharkdp/bat/issues/3433),
  [fzf#4317](https://github.com/junegunn/fzf/issues/4317)), so `bat --theme=auto`
  cannot probe there and would stay dark. Standalone `bat` keeps its 24-bit
  Catppuccin themes.
- Installed via `go install github.com/junegunn/fzf@latest` (version-gated at
  0.48.0) instead of distro packages: Ubuntu 22.04 apt ships fzf 0.29.0, which
  lacks embedded `fzf --zsh` shell integration and the `--color=16` dim-border
  fix ([fzf#4501](https://github.com/junegunn/fzf/issues/4501)). Building via Go
  gives all platforms a modern, self-contained binary.
- Ctrl+R is explicitly disabled via `FZF_CTRL_R_COMMAND=""` to avoid conflict
  with atuin's superior history search.
- Ctrl+G grep widget uses the "Interactive Ripgrep Launcher" pattern from
  fzf ADVANCED.md: https://github.com/junegunn/fzf/blob/master/ADVANCED.md#using-fzf-as-interactive-ripgrep-launcher
