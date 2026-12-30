#!/usr/bin/env bash
# tests/test_install.sh — Integration test for install.sh and uninstall.sh.
# Runs on a clean system (CI only — will modify the environment).
set -euo pipefail
IFS=$'\n\t'

DOTFILES_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FAILURES=0

# Create diagnostics directory early so it exists even if tests fail before Phase 2b.
mkdir -p /tmp/dotfiles-diagnostics
printf 'diagnostics will be written here if tests reach Phase 2b\n' \
  >/tmp/dotfiles-diagnostics/README.txt

assert() {
  local desc="${1}"
  shift
  if "$@"; then
    printf '  ✓ %s\n' "${desc}"
  else
    printf '  ✗ %s\n' "${desc}"
    FAILURES=$((FAILURES + 1))
  fi
}

assert_file_exists() {
  assert "file exists: ${1}" test -f "${1}"
}

assert_file_missing() {
  assert "file missing: ${1}" test ! -f "${1}"
}

assert_dir_exists() {
  assert "dir exists: ${1}" test -d "${1}"
}

assert_dir_missing() {
  assert "dir missing: ${1}" test ! -d "${1}"
}

assert_command() {
  assert "command on PATH: ${1}" command -v "${1}"
}

assert_file_contains() {
  assert "file ${1} contains '${2}'" grep -q -- "${2}" "${1}"
}

assert_file_not_contains() {
  if grep -q -- "${2}" "${1}"; then
    printf '  ✗ file %s still contains %s\n' "${1}" "${2}"
    FAILURES=$((FAILURES + 1))
  else
    printf '  ✓ file %s missing %s\n' "${1}" "${2}"
  fi
}

detect_os() {
  case "$(uname -s)" in
  Darwin) printf 'mac' ;;
  Linux) printf 'linux' ;;
  esac
}

OS="$(detect_os)"

# Set git identity for non-interactive CI environment.
git config --global user.name "Test User"
git config --global user.email "test@example.com"

# ─── Phase 1: Install ──────────────────────────────────────────────
printf '\n══ Phase 1: Running install.sh ══\n'

"${DOTFILES_ROOT}/install.sh"

# install.sh runs as a child process, so PATH changes made by modules
# (e.g. rust sourcing ~/.cargo/env, golang exporting /usr/local/go/bin)
# only affect that subprocess. Source ~/.zshenv here to pick them up
# in the test process before Phase 2 checks for those binaries.
# shellcheck source=/dev/null
[[ -f "${HOME}/.zshenv" ]] && source "${HOME}/.zshenv"

# ─── Phase 1b: Idempotency — run install.sh a second time ─────────
printf '\n══ Phase 1b: Running install.sh again (idempotency check) ══\n'

"${DOTFILES_ROOT}/install.sh"

# If we got here without error, the second run didn't crash.
printf '  ✓ install.sh second run completed without error\n'

# Verify no duplicate managed blocks in .zshrc
zshrc_blocks=(fzf zoxide sheldon atuin starship ssh zsh-config)
if [[ "${OS}" == "mac" ]]; then
  zshrc_blocks+=(homebrew)
fi
for block_id in "${zshrc_blocks[@]}"; do
  count="$(grep -c "BEGIN dotfiles:${block_id}" "${HOME}/.zshrc" 2>/dev/null)" || count=0
  if [[ "${count}" -gt 1 ]]; then
    printf '  ✗ duplicate block: %s (count: %s)\n' "${block_id}" "${count}"
    FAILURES=$((FAILURES + 1))
  else
    printf '  ✓ no duplicate block: %s\n' "${block_id}"
  fi
done

# Verify no duplicate managed blocks in .zshenv
for block_id in rust golang python nodejs; do
  count="$(grep -c "BEGIN dotfiles:${block_id}" "${HOME}/.zshenv" 2>/dev/null)" || count=0
  if [[ "${count}" -gt 1 ]]; then
    printf '  ✗ duplicate block: %s (count: %s)\n' "${block_id}" "${count}"
    FAILURES=$((FAILURES + 1))
  else
    printf '  ✓ no duplicate block: %s\n' "${block_id}"
  fi
done

