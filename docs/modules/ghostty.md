# Module: ghostty

[Ghostty](https://ghostty.org/) terminal emulator. macOS only.

## Module hooks

| Hook | Action |
|---|---|
| `install` | `core::pkg_install ghostty`; writes config to `~/.config/ghostty/config` |
| `uninstall` | removes `~/.config/ghostty/config` |

## Notes

Default settings:

- **Font**: Hack Nerd Font Mono, size 15
- **Theme**: `light:Catppuccin Latte,dark:Catppuccin Mocha` — Ghostty swaps
  palettes with the macOS appearance, and CLI tools follow it from there
- **macOS Option key**: treated as Alt
