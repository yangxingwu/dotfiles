# Module: git

Complete Git configuration: identity, modern workflow defaults, delta diff pager,
lazygit TUI, SSH commit signing, and global gitignore.

git itself is already installed by bootstrap (CLT on macOS, dev_tools on Linux).

## Identity

Git identity is **not hardcoded**. Resolution order:

1. Existing `git config --global` (reuse if already set)
2. Interactive prompt (if TTY available)
3. Skip silently (non-interactive, e.g. CI with pre-configured git config)

Uninstall does not remove identity — it is user data, not dotfiles-managed config.

## Module hooks

| Hook | Action |
|---|---|
| `install` | configure identity; install delta (cargo, >= 0.24.0) + lazygit (go, >= 0.66.0); write lazygit config; write global gitignore; set workflow/delta/signing git config |
| `uninstall` | remove workflow/delta/signing git config (including the `delta.dark` / `delta.light` subsections); remove lazygit config; remove global gitignore; on Linux remove `git-signing.pub`; on macOS unset the GitHub `insteadOf` rewrite; retain identity + delta/lazygit binaries |

## Tools installed

| Tool | Install method | Purpose |
|---|---|---|
| delta | `cargo install git-delta` (>= 0.24.0) | Syntax-highlighted diff pager (unified format with syntax highlighting) |
| lazygit | `go install lazygit@latest` (>= 0.66.0) | Terminal UI for git |

## Configuration files

| File | Content |
|---|---|
| `~/.gitconfig` | Identity, workflow, delta, signing config |
| `~/.config/dotfiles/git-signing.pub` | Linux only: pinned signing public key copied from the forwarded macOS agent |
| `$(lazygit --print-config-dir)/config.yml` | Nerd Font icons, `gui.colorScheme`, delta diff renderer. macOS: `~/Library/Application Support/lazygit/config.yml`; Linux: `~/.config/lazygit/config.yml` |
| `~/.config/git/ignore` | Global gitignore (OS/editor artifacts) |

## Git config summary

**Workflow:** init.defaultBranch=main, pull.rebase, rebase.autoStash,
push.autoSetupRemote, merge.conflictstyle=zdiff3, rerere.enabled, core.editor=nvim

**Diff:** diff.algorithm=histogram, diff.colorMoved=default

**Delta:** core.pager=delta, interactive.diffFilter, delta.navigate=true,
delta.line-numbers=true, delta.dark.syntax-theme="Catppuccin Mocha",
delta.light.syntax-theme="Catppuccin Latte". `delta.dark` is deliberately left
unset: setting it pins the mode and disables the terminal probe.

**URL rewrite:** `url."git@github.com:".insteadOf "https://github.com/"` — set
on macOS when the local public key is registered on GitHub. Linux has no
local GitHub private key, and SSH to GitHub works only while a macOS agent
is forwarded into the current login. A global rewrite would break HTTPS
clones in sessions without that agent, so Linux keeps HTTPS.

**Signing:** always on for git >= 2.34. macOS sets
`user.signingkey=~/.ssh/id_ed25519.pub`. Linux sets `user.signingkey` to
`~/.config/dotfiles/git-signing.pub`. That file is copied from the forwarded
agent during install: one ed25519 key is saved automatically; several keys
require an interactive choice; no TTY with several keys fails the install.
If the file already exists, install warns and keeps it. If the matching
private key is missing, `git commit` fails.

**Gitignore:** core.excludesFile=~/.config/git/ignore

**Performance:** core.untrackedcache=true (global), core.fsmonitor intentionally
NOT set globally (see below)

## fsmonitor guide

Git's fsmonitor feature watches filesystem events so `git status` only stat's
changed files. Huge speedup on large repos (80k+ files), but setup differs by
platform.

**Platform support:**

| Platform | Method | Status |
|----------|--------|--------|
| macOS | `core.fsmonitor=true` (built-in daemon via FSEvents) | Works out of the box |
| Windows | `core.fsmonitor=true` (built-in daemon via ReadDirectoryChangesW) | Works out of the box |
| Linux | Built-in daemon | **NOT supported** (reports `not supported on this platform`) |
| Linux | Watchman + hook | Works with manual setup (see below) |

On macOS/Windows each daemon costs ~12 threads and ~5 MB RSS and **never exits**
once started.

### Why NOT global

If enabled globally, any tool that touches git repos (e.g. Neovim lazy.nvim
syncing 40+ plugins) spawns 40+ persistent daemons. After hours of idle, macOS
memory-compresses their pages. Next `git status` must decompress/page-in the
daemon before it can respond — easily exceeds Starship's 500ms timeout,
producing `Executing command "/usr/bin/git" timed out` warnings.

### Recommended usage — macOS

Enable per-repo only on large codebases where `git status` is noticeably slow:

