#!/usr/bin/env bash
# uninstall.sh — runs each module's uninstall() hook.
# Usage: ./uninstall.sh

# Bash version gate. See install.sh for rationale (kept identical so users
# hitting either entry point get the same actionable error).
_have_major="${BASH_VERSINFO[0]:-0}"
_have_minor="${BASH_VERSINFO[1]:-0}"
if [ "${_have_major}" -lt 4 ] ||
  { [ "${_have_major}" -eq 4 ] && [ "${_have_minor}" -lt 3 ]; }; then
  echo "error: bash >= 4.3 required (current: ${BASH_VERSION:-unknown})" >&2
  echo "       on macOS: run ./bootstrap-macos.sh first" >&2
  exit 1
fi
unset _have_major _have_minor

set -euo pipefail
IFS=$'\n\t'

DOTFILES_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly DOTFILES_ROOT

# shellcheck source=lib/modules.sh
source "${DOTFILES_ROOT}/lib/modules.sh"
# shellcheck source=lib/detect.sh
source "${DOTFILES_ROOT}/lib/detect.sh"
# shellcheck source=lib/core.sh
source "${DOTFILES_ROOT}/lib/core.sh"

main() {
  core::init
  core::parse_args "$@"

  # Only detect::os is needed: uninstall hooks clean up config files and
  # clones, not packages — so DOTFILES_PKG_MANAGER is never read.
  detect::os

  # Ensure tools installed by modules (cargo, go, etc.) are on PATH.
  # In a normal interactive shell .zshenv is sourced automatically; here we
  # source it explicitly because uninstall.sh may run in a non-login
  # process (e.g. CI, a plain bash invocation) where .zshenv was never
  # loaded.
  # shellcheck source=/dev/null
  [[ -f "${HOME}/.zshenv" ]] && source "${HOME}/.zshenv"

  local total=${#DOTFILES_SELECTED_MODULES[@]} i=0 name
  local failed=()
  for name in "${DOTFILES_SELECTED_MODULES[@]}"; do
    i=$((i + 1))
    if ! core::run_module uninstall "${name}" "${i}" "${total}"; then
      failed+=("${name}")
    fi
  done

  if [[ ${#failed[@]} -gt 0 ]]; then
    core::log WARN "Failed modules: ${failed[*]}"
  fi

  core::summary "---"
  core::summary "  Note: binaries installed by modules (brew/apt/dnf packages,"
  core::summary "  rustup toolchain, Go toolchain, cargo-installed tools,"
  core::summary "  go-installed tools) are left in place. Remove them manually"
  core::summary "  if needed."

  core::print_summary "Uninstall"

  if [[ ${#failed[@]} -gt 0 ]]; then
    return 1
  fi
}

main "$@"
