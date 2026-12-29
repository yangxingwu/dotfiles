#!/usr/bin/env bash
# modules/ssh.sh — SSH client configuration and key management
# Platform: all
# shellcheck disable=SC2034  # module interface vars are read by the installer when sourced
set -euo pipefail
IFS=$'\n\t'

MODULE_NAME="ssh"
MODULE_DESC="SSH client configuration and key management"
MODULE_PLATFORM="all"

# Install sshpass and gh with platform-specific source setup.
# gh install follows official docs:
#   https://github.com/cli/cli/blob/trunk/docs/install_linux.md
#   https://github.com/cli/cli/blob/trunk/docs/install_macos.md
_ssh::install_packages() {
  # sshpass: available in homebrew-core, apt, and dnf default repos.
  core::pkg_install sshpass || return 1

  # gh (GitHub CLI): platform-specific repository setup before install.
  case "${DOTFILES_PKG_MANAGER}" in
  apt)
    # https://github.com/cli/cli/blob/trunk/docs/install_linux.md#debian
    if [[ ! -f /etc/apt/sources.list.d/github-cli.list ]]; then
      # shellcheck disable=SC2016
      core::run_cmd "Adding GitHub CLI APT repository" bash -c '
        (type -p wget >/dev/null || (sudo apt update && sudo apt install wget -y)) &&
        sudo mkdir -p -m 755 /etc/apt/keyrings &&
        out=$(mktemp) &&
        wget -nv -O"${out}" https://cli.github.com/packages/githubcli-archive-keyring.gpg &&
        cat "${out}" | sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg >/dev/null &&
        rm -f "${out}" &&
        sudo chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg &&
        echo "deb [arch=$(dpkg --print-architecture)" \
          "signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg]" \
          "https://cli.github.com/packages stable main" |
        sudo tee /etc/apt/sources.list.d/github-cli.list >/dev/null &&
        sudo apt update
      ' || return 1
    fi
    ;;
  dnf)
    if [[ ! -f /etc/yum.repos.d/gh-cli.repo ]]; then
      # Try dnf5 first (Fedora 41+), fall back to dnf4 (Fedora 40 and below).
      if dnf5 --version >/dev/null 2>&1; then
        # https://github.com/cli/cli/blob/trunk/docs/install_linux.md#dnf5
        core::run_cmd "Adding GitHub CLI DNF repository" bash -c '
          sudo dnf install -y dnf5-plugins &&
          sudo dnf config-manager addrepo \
            --from-repofile=https://cli.github.com/packages/rpm/gh-cli.repo
        ' || return 1
      else
        # https://github.com/cli/cli/blob/trunk/docs/install_linux.md#dnf4
        core::run_cmd "Adding GitHub CLI DNF repository" bash -c "
          sudo dnf install -y 'dnf-command(config-manager)' &&
          sudo dnf config-manager --add-repo https://cli.github.com/packages/rpm/gh-cli.repo
        " || return 1
      fi
    fi
    # gh-cli repo requires explicit --repo flag per official docs.
    core::run_cmd "Installing gh" sudo dnf install -y gh --repo gh-cli || return 1
    core::log INFO "Installed gh via dnf (--repo gh-cli)"
    core::summary "    ✓ gh installed via dnf"
    ;;
  esac
  # On brew/apt, core::pkg_install handles gh normally.
  if [[ "${DOTFILES_PKG_MANAGER}" != "dnf" ]]; then
    core::pkg_install gh || return 1
  fi
}

