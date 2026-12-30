#!/usr/bin/env bash
# modules/git.sh — Git configuration, tools, and workflow defaults
# Platform: all
#
# Configures:
#   - User identity (name, email)
#   - delta (syntax-highlighted diff pager) via cargo
#   - lazygit (git TUI) via go install
#   - SSH commit signing (macOS local key, Linux forwarded agent)
#   - Global gitignore (~/.config/git/ignore)
#   - Modern workflow defaults (rebase, autostash, histogram diff, etc.)
#   - lazygit config (Nerd Font icons, delta diff renderer)
#
# shellcheck disable=SC2034  # module interface vars are read by the installer when sourced
set -euo pipefail
IFS=$'\n\t'

MODULE_NAME="git"
MODULE_DESC="Git configuration, delta, lazygit, SSH signing"
MODULE_PLATFORM="all"
MODULE_DEPS=("ssh" "rust" "golang")

_GIT_GLOBAL_IGNORE="${HOME}/.config/git/ignore"
_GIT_SSH_PUB_KEY="${HOME}/.ssh/id_ed25519.pub"
_GIT_LINUX_SIGNING_PUB="${DOTFILES_CONFIG_DIR}/git-signing.pub"
# Minimum delta version supporting [delta "dark"] / [delta "light"] sections.
# 0.20.0 is also where delta gained the OSC1717 support lazygit's in-view hunk
# staging relies on, so this floor covers both.
_GIT_DELTA_MIN_VERSION="0.24.0"
# Minimum lazygit version supporting gui.colorScheme and git.diffRenderers.
_GIT_LAZYGIT_MIN_VERSION="0.66.0"

# Set git user identity.
# Configure git identity from existing config or interactive prompt.
# Priority: existing git config → interactive prompt → skip.
_git::configure_identity() {
  local name=""
  local email=""

  # Resolve name.
  name="$(git config --global user.name 2>/dev/null || true)"
  if [[ -n "${name}" ]]; then
    core::log INFO "Using existing git user.name: ${name}"
  else
    [[ ! -t 0 ]] && {
      core::log WARN "Git user.name not set — skipping"
      return 0
    }
    read -rp '  Git user.name not configured. Name: ' name || true
    if [[ -n "${name}" ]]; then
      git config --global user.name "${name}"
      core::log INFO "Configured git user.name: ${name}"
    else
      core::log WARN "Git user.name empty — skipping"
    fi
  fi

  # Resolve email.
  email="$(git config --global user.email 2>/dev/null || true)"
  if [[ -n "${email}" ]]; then
    core::log INFO "Using existing git user.email: ${email}"
  else
    [[ ! -t 0 ]] && {
      core::log WARN "Git user.email not set — skipping"
      return 0
    }
    read -rp '  Git user.email not configured. Email: ' email || true
    if [[ -n "${email}" ]]; then
      git config --global user.email "${email}"
      core::log INFO "Configured git user.email: ${email}"
    else
      core::log WARN "Git user.email empty — skipping"
    fi
  fi

  if [[ -n "${name}" && -n "${email}" ]]; then
    core::summary "    ✓ identity: ${name} <${email}>"
  else
    core::summary "    — identity incomplete (skipped empty field)"
  fi
}

