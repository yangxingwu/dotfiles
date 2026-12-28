# Module: font-jetbrains-mono-nerd-font

[JetBrainsMono Nerd Font](https://github.com/ryanoasis/nerd-fonts/tree/master/patched-fonts/JetBrainsMono)
— the JetBrains Mono typeface patched with Nerd Font glyphs (Powerline, Devicons, Font Awesome,
etc.). macOS only.

## Module hooks

| Hook | Action |
|---|---|
| `install` | `core::pkg_install font-jetbrains-mono-nerd-font` (Homebrew cask) |
| `uninstall` | no-op — `brew uninstall` is left to the user to avoid removing a font other tools depend on |

## Notes

- The cask installs `.ttf` files into `~/Library/Fonts/` — no manual font-cache refresh
  is needed on macOS.
- Terminal emulators (Rex, iTerm2, etc.) must be configured separately to use the
  font. The Rex module's defaults already reference `JetBrainsMono Nerd Font Mono`
  (the monospace Mono variant, not `JetBrainsMono Nerd Font`).
- Linux is not supported by this module. On Linux, Nerd Fonts can be installed manually
  or via distro packages.
