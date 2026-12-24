# Module: starship

[Starship](https://starship.rs/) prompt, running on its upstream defaults with
no configuration file of our own.

## Module hooks

| Hook | Action |
|---|---|
| `install` | install starship via `cargo install starship`; write managed `starship` block to `~/.zshrc` |
| `uninstall` | remove the `starship` block from `~/.zshrc` |

## Notes

- Installed via `cargo install starship` (the official curl installer assumes
  /usr/local/bin exists, which fails on Apple Silicon; cargo is already available
  from the rust module).
- The managed `starship` block in `~/.zshrc` contains: `eval "$(starship init zsh)"`.
- **The `catppuccin/starship` theme was dropped because it cannot follow
  light/dark.** Its `starship.toml` defines all four flavours as 24-bit hex
  palettes and pins one with a static `palette = "catppuccin_macchiato"`. The
  light flavour sits in the same file; what is missing is any way for starship
  to pick it at runtime. Starship does not detect the terminal's background
  (upstream decided against it,
  [starship#2388](https://github.com/starship/starship/issues/2388)) and offers
  no per-mode hook — no `{{colorScheme}}` template as lazygit has, no
  `[delta "dark"]`-style sections as delta has. Whichever flavour is pinned is
  therefore wrong half the time.
- **No `~/.config/starship.toml` is generated.** Starship's
  built-in defaults already use plain ANSI colours 0–15 across every core module
  (`character`, `directory`, `git_branch`, `git_status`, the language modules).
  The terminal's active palette therefore decides the actual colours, so the
  prompt follows light/dark changes with nothing to probe, works unchanged over
  SSH, and repaints prompts already sitting in the scrollback — none of which a
  probing scheme could do.
- A `~/.config/starship.toml` found on disk is the user's own: this module never
  creates it, and `uninstall` does not delete it. Any custom prompt placed there
  should stick to ANSI colour names (`green`, `purple`, `bright-black`, …) rather
  than hex values, so it keeps following the terminal. Starship accepts those
  names in `palettes` entries too, so a palette can be remapped to ANSI slots
  without rewriting each `style`.
