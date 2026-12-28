#!/usr/bin/env bash
# modules/rex.sh — Rex terminal emulator
# https://www.superlogical.com/rex
# Platform: mac
# shellcheck disable=SC2034  # installer reads these vars when sourced
set -euo pipefail
IFS=$'\n\t'

MODULE_NAME="rex"
MODULE_DESC="Rex terminal emulator"
MODULE_PLATFORM="mac"

_REX_DEFAULTS_DOMAIN="com.superlogical.rex"
_REX_APP="/Applications/Rex.app"

# Scalar defaults that differ from Rex's own defaults.
# Workspace.appearance and Workspace.interfaceStyle stay unset: Rex already
# defaults to system (Auto) and useTheme.
# Option key: actsAsAlt matches Ghostty's macos-option-as-alt = true, so
# Alt bindings such as fzf Alt+C receive ESC sequences instead of composed
# characters. Rex's own default is automatic (compose by keyboard layout).
# Themes are not imported here: Catppuccin Mocha/Latte are imported once
# by hand in Rex Settings (see docs/modules/rex.md).
_rex::write_defaults() {
  defaults write "${_REX_DEFAULTS_DOMAIN}" \
    Workspace.terminalFontName -string \
    "JetBrainsMono Nerd Font Mono"
  defaults write "${_REX_DEFAULTS_DOMAIN}" \
    Workspace.terminalFontPointSize -float 13.5
  defaults write "${_REX_DEFAULTS_DOMAIN}" \
    Workspace.terminalCursorStyle -string "bar"
  defaults write "${_REX_DEFAULTS_DOMAIN}" \
    Workspace.terminalOptionKeyBehavior -string "actsAsAlt"
  core::log INFO "Wrote Rex defaults"
  core::summary "    ✓ defaults → ${_REX_DEFAULTS_DOMAIN}"
}

_rex::delete_default() {
  local key="${1}"
  if defaults read "${_REX_DEFAULTS_DOMAIN}" "${key}" >/dev/null 2>&1; then
    defaults delete "${_REX_DEFAULTS_DOMAIN}" "${key}"
  fi
}

install() {
  # brew list is a presence check only. A DMG install leaves Rex.app in
  # /Applications without registering the rex-app cask; brew install would
  # then fail because the app bundle already exists.
  if brew list --cask rex-app >/dev/null 2>&1; then
    core::log INFO "Already installed: rex-app"
    core::summary "    ✓ rex-app already installed"
  elif [[ -d "${_REX_APP}" ]]; then
    local skip_msg
    skip_msg="Rex.app is already installed outside Homebrew;"
    skip_msg+=" skipping brew install rex-app"
    core::log WARN "${skip_msg}"
    core::summary \
      "    — skipped rex-app install (Rex.app present, cask not installed)"
  else
    core::pkg_install rex-app || return 1
  fi

  _rex::write_defaults
}

uninstall() {
  _rex::delete_default Workspace.terminalFontName
  _rex::delete_default Workspace.terminalFontPointSize
  _rex::delete_default Workspace.terminalCursorStyle
  _rex::delete_default Workspace.terminalOptionKeyBehavior
  core::summary "    ✓ removed managed Rex defaults"
}
