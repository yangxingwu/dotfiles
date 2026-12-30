# Dotfiles User Guide

> **English** | [中文](guide.zh-CN.md)

A detailed reference for everything installed and configured by this dotfiles project.
After running `./install.sh`, this guide tells you what you got, how to use it, and
where to find configuration files.

---

## Table of Contents

1. [Shell Environment](#shell-environment)
2. [Fuzzy Finding and Navigation](#fuzzy-finding-and-navigation)
3. [Modern CLI Tools](#modern-cli-tools)
4. [Git and Version Control](#git-and-version-control)
5. [Programming Languages](#programming-languages)
6. [Terminal and Editor](#terminal-and-editor)
7. [SSH](#ssh)
8. [Theme](#theme)
9. [Configuration Files](#configuration-files)
10. [Day-to-Day Operations](#day-to-day-operations)

---

## Shell Environment

### zsh

**What it is:** The Z shell — a modern, POSIX-compatible shell with better
completion, globbing, and scripting features than bash.

**Why this tool:** zsh is the default shell on macOS and offers superior
interactive features (programmable completion, shared history, spelling
correction) while remaining compatible with bash scripts.

**Common usage:**

```bash
# Your shell is already zsh after install. Key features:
# - Tab completion with descriptions
# - Shared history across terminals
# - Glob qualifiers: ls *(.) lists only files, ls *(/) lists only directories
```

**Config location:** `~/.zshrc` (managed blocks written by modules), `~/.zshenv` (PATH setup)

---

### Shell environment and aliases (zsh-config)

The `zsh-config` module configures the shell environment so that everything works
out of the box after install. It writes a managed block to `~/.zshrc` with
environment variables, history tuning, zsh options, and aliases for modern CLI tools.

**Environment variables:**

| Variable | Value | Purpose |
|---|---|---|
| `EDITOR` | `nvim` | Default editor for git commit, crontab, etc. |
| `VISUAL` | `nvim` | Default visual editor |
| `PAGER` | `less -R` | Pager with ANSI color passthrough |
| `LANG` | `en_US.UTF-8` | System locale |
| `LC_ALL` | `en_US.UTF-8` | Override all locale categories |

**History configuration:**

| Setting | Value | Purpose |
|---|---|---|
| `HISTSIZE` | 100000 | In-memory history entries |
| `SAVEHIST` | 100000 | Entries written to file |
| `HISTFILE` | `~/.zsh_history` | History file location |

History options: `share_history` (sync across terminals), `hist_ignore_all_dups`
(no duplicates), `hist_reduce_blanks` (trim whitespace), `hist_verify` (expand
before executing), `extended_history` (timestamps).

**Aliases:**

All aliases are guarded — only defined if the target command exists. If you did a
partial install (e.g. without cli-tools), the aliases simply won't appear.

| Alias | Expands to | What it does |
|---|---|---|
| `ls` | `eza --icons --group-directories-first` | Colorized listing with icons |
| `ll` | `eza -l --icons --git --group-directories-first` | Long format with git status |
| `la` | `eza -la --icons --git --group-directories-first` | Long format including hidden files |
| `lt` | `eza --tree --level=2 --icons` | Tree view (2 levels deep) |
| `cat` | `bat --paging=never` | Syntax-highlighted file viewing |

**Tips:**

- To use the original `cat` (e.g. for binary output): `command cat` or `\cat`
- To use the original `ls`: `command ls` or `\ls`
- `auto_cd` is enabled — you can type a directory name without `cd` to enter it
  (e.g., type `..` instead of `cd ..`, or `~/projects` instead of `cd ~/projects`)
- History is still written to `~/.zsh_history` as a fallback even though atuin
  manages interactive search

**Config location:** `~/.zshrc` (managed block `zsh-config`)

---

### sheldon

**What it is:** A fast, configurable zsh plugin manager written in Rust.

**Why this tool:** sheldon uses a declarative TOML config, installs plugins in
parallel, and generates a single `source` eval — no slow plugin-by-plugin loading
at shell startup.

**Plugins installed:**

| Plugin | Purpose |
|---|---|
| `zsh-users/zsh-completions` | Additional completion definitions for hundreds of commands |
| `Aloxaf/fzf-tab` | Replaces default tab completion with fzf-powered fuzzy matching |
| `mattmc3/zsh-safe-rm` | Moves files to trash instead of permanent deletion on `rm` |
| `zsh-users/zsh-autosuggestions` | Fish-like inline command suggestions (grayed text from history) |
| `zsh-users/zsh-syntax-highlighting` | Syntax coloring as you type (valid commands = green, errors = red) |

**Common usage:**

```bash
# Update all plugins to latest versions
sheldon lock --update

# List installed plugins
sheldon list

# The plugins load automatically — no action needed after install
```

**Config location:** `~/.config/sheldon/plugins.toml`

---

### atuin

**What it is:** A shell history replacement that stores commands in a SQLite
database with full-text search, context (directory, exit code, duration), and a
full-screen TUI for browsing.

**Why this tool:** Traditional shell history is a flat file with no metadata.
Atuin lets you search by command text, filter by directory or exit status, and
see how long commands took. Cloud sync is available but disabled by default
(local history only).

**Common usage:**

```bash
# Press Ctrl+R to open the full-screen history search
# Type to filter, arrow keys to navigate, Enter to select

# Search history from the command line
atuin search "docker"

# Show stats about your shell usage
atuin stats
```

**Config location:** `~/.config/atuin/config.toml`

---

### starship

**What it is:** A cross-shell prompt written in Rust that shows contextual
information (git branch, language versions, command duration, exit status) with
minimal latency.

**Why this tool:** Starship renders in under 10ms, works identically across
shells, and supports every dev ecosystem out of the box. This repo writes no
config for it at all: Starship's built-in defaults already use plain ANSI colours
0–15, so the prompt picks up whatever palette your terminal has active and
follows light/dark switches on its own.

**What you see in your prompt:**

- Current directory (abbreviated)
- Git branch + status (dirty, ahead/behind, conflicts)
- Language versions when inside a project (Rust, Go, Python, Node)
- Command duration (if > 2s)
- Exit code indicator (red on failure)

**Common usage:**

```bash
# The prompt configures itself automatically. To customize, create your own:
nvim ~/.config/starship.toml
```

A `~/.config/starship.toml` you create is yours: this repo never writes or
removes it. Prefer ANSI colour names (`green`, `purple`, `bright-black`, …) over
hex values there, so your prompt keeps following the terminal's theme.

**Config location:** none written (upstream defaults; `~/.config/starship.toml`
is read if you create one)

---

## Fuzzy Finding and Navigation

### fzf

**What it is:** A general-purpose command-line fuzzy finder. It reads lines from
stdin (or a configured source command) and presents an interactive filter with
real-time matching.

**Why this tool:** fzf transforms every list into an interactive picker. File
selection, history search, git branches, process killing — anything that
produces lines of text can be piped through fzf.

**Key bindings:**

| Shortcut | Action | Preview |
|---|---|---|
| `Ctrl+T` | Fuzzy file picker (insert path at cursor) | bat syntax highlighting |
| `Alt+C` | Fuzzy directory jump (cd into selection) | eza tree view |
| `Ctrl+G` | Interactive ripgrep (search file contents) | bat with line highlight |
| `Ctrl+R` | History search (handled by atuin, not fzf) | — |

**Common usage:**

```bash
# Pipe anything into fzf
git branch | fzf                    # pick a branch
ps aux | fzf                        # find a process
cat ~/.ssh/config | fzf             # search SSH hosts

# Use fzf inline with commands
nvim $(fzf)                         # open a file
cd $(fd --type d | fzf)             # jump to a directory

# Ctrl+G grep workflow:
# 1. Press Ctrl+G
# 2. Type search pattern (ripgrep searches as you type)
# 3. Preview shows syntax-highlighted match context
# 4. Press Enter to open file in nvim at the exact line
```

**Config location:** `~/.config/dotfiles/fzf.zsh` (sourced from `~/.zshrc`)

---

### zoxide

**What it is:** A smarter `cd` command that learns your most-visited directories
and lets you jump to them by typing a partial name. Think of it as `cd` with
fuzzy memory.

**Why this tool:** Instead of typing full paths (`cd ~/projects/company/frontend/src`),
you type `z front` and zoxide jumps to the best match based on frequency and
recency (a "frecency" algorithm).

**Common usage:**

```bash
# Jump to a directory by partial name
z dotfiles                    # cd to ~/Code/dotfiles (or wherever it is)
z proj                        # cd to your most-visited "proj*" directory

# Multiple tokens narrow the match
z code dot                    # matches ~/Code/dotfiles

# Interactive mode (fzf-powered picker)
zi                            # browse all tracked directories
zi proj                       # fuzzy-filter tracked directories matching "proj"

# zoxide learns automatically — just use cd normally and it builds the database
cd ~/some/deep/path           # zoxide records this visit
z deep                        # next time, jump there directly
```

**Database location:** `~/.local/share/zoxide/db.zo` (persists across installs)

---

## Modern CLI Tools

These tools replace traditional Unix utilities with faster, more readable, and
more featureful alternatives. All are installed via cargo (Rust binaries).

### bat

**What it is:** A `cat` replacement with syntax highlighting, line numbers, git
integration, and automatic paging.

**Why this tool:** Reading source files in the terminal becomes instantly more
productive. bat highlights 200+ languages, shows git modifications in the margin,
and integrates with fzf for previews.

**Common usage:**

```bash
# View a file with syntax highlighting
bat src/main.rs

# Show line numbers and git changes (default)
bat --diff config.toml

# Use as a plain pager (no line numbers, no header)
bat --plain README.md

# Concatenate files (like cat, but highlighted)
bat src/*.rs

# List available themes
bat --list-themes
```

**Config location:** `~/.config/bat/config` (sets
`--theme-dark="Catppuccin Mocha"` and `--theme-light="Catppuccin Latte"`; no
`--theme` line, so bat's default `auto` picks between them by asking the
terminal)

---

### eza

**What it is:** A modern replacement for `ls` with color output, file type icons
(via Nerd Font), git status per file, and tree view.

**Why this tool:** eza provides a richer default display — colors by file type,
git status indicators, human-readable sizes, and a built-in tree mode that
replaces the `tree` command.

**Common usage:**

```bash
# Basic listing (colored, with icons if Nerd Font is installed)
eza

# Long format with git status
eza -la --git

# Tree view (replaces `tree` command)
eza --tree --level=3

# Sort by modification time (newest first)
eza -la --sort=modified

# Only directories
eza -D
```

---

### ripgrep (rg)

**What it is:** A line-oriented search tool that recursively searches directories
for a regex pattern. Extremely fast (uses parallelism, memory maps, SIMD).

**Why this tool:** ripgrep is 2-5x faster than grep on large codebases. It
automatically respects `.gitignore`, skips binary files, and provides colored,
contextual output by default.

**Common usage:**

```bash
# Search for a pattern in current directory (recursive)
rg "TODO"

# Search specific file types
rg "import" --type rust
rg "useState" --type tsx

# Case-insensitive search
rg -i "error"

# Show context (2 lines before and after)
rg -C 2 "panic"

# Search with fixed string (no regex interpretation)
rg -F "func(*http.Request)"

# Count matches per file
rg -c "TODO"

# List files that contain a match (no content shown)
rg -l "deprecated"
```

---

### fd

**What it is:** A fast, user-friendly alternative to `find`. Uses sensible
defaults (recursive, colored output, respects `.gitignore`, ignores hidden
files by default).

**Why this tool:** `find` syntax is notoriously awkward (`find . -name "*.rs"
-type f`). fd uses a simpler interface (`fd .rs`) and is 5-10x faster on large
directory trees.

**Common usage:**

```bash
# Find files matching a pattern
fd "test"                     # finds *test* anywhere in filename
fd ".rs$"                     # regex: files ending in .rs

# Find by extension
fd -e json                    # all .json files
fd -e py -e pyi               # multiple extensions

# Find directories only
fd --type d "config"

# Find and execute a command (like find -exec)
fd -e log --exec rm {}

# Include hidden files and gitignored files
fd --hidden --no-ignore "secret"

# Find files modified in the last 24 hours
fd --changed-within 1d
```

---

### jq

**What it is:** A lightweight command-line JSON processor. Reads JSON from
stdin or files, applies transformations, and outputs formatted results.

**Why this tool:** jq is the standard tool for parsing JSON in shell scripts
and one-liners. It handles filtering, mapping, reformatting, and extracting
nested values with a concise expression language.

**Common usage:**

```bash
# Pretty-print JSON
curl -s https://api.github.com/users/octocat | jq .

# Extract a field
echo '{"name": "test", "version": "1.0"}' | jq '.name'

# Filter arrays
cat data.json | jq '.items[] | select(.status == "active")'

# Transform structure
jq '{name: .full_name, stars: .stargazers_count}' repo.json

# Process multiple files
jq '.dependencies' package.json
```

---

### tldr (tealdeer)

**What it is:** A fast client for [tldr-pages](https://tldr.sh/) — community-maintained
command cheatsheets showing practical examples instead of man page verbosity.

**Why this tool:** Man pages are comprehensive but slow to scan for the common
use case. `tldr` shows the 5-10 most common invocations of any command, with
real-world examples.

**Common usage:**

```bash
# Look up common usage for a command
tldr tar
tldr git rebase
tldr curl

# Update the local page cache
tldr --update

# List all available pages
tldr --list
```

---

### ast-grep

**What it is:** [ast-grep](https://ast-grep.github.io/) is a structural search and
replace tool based on abstract syntax trees (AST). Unlike ripgrep's text matching,
it understands code structure — it knows what's a function name, argument, or variable.

**Why this tool:** Precisely match code patterns during refactoring without false
positives from comments or string literals. In nvim it's wired into grug-far
(`<leader>sr`) as the **default** search engine. Inside the grug-far window,
`<localleader>e` (localleader defaults to `\`) cycles engines: ripgrep / astgrep /
astgrep-rules. Note ast-grep does not support grug-far's Sync operations (`\s`,
`\l`, …) — switch back to ripgrep for those.

**Common usage:**

```bash
# Search all fmt.Println calls
ast-grep -p 'fmt.Println($$$)' -l go

# Replace fmt.Println(x) with log.Info(x)
ast-grep -p 'fmt.Println($ARG)' -r 'log.Info($ARG)' -l go

# In nvim: <leader>sr opens grug-far (ast-grep is the default engine)
```

---

## Git and Version Control

### delta

**What it is:** A syntax-highlighting pager for `git diff`, `git log`, `git
show`, and `git blame`. Replaces the default diff output with colored,
line-numbered, navigate-able diffs.

**Why this tool:** Default git diffs are monochrome and hard to scan. delta adds
language-aware syntax highlighting, line numbers, and keyboard navigation between
hunks. It integrates transparently — just use `git diff` as normal.

**What changes after install:**

```bash
# These commands now show highlighted, navigable output automatically:
git diff
git show HEAD
git log -p
git stash show -p

# Navigate between diff hunks with n/N (like vim search)

# Delta shows unified diff format with syntax highlighting
```

**Config location:** `~/.gitconfig` (delta section)

---

### lazygit

**What it is:** A terminal UI for git that shows staged/unstaged changes, commit
history, branches, and stashes in interactive panels. Keyboard-driven with vim
bindings.

**Why this tool:** Complex git workflows (interactive rebase, partial staging,
conflict resolution) are faster in a visual interface. lazygit provides that
without leaving the terminal.

**Common usage:**

```bash
# Launch lazygit
lazygit

# Inside lazygit:
#   Tab      — switch panels (files, branches, commits, stash)
#   Space    — stage/unstage file
#   c        — commit
#   p        — push
#   P        — pull
#   r        — rebase
#   ?        — show all keybindings
#   q        — quit
```

**Config location:** `$(lazygit --print-config-dir)/config.yml` — Nerd Font
icons, `gui.colorScheme`, and the delta diff renderer. On macOS that is
`~/Library/Application Support/lazygit/config.yml`; on Linux
`~/.config/lazygit/config.yml`. Since 0.66.0 lazygit detects the terminal's
background itself and switches its colours live, so no theme is overridden here;
`{{colorScheme}}` in the diff renderer passes the same decision to delta.

---

### Git workflow defaults

The installer configures modern git defaults that eliminate common friction:

| Setting | Value | What it does |
|---|---|---|
| `init.defaultBranch` | `main` | New repos start with `main` instead of `master` |
| `pull.rebase` | `true` | `git pull` rebases instead of creating merge commits |
| `rebase.autoStash` | `true` | Automatically stash/pop dirty working tree during rebase |
| `push.autoSetupRemote` | `true` | First push auto-sets upstream (no more `-u origin branch`) |
| `rerere.enabled` | `true` | Remember conflict resolutions; auto-apply next time |
| `merge.conflictstyle` | `zdiff3` | Shows base version in conflicts (easier to resolve) |
| `diff.algorithm` | `histogram` | More readable diffs (better at detecting moved blocks) |
| `diff.colorMoved` | `default` | Moved code blocks shown in different color |
| `core.editor` | `nvim` | Neovim for commit messages, interactive rebase, etc. |

### SSH commit signing

**What it is:** Git commits and tags are signed with your SSH key. GitHub shows
a "Verified" badge next to signed commits.

**Why SSH instead of GPG:** The SSH key already exists on macOS (this project
generates it automatically). Setup is simpler, and GitHub supports it natively.

Configured automatically (git >= 2.34):
- `commit.gpgsign = true` — sign every commit
- `tag.gpgsign = true` — sign every tag
- `gpg.format = ssh` — use SSH signatures
- macOS: `user.signingkey = ~/.ssh/id_ed25519.pub`
- Linux: `user.signingkey = ~/.config/dotfiles/git-signing.pub`

On Linux, install copies the signing public key from the forwarded agent.
One ed25519 key is saved automatically. Several keys are listed by
fingerprint for you to choose; without a TTY the install fails. If
`git-signing.pub` already exists, install warns and keeps it. Signing stays
enabled even if the pubkey has not been copied yet; `git commit` then fails
until a forwarded install writes the file and the agent holds the matching
private key.

On macOS, GitHub HTTPS URLs are rewritten to SSH only after the local public
key is registered on GitHub. Linux keeps HTTPS: it has no local GitHub
private key, and SSH works only while a macOS agent is forwarded into the
current login.

The signing key is uploaded to GitHub during macOS ssh install, separately from
the authentication key. To view it:

```bash
gh ssh-key list
# Entries with type "signing" are the commit signing keys
```

### Global gitignore

Common OS and editor artifacts are ignored globally (no need to add `.DS_Store`
to every project):

- macOS: `.DS_Store`, `._*`, `.Spotlight-V100`, `.Trashes`
- Linux: `*~`, `.directory`
- Vim/Neovim: `*.swp`, `*.swo`, `tags`, `Session.vim`
- JetBrains: `.idea/`
- VS Code: `.vscode/`, `*.code-workspace`

**Config location:** `~/.config/git/ignore`

### fsmonitor (per-repo performance optimization)

Git's fsmonitor feature uses OS filesystem events to track which files changed,
so `git status` only needs to stat those files instead of walking the entire
worktree. This reduces `git status` from seconds to milliseconds on large repos
(e.g. Linux kernel with 80k+ files).

**Platform support:**

| Platform | Method | Status |
|----------|--------|--------|
| macOS | Built-in daemon (FSEvents) | Works out of the box |
| Windows | Built-in daemon (ReadDirectoryChangesW) | Works out of the box |
| Linux | Built-in daemon | **NOT supported** on most distros |
| Linux | Watchman + hook (see below) | Works with manual setup |

**This is NOT enabled globally** — on macOS/Windows each daemon is persistent
(~12 threads, ~5 MB RSS) and never exits once started. If enabled globally,
tools that touch many repos (e.g. Neovim lazy.nvim syncing 40+ plugins) will
spawn dozens of idle daemons. After hours of inactivity, macOS
memory-compresses (or swaps out) their pages. The next `git status` must
decompress/page-in the daemon before it can respond — easily exceeding prompt
timeouts.

**When to enable:**

- Repos with 10k+ tracked files where `git status` is noticeably slow
- Repos you actively develop in (not read-only clones or plugin directories)

**How to enable — macOS (built-in daemon):**

```bash
# Enable on a specific large repo
git -C /path/to/large-repo config core.fsmonitor true

# Check if daemon is running
git -C /path/to/large-repo fsmonitor--daemon status

# Stop daemon for a repo
git -C /path/to/large-repo fsmonitor--daemon stop

# Kill all daemons system-wide (cleanup)
pkill -f 'fsmonitor--daemon'
```

**How to enable — Linux (Watchman + hook):**

The built-in `fsmonitor--daemon` is not available on Linux. Instead, use
[Facebook Watchman](https://facebook.github.io/watchman/) with the sample hook
script that ships with Git (`fsmonitor-watchman.sample` in `.git/hooks/`):

```bash
# 1. Install Watchman — see https://facebook.github.io/watchman/docs/install
#    Fedora/RHEL: dnf install watchman
#    Ubuntu/Debian: install from GitHub releases or build from source

# 2. Activate the hook in your repo
cd /path/to/large-repo
cp .git/hooks/fsmonitor-watchman.sample .git/hooks/query-watchman
git config core.fsmonitor .git/hooks/query-watchman

# 3. Verify Watchman is watching
watchman watch-list
```

> The hook is a Perl script (requires `JSON::PP` or `JSON::XS`). It queries the
> Watchman daemon for files changed since the last token, providing the same
> speedup as the built-in daemon without requiring kernel-level support.

**When NOT to enable:**

- Small repos (< 1k files) — `git status` is already fast enough
- Read-only clones (package manager plugins, vendored dependencies)
- Repos you rarely touch

**References:**

- [git-config: core.fsmonitor](https://git-scm.com/docs/git-config#Documentation/git-config.txt-corefsmonitor)
- [githooks: fsmonitor-watchman](https://git-scm.com/docs/githooks#_fsmonitor_watchman)
- [Facebook Watchman](https://facebook.github.io/watchman/)

---

## Programming Languages

### Rust

**What it is:** The Rust programming language toolchain, installed via rustup
(the official Rust installer and version manager).

**Why it is here:** Many tools in this dotfiles project are written in Rust and
installed via `cargo install` (sheldon, atuin, bat, eza, ripgrep, fd, delta,
tealdeer, tree-sitter-cli). The rust module ensures the toolchain is available
for these installations.

**What you get:**

- `rustc` — the Rust compiler
- `cargo` — package manager and build tool
- `rustup` — toolchain version manager

**Common usage:**

```bash
# Update Rust to latest stable
rustup update

# Install a Rust tool
cargo install tool-name

# Check installed toolchain
rustc --version
cargo --version

# Add a compilation target (e.g., for cross-compilation)
rustup target add x86_64-unknown-linux-musl
```

**Binary location:** `~/.cargo/bin/` (added to PATH via `~/.zshenv`)

> **Note:** Only the official `rustup` installer (`https://sh.rustup.rs`, which creates `~/.cargo/env`) is supported. Homebrew / package-manager `rustup` installations (e.g., `brew install rustup`) are not supported — uninstall them first (e.g., `brew uninstall rustup`) before running `./install.sh`.

---

### Go

**What it is:** The Go programming language toolchain, installed from official
tarballs at go.dev.

**Why it is here:** lazygit is installed via `go install`. The Go toolchain also
supports Go development workflows.

**What you get:**

- `go` — compiler, build tool, and package manager
- `gofmt` — code formatter

**Common usage:**

```bash
# Check version
go version

# Install a Go tool
go install github.com/user/tool@latest

# Initialize a new module
go mod init github.com/user/project

# Build and run
go run main.go
go build -o myapp .
```

**Binary locations:**
- Go toolchain: `/usr/local/go/bin/`
- Installed tools: `~/go/bin/`
- Both added to PATH via `~/.zshenv`

---

### Python

**What it is:** Python 3 runtime with pip, venv support, and pipx for isolated
CLI tool installation.

**Why it is here:** Python is ubiquitous for scripting, automation, and data
work. pipx provides a clean way to install Python CLI tools (like httpie, ruff,
black) without polluting the global environment.

**What you get:**

- `python3` / `python` — the interpreter
- `pip` — package installer
- `python -m venv` — virtual environment creation
- `pipx` — install Python CLI tools in isolated environments

**Common usage:**

```bash
# Install a CLI tool globally (isolated venv, binary in ~/.local/bin)
pipx install httpie
pipx install ruff
pipx install black

# Create a project virtual environment
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt

# Deactivate the venv
deactivate

# List pipx-installed tools
pipx list
```

**Binary location:** `~/.local/bin/` (pipx and pip --user binaries, added to PATH via `~/.zshenv`)

---

### Node.js (fnm)

**What it is:** Node.js runtime managed by [fnm](https://github.com/Schniz/fnm)
(Fast Node Manager) — a Rust-based Node.js version manager that handles
installing, switching, and auto-selecting Node versions per project.

**Why this tool:** fnm is fast (Rust binary), supports `.node-version` and
`.nvmrc` files for automatic version switching when you `cd` into a project,
and installs Node versions in user space (no sudo required).

**What you get:**

- `fnm` — Node.js version manager
- `node` — JavaScript runtime (LTS version installed by default)
- `npm` — package manager (bundled with Node)

**Common usage:**

```bash
# Install the latest LTS version
fnm install --lts

# Install a specific version
fnm install 20

# Switch to a version
fnm use 20

# Set default version
fnm default 22

# Per-project version pinning (fnm auto-switches on cd)
echo "22" > .node-version

# Check current version
node -v
npm -v

# List installed versions
fnm list
```

**How auto-switching works:** The shell block in `~/.zshenv` includes
`--use-on-cd`, which makes fnm automatically switch Node versions when you
enter a directory containing a `.node-version` or `.nvmrc` file.

**Binary locations:**
- fnm: `~/.cargo/bin/fnm`
- Node versions and global packages: `~/.local/share/fnm/`

---

## Terminal and Editor

### Rex (macOS only)

**What it is:** [Rex](https://www.superlogical.com/rex) is a macOS terminal
emulator with a built-in multiplexer. This module installs the Homebrew cask
`rex-app` and writes scalar UserDefaults.

**Why this tool:** Rex combines a native terminal built on libghostty — the
same core as Ghostty — with a powerful multiplexer. Sessions run on a Rex
server, so panes and history survive disconnects and restarts. The `rex` CLI
and built-in agent skill also let scripts and coding agents open panes, type
commands, and read screens through a proper API.

**Configuration applied:**

| Setting | Value |
|---|---|
| Font | JetBrainsMono Nerd Font Mono, size 13.5 |
| Cursor | `bar` |
| Option key | Send Alt (`actsAsAlt`), same role as Ghostty `macos-option-as-alt` |

Catppuccin Mocha / Latte are not built in. Import those themes once by hand and
assign them to the dark and light slots — see [`docs/modules/rex.md`](modules/rex.md).

If `/Applications/Rex.app` is already installed from a DMG and the `rex-app`
cask is not, this module skips the cask install, warns, and still writes the
defaults. One-time migration steps are in the module doc.

Restart Rex after install so the new defaults take effect.

**Config location:** UserDefaults domain `com.superlogical.rex`

---

### Terminal multiplexing

**Terminal multiplexing** is provided by Rex's built-in multiplexer. This repo
manages Rex installation and the scalar defaults described above; see Rex's
official documentation for sessions, windows and panes.

---

### Neovim

**What it is:** A modern, extensible text editor based on Vim. Configured with
[LazyVim](https://www.lazyvim.org/) — a Neovim setup powered by the lazy.nvim
plugin manager with carefully selected defaults and extras.

**Why this tool:** Neovim provides a fast, keyboard-driven editing experience
with full IDE capabilities (LSP, treesitter, debugging, git integration) through
its plugin ecosystem. LazyVim packages this into a coherent, maintained
configuration.

**What you get:**

- Full LSP support (auto-complete, go-to-definition, rename, diagnostics)
- Treesitter syntax highlighting and text objects
- fuzzy finder integration (telescope)
- Git integration (lazygit accessible via leader key)
- File explorer (neo-tree)
- Mason auto-installs language servers on first launch

**Common usage:**

```bash
# Open a file
nvim src/main.rs

# Open a directory (shows neo-tree file explorer)
nvim .

# Inside neovim (Space is the leader key in LazyVim):
#   Space Space  — find files (telescope)
#   Space /      — live grep (search file contents)
#   Space e      — toggle file explorer
#   Space g g    — open lazygit
#   g d          — go to definition
#   K            — hover documentation
#   Space c a    — code actions
#   Space b d    — close buffer
#   :Lazy        — plugin manager UI
#   :Mason       — LSP server manager
```

**Config location:** `~/.config/nvim/` (cloned from yangxingwu/neovim-lua-config)

**First launch note:** Mason will auto-install LSP servers in the background
(~10-20 seconds). You will see progress notifications in the bottom-right corner.
After installation completes, full LSP features are available.

---

## SSH

### Key management

macOS holds the only private key. The installer generates a passphrase-protected
ed25519 key pair (if absent), stores the passphrase in Keychain, and pushes the
public key to GitHub for both authentication and commit signing. An existing
key with an empty passphrase is upgraded on the next interactive
`./install.sh --only ssh,git`.

Linux does not generate a key or start a local agent. SSH and git use the
agent forwarded from macOS. If an older install left `~/.ssh/id_ed25519` on
Linux, remove it yourself so OpenSSH does not keep offering that local key.

**What is configured on macOS:**

- `~/.ssh/id_ed25519` — private key (generated if absent, passphrase required)
- `~/.ssh/id_ed25519.pub` — public key (pushed to GitHub)
- Key comment format: `user@hostname-YYYYMMDD`
- `~/.config/dotfiles/ssh-agent.sh` — loads the key from Keychain at login

Install prompts mention `openssl rand -base64 32` as one way to generate a
passphrase. Save it before pasting it into `ssh-keygen`.

### Connection multiplexing

SSH connections are multiplexed — the first connection to a host opens a socket,
and subsequent connections reuse it. This eliminates connection setup time for
repeated SSH/git operations to the same host.

```
Host *
    ControlMaster auto
    ControlPath ~/.ssh/sockets/%r@%h-%p
    ControlPersist 10m
```

After connecting to a host, subsequent SSH commands to the same host are instant
for the next 10 minutes.

### SSH config defaults

| Setting | Value | Purpose |
|---|---|---|
| `ServerAliveInterval` | 60 | Send keepalive every 60s (prevent timeout) |
| `ServerAliveCountMax` | 3 | Disconnect after 3 missed keepalives |
| `Compression` | yes | Compress data (faster on slow links) |
| `ControlMaster` | auto | Connection multiplexing |
| `ControlPersist` | 10m | Keep master connection open 10 minutes |
| `IdentityFile` | `~/.ssh/id_ed25519` | macOS only: default key for all hosts |
| `IdentitiesOnly` | yes | macOS only: only offer configured keys |
| `AddKeysToAgent` | yes | macOS only: add the key to the agent on use |
| `UseKeychain` | yes | macOS only: read the key passphrase from Keychain |

Linux omits `IdentitiesOnly` so OpenSSH can still use keys from a forwarded
agent. `IdentityFile` is omitted because this host does not hold
`~/.ssh/id_ed25519`. `UseKeychain` is Apple-specific and is never written
on Linux.

These defaults are loaded from a managed block at the end of `~/.ssh/config`.
Add Host entries above that block. A Host entry appended after it cannot
override the defaults.

### Agent forwarding to Linux

The installer does not write `ForwardAgent`. After install it prints a
reminder, and on macOS the managed `~/.ssh/config` block repeats it. Add it
yourself on macOS for each trusted Linux development host, above the managed
Include block:

```
Host my-linux-dev
    HostName 192.168.1.100
    User yourname
    ForwardAgent yes
```

Then SSH in and confirm with `ssh-add -l`. If you just changed the Host block,
disconnect any multiplexed master first (`ControlPersist` keeps it for 10
minutes). Then run `./install.sh --only ssh,git` on Linux so it can copy the
signing public key. Later commits need the same forwarded agent, but not
another install, unless the macOS key was rotated.

### Password-based login (sshpass wrapper)

For hosts where key-based auth is not available, the installer provides a
transparent `ssh()` wrapper function. If a password file exists for a host, it
uses `sshpass` automatically.

```bash
# Set up password-based login for a host:
# 1. Create the password file
echo "mypassword" > ~/.ssh/passwords/server.example.com
chmod 600 ~/.ssh/passwords/server.example.com

# 2. Optionally set the username in SSH config.
#    Add Host entries above the managed Include block at the end of the file.
#    Host server.example.com
#        User admin

# 3. Connect normally — sshpass is used transparently
ssh server.example.com
```

**Config locations:**
- `~/.ssh/config` — host definitions; managed Include block at the end loads defaults
- `~/.ssh/config.d/dotfiles-defaults` — managed Host * defaults
- `~/.ssh/passwords/` — password files (one per host, mode 600)
- `~/.ssh/sockets/` — control sockets for multiplexing
- `~/.config/dotfiles/ssh-wrapper.sh` — wrapper function (sourced from .zshrc)
- `~/.config/dotfiles/ssh-agent.sh` — macOS Keychain agent loader (sourced from .zshrc)

---

## Theme

Colours follow your terminal's light/dark appearance instead of being pinned to
one palette. Catppuccin is still the palette: **Mocha** when the terminal is
dark, **Latte** when it is light.

The question a tool has to answer is "is the background dark or light right
now?", and the right place to ask is the **terminal emulator**, not the
operating system. A CLI tool asks by writing an escape sequence to stdout —
`OSC 11` — and reading the answer back from stdin. Those are just bytes, so the
question travels down an SSH connection untouched and is answered by the
terminal on your desk, not by the server the command happens to run on. Asking
the OS instead would give the wrong answer the moment you SSH anywhere.

Three mechanisms, picked by how long the program lives:

| Mechanism | Tools | How it works |
|---|---|---|
| Probe on each run (`OSC 11`) | bat, delta | Short-lived commands ask once at startup, so every run reflects the current appearance |
| Subscribe to changes (DEC Mode 2031 + `OSC 11`) | lazygit (>= 0.66), nvim | Long-running TUIs ask the terminal to notify them, then repaint in place when you switch |
| No probe — emit ANSI 0–15 | fzf, starship | Only colour *indices* are emitted; the terminal's palette supplies the actual colours |

The third row is not a fallback. Both maintainers argue it is the better default
([fzf#4489](https://github.com/junegunn/fzf/issues/4489),
[starship#2388](https://github.com/starship/starship/issues/2388)), and it does
something no probe can: because the cells in your scrollback store "colour index
4" rather than a hex value, **output printed before the switch recolours too**.

| Tool | How it adapts |
|---|---|
| Rex | Follows the system appearance by default; assign Catppuccin Latte / Mocha to the light/dark slots by hand |
| bat | `--theme-dark` / `--theme-light` with `--theme=auto` (the default) probing via OSC 11 |
| delta | `[delta "dark"]` / `[delta "light"]` syntax themes, selected by probing (delta >= 0.24.0) |
| lazygit | Upstream's own dark/light themes, switched live (lazygit >= 0.66.0); passes the mode to delta via `{{colorScheme}}` |
| fzf | `--color=16` (upstream `Default16`) — inherits the terminal palette |
| starship | Upstream defaults, which are already pure ANSI 0–15 |

Nothing is cloned or fetched, so there are no themes to update. The one thing
that is *not* automatic is the terminal itself: point yours at a Catppuccin
Latte / Mocha pair and let it follow the system appearance.

---

## Configuration Files

### Files written to ~/.zshrc (managed blocks)

Each block is fenced with comments and managed independently by `core::ensure_block`.
Running `./install.sh` again updates them idempotently.

| Block ID | Content |
|---|---|
| `homebrew` | Homebrew shellenv (macOS only) |
| `fzf` | `source "${HOME}/.config/dotfiles/fzf.zsh"` |
| `zoxide` | `eval "$(zoxide init zsh)"` |
| `sheldon` | `eval "$(sheldon source)"` (includes inline `compinit`) |
| `atuin` | `eval "$(atuin init zsh)"` |
| `starship` | `eval "$(starship init zsh)"` |
| `ssh` | macOS: source ssh-agent.sh and ssh-wrapper.sh; Linux: source ssh-wrapper.sh |
| `zsh-config` | Environment variables, history, options, aliases |

### Files written to ~/.zshenv (managed blocks)

| Block ID | Content |
|---|---|
| `rust` | `. "${HOME}/.cargo/env"` |
| `golang` | PATH additions for `/usr/local/go/bin` and `~/go/bin` |
| `python` | `export PATH="${HOME}/.local/bin:${PATH}"` |
| `nodejs` | `eval "$(fnm env --use-on-cd)"` |

### Files in ~/.config/

| Path | Module | Description |
|---|---|---|
| `~/.config/dotfiles/fzf.zsh` | fzf | fzf environment variables, key bindings, Ctrl+G widget |
| `~/.config/dotfiles/ssh-wrapper.sh` | ssh | ssh() wrapper function for sshpass |
| `~/.config/dotfiles/ssh-agent.sh` | ssh | macOS Keychain agent loader |
| `~/.config/dotfiles/git-signing.pub` | git | Linux pinned signing public key |
| `~/.config/atuin/config.toml` | atuin | Sync disabled, local history only |
| `~/.config/bat/config` | cli-tools | `--theme-dark` / `--theme-light` (Catppuccin Mocha / Latte) |
| `com.superlogical.rex` (UserDefaults) | rex | Font, size, cursor (macOS only) |
| `~/.config/git/ignore` | git | Global gitignore (OS/editor artifacts) |
| `$(lazygit --print-config-dir)/config.yml` | git | Nerd Font icons, `gui.colorScheme`, delta diff renderer (macOS: `~/Library/Application Support/lazygit/`) |
| `~/.config/nvim/` | nvim | LazyVim configuration (cloned repo) |
| `~/.config/sheldon/plugins.toml` | sheldon | Declarative plugin list |

### Git configuration

| Path | Description |
|---|---|
| `~/.gitconfig` | Identity, workflow defaults, delta pager, SSH signing |

### SSH files

| Path | Description |
|---|---|
| `~/.ssh/config` | Host definitions; managed Include block at the end |
| `~/.ssh/config.d/dotfiles-defaults` | Managed Host * defaults |
| `~/.ssh/id_ed25519` | Private key (macOS) |
| `~/.ssh/id_ed25519.pub` | Public key (macOS) |
| `~/.ssh/passwords/` | Password files for sshpass (one per host) |
| `~/.ssh/sockets/` | Control sockets for connection multiplexing |

### Other locations

| Path | Module | Description |
|---|---|---|
| `~/.cargo/` | rust | Rust toolchain and cargo-installed binaries |
| `/usr/local/go/` | golang | Go toolchain |
| `~/go/bin/` | golang | Go-installed binaries (lazygit) |
| `~/.local/bin/` | python | pipx and pip --user binaries |
| `~/.local/share/fnm/` | nodejs | Node.js versions and global packages (managed by fnm) |
| `~/.local/share/sheldon/` | sheldon | Downloaded plugin repositories |
| `~/.local/share/zoxide/db.zo` | zoxide | Directory frecency database |

---

## Day-to-Day Operations

### Updating

Pull the latest dotfiles and re-run the installer. It is idempotent — already-installed
tools are skipped, configs are updated to the latest desired state.

```bash
cd ~/path/to/dotfiles
git pull
./install.sh
```

### Installing specific modules

```bash
# Install only specific modules
./install.sh --only git,nvim

# Install everything except certain modules
./install.sh --skip rex,font-jetbrains-mono-nerd-font

# List modules with platform and install status
./install.sh --list
```

### China mirrors (`--mirror-cn`)

For users in mainland China, the `--mirror-cn` flag configures faster mirrors
for all package sources:

```bash
./install.sh --mirror-cn
```

This sets up:
- **Homebrew**: USTC mirror (brew git remote + bottle domain)
- **Rust**: rsproxy.cn (rustup dist server + cargo sparse registry)
- **Go**: golang.google.cn (tarball download) + goproxy.cn (module proxy)
- **npm**: npmmirror.com (registry mirror)

See the project README for full details on each mirror configuration.

### Uninstalling

```bash
# Uninstall all modules (removes configs, retains binaries)
./uninstall.sh

# Uninstall specific modules only
./uninstall.sh --only git,nvim

# Uninstall everything except certain modules
./uninstall.sh --skip ssh,rust
```

**What uninstall does:**
- Removes managed blocks from `~/.zshrc` and `~/.zshenv`
- Removes configuration files written by each module
- Removes cloned repositories (nvim config)
- Does NOT remove installed binaries (brew/apt/cargo/go packages stay)
- Does NOT remove user data (SSH keys, git identity, zoxide database)

### Module order

Modules run in dependency order. The full sequence is:

1. homebrew (macOS only)
2. font-jetbrains-mono-nerd-font (macOS only)
3. ssh
4. rust
5. golang
6. git
7. cli-tools
8. python
9. nodejs
10. fzf
11. zoxide
12. sheldon
13. atuin
14. starship
15. rex (macOS only)
16. nvim
17. zsh-config

### Troubleshooting

```bash
# Shell changes not taking effect?
# Source your shell config or open a new terminal
source ~/.zshenv
source ~/.zshrc

# Or just open a new terminal tab/window

# Tool not found after install?
# Ensure PATH blocks are loaded
echo $PATH | tr ':' '\n' | grep -E "(cargo|go|local)"

# Sheldon plugins not loading?
sheldon lock --update

# Neovim LSP not working?
# Open neovim and check Mason status
:Mason
# LSP servers auto-install on first launch — wait 10-20 seconds

# fzf key bindings not working?
# Verify fzf is on PATH and the init script is sourced
which fzf
cat ~/.zshrc | grep fzf
```
