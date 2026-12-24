#!/usr/bin/env bash
# modules/starship.sh — Starship prompt (upstream ANSI-16 defaults, zero config)
# https://github.com/starship/starship
# Platform: all
# shellcheck disable=SC2034  # module interface vars are read by the installer when sourced
set -euo pipefail
IFS=$'\n\t'

MODULE_NAME="starship"
MODULE_DESC="Starship prompt (upstream ANSI-16 defaults)"
MODULE_PLATFORM="all"
MODULE_DEPS=("rust")

# Install starship via cargo (avoids official curl installer's /usr/local/bin
# assumption which fails on Apple Silicon Macs where that directory doesn't exist).
#
# Deliberately writes no ~/.config/starship.toml. Starship does not probe the
# terminal for its background (upstream decided against it, starship#2388), but
# its built-in defaults already use plain ANSI 0-15 across every core module, so
# the prompt inherits whatever palette the local terminal has active. That
# follows light/dark changes over SSH too, and repaints prompts already in the
# scrollback — neither of which a probe could do.
install() {
  if ! core::check_installed starship; then
    core::run_cmd "Installing starship" cargo install --locked starship || return 1
    core::summary "    ✓ installed via cargo"
  else
    core::log INFO "starship already installed"
    core::summary "    ✓ starship already installed"
  fi

  # shellcheck disable=SC2016
  core::ensure_block "${HOME}/.zshrc" "starship" 'eval "$(starship init zsh)"'
  core::summary "    ✓ config → ~/.zshrc (starship init zsh; upstream defaults)"
}

# Leaves ~/.config/starship.toml alone: this module never creates it, so a file
# found there is the user's own.
uninstall() {
  core::remove_block "${HOME}/.zshrc" "starship"
  core::summary "    ✓ removed block from ~/.zshrc"
}
