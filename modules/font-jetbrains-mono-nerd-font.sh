#!/usr/bin/env bash
# modules/font-jetbrains-mono-nerd-font.sh — JetBrainsMono Nerd Font cask
# Platform: mac
# shellcheck disable=SC2034  # installer reads these vars when sourced
set -euo pipefail
IFS=$'\n\t'

MODULE_NAME="font-jetbrains-mono-nerd-font"
MODULE_DESC="JetBrainsMono Nerd Font (patched with Nerd Font icons)"
MODULE_PLATFORM="mac"

# JetBrainsMono Nerd Font is a Homebrew cask — core::pkg_install handles cask
# detection transparently (brew list / brew install).
install() {
  core::pkg_install font-jetbrains-mono-nerd-font || return 1
}

uninstall() {
  core::summary "    — no-op (font not managed by uninstall)"
}
