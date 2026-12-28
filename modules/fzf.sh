#!/usr/bin/env bash
# modules/fzf.sh — fzf fuzzy finder with fd/bat/eza integration
# Platform: all
#
# Configures:
#   - fzf binary installation via go install (>= 0.48.0)
#   - ANSI 16-color mode (--color=16, upstream Default16, inherits terminal palette)
#   - fd as default search source (respects .gitignore)
#   - bat as file preview for Ctrl+T
#   - eza as directory preview for Alt+C
#   - Ctrl+G: interactive ripgrep content search (rg + fzf + bat preview)
#   - Layout defaults (height, reverse, border)
#   - Ctrl+R disabled (atuin handles history search)
#
# shellcheck disable=SC2034  # module interface vars are read by the installer when sourced
set -euo pipefail
IFS=$'\n\t'

MODULE_NAME="fzf"
MODULE_DESC="fzf fuzzy finder with fd/bat/eza integration"
MODULE_PLATFORM="all"
MODULE_DEPS=("golang" "cli-tools")

# Minimum fzf version with embedded `fzf --zsh` shell integration (Ubuntu 22.04
# apt ships 0.29.0, which lacks --zsh and the fzf#4501 dim-border fix).
_FZF_MIN_VERSION="0.48.0"
_FZF_INIT_SCRIPT="${DOTFILES_CONFIG_DIR}/fzf.zsh"

# Install fzf via go install (version-gated so older distro packages like
# Ubuntu 22.04's 0.29.0 are upgraded to a version supporting `fzf --zsh`).
_fzf::install_fzf() {
  local fzf_version=""
  if core::check_installed fzf; then
    fzf_version="$(fzf --version | awk '{print $1}')"
  fi

  if [[ -n "${fzf_version}" ]] && core::version_ge "${fzf_version}" "${_FZF_MIN_VERSION}"; then
    core::log INFO "Already installed: fzf (${fzf_version})"
    core::summary "    ✓ fzf already installed"
  else
    core::run_cmd "Installing fzf" go install github.com/junegunn/fzf@latest || return 1
    core::summary "    ✓ fzf installed via go"
  fi
}

# Write fzf configuration to ~/.config/dotfiles/fzf.zsh and source from .zshrc.
_fzf::write_config() {
  mkdir -p "${DOTFILES_CONFIG_DIR}"
  cat >"${_FZF_INIT_SCRIPT}" <<'FZF_CONFIG'
# fzf.zsh — fzf configuration managed by dotfiles
# See: https://github.com/junegunn/fzf#environment-variables

# Layout and behavior defaults.
# --color=16 is not redundant: fzf defaults to its own dark scheme on a
# 256-color terminal. Asking for ANSI 0-15 instead lets the terminal's palette
# decide the pixels, which follows light/dark changes with no probing, works
# over SSH, and repaints output already in the scrollback.
export FZF_DEFAULT_OPTS="--color=16 --height=60% --layout=reverse --border --info=inline"

# Use fd as default source (respects .gitignore, fast, hidden files included)
export FZF_DEFAULT_COMMAND='fd --type f --hidden --follow --exclude .git'

# Ctrl+T: file picker with bat preview
export FZF_CTRL_T_COMMAND='fd --type f --hidden --follow --exclude .git'
# --theme=ansi: fzf owns /dev/tty and does not tell preview subprocesses whether
# the terminal is light or dark, so bat cannot probe here (sharkdp/bat#3433,
# junegunn/fzf#4317). Inheriting the terminal's ANSI palette keeps previews
# readable in both modes. Standalone bat still uses 24-bit Catppuccin.
export FZF_CTRL_T_OPTS="--preview 'bat --color=always --theme=ansi --style=numbers"
export FZF_CTRL_T_OPTS="${FZF_CTRL_T_OPTS} --line-range :300 {}' --select-1 --exit-0"

# Ctrl+R: disabled — atuin handles history search (runs after fzf in module order)
export FZF_CTRL_R_COMMAND=""

# Alt+C: directory jump with eza tree preview
export FZF_ALT_C_COMMAND='fd --type d --hidden --follow --exclude .git'
export FZF_ALT_C_OPTS="--preview 'eza --tree --level=2 --color=always {}'"

# Activate fzf key bindings and completion for zsh
eval "$(fzf --zsh)"

# ── Ctrl+G: interactive ripgrep content search ──────────────────────────
# Uses the "Interactive Ripgrep" pattern from fzf official documentation:
# https://github.com/junegunn/fzf/blob/master/ADVANCED.md#using-fzf-as-interactive-ripgrep-launcher
#
# How it works:
#   - fzf starts in "disabled" mode (no fuzzy filtering — rg does the searching)
#   - Every keystroke triggers rg to re-search with the current query
#   - Results shown with bat syntax-highlighted preview at the matching line
#   - Press Enter to open the file in nvim at the exact line number
#
# Key binding follows the same zsh widget pattern as fzf's own Ctrl+T/Alt+C:
#   1. Define function  2. Register as zle widget  3. bindkey
#   (See output of `fzf --zsh` for reference implementation)
fzf-grep-widget() {
  local RG_PREFIX="rg --column --line-number --no-heading --color=always --smart-case "
  local selected
  selected="$(
    fzf --ansi --disabled --query "" \
        --bind "start:reload:${RG_PREFIX} {q} || true" \
        --bind "change:reload:sleep 0.1; ${RG_PREFIX} {q} || true" \
        --delimiter : \
        --preview 'bat --color=always --theme=ansi {1} --highlight-line {2}' \
        --preview-window 'up,60%,border-bottom,+{2}+3/3,~3' \
        --bind 'enter:become(printf "%s\t%s\n" {1} {2})'
  )"
  if [[ -n "${selected}" ]]; then
    local file line
    IFS=$'\t' read -r file line <<<"${selected}"
    BUFFER="nvim +${line} ${(q)file}"
    zle accept-line
  fi
  zle reset-prompt
}
zle -N fzf-grep-widget
bindkey '^G' fzf-grep-widget
FZF_CONFIG
  chmod 644 "${_FZF_INIT_SCRIPT}"
  core::log INFO "Wrote fzf config: ${_FZF_INIT_SCRIPT}"

  # shellcheck disable=SC2016
  core::ensure_block "${HOME}/.zshrc" "fzf" \
    'source "${HOME}/.config/dotfiles/fzf.zsh"'
  core::summary "    ✓ config → ~/.config/dotfiles/fzf.zsh"
  core::summary "    ✓ config → ~/.zshrc (source fzf.zsh)"
}

install() {
  _fzf::install_fzf || return 1
  _fzf::write_config || return 1
}

uninstall() {
  core::remove_block "${HOME}/.zshrc" "fzf"
  core::summary "    ✓ removed fzf block from ~/.zshrc"

  rm -f "${_FZF_INIT_SCRIPT}"
  core::log INFO "Removed ${_FZF_INIT_SCRIPT}"
  core::summary "    ✓ removed ~/.config/dotfiles/fzf.zsh"

  # Binary intentionally NOT removed (consistent with other go-installed tools).
  core::log INFO "Retained binary: fzf"
  core::summary "    — retained binary: fzf"
}
