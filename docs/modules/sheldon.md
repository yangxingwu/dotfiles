# Module: sheldon

[sheldon](https://github.com/rossmacarthur/sheldon) zsh plugin manager with a
curated plugin set.

## Module hooks

| Hook | Action |
|---|---|
| `install` | install sheldon via cargo; write plugins.toml; run `sheldon lock --update`; write managed `sheldon` block to `~/.zshrc` |
| `uninstall` | remove config dir; remove data dir; remove `sheldon` block from `~/.zshrc` |

## Plugins

Listed in load order:

| Plugin | Purpose |
|---|---|
| `zsh-users/zsh-completions` | additional completion definitions (`apply = ["fpath"]`) |
| `compinit` (inline) | initializes zsh completion system before `fzf-tab` |
| `Aloxaf/fzf-tab` | fzf-powered tab completion |
| `mattmc3/zsh-safe-rm` | trash instead of real `rm` |
| `zsh-users/zsh-autosuggestions` | fish-like command suggestions |
| `zsh-users/zsh-syntax-highlighting` | syntax coloring while typing (must load last) |

## Notes

- sheldon is not in apt/dnf — installed via `cargo install sheldon --locked`
  on all platforms for consistency.
- `zsh-completions` uses `apply = ["fpath"]` to avoid "insecure directories" warnings.
- `compinit` runs inline inside `plugins.toml` (after `zsh-completions` and before
  `fzf-tab`), so `fzf-tab` initializes after `compinit` and before widget-wrapping
  plugins (`zsh-autosuggestions`, `zsh-syntax-highlighting`).
- `[plugins.fzf-tab]` sets `hooks.post = "zstyle ':fzf-tab:*' fzf-flags --color=16"`
  because `fzf-tab` clears `FZF_DEFAULT_OPTS` by default; passing `--color=16`
  keeps completion popups adaptive to light/dark terminal palettes.
- The managed `sheldon` block in `~/.zshrc` contains `eval "$(sheldon source)"`.