# Install delta (diff pager) and lazygit (git TUI), both version-gated.
# A plain presence check is not enough: delta below _GIT_DELTA_MIN_VERSION
# silently ignores the [delta "dark"] / [delta "light"] sections, and lazygit
# below _GIT_LAZYGIT_MIN_VERSION silently ignores every key in the config
# written here (it skips unknown YAML fields rather than erroring).
_git::install_tools() {
  local delta_version=""
  if core::check_installed delta; then
    delta_version="$(delta --version | awk '{print $2}')"
  fi

  if [[ -n "${delta_version}" ]] &&
    core::version_ge "${delta_version}" "${_GIT_DELTA_MIN_VERSION}"; then
    core::log INFO "Already installed: delta (${delta_version})"
    core::summary "    ✓ delta already installed"
  else
    core::run_cmd "Installing git-delta" cargo install --locked git-delta || return 1
    core::summary "    ✓ delta installed via cargo"
  fi

  local lazygit_version=""
  if core::check_installed lazygit; then
    # lazygit --version prints comma-separated fields and ends with git's own
    # version, e.g. "commit=, build source=Homebrew, version=0.68.0, os=darwin,
    # arch=arm64, git version=2.39.5". Split on commas and match the version
    # field exactly, so "git version=" cannot be picked up instead. A source
    # build without ldflags reports "unversioned" and yields an empty string.
    lazygit_version="$(lazygit --version | tr ',' '\n' | sed -nE 's/^ *version=v?([0-9.]+)$/\1/p')"
  fi

  if [[ -n "${lazygit_version}" ]] &&
    core::version_ge "${lazygit_version}" "${_GIT_LAZYGIT_MIN_VERSION}"; then
    core::log INFO "Already installed: lazygit (${lazygit_version})"
    core::summary "    ✓ lazygit already installed"
  else
    core::run_cmd "Installing lazygit" \
      go install github.com/jesseduffield/lazygit@latest || return 1
    core::summary "    ✓ lazygit installed via go"
  fi
}

# Write minimal lazygit config: Nerd Font icons plus a delta diff renderer that
# follows the terminal's background. No theme overrides at all — lazygit >= 0.66
# picks its own dark/light colors from OSC 11 and DEC Mode 2031. Asking lazygit
# for its own config dir keeps this right on both platforms (macOS defaults to
# ~/Library/Application Support/lazygit, Linux to ~/.config/lazygit) and makes
# the config apply however lazygit is launched, including from Neovim.
_git::configure_lazygit() {
  local config_dir
  config_dir="$(lazygit --print-config-dir)"
  local config_file="${config_dir}/config.yml"

  mkdir -p "${config_dir}"
  cat >"${config_file}" <<'YAML'
gui:
  # Use Nerd Font v3 icons in lazygit UI
  # (pairs with JetBrainsMono Nerd Font installed by font module)
  nerdFontsVersion: "3"
  # Already lazygit's default: detect the terminal's dark/light background.
  # Stated here as documentation, not because anything depends on it.
  colorScheme: auto
git:
  # Verbatim from lazygit's docs/Custom_DiffRenderers.md. --{{colorScheme}}
  # expands to --dark or --light so delta matches the terminal.
  diffRenderers:
    - command: delta --{{colorScheme}} --paging=never
YAML
  core::log INFO "Wrote lazygit config: ${config_file}"
  core::summary "    ✓ config → ${config_file} (colorScheme=auto + delta diffRenderer)"
}

# Write global gitignore for common OS/editor artifacts.
_git::write_global_gitignore() {
  mkdir -p "$(dirname "${_GIT_GLOBAL_IGNORE}")"
  cat >"${_GIT_GLOBAL_IGNORE}" <<'GITIGNORE'
# Global gitignore — OS and editor artifacts only.
# Project-specific ignores (node_modules, .env, etc.) belong in each project's .gitignore.
#
# Sources:
#   https://github.com/github/gitignore/blob/main/Global/macOS.gitignore
#   https://github.com/github/gitignore/blob/main/Global/Linux.gitignore
#   https://github.com/github/gitignore/blob/main/Global/Vim.gitignore
#   https://github.com/github/gitignore/blob/main/Global/JetBrains.gitignore

# --- macOS ---
.DS_Store
.AppleDouble
.LSOverride
._*
.Spotlight-V100
.Trashes

# --- Linux ---
*~
.directory

# --- Vim / Neovim ---
*.swp
*.swo
[._]*.un~
Session.vim
Sessionx.vim
.netrwhist
tags
.nvim.lua  # exrc: per-project neovim config (:help exrc)

# --- JetBrains IDEs ---
.idea/

# --- Visual Studio Code ---
.vscode/
*.code-workspace
GITIGNORE
  core::log INFO "Wrote global gitignore: ${_GIT_GLOBAL_IGNORE}"
  core::summary "    ✓ config → ~/.config/git/ignore (global gitignore)"
}

# Print ssh-ed25519 public keys currently offered by ssh-agent, one per line.
_git::linux_agent_ed25519_keys() {
  ssh-add -L 2>/dev/null | awk '$1 == "ssh-ed25519" { print }' || true
}