# ─── Phase 2: Verify install ───────────────────────────────────────
printf '\n══ Phase 2: Verifying install ══\n'

# Binaries (all platforms)
assert_command git
assert_command zsh
assert_command nvim
assert_command fzf
assert "fzf supports --zsh" bash -c 'fzf --zsh >/dev/null 2>&1'
assert_file_exists "${HOME}/.config/dotfiles/fzf.zsh"
assert_file_contains "${HOME}/.config/dotfiles/fzf.zsh" "FZF_DEFAULT_COMMAND"
assert_file_contains "${HOME}/.config/dotfiles/fzf.zsh" "--color=16"
assert_file_contains "${HOME}/.config/dotfiles/fzf.zsh" \
  "bat --color=always --theme=ansi --style=numbers"
assert_file_contains "${HOME}/.config/dotfiles/fzf.zsh" \
  "bat --color=always --theme=ansi {1} --highlight-line {2}"
assert_command zoxide
assert_command cargo
assert_command rustup
assert_command sheldon
assert_command starship

# cli-tools
assert_command bat
assert_command eza
assert_command rg
assert_command fd
assert_command jq
assert_command tldr
assert_command ast-grep
assert_file_exists "${HOME}/.config/bat/config"
assert_file_contains "${HOME}/.config/bat/config" '--theme-dark="Catppuccin Mocha"'
assert_file_contains "${HOME}/.config/bat/config" '--theme-light="Catppuccin Latte"'
# No bare --theme= line: bat's default "auto" must stay in effect.
assert_file_not_contains "${HOME}/.config/bat/config" "^--theme="

# python module
assert_command python3
assert_command pip3
assert_command pipx
assert_file_contains "${HOME}/.zshenv" "BEGIN dotfiles:python"

# nodejs module
assert_command fnm
assert_command node
assert_command npm
assert_file_contains "${HOME}/.zshenv" "BEGIN dotfiles:nodejs"

# macOS-only binaries
if [[ "${OS}" == "mac" ]]; then
  assert "rex-app installed" brew list --cask rex-app
  assert "font-jetbrains-mono-nerd-font installed" \
    brew list --cask font-jetbrains-mono-nerd-font
fi

# Git config
assert_file_contains "${HOME}/.gitconfig" "Test User"

# git module — tools and config
assert_command delta
assert_command lazygit
lazygit_config="$(lazygit --print-config-dir)/config.yml"
assert_file_exists "${lazygit_config}"
assert_file_contains "${lazygit_config}" "nerdFontsVersion"
assert_file_contains "${lazygit_config}" "colorScheme: auto"
assert_file_contains "${lazygit_config}" "diffRenderers:"
assert_file_contains "${lazygit_config}" "delta --{{colorScheme}}"
assert_file_exists "${HOME}/.config/git/ignore"
assert_file_contains "${HOME}/.config/git/ignore" ".DS_Store"
assert "git core.pager is delta" test "$(git config --global core.pager)" = "delta"
assert "git delta.dark.syntax-theme is Catppuccin Mocha" \
  test "$(git config --global delta.dark.syntax-theme)" = "Catppuccin Mocha"
assert "git delta.light.syntax-theme is Catppuccin Latte" \
  test "$(git config --global delta.light.syntax-theme)" = "Catppuccin Latte"
# delta.dark must stay unset, otherwise delta skips the terminal probe.
assert "git delta.dark is unset" test -z "$(git config --global delta.dark 2>/dev/null || true)"
assert "git pull.rebase is true" test "$(git config --global pull.rebase)" = "true"
# Signing is always on for git >= 2.34. macOS CI has no TTY, so no key is
# generated; user.signingkey still points at the expected pubkey path.
# Linux pins user.signingkey to the copied pubkey file. CI has no forwarded
# agent, so that file is not created.
assert "git commit.gpgsign is true" \
  test "$(git config --global commit.gpgsign)" = "true"
assert "git tag.gpgsign is true" \
  test "$(git config --global tag.gpgsign)" = "true"