# Create ~/.ssh directory structure and write managed defaults via Include.
_ssh::setup_dirs_and_config() {
  local ssh_dir="${HOME}/.ssh"
  local ssh_config_dir="${ssh_dir}/config.d"
  local defaults_file="${ssh_config_dir}/dotfiles-defaults"

  mkdir -p "${ssh_dir}" "${ssh_dir}/passwords" "${ssh_dir}/sockets" "${ssh_config_dir}"
  chmod 700 "${ssh_dir}" "${ssh_dir}/passwords" "${ssh_dir}/sockets" "${ssh_config_dir}"
  core::log INFO \
    "Ensured directory structure: ~/.ssh, ~/.ssh/{passwords,sockets,config.d} (mode 700)"
  core::summary "    ✓ directories: ~/.ssh, ~/.ssh/{passwords,sockets,config.d} (mode 700)"

  # Create config file if absent (user may already have one).
  if [[ ! -f "${ssh_dir}/config" ]]; then
    touch "${ssh_dir}/config"
    chmod 600 "${ssh_dir}/config"
  fi

  # Write fully-managed defaults file (overwritten each run).
  cat >"${defaults_file}" <<'SSH_DEFAULTS'
# Managed by dotfiles — do not edit manually.
# Override any value by setting it in ~/.ssh/config above the managed Include block.
Host *
    ServerAliveInterval 60
    ServerAliveCountMax 3
    Compression yes
    ControlMaster auto
    ControlPath ~/.ssh/sockets/%r@%h-%p
    ControlPersist 10m
    IdentityFile ~/.ssh/id_ed25519
    IdentitiesOnly yes
SSH_DEFAULTS
  chmod 600 "${defaults_file}"
  core::log INFO "Wrote managed defaults to ~/.ssh/config.d/dotfiles-defaults"

  # Append the managed Include at the END of ~/.ssh/config. OpenSSH keeps the
  # first value it obtains, so Host-specific blocks must appear before defaults.
  # Include is Host/Match-scoped: a trailing Include after the last Host block
  # would only apply when that Host matches. Match all resets that context.
  # ensure_block removes any previous ssh block first, which also moves a
  # previously prepended Include back to the end on reinstall.
  # The comments in the managed block tell people who edit the file by hand
  # to add Host entries above this block, not at the end of the file.
  local include_block
  include_block="$(
    cat <<'EOF'
# Host-specific settings belong above this block.
# OpenSSH keeps the first value it reads. Host entries appended after
# this block cannot override the defaults in config.d/dotfiles-defaults.
# Match all ends the previous Host stanza so Include applies to every host.
Match all
    Include config.d/dotfiles-defaults
EOF
  )"
  core::ensure_block "${ssh_dir}/config" "ssh" "${include_block}"
  core::summary "    ✓ ~/.ssh/config.d/dotfiles-defaults (managed Host * defaults)"
  core::summary "    ✓ ~/.ssh/config Include directive (end of file)"
}

# Generate ed25519 key pair if not already present.
_ssh::generate_key() {
  local key_file="${HOME}/.ssh/id_ed25519"

  if [[ -f "${key_file}" ]]; then
    core::log INFO "SSH key already exists: ${key_file}"
    core::summary "    ✓ key already exists: ~/.ssh/id_ed25519"
  else
    # Comment includes user@hostname-date for easy identification when
    # multiple keys are registered on GitHub/GitLab (one per device).
    # Use `hostname -s` (short name) instead of `uname -n` because macOS
    # appends `.local` to uname -n when no DNS domain is provided by the
    # network (e.g. home routers without a search domain).
    if [[ "${DOTFILES_OS}" == "linux" ]] && ! command -v hostname >/dev/null 2>&1; then
      core::pkg_install hostname || return 1
    fi
    local comment
    comment="$(whoami)@$(hostname -s)-$(date +%Y%m%d)"
    core::run_cmd "Generating SSH key" \
      ssh-keygen -t ed25519 -C "${comment}" -f "${key_file}" -N "" -a 64 || return 1
    core::log INFO "Generated SSH key: ${key_file}"
    core::summary "    ✓ generated key: ~/.ssh/id_ed25519 (${comment})"
  fi
}

