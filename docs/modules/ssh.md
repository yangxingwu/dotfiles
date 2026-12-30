# Module: ssh

SSH client configuration, key management, and transparent password-based login via sshpass.

macOS is the key source. Linux is the development host and uses a forwarded agent
from macOS instead of a local private key.

```
  macOS (key source)                Linux (development host)
  +---------------------------+     +---------------------------+
  | ~/.ssh/id_ed25519         |     | no private key            |
  | passphrase in Keychain    | SSH | no local ssh-agent        |
  | launchd agent             |---->| uses forwarded agent      |
  | pubkey on GitHub          |Agent| ssh/git use that agent    |
  +---------------------------+     +---------------------------+
                  |                                 |
                  +------------ GitHub -------------+
```

`ForwardAgent` is added by hand on the macOS Host block; the installer does
not write it.

## Module hooks

| Hook | Action |
|---|---|
| `install` | install sshpass + gh; create ~/.ssh dirs; write default config; on macOS generate or passphrase-protect the ed25519 key, load it via Keychain, and push the pubkey to GitHub as authentication and signing keys; install ssh() wrapper; remind the user to enable `ForwardAgent` |
| `uninstall` | remove the ssh block from ~/.zshrc; remove ~/.config/dotfiles/ssh-wrapper.sh and ssh-agent.sh; remove managed SSH defaults and the Include block; retain keys, config, passwords |

## What it manages

- **Packages**: `sshpass`, `gh` (GitHub CLI)
- **Directories**: `~/.ssh` (700), `~/.ssh/passwords` (700), `~/.ssh/sockets` (700)
- **Config**: `~/.ssh/config.d/dotfiles-defaults` — managed Host * defaults
  (overwritten each run). `~/.ssh/config` ends with a managed `Match all` +
  Include block for that file, so Host-specific blocks above it can override
  the defaults.
- **Key (macOS only)**: `~/.ssh/id_ed25519` — generated if absent, passphrase
  required. An existing empty-passphrase key is upgraded with `ssh-keygen -p`
  on the next interactive install. The passphrase is stored in Keychain.
  Install prompts mention `openssl rand -base64 32` as one way to generate a
  passphrase; save it before pasting it into `ssh-keygen`.
- **GitHub (macOS only)**: pushes the public key via `gh ssh-key add` as both
  an authentication key and a signing key (interactive auth if needed)
- **Wrapper**: `~/.config/dotfiles/ssh-wrapper.sh` sourced from ~/.zshrc managed block
- **Agent (macOS only)**: `~/.config/dotfiles/ssh-agent.sh` loads the key with
  `--apple-load-keychain` / `--apple-use-keychain`

## SSH config defaults

Shared defaults in `~/.ssh/config.d/dotfiles-defaults`:

```
Host *
    ServerAliveInterval 60
    ServerAliveCountMax 3
    Compression yes
    ControlMaster auto
    ControlPath ~/.ssh/sockets/%r@%h-%p
    ControlPersist 10m
```

macOS appends:

```
    IdentityFile ~/.ssh/id_ed25519
    IdentitiesOnly yes
    AddKeysToAgent yes
    UseKeychain yes
```

Linux does **not** set `IdentitiesOnly`: that option would restrict
authentication to identity files on disk and skip keys offered by a
forwarded agent. `IdentityFile` is omitted because this host does not hold
`~/.ssh/id_ed25519`. `UseKeychain` is Apple-specific and is never written
on Linux.

`~/.ssh/config` ends with a managed block. On macOS the block starts with a
reminder to add `ForwardAgent yes` to trusted Linux Host entries:

```
# Add ForwardAgent yes to each trusted Linux Host block above.
# Host-specific settings belong above this block.
# OpenSSH keeps the first value it reads. Host entries appended after
# this block cannot override the defaults in config.d/dotfiles-defaults.
# Match all ends the previous Host stanza so Include applies to every host.
Match all
    Include config.d/dotfiles-defaults
```

Add or edit Host entries above that block. OpenSSH keeps the first value it
reads, so a Host entry appended after the managed block cannot override these
defaults. `Match all` ends the previous Host stanza; a bare trailing Include
would otherwise apply only when the last Host pattern matches. Reinstalling
the module moves the managed block back to the end of the file.

## Agent forwarding (manual)

The installer does not write `ForwardAgent`. After install it prints a
reminder, and on macOS the managed `~/.ssh/config` block repeats it. Add
`ForwardAgent yes` yourself to each trusted Linux development host, above
the managed Include block:

```
Host my-linux-dev
    HostName 192.168.1.100
    User yourname
    ForwardAgent yes
```

The Linux sshd must allow agent forwarding (`AllowAgentForwarding yes`, the
usual default). After changing the Host block, drop any multiplexed master
connection (`ControlPersist 10m`) or the old session will keep running without
forwarding.

On Linux, confirm the forward with `echo $SSH_AUTH_SOCK` and `ssh-add -l`.

## Password-based login

The ssh() wrapper checks `~/.ssh/passwords/<hostname>` on each connection.
If a password file exists, it uses `sshpass -f` transparently. Otherwise,
plain ssh runs as normal.

Credential layout:
- **Username**: defined in `~/.ssh/config` via `User` directive per Host.
- **Password**: one password per file (plain text, mode 600) in `~/.ssh/passwords/<hostname>`.

## Migration

Re-running `./install.sh --only ssh,git` converges an existing machine:

1. On macOS, set a passphrase on an unprotected `id_ed25519`, store it in
   Keychain, and refresh SSH/git config.
2. Add `ForwardAgent yes` to the Linux Host block by hand.
3. SSH from macOS to Linux with `ForwardAgent yes` and run
   `./install.sh --only ssh,git` so Linux can copy the signing public key.
   Remove any leftover Linux `~/.ssh/id_ed25519` yourself; the installer
   does not move or delete it.

Non-interactive installs (CI) skip key generation and passphrase upgrade.

## Platform notes

- **sshpass**: available in homebrew-core, apt, and dnf default repos.
- **gh (apt)**: requires adding official GitHub CLI APT repository first.
- **gh (dnf)**: requires adding gh-cli repo; detects dnf5 vs dnf4 automatically.
- **gh (brew)**: available in default formulae.
- **Key generation, agent, GitHub key push**: macOS only.