assert "git gpg.format is ssh" test "$(git config --global gpg.format)" = "ssh"
if [[ "${OS}" == "mac" ]]; then
  assert "git user.signingkey is the macOS pubkey" \
    test "$(git config --global user.signingkey)" = \
    "${HOME}/.ssh/id_ed25519.pub"
  assert "github insteadOf is not set on macOS CI" \
    test -z "$(git config --global --get url.git@github.com:.insteadOf 2>/dev/null || true)"
else
  assert "git user.signingkey is the Linux pubkey file" \
    test "$(git config --global user.signingkey)" = \
    "${HOME}/.config/dotfiles/git-signing.pub"
  assert_file_missing "${HOME}/.config/dotfiles/git-signing.pub"
  assert "github insteadOf is not set on Linux" \
    test -z "$(git config --global --get url.git@github.com:.insteadOf 2>/dev/null || true)"
fi

# SSH module
assert_dir_exists "${HOME}/.ssh"
assert "${HOME}/.ssh mode 700" \
  test "$(stat -c '%a' "${HOME}/.ssh" 2>/dev/null || stat -f '%Lp' "${HOME}/.ssh")" = "700"
assert_dir_exists "${HOME}/.ssh/sockets"
assert_dir_exists "${HOME}/.ssh/passwords"
assert_file_exists "${HOME}/.ssh/config"
assert_dir_exists "${HOME}/.ssh/config.d"
assert_file_exists "${HOME}/.ssh/config.d/dotfiles-defaults"
assert_file_contains "${HOME}/.ssh/config.d/dotfiles-defaults" "ServerAliveInterval 60"
assert_file_contains "${HOME}/.ssh/config.d/dotfiles-defaults" "ServerAliveCountMax 3"
assert_file_contains "${HOME}/.ssh/config.d/dotfiles-defaults" "Compression yes"
assert_file_contains "${HOME}/.ssh/config.d/dotfiles-defaults" "ControlMaster auto"
assert_file_contains "${HOME}/.ssh/config.d/dotfiles-defaults" "ControlPath ~/.ssh/sockets/%r@%h-%p"
assert_file_contains "${HOME}/.ssh/config.d/dotfiles-defaults" "ControlPersist 10m"
assert_file_contains "${HOME}/.ssh/config" "Include config.d/dotfiles-defaults"
assert_file_contains "${HOME}/.ssh/config" "Match all"
assert_file_contains "${HOME}/.ssh/config" "Host-specific settings belong above this block."
if [[ "${OS}" == "mac" ]]; then
  assert_file_contains "${HOME}/.ssh/config" \
    "Add ForwardAgent yes to each trusted Linux Host block above."
else
  assert_file_not_contains "${HOME}/.ssh/config" "ForwardAgent"
fi
assert "ssh Include block is at end of ~/.ssh/config" \
  test "$(awk 'NF{line=$0} END{print line}' "${HOME}/.ssh/config")" = "# END dotfiles:ssh"
assert_file_exists "${HOME}/.config/dotfiles/ssh-wrapper.sh"
assert_file_contains "${HOME}/.zshrc" "BEGIN dotfiles:ssh"
assert_command sshpass
assert_command gh

# Non-interactive CI cannot create a passphrase-protected key.
assert_file_missing "${HOME}/.ssh/id_ed25519"
assert_file_missing "${HOME}/.ssh/id_ed25519.pub"

if [[ "${OS}" == "mac" ]]; then
  assert_file_contains "${HOME}/.ssh/config.d/dotfiles-defaults" \
    "IdentityFile ~/.ssh/id_ed25519"
  assert_file_contains "${HOME}/.ssh/config.d/dotfiles-defaults" "IdentitiesOnly yes"
  assert_file_contains "${HOME}/.ssh/config.d/dotfiles-defaults" "AddKeysToAgent yes"
  assert_file_contains "${HOME}/.ssh/config.d/dotfiles-defaults" "UseKeychain yes"
  assert_file_exists "${HOME}/.config/dotfiles/ssh-agent.sh"
  assert_file_contains "${HOME}/.config/dotfiles/ssh-agent.sh" "apple-load-keychain"
  assert_file_contains "${HOME}/.config/dotfiles/ssh-agent.sh" "apple-use-keychain"
  assert_file_contains "${HOME}/.config/dotfiles/ssh-agent.sh" \
    "${HOME}/.ssh/id_ed25519"
  assert_file_contains "${HOME}/.zshrc" "ssh-agent.sh"