```bash
# Enable on a specific large repo
git -C /path/to/large-repo config core.fsmonitor true

# Verify daemon is running
git -C /path/to/large-repo fsmonitor--daemon status

# Stop daemon for a repo
git -C /path/to/large-repo fsmonitor--daemon stop

# Kill all daemons system-wide (useful for cleanup)
pkill -f 'fsmonitor--daemon'
```

### Recommended usage — Linux (Watchman + hook)

The built-in `fsmonitor--daemon` is not available on Linux. Use
[Facebook Watchman](https://facebook.github.io/watchman/) with the sample hook
script that Git ships in every repo (`fsmonitor-watchman.sample`):

```bash
# 1. Install Watchman — https://facebook.github.io/watchman/docs/install
#    Fedora/RHEL: dnf install watchman
#    Ubuntu/Debian: install from GitHub releases or build from source

# 2. Activate the hook in your repo
cd /path/to/large-repo
cp .git/hooks/fsmonitor-watchman.sample .git/hooks/query-watchman
git config core.fsmonitor .git/hooks/query-watchman

# 3. Verify Watchman is watching
watchman watch-list
```

The hook is a Perl script (requires `JSON::PP` or `JSON::XS`) that queries the
Watchman daemon for files changed since the last token — same speedup as the
built-in daemon, no kernel-level support required.

### When to enable / not enable

Good candidates: repos with 10k+ tracked files (Linux kernel, Chromium, large
monorepos). Bad candidates: small repos (<1k files), read-only clones (package
manager plugins), repos you rarely touch.

### References

- [git-config: core.fsmonitor](https://git-scm.com/docs/git-config#Documentation/git-config.txt-corefsmonitor)
- [githooks: fsmonitor-watchman](https://git-scm.com/docs/githooks#_fsmonitor_watchman)
- [Facebook Watchman](https://facebook.github.io/watchman/)

## Notes

- Module runs after ssh (needs SSH key or forwarded agent for signing), rust
  (needs cargo for delta), and golang (needs go for lazygit).
- The ssh module pushes the public key to GitHub as both authentication and
  signing keys on macOS. View at:
  - CLI: `gh ssh-key list` (type column shows `signing`)
  - Web: https://github.com/settings/keys → "Signing Keys" section
- On Linux, copy the signing pubkey by running `./install.sh --only ssh,git`
  from a macOS SSH session with `ForwardAgent yes`. After the pubkey file
  exists, later commits only need the forwarded agent to hold the matching
  private key.
  Delete `~/.config/dotfiles/git-signing.pub` before reinstalling if the
  macOS key was rotated.
- lazygit was previously installed by the nvim module; ownership moved here.
- **delta follows the terminal's background.** `[delta "dark"]` and
  `[delta "light"]` (delta >= 0.24.0) hold a syntax theme each, and delta decides
  which applies by querying the terminal with OSC 11. The query reaches the
  terminal the user is actually looking at, so this stays correct over SSH. When
  the output is redirected delta skips the query and falls back to dark; the one
  exception is `--color-only`, which delta treats as a signal that it is running
  as `interactive.diffFilter` and queries anyway.
- **lazygit themes itself**, with no overrides from this repo. Since 0.66.0 it
  detects the terminal's background via OSC 11 and DEC Mode 2031 and switches
  live, so the config only sets Nerd Font icons and a diff renderer. The
  `{{colorScheme}}` template in `git.diffRenderers` expands to `--dark` or
  `--light`, passing the same decision down to delta. `gui.colorScheme: auto` is
  written for documentation only — it is already lazygit's default.
- The config is written to `lazygit --print-config-dir`, not a hardcoded path,
  so it applies on both platforms and however lazygit is launched (including
  from Neovim).
- **Both tools are version-gated**, checking `delta --version` and
  `lazygit --version` rather than mere presence: an older delta silently ignores
  the mode sections, and an older lazygit silently ignores every key in the
  config (it skips unknown YAML fields rather than erroring), so a presence
  check would leave a setup that looks installed and does nothing.
- One caveat on macOS: cargo and go install into `~/.cargo/bin` and `~/go/bin`,
  which come after `/opt/homebrew/bin` on PATH, so a copy installed earlier via
  Homebrew keeps winning even after the upgrade. The module does not re-check
  for this — it is a one-off environment problem, not something worth
  re-verifying on every run. Remove the shadowing copy
  (`brew uninstall lazygit`) if the version on PATH disagrees with what was just
  installed.
- No Catppuccin theme is applied to lazygit itself: `catppuccin/lazygit` still
  ships one `gui.theme` block per flavour and has not adapted to the
  `gui.darkTheme` / `gui.lightTheme` split, so there is no way to load both at
  once without hand-copying colour values. Tracked as an issue; revisit when
  upstream splits the files.