_git::write_linux_signing_pub() {
  local key="${1}"
  mkdir -p "${DOTFILES_CONFIG_DIR}"
  printf '%s\n' "${key}" >"${_GIT_LINUX_SIGNING_PUB}"
  chmod 644 "${_GIT_LINUX_SIGNING_PUB}"
}

# Ask which forwarded ed25519 key to pin. Requires a TTY.
_git::choose_linux_signing_key() {
  local -a keys=("$@")
  local i=0
  local choice=""
  local fingerprint=""

  printf '  Multiple ssh-ed25519 keys are available in ssh-agent.\n' >&2
  printf '  Select the key to use for git commit signing:\n' >&2
  for key in "${keys[@]}"; do
    i=$((i + 1))
    fingerprint="$(printf '%s\n' "${key}" | ssh-keygen -lf - | awk '{print $2}')"
    printf '    %d) %s %s\n' "${i}" "${fingerprint}" \
      "$(printf '%s\n' "${key}" | awk '{print $3}')" >&2
  done

  while true; do
    read -rp "  Key number: " choice || true
    if [[ "${choice}" =~ ^[0-9]+$ ]] &&
      ((choice >= 1 && choice <= ${#keys[@]})); then
      printf '%s\n' "${keys[$((choice - 1))]}"
      return 0
    fi
    printf '  Enter a number between 1 and %d.\n' "${#keys[@]}" >&2
  done
}

# Pin the Linux signing identity to a public-key file copied from the
# forwarded macOS agent. An existing file is kept and only warned about.
_git::ensure_linux_signing_pub() {
  local -a keys=()
  local key=""
  local line=""

  if [[ -f "${_GIT_LINUX_SIGNING_PUB}" ]]; then
    core::log WARN "Linux signing pubkey already exists: ${_GIT_LINUX_SIGNING_PUB}"
    core::summary "    ⚠ keeping existing ${_GIT_LINUX_SIGNING_PUB}"
    return 0
  fi

  while IFS= read -r line || [[ -n "${line}" ]]; do
    [[ -n "${line}" ]] && keys+=("${line}")
  done < <(_git::linux_agent_ed25519_keys)

  case "${#keys[@]}" in
  0)
    core::log WARN "No ssh-ed25519 key in ssh-agent — signing pubkey not saved"
    core::summary "    — Linux signing pubkey not saved (no forwarded agent key)"
    core::summary "      ℹ re-run from macOS with ForwardAgent to copy the pubkey"
    return 0
    ;;
  1)
    _git::write_linux_signing_pub "${keys[0]}"
    core::log INFO "Saved Linux signing pubkey from forwarded agent"
    core::summary "    ✓ signing pubkey → ${_GIT_LINUX_SIGNING_PUB}"
    return 0
    ;;
  esac

  if [[ ! -t 0 ]]; then
    core::log ERROR "Multiple ssh-ed25519 keys in ssh-agent and no TTY"
    return 1
  fi

  key="$(_git::choose_linux_signing_key "${keys[@]}")" || return 1
  _git::write_linux_signing_pub "${key}"
  core::log INFO "Saved selected Linux signing pubkey"
  core::summary "    ✓ signing pubkey → ${_GIT_LINUX_SIGNING_PUB}"
}

_git::enable_ssh_signing() {
  local git_version="${1}"

  git config --global commit.gpgsign true
  git config --global tag.gpgsign true
  git config --global gpg.format ssh

  if [[ "${DOTFILES_OS}" == "mac" ]]; then
    git config --global user.signingkey "${_GIT_SSH_PUB_KEY}"
  else
    _git::ensure_linux_signing_pub || return 1
    git config --global user.signingkey "${_GIT_LINUX_SIGNING_PUB}"
  fi
  core::summary "    ✓ config → SSH commit signing (git ${git_version})"
}

# Configure modern git workflow defaults, delta integration, and SSH signing.
_git::configure_workflow() {
  # -- Workflow --
  # Default branch name for new repos
  git config --global init.defaultBranch main
  # Use rebase instead of merge on pull (linear history)
  git config --global pull.rebase true
  # Auto-stash before rebase, auto-pop after
  git config --global rebase.autoStash true
  # Auto-set upstream tracking branch on push (no more -u origin branch)
  git config --global push.autoSetupRemote true
  # Remember conflict resolutions and auto-apply next time
  git config --global rerere.enabled true
  # Use nvim as default editor for commit messages, rebase, etc.
  git config --global core.editor nvim

  # -- Diff --
  # Histogram diff algorithm (more readable output than default myers)
  git config --global diff.algorithm histogram
  # Color moved code blocks differently (distinguish moves from changes)
  git config --global diff.colorMoved default

  # -- Delta integration (official recommended config) --
  # See: https://dandavison.github.io/delta/get-started.html
  # Use delta as pager (syntax highlighting for diffs)
  git config --global core.pager delta
  # Use delta for interactive rebase coloring
  git config --global interactive.diffFilter "delta --color-only"
  # Enable n/N navigation between diff hunks in delta
  git config --global delta.navigate true
  # Show line numbers with colored +/- markers in the gutter
  git config --global delta.line-numbers true
  # Per-mode syntax themes (delta >= 0.24.0). delta.dark is deliberately unset:
  # setting it would pin the mode and disable the terminal probe that makes this
  # follow the local appearance, including over SSH.
  git config --global delta.dark.syntax-theme "Catppuccin Mocha"
  git config --global delta.light.syntax-theme "Catppuccin Latte"

  # -- Version-gated features --
  local git_version
  git_version="$(git --version | awk '{print $3}')"

  # zdiff3 conflict style requires git >= 2.35.
  if core::version_ge "${git_version}" "2.35"; then
    git config --global merge.conflictstyle zdiff3
  else
    core::log WARN "Git ${git_version} < 2.35 — skipping merge.conflictstyle=zdiff3"
  fi

  # SSH commit signing requires git >= 2.34.
  if core::version_ge "${git_version}" "2.34"; then
    _git::enable_ssh_signing "${git_version}" || return 1
  else
    core::log WARN "Git ${git_version} < 2.34 — skipping SSH signing config"
    core::summary "    — skipped SSH signing (git ${git_version} < 2.34)"
  fi

  # Built-in fsmonitor daemon (git >= 2.37): watches filesystem events in the
  # background so git-status only checks actually-changed files instead of
  # stat'ing the entire worktree. Reduces git-status from seconds to
  # milliseconds on large repos (e.g. Linux kernel with ~80k files).
  #
  # WARNING: do NOT enable fsmonitor globally. Any git command in any repo
  # spawns a persistent daemon (~12 threads, ~5 MB RSS) that never exits.
  # Tools like Neovim lazy.nvim run git in 40+ plugin directories during sync,
  # creating 40+ orphan daemons (529 threads, 210 MB RSS) whose pages get
  # memory-compressed by macOS. When later queried, the cold daemon takes
  # >500ms to respond (decompress + process backlog), causing Starship prompt
  # timeouts. Enable fsmonitor per-repo only on large codebases where the
  # speedup justifies the daemon overhead:
  #   git -C /path/to/large-repo config core.fsmonitor true
  #
  # untrackedcache: caches directory scan results for untracked files — if a
  # directory's mtime hasn't changed, skip re-scanning it. Safe to enable
  # globally as it adds no background processes.
  if core::version_ge "${git_version}" "2.37"; then
    git config --global core.untrackedcache true
    core::summary "    ✓ config → untrackedcache (git ${git_version})"
    core::summary "      ℹ fsmonitor not set globally — enable per-repo on large codebases"
  else
    core::log WARN "Git ${git_version} < 2.37 — skipping untrackedcache"
    core::summary "    — skipped untrackedcache (git ${git_version} < 2.37)"
  fi

  # -- Global gitignore --
  # Shared ignore rules for OS/editor/language junk across all repos
  git config --global core.excludesFile "${_GIT_GLOBAL_IGNORE}"

  # -- GitHub SSH --
  # macOS rewrites GitHub HTTPS to SSH only when this machine's key is
  # registered on GitHub. CI skips the key push, so rewrite stays off.
  #
  # Linux has no local GitHub private key. SSH to GitHub works only for the
  # current login when macOS forwards its agent. A global insteadOf would
  # rewrite every HTTPS clone to SSH, including sessions with no forwarded
  # agent, so Linux keeps HTTPS.
  local key_body=""
  if [[ "${DOTFILES_OS}" == "mac" ]]; then
    key_body="$(awk '{print $2}' "${_GIT_SSH_PUB_KEY}" 2>/dev/null || true)"
    if [[ -n "${key_body}" ]] && gh ssh-key list 2>/dev/null | grep -qF "${key_body}"; then
      git config --global url."git@github.com:".insteadOf "https://github.com/"
    fi
  fi

  core::log INFO "Configured git workflow defaults"
  core::summary "    ✓ config → ~/.gitconfig (workflow, delta, signing, gitignore)"
}

install() {
  _git::configure_identity || return 1
  _git::install_tools || return 1
  _git::configure_lazygit || return 1
  _git::write_global_gitignore || return 1
  _git::configure_workflow || return 1
}

uninstall() {
  # Identity — not removed (user data, not dotfiles-managed config)

  # Workflow
  git config --global --unset init.defaultBranch 2>/dev/null || true
  git config --global --unset pull.rebase 2>/dev/null || true
  git config --global --unset rebase.autoStash 2>/dev/null || true
  git config --global --unset push.autoSetupRemote 2>/dev/null || true
  git config --global --unset merge.conflictstyle 2>/dev/null || true
  git config --global --unset rerere.enabled 2>/dev/null || true
  git config --global --unset core.editor 2>/dev/null || true

  # Diff
  git config --global --unset diff.algorithm 2>/dev/null || true
  git config --global --unset diff.colorMoved 2>/dev/null || true

  # Delta
  git config --global --unset core.pager 2>/dev/null || true
  git config --global --unset interactive.diffFilter 2>/dev/null || true
  git config --global --remove-section delta 2>/dev/null || true
  # --remove-section delta does not touch the [delta "dark"] / [delta "light"]
  # subsections, so remove those explicitly.
  git config --global --remove-section delta.dark 2>/dev/null || true
  git config --global --remove-section delta.light 2>/dev/null || true

  # Signing
  git config --global --unset commit.gpgsign 2>/dev/null || true
  git config --global --unset tag.gpgsign 2>/dev/null || true
  git config --global --unset gpg.format 2>/dev/null || true
  git config --global --unset user.signingkey 2>/dev/null || true
  if [[ "${DOTFILES_OS}" == "linux" ]]; then
    rm -f "${_GIT_LINUX_SIGNING_PUB}"
  fi

  # Fsmonitor / untrackedcache
  git config --global --unset core.untrackedcache 2>/dev/null || true

  # Gitignore
  git config --global --unset core.excludesFile 2>/dev/null || true
  rm -f "${_GIT_GLOBAL_IGNORE}"

  # GitHub SSH insteadOf (written on macOS only)
  if [[ "${DOTFILES_OS}" == "mac" ]]; then
    git config --global --unset url."git@github.com:".insteadOf 2>/dev/null || true
  fi

  # Lazygit config. uninstall() may not assume DOTFILES_PKG_MANAGER, but it may
  # use DOTFILES_OS — needed here only if lazygit itself is already gone.
  local lazygit_dir
  lazygit_dir="$(lazygit --print-config-dir 2>/dev/null)" || {
    case "${DOTFILES_OS}" in
    mac) lazygit_dir="${HOME}/Library/Application Support/lazygit" ;;
    *) lazygit_dir="${HOME}/.config/lazygit" ;;
    esac
  }
  rm -f "${lazygit_dir}/config.yml"

  core::log INFO "Removed git config, lazygit config, global gitignore"
  core::summary "    ✓ removed git config entries"
  core::summary "    ✓ removed ${lazygit_dir}/config.yml"
  core::summary "    ✓ removed ~/.config/git/ignore"

  # Binaries intentionally NOT removed: delta, lazygit
  core::log INFO "Retained binaries: delta, lazygit"
  core::summary "    — retained binaries: delta, lazygit"
}