else
  assert_file_not_contains "${HOME}/.ssh/config.d/dotfiles-defaults" "IdentityFile"
  assert_file_not_contains "${HOME}/.ssh/config.d/dotfiles-defaults" "IdentitiesOnly"
  assert_file_not_contains "${HOME}/.ssh/config.d/dotfiles-defaults" "AddKeysToAgent"
  assert_file_not_contains "${HOME}/.ssh/config.d/dotfiles-defaults" "UseKeychain"
  assert_file_missing "${HOME}/.config/dotfiles/ssh-agent.sh"
  assert_file_not_contains "${HOME}/.zshrc" "ssh-agent.sh"
fi

# Rex defaults (macOS only)
if [[ "${OS}" == "mac" ]]; then
  assert "rex font name" test \
    "$(defaults read com.superlogical.rex Workspace.terminalFontName)" = \
    "JetBrainsMono Nerd Font Mono"
  assert "rex font size" test \
    "$(defaults read com.superlogical.rex Workspace.terminalFontPointSize)" \
    = "13.5"
  assert "rex cursor style" test \
    "$(defaults read com.superlogical.rex Workspace.terminalCursorStyle)" = \
    "bar"
  assert "rex option key sends alt" test \
    "$(defaults read com.superlogical.rex Workspace.terminalOptionKeyBehavior)" = \
    "actsAsAlt"
fi

# Starship (zero-config upstream defaults — must not create starship.toml)
assert_file_missing "${HOME}/.config/starship.toml"

# Nvim config (cloned repo)
assert_dir_exists "${HOME}/.config/nvim/.git"

# nvim headless init
assert_dir_exists "${HOME}/.local/share/nvim/lazy"
assert_command luarocks

# Module status file
assert_file_exists "${HOME}/.config/dotfiles/installed-modules"
assert_file_contains "${HOME}/.config/dotfiles/installed-modules" "rust"
assert_file_contains "${HOME}/.config/dotfiles/installed-modules" "nvim"
assert_file_contains "${HOME}/.config/dotfiles/installed-modules" "cli-tools"

# Shell init blocks in ~/.zshrc
assert_file_contains "${HOME}/.zshrc" "BEGIN dotfiles:fzf"
assert_file_contains "${HOME}/.zshrc" "BEGIN dotfiles:zoxide"
assert_file_contains "${HOME}/.zshrc" "BEGIN dotfiles:sheldon"
assert_file_contains "${HOME}/.zshrc" "BEGIN dotfiles:atuin"
assert_file_contains "${HOME}/.zshrc" "BEGIN dotfiles:starship"
assert_file_contains "${HOME}/.zshrc" "BEGIN dotfiles:zsh-config"

# zsh-config
assert_file_contains "${HOME}/.zshrc" 'EDITOR="nvim"'
assert_file_contains "${HOME}/.zshrc" "setopt share_history"

# Sheldon config (inline compinit, plugin load order, adaptive ANSI-16 for fzf-tab)
assert_file_exists "${HOME}/.config/sheldon/plugins.toml"
assert_file_not_contains "${HOME}/.zshrc" "autoload -Uz compinit"
sheldon source >/tmp/sheldon-source.zsh
assert_file_contains /tmp/sheldon-source.zsh "zstyle ':fzf-tab:\*' fzf-flags --color=16"
assert "sheldon load order: zsh-completions -> compinit -> fzf-tab" \
  awk '
    /zsh-completions/ && !c { c = NR }
    /compinit/ && !i { i = NR }
    /fzf-tab\.plugin\.zsh/ && !f { f = NR }
    /zsh-autosuggestions\.plugin\.zsh/ && !a { a = NR }
    /zsh-syntax-highlighting\.plugin\.zsh/ && !s { s = NR }
    END { exit !(c > 0 && c < i && i < f && f < a && a < s) }
  ' /tmp/sheldon-source.zsh

# Atuin
assert_command atuin
assert_file_exists "${HOME}/.config/atuin/config.toml"
assert_file_contains "${HOME}/.config/atuin/config.toml" "auto_sync = false"

