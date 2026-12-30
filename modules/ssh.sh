#!/usr/bin/env bash
# modules/ssh.sh — SSH client configuration and key management
# Platform: all
#
# macOS is the key source: generate a passphrase-protected ed25519 key, store
# the passphrase in Keychain, load it into the launchd agent, and push the
# public key to GitHub.
# Linux is the development host: do not generate a local key or start an agent.
# Git and SSH on Linux use the forwarded agent from macOS.
#
#   macOS (key source)                Linux (development host)
#   +---------------------------+     +---------------------------+
#   | ~/.ssh/id_ed25519         |     | no private key            |
#   | passphrase in Keychain    | SSH | no local ssh-agent        |
#   | launchd agent             |---->| uses forwarded agent      |
#   | pubkey on GitHub          |Agent| ssh/git use that agent    |
#   +---------------------------+     +---------------------------+
#                   |                                 |
#                   +------------ GitHub -------------+
#
# ForwardAgent is added by hand on the macOS Host block; the installer
# does not write it.
# shellcheck disable=SC2034  # module interface vars are read by the installer when sourced
set -euo pipefail
IFS=$'\n\t'

MODULE_NAME="ssh"
MODULE_DESC="SSH client configuration and key management"
MODULE_PLATFORM="all"

_SSH_KEY_FILE="${HOME}/.ssh/id_ed25519"

# Return 0 when the private key can be unlocked with an empty passphrase.
_ssh::key_has_empty_passphrase() {
  local key_file="${1}"
  ssh-keygen -y -P "" -f "${key_file}" >/dev/null 2>&1
}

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
  # Linux has no local GitHub private key. IdentitiesOnly would restrict
  # authentication to identity files on disk and skip the forwarded agent,
  # so it is omitted. IdentityFile is omitted because this host does not
  # hold ~/.ssh/id_ed25519. UseKeychain is Apple OpenSSH only and must not
  # be written on Linux.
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
SSH_DEFAULTS
  if [[ "${DOTFILES_OS}" == "mac" ]]; then
    cat >>"${defaults_file}" <<'SSH_MAC_DEFAULTS'
    IdentityFile ~/.ssh/id_ed25519
    IdentitiesOnly yes
    AddKeysToAgent yes
    UseKeychain yes
SSH_MAC_DEFAULTS
  fi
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
  # macOS also reminds the user to enable ForwardAgent on Linux Hosts.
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
  if [[ "${DOTFILES_OS}" == "mac" ]]; then
    include_block="# Add ForwardAgent yes to each trusted Linux Host block above.
${include_block}"
  fi
  core::ensure_block "${ssh_dir}/config" "ssh" "${include_block}"
  core::summary "    ✓ ~/.ssh/config.d/dotfiles-defaults (managed Host * defaults)"
  core::summary "    ✓ ~/.ssh/config Include directive (end of file)"
}

# Build the default key comment: user@hostname-YYYYMMDD.
# Use `hostname -s` (short name) instead of `uname -n` because macOS
# appends `.local` to uname -n when no DNS domain is provided by the
# network (e.g. home routers without a search domain).
_ssh::key_comment() {
  printf '%s@%s-%s\n' "$(whoami)" "$(hostname -s)" "$(date +%Y%m%d)"
}