# Ensure ssh-agent is running for the current install session and write
# persistent auto-start script. libgit2 (used by sheldon, cargo, etc.)
# requires a running agent — unlike system OpenSSH which reads keys from disk.
_ssh::ensure_agent() {
  local agent_file="${DOTFILES_CONFIG_DIR}/ssh-agent.sh"
  local key_file="${HOME}/.ssh/id_ed25519"

  # Write persistent agent auto-start script.
  # Linux: start agent if not running, then add key.
  # macOS: launchd always provides an agent, but it may be empty after reboot —
  #        check whether the key is loaded and add it if not.
  mkdir -p "${DOTFILES_CONFIG_DIR}"
  cat >"${agent_file}" <<'AGENT'
# ssh-agent.sh — ensure ssh-agent has the default key loaded on login.
#
# Linux: reuses a single persistent agent socket across shells instead of
#        spawning a new ssh-agent daemon on every login.
# macOS: launchd provides the agent socket; only the key-add is needed.
# In both cases, silently skips if the key file is missing or already loaded.

if [[ ! -f "${HOME}/.ssh/id_ed25519" ]]; then
  return 0
fi

# Linux: connect to a fixed user-private socket when no live socket is set.
if [[ -z "${SSH_AUTH_SOCK:-}" || ! -S "${SSH_AUTH_SOCK}" ]]; then
  if [[ -n "${XDG_RUNTIME_DIR:-}" && -d "${XDG_RUNTIME_DIR}" ]]; then
    export SSH_AUTH_SOCK="${XDG_RUNTIME_DIR}/ssh-agent.sock"
  else
    export SSH_AUTH_SOCK="${HOME}/.ssh/ssh-agent.sock"
  fi
  # ssh-add -l exits 0 (keys loaded), 1 (agent alive, no keys), or 2 (unreachable).
  if [[ ! -S "${SSH_AUTH_SOCK}" ]] || { ssh-add -l >/dev/null 2>&1; [[ $? -eq 2 ]]; }; then
    rm -f "${SSH_AUTH_SOCK}"
    ssh-agent -a "${SSH_AUTH_SOCK}" >/dev/null 2>&1
  fi
fi

# Add key only if not already loaded (avoids passphrase prompt on every shell).
# ssh-add -l prints the key comment (user@host-date), not the filename.
_dotfiles_ssh_fingerprint="$(
  ssh-keygen -lf "${HOME}/.ssh/id_ed25519" 2>/dev/null | awk '{print $2}'
)"
if [[ -z "${_dotfiles_ssh_fingerprint}" ]] ||
  ! ssh-add -l 2>/dev/null | grep -qF "${_dotfiles_ssh_fingerprint}"; then
  ssh-add "${HOME}/.ssh/id_ed25519" 2>/dev/null
fi
unset _dotfiles_ssh_fingerprint
AGENT
  chmod 644 "${agent_file}"
  core::log INFO "Wrote ssh-agent auto-start to ${agent_file}"
  core::summary "    ✓ ssh-agent.sh → ~/.config/dotfiles/ssh-agent.sh"

  # Ensure key is loaded now (so subsequent modules can use SSH).
  if [[ -f "${key_file}" ]]; then
    # shellcheck source=/dev/null
    source "${agent_file}"
    core::log INFO "Ensured SSH key is loaded into agent for this install session"
    core::summary "    ✓ ssh key loaded into agent (install session)"
  fi
}

# Push public key to GitHub via gh CLI. Authenticates interactively if needed.
# Skipped in non-interactive environments (CI). Requires the "admin:public_key"
# OAuth scope — requests it via gh auth refresh if not already granted.
_ssh::push_key_to_github() {
  # Auth and scope refresh require interactive TTY — skip entirely without one.
  if [[ ! -t 0 ]]; then
    core::log INFO "No TTY — skipping GitHub key push"
    core::summary "    — skipped GitHub key push (non-interactive)"
    return 0
  fi

  local pub_key="${HOME}/.ssh/id_ed25519.pub"
  local key_title
  key_title="$(awk '{print $3}' "${pub_key}")"

  # Check auth status and scope in one call.
  local auth_output
  auth_output="$(gh auth status 2>&1)" || {
    core::log INFO "gh not authenticated — starting interactive login"
    if ! gh auth login --skip-ssh-key; then
      core::log WARN "GitHub authentication failed — skipping key push"
      core::summary "    — skipped GitHub key push (auth failed)"
      return 0
    fi
    auth_output="$(gh auth status 2>&1)"
  }

  # Ensure gh has the admin:public_key scope (required for SSH key operations).
  if [[ "${auth_output}" != *"admin:public_key"* ]]; then
    core::log INFO "Requesting admin:public_key scope from GitHub"
    if ! gh auth refresh -h github.com -s admin:public_key; then
      core::log WARN "Failed to refresh gh scope — skipping key push"
      core::summary "    — skipped GitHub key push (scope refresh failed)"
      return 0
    fi
  fi

  # Check if this key is already registered on GitHub.
  local key_body
  key_body="$(awk '{print $2}' "${pub_key}")"
  if gh ssh-key list 2>/dev/null | grep -F "${key_body}" | grep -q "authentication"; then
    core::log INFO "SSH key already registered on GitHub"
    core::summary "    ✓ public key already on GitHub"
  else
    gh ssh-key add "${pub_key}" --title "${key_title}"
    core::log INFO "Pushed SSH public key to GitHub (title: ${key_title})"
    core::summary "    ✓ public key pushed to GitHub (title: ${key_title})"
  fi
}