# Shell init blocks in ~/.zshenv
assert_file_contains "${HOME}/.zshenv" "BEGIN dotfiles:rust"
assert_file_contains "${HOME}/.zshenv" "BEGIN dotfiles:golang"
if [[ "${OS}" == "mac" ]]; then
  assert_file_contains "${HOME}/.zshrc" "BEGIN dotfiles:homebrew"
fi

# Interactive Zsh startup smoke test (verifies ~/.zshenv + ~/.zshrc load cleanly)
zsh_err="$(mktemp)"
# shellcheck disable=SC2016
if zsh -i -c '
  [[ "${EDITOR}" == "nvim" ]] &&
    (( $+functions[fzf-grep-widget] )) &&
    (( $+functions[fzf-tab-complete] )) &&
    (( $+functions[_zsh_autosuggest_start] )) &&
    (( $+functions[_zsh_highlight] )) &&
    (( $+functions[z] || $+functions[__zoxide_z] )) &&
    (( $+functions[_atuin_search] )) &&
    (( $+functions[prompt_starship_precmd] ))
' </dev/null >/dev/null 2>"${zsh_err}"; then
  printf '  ✓ zsh interactive startup loads config and plugins\n'
else
  printf '  ✗ zsh interactive startup failed to load config or plugins\n'
  FAILURES=$((FAILURES + 1))
fi
zsh_err_re='command not found|no such file or directory|parse error'
zsh_err_re+='|syntax error|unknown option|bad option'
if grep -iqE "(${zsh_err_re})" "${zsh_err}"; then
  printf '  ✗ zsh startup emitted errors:\n'
  sed 's/^/    /' "${zsh_err}"
  FAILURES=$((FAILURES + 1))
else
  printf '  ✓ zsh startup has no shell or plugin errors\n'
fi
rm -f "${zsh_err}"

# ─── Phase 2b: Diagnostic dumps (uploaded as CI artifacts) ─────────
printf '\n══ Phase 2b: Diagnostic dumps ══\n'

# Equivalent to :LazyHealth — force-loads all plugins then runs checkhealth.
# This captures the full health state including lazy-loaded plugin checks.
nvim --headless -c "Lazy! load all" -c "checkhealth" \
  -c "w! /tmp/dotfiles-diagnostics/nvim-health.txt" -c "qa" 2>/dev/null || true
printf '  ✓ nvim LazyHealth saved to /tmp/dotfiles-diagnostics/nvim-health.txt\n'

# ─── Phase 2c: --list overview smoke test ─────────────────────────
printf '\n══ Phase 2c: --list overview ══\n'
"${DOTFILES_ROOT}/install.sh" --list >/tmp/dotfiles-list.txt 2>&1
assert_file_contains /tmp/dotfiles-list.txt "MODULE"
assert_file_contains /tmp/dotfiles-list.txt "installed"
assert "--list marks nvim installed" grep -qE "nvim .*✓" /tmp/dotfiles-list.txt

# ─── Phase 3: Uninstall ────────────────────────────────────────────
printf '\n══ Phase 3: Running uninstall.sh ══\n'

"${DOTFILES_ROOT}/uninstall.sh"

# ─── Phase 4: Verify uninstall ─────────────────────────────────────
printf '\n══ Phase 4: Verifying uninstall ══\n'

# Config files removed
if [[ "${OS}" == "mac" ]]; then
  rex_key_removed() {
    ! defaults read com.superlogical.rex "${1}" >/dev/null 2>&1
  }
  assert "rex font name removed" \
    rex_key_removed Workspace.terminalFontName
  assert "rex font size removed" \
    rex_key_removed Workspace.terminalFontPointSize
  assert "rex cursor style removed" \
    rex_key_removed Workspace.terminalCursorStyle
  assert "rex option key removed" \
    rex_key_removed Workspace.terminalOptionKeyBehavior
fi
assert_dir_missing "${HOME}/.config/nvim"

