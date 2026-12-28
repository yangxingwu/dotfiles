# Module: rex

[Rex](https://www.superlogical.com/rex) terminal emulator. macOS only.

## Module hooks

| Hook | Action |
|---|---|
| `install` | Install Homebrew cask `rex-app`, or skip that install with a warning when `/Applications/Rex.app` is already present from a DMG and the cask is not installed; write the four managed scalar defaults below |
| `uninstall` | Delete only those four managed keys from `com.superlogical.rex` |

Skipping the cask install does not skip writing defaults. A DMG-installed Rex still
reads `com.superlogical.rex`.

## Managed defaults

| Key | Type | Value |
|---|---|---|
| `Workspace.terminalFontName` | string | `JetBrainsMono Nerd Font Mono` |
| `Workspace.terminalFontPointSize` | float | `13.5` |
| `Workspace.terminalCursorStyle` | string | `bar` |
| `Workspace.terminalOptionKeyBehavior` | string | `actsAsAlt` |

`actsAsAlt` is the Rex equivalent of Ghostty's `macos-option-as-alt = true`:
both Option keys send Alt, so terminal bindings such as fzf Alt+C receive
ESC sequences. Rex's own default is `automatic`, which composes characters
from the keyboard layout.

Keys that already match Rex's defaults are left unset. `Workspace.appearance`
defaults to `system` (Color Scheme = Auto). `Workspace.interfaceStyle` defaults
to Themed (`useTheme`).

This module does not import or select themes. Catppuccin Mocha and Latte are
not built in, so import them once in Rex and assign them to the dark and light
slots. Rex stores that choice itself; you do not edit preference keys by hand.

Restart Rex after defaults are written so the running app picks them up.

## Catppuccin Mocha / Latte (one-time import)

Rex's built-in themes do not include Catppuccin Mocha or Latte. Import them once:

1. Obtain the theme files `Catppuccin Mocha` and `Catppuccin Latte`
   (built-in Ghostty themes, or the same files from the Catppuccin Ghostty
   theme repository).
2. In Rex: Settings → Themes → Import Theme, and import each file.
3. Settings → Themes → Dark Mode: Catppuccin Mocha. Light Mode: Catppuccin Latte.
4. Settings → Interface → Appearance → Color scheme stays Auto (Rex's default).
5. Restart Rex.

## DMG install → Homebrew cask (one-time)

If Rex was installed from a DMG, this module skips `brew install rex-app` so
`install.sh` can finish. The `rex` CLI may still be missing from PATH, because a
DMG install does not create Homebrew's `bin/rex` link.

To move that machine onto the cask (this module does not do it automatically):

```bash
# Quit Rex first.
rm -rf /Applications/Rex.app
brew install --cask rex-app
```

Then re-run `./install.sh --only rex` so the cask can add the `rex` CLI and
shell completions. UserDefaults, `~/Library/Application Support/rex`, and any
imported custom themes live outside the app bundle, so removing
`/Applications/Rex.app` does not clear them.

## Notes

- Platform: macOS only. Linux has no Rex GUI yet.
- `rex-app` requires macOS 15 (Sequoia) or later. The app auto-updates via
  Sparkle; `brew upgrade` is not Rex's upgrade path.
- This module does not write `~/.config/rex/init.lua`. That file currently
  covers keybinds, custom actions, and Resume Rules; `rex.set` does not yet
  apply general settings such as font and theme.
- Sessions, hosts, window layout, Sparkle, server, and sync settings are not
  managed. `uninstall` does not delete the whole defaults domain.
- Do not run `rex do client.setting.*` from the installer: those actions need a
  running Rex GUI. Option-as-Alt is written through UserDefaults instead.