# Write the ssh() wrapper function to ~/.config/dotfiles/ssh-wrapper.sh.
_ssh::install_wrapper() {
  local wrapper_file="${DOTFILES_CONFIG_DIR}/ssh-wrapper.sh"

  mkdir -p "${DOTFILES_CONFIG_DIR}"
  cat >"${wrapper_file}" <<'WRAPPER'
# ssh-wrapper.sh — transparent password-based SSH via sshpass
#
# Credential layout:
#   - Username: defined in ~/.ssh/config via "User" directive per Host.
#   - Password: stored as plain text (one password per file, no other content)
#     in ~/.ssh/passwords/<hostname> with mode 600.
#
# If a password file exists for the target host, sshpass feeds it automatically.
# Otherwise, plain ssh runs as normal (key-based or interactive password prompt).

ssh() {
  # Resolve the effective hostname via ssh's own config parser.
  # Handles aliases, User@Host, -p port, etc. without manual parsing.
  local host
  host=$(command ssh -G "$@" 2>/dev/null | awk '/^hostname / {print $2; exit}')

  # If a password file exists for this host, prepend sshpass.
  local password_file="${HOME}/.ssh/passwords/${host}"
  if [[ -n "${host}" ]] && [[ -f "${password_file}" ]]; then
    sshpass -f "${password_file}" command ssh "$@"
    return
  fi

  command ssh "$@"
}
WRAPPER
  chmod 644 "${wrapper_file}"
  core::log INFO "Wrote ssh wrapper to ${wrapper_file}"
  core::summary "    ✓ ssh-wrapper.sh → ~/.config/dotfiles/ssh-wrapper.sh"
}

install() {
  _ssh::install_packages || return 1
  _ssh::setup_dirs_and_config || return 1
  _ssh::generate_key || return 1
  _ssh::ensure_agent || return 1
  _ssh::push_key_to_github || return 1
  _ssh::install_wrapper || return 1

  # Shell integration: single block sources both ssh module files.
  # shellcheck disable=SC2016
  core::ensure_block "${HOME}/.zshrc" "ssh" \
    'source "${HOME}/.config/dotfiles/ssh-agent.sh"
source "${HOME}/.config/dotfiles/ssh-wrapper.sh"'
  core::summary "    ✓ config → ~/.zshrc (ssh-agent, ssh-wrapper)"
}

uninstall() {
  rm -f "${DOTFILES_CONFIG_DIR}/ssh-agent.sh"
  rm -f "${DOTFILES_CONFIG_DIR}/ssh-wrapper.sh"
  core::log INFO "Removed ${DOTFILES_CONFIG_DIR}/ssh-agent.sh and ssh-wrapper.sh"
  core::summary "    ✓ removed ~/.config/dotfiles/ssh-agent.sh"
  core::summary "    ✓ removed ~/.config/dotfiles/ssh-wrapper.sh"

  core::remove_block "${HOME}/.zshrc" "ssh"
  core::summary "    ✓ removed ssh block from ~/.zshrc"

  # ssh config defaults: remove managed file first, then the Include directive.
  rm -f "${HOME}/.ssh/config.d/dotfiles-defaults"
  core::log INFO "Removed ~/.ssh/config.d/dotfiles-defaults"
  core::summary "    ✓ removed ~/.ssh/config.d/dotfiles-defaults"

  core::remove_block "${HOME}/.ssh/config" "ssh"
  core::summary "    ✓ removed ssh block from ~/.ssh/config"

  # Intentionally NOT removed:
  #   ~/.ssh, keys, config, passwords — user data that may predate this module
  #   sshpass, gh — packages are not removed per the module uninstall contract
  core::log INFO "Retained ~/.ssh (keys, config, passwords) and packages (sshpass, gh)"
  core::summary "    — retained ~/.ssh (keys, config, passwords) and packages (sshpass, gh)"
}