# Managed blocks removed from ~/.zshrc
assert_file_not_contains "${HOME}/.zshrc" "BEGIN dotfiles:fzf"
assert_file_missing "${HOME}/.config/dotfiles/fzf.zsh"
assert_file_not_contains "${HOME}/.zshrc" "BEGIN dotfiles:zoxide"
assert_file_not_contains "${HOME}/.zshrc" "BEGIN dotfiles:sheldon"
assert_file_not_contains "${HOME}/.zshrc" "BEGIN dotfiles:atuin"
assert_file_not_contains "${HOME}/.zshrc" "BEGIN dotfiles:starship"
assert_file_not_contains "${HOME}/.zshrc" "BEGIN dotfiles:zsh-config"

# Atuin uninstall
assert_file_missing "${HOME}/.config/atuin/config.toml"

# Sheldon uninstall
assert_dir_missing "${HOME}/.config/sheldon"
assert_dir_missing "${HOME}/.local/share/sheldon"

# Managed blocks removed from ~/.zshenv
assert_file_not_contains "${HOME}/.zshenv" "BEGIN dotfiles:rust"
assert_file_not_contains "${HOME}/.zshenv" "BEGIN dotfiles:golang"
assert_file_not_contains "${HOME}/.zshenv" "BEGIN dotfiles:python"
assert_file_not_contains "${HOME}/.zshenv" "BEGIN dotfiles:nodejs"
if [[ "${OS}" == "mac" ]]; then
  assert_file_not_contains "${HOME}/.zshrc" "BEGIN dotfiles:homebrew"
fi

# Git config entries removed (identity preserved — user data)
assert_file_not_contains "${HOME}/.gitconfig" "defaultBranch"
assert "git delta.dark.syntax-theme unset" \
  test -z "$(git config --global delta.dark.syntax-theme 2>/dev/null || true)"
assert "git delta.light.syntax-theme unset" \
  test -z "$(git config --global delta.light.syntax-theme 2>/dev/null || true)"
assert_file_not_contains "${HOME}/.gitconfig" '\[delta "dark"\]'
assert_file_not_contains "${HOME}/.gitconfig" '\[delta "light"\]'
assert_file_missing "$(lazygit --print-config-dir)/config.yml"
assert_file_missing "${HOME}/.config/git/ignore"
assert_file_missing "${HOME}/.config/dotfiles/git-signing.pub"
assert "git commit.gpgsign unset" \
  test -z "$(git config --global commit.gpgsign 2>/dev/null || true)"
assert "git tag.gpgsign unset" \
  test -z "$(git config --global tag.gpgsign 2>/dev/null || true)"
assert "git gpg.format unset" \
  test -z "$(git config --global gpg.format 2>/dev/null || true)"
assert "git user.signingkey unset" \
  test -z "$(git config --global user.signingkey 2>/dev/null || true)"
assert "github insteadOf unset" \
  test -z "$(git config --global --get url.git@github.com:.insteadOf 2>/dev/null || true)"
# git binaries retained
assert_command delta
assert_command lazygit

# cli-tools uninstall — config removed, binaries retained
assert_file_missing "${HOME}/.config/bat/config"
assert_command bat
assert_command eza
assert_command rg
assert_command fd
assert_command jq
assert_command tldr
assert_command ast-grep

# SSH module uninstall — wrapper removed, user data retained
assert_file_not_contains "${HOME}/.zshrc" "BEGIN dotfiles:ssh"
assert_file_missing "${HOME}/.config/dotfiles/ssh-agent.sh"
assert_file_missing "${HOME}/.config/dotfiles/ssh-wrapper.sh"
assert_file_missing "${HOME}/.ssh/config.d/dotfiles-defaults"
assert_file_not_contains "${HOME}/.ssh/config" "Include config.d/dotfiles-defaults"
assert_dir_exists "${HOME}/.ssh"
assert_file_exists "${HOME}/.ssh/config"

# Module status cleared after uninstall
assert_file_not_contains "${HOME}/.config/dotfiles/installed-modules" "nvim"
assert_file_not_contains "${HOME}/.config/dotfiles/installed-modules" "rust"

# ─── Result ─────────────────────────────────────────────────────────
printf '\n══ Result ══\n'
if ((FAILURES > 0)); then
  printf '%d test(s) failed\n' "${FAILURES}"
  exit 1
else
  printf 'All tests passed\n'
fi
