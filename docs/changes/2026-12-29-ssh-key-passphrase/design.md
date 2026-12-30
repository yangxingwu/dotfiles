# SSH key passphrase and Linux agent forwarding

Date: 2026-12-29

## Problem

`modules/ssh.sh` generated `~/.ssh/id_ed25519` with an empty passphrase on every
platform, then loaded that key into ssh-agent. The private key sat on disk
unprotected. The usual workflow is macOS → SSH → Linux development host, so the
Linux machine does not need its own GitHub key.

## Decisions

1. **macOS is the key source.** Generate a passphrase-protected ed25519 key,
   reject an empty passphrase, store the passphrase in Keychain, load the key
   into the launchd agent, and push authentication and signing keys to GitHub.
2. **Linux does not generate a key, start an agent, or push keys to GitHub.**
   Client defaults omit `IdentitiesOnly` so OpenSSH can still use keys from
   a forwarded agent. `IdentityFile` is omitted because the Linux host does
   not hold `~/.ssh/id_ed25519`.
3. **`ForwardAgent` is not written by the installer.** Document a Host-block
   example; the user adds it for trusted Linux hosts. Install prints a
   reminder, and the macOS managed `~/.ssh/config` block repeats it.
4. **Linux git signing is always on.** Install copies the forwarded agent's
   ed25519 public key to `~/.config/dotfiles/git-signing.pub` and pins
   `user.signingkey` to that file. One key is saved automatically; several
   keys require an interactive choice; no TTY with several keys fails.
   An existing pubkey file is kept with a warning. A missing agent or
   missing file makes `git commit` fail. Linux does not rewrite GitHub
   HTTPS to SSH.
5. **The ssh module pushes the public key to GitHub as both authentication
   and signing keys.** The git module only writes git config.
6. **Re-running `./install.sh --only ssh,git` migrates an existing machine.**
   macOS upgrades an empty-passphrase key with `ssh-keygen -p`. Leftover Linux
   private keys and old `ssh-agent.sh` files are cleaned up by hand.
7. **Non-interactive installs skip key generation and passphrase upgrade.**
   Git signing is still enabled. macOS CI sets `user.signingkey` to
   `~/.ssh/id_ed25519.pub` even though that file is not created. The GitHub
   HTTPS-to-SSH rewrite stays off until the local key is registered on
   GitHub. Linux CI still enables signing; commits are not part of the
   integration test.

## Migration order

1. On macOS: `./install.sh --only ssh,git` (interactive passphrase).
2. Add `ForwardAgent yes` to the Linux Host block on macOS.
3. SSH from macOS to Linux and run `./install.sh --only ssh,git` there.

## Files

- `modules/ssh.sh`, `modules/git.sh`
- `tests/test_install.sh`
- `docs/modules/ssh.md`, `docs/modules/git.md`
- `docs/guide.md`, `docs/guide.zh-CN.md`
- `README.md`, `README.zh-CN.md`