# Generate a passphrase-protected ed25519 key on macOS, or add a passphrase to
# an existing unprotected key. Interactive: ssh-keygen reads the passphrase
# from the terminal, so this must not go through core::run_cmd.
_ssh::generate_key() {
  local key_file="${_SSH_KEY_FILE}"
  local comment=""

  if [[ ! -t 0 ]]; then
    core::log INFO "No TTY — skipping SSH key generation and passphrase setup"
    core::summary "    — skipped SSH key setup (non-interactive)"
    return 0
  fi

  if [[ -f "${key_file}" ]]; then
    if _ssh::key_has_empty_passphrase "${key_file}"; then
      core::log INFO "Existing SSH key has an empty passphrase — set one now"
      printf '  The existing key at %s is not passphrase-protected.\n' "${key_file}" >&2
      printf '  Enter a new passphrase when ssh-keygen asks.\n' >&2
      printf '  You can generate a passphrase with: openssl rand -base64 32\n' >&2
      printf '  Save it first, then paste it when ssh-keygen asks.\n' >&2
      ssh-keygen -p -f "${key_file}" || return 1
      if _ssh::key_has_empty_passphrase "${key_file}"; then
        core::log ERROR "SSH key passphrase cannot be empty"
        return 1
      fi
      core::summary "    ✓ added passphrase to ${key_file}"
    else
      core::log INFO "SSH key already exists: ${key_file}"
      core::summary "    ✓ key already exists: ${key_file}"
    fi
    return 0
  fi

  comment="$(_ssh::key_comment)" || return 1
  core::log INFO "Generating passphrase-protected SSH key"
  printf '  ssh-keygen will prompt for a passphrase for %s\n' "${key_file}" >&2
  printf '  An empty passphrase is rejected.\n' >&2
  printf '  You can generate a passphrase with: openssl rand -base64 32\n' >&2
  printf '  Save it first, then paste it when ssh-keygen asks.\n' >&2
  ssh-keygen -t ed25519 -C "${comment}" -f "${key_file}" -a 64 || return 1
  if _ssh::key_has_empty_passphrase "${key_file}"; then
    rm -f "${key_file}" "${key_file}.pub"
    core::log ERROR "SSH key passphrase cannot be empty — key removed, re-run install"
    return 1
  fi
  core::log INFO "Generated SSH key: ${key_file}"
  core::summary "    ✓ generated key: ${key_file} (${comment})"
}

# Ensure the macOS launchd agent has the default key loaded, using Keychain
# for the passphrase. Writes a persistent login script sourced from ~/.zshrc.
_ssh::ensure_agent() {
  local agent_file="${DOTFILES_CONFIG_DIR}/ssh-agent.sh"
  local key_file="${_SSH_KEY_FILE}"

  mkdir -p "${DOTFILES_CONFIG_DIR}"
  cat >"${agent_file}" <<AGENT
# ssh-agent.sh — load the default macOS SSH key into the launchd agent.
# The passphrase is stored in Keychain after the first successful unlock.
# Silently skips if the key file is missing or already loaded.

if [[ ! -f "${key_file}" ]]; then
  return 0
fi

_dotfiles_ssh_fingerprint="\$(
  ssh-keygen -lf "${key_file}.pub" 2>/dev/null | awk '{print \$2}'
)"
if [[ -z "\${_dotfiles_ssh_fingerprint}" ]] ||
  ! ssh-add -l 2>/dev/null | grep -qF "\${_dotfiles_ssh_fingerprint}"; then
  if ! ssh-add --apple-load-keychain "${key_file}" >/dev/null 2>&1; then
    ssh-add --apple-use-keychain "${key_file}"
  fi
fi
unset _dotfiles_ssh_fingerprint
AGENT
  chmod 644 "${agent_file}"
  core::log INFO "Wrote ssh-agent auto-start to ${agent_file}"
  core::summary "    ✓ ssh-agent.sh → ${agent_file}"

  if [[ -f "${key_file}" ]]; then
    # Load now so later modules (git signing, GitHub SSH) can use the key.
    # --apple-use-keychain stores the passphrase after a successful unlock.
    if [[ -t 0 ]]; then
      ssh-add --apple-use-keychain "${key_file}" || return 1
    else
      ssh-add --apple-load-keychain "${key_file}" >/dev/null 2>&1 || true
    fi
    core::log INFO "Ensured SSH key is loaded into agent for this install session"
    core::summary "    ✓ ssh key loaded into agent (install session)"
  fi
}

# Push public key to GitHub as both an authentication key and a signing key.
# GitHub stores those as separate records. Authenticates interactively if
# needed. Skipped in non-interactive environments (CI). Requires the
# admin:public_key and admin:ssh_signing_key OAuth scopes.
_ssh::push_key_to_github() {
  # Auth and scope refresh require interactive TTY — skip entirely without one.
  if [[ ! -t 0 ]]; then
    core::log INFO "No TTY — skipping GitHub key push"
    core::summary "    — skipped GitHub key push (non-interactive)"
    return 0
  fi

  local pub_key="${_SSH_KEY_FILE}.pub"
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

  # Ensure gh has the scopes required for authentication and signing keys.
  if [[ "${auth_output}" != *"admin:public_key"* ]] ||
    [[ "${auth_output}" != *"admin:ssh_signing_key"* ]]; then
    core::log INFO "Requesting GitHub SSH key scopes"
    if ! gh auth refresh -h github.com -s admin:public_key \
      -s admin:ssh_signing_key; then
      core::log WARN "Failed to refresh gh scopes — skipping key push"
      core::summary "    — skipped GitHub key push (scope refresh failed)"
      return 0
    fi
  fi

  local key_body
  key_body="$(awk '{print $2}' "${pub_key}")"
  if gh ssh-key list 2>/dev/null | grep -F "${key_body}" | grep -q "authentication"; then
    core::log INFO "SSH authentication key already registered on GitHub"
    core::summary "    ✓ authentication key already on GitHub"
  else
    gh ssh-key add "${pub_key}" --title "${key_title}"
    core::log INFO "Pushed SSH authentication key to GitHub (title: ${key_title})"
    core::summary "    ✓ authentication key pushed to GitHub (title: ${key_title})"
  fi

  if gh ssh-key list 2>/dev/null | grep -F "${key_body}" | grep -q "signing"; then
    core::log INFO "SSH signing key already registered on GitHub"
    core::summary "    ✓ signing key already on GitHub"
  else
    if gh ssh-key add "${pub_key}" --title "${key_title}" --type signing; then
      core::log INFO "Pushed SSH signing key to GitHub (title: ${key_title})"
      core::summary "    ✓ signing key pushed to GitHub (title: ${key_title})"
    else
      core::log WARN "Failed to push SSH signing key to GitHub"
      core::summary "    — failed to push signing key (check gh auth scope)"
      return 1
    fi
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

  if [[ "${DOTFILES_OS}" == "mac" ]]; then
    _ssh::generate_key || return 1
    _ssh::ensure_agent || return 1
    _ssh::push_key_to_github || return 1
  else
    core::summary "    — skipped key generation, agent, and GitHub key push (Linux)"
  fi

  _ssh::install_wrapper || return 1

  if [[ "${DOTFILES_OS}" == "mac" ]]; then
    # shellcheck disable=SC2016
    core::ensure_block "${HOME}/.zshrc" "ssh" \
      'source "${HOME}/.config/dotfiles/ssh-agent.sh"
source "${HOME}/.config/dotfiles/ssh-wrapper.sh"'
    core::summary "    ✓ config → ~/.zshrc (ssh-agent, ssh-wrapper)"
    core::log INFO "Add ForwardAgent yes to trusted Linux Host blocks in ~/.ssh/config"
    core::summary "    ℹ add ForwardAgent yes to trusted Linux Host blocks in ~/.ssh/config"
    core::summary "      put it above the managed Include; the installer does not write it"
  else
    # shellcheck disable=SC2016
    core::ensure_block "${HOME}/.zshrc" "ssh" \
      'source "${HOME}/.config/dotfiles/ssh-wrapper.sh"'
    core::summary "    ✓ config → ~/.zshrc (ssh-wrapper)"
    core::log INFO "Enable ForwardAgent yes on the macOS Host used to reach this machine"
    core::summary "    ℹ enable ForwardAgent yes on the macOS Host used to reach this machine"
  fi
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
  #   ~/.ssh, keys, config, passwords — user data
  #   sshpass, gh — packages are not removed per the module uninstall contract
  core::log INFO "Retained ~/.ssh (keys, config, passwords) and packages (sshpass, gh)"
  core::summary "    — retained ~/.ssh (keys, config, passwords) and packages (sshpass, gh)"
}
