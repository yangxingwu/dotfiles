# dotfiles

A full auto-installer for macOS and Linux development configurations. Not just a config
archive — it installs packages, writes configs, and manages shell init blocks.

## Platform Support

- **macOS**: full install (all modules including GUI terminal configs)
- **Linux**: minimal/server install (core dev tools only, no GUI)

## Architecture & Invariants

See `docs/changes/2026-04-21-dotfiles-project-design/design.md` for the initial design
and `docs/changes/2026-04-22-system-optimization/design.md` for the current shape.

Key invariants:
- **Idempotent**: safe to run `./install.sh` multiple times.
- **No direct package manager calls in modules**: use `core::pkg_install` inside
  `install()`; never call brew/apt/dnf directly. Exception: modules that install
  via cargo, go, curl, or rustup (`sheldon`, `starship`, `rust`, `fzf`, `git`,
  `cli-tools`, `atuin`, `nodejs`) handle it themselves; `ssh` calls `dnf` directly
  for `gh` (`--repo gh-cli` flag required by upstream).
- **Module docs**: when adding or modifying `modules/<name>.sh`, read and keep
  `docs/modules/<name>.md` in sync.

## Module Interface Contract

Every file in `modules/` must declare:

```bash
MODULE_NAME="<name>"
MODULE_DESC="<description>"
MODULE_PLATFORM="all"   # all | mac | linux
MODULE_DEPS=()          # optional: modules that must be installed first

install() { :; }        # install packages / external tools / write config files
uninstall() { :; }      # clean up install()'s side effects
```

Both `install()` and `uninstall()` hooks are required (use `{ :; }` when a module has
nothing to do). `MODULE_DEPS=()` is optional; omit it when a module has no prerequisites.

**Hook responsibilities:**

- `install()` runs after `detect::os` + `detect::pkg_manager`, so it may assume
  `DOTFILES_OS` and `DOTFILES_PKG_MANAGER` are both set and that `core::pkg_install`
  works. Config files are written inline (heredoc, `git config`, `core::ensure_block`, etc.).
- `uninstall()` runs only after `detect::os`, so it may use `DOTFILES_OS` but
  **must not** depend on `DOTFILES_PKG_MANAGER`: no `core::pkg_install` calls, no
  direct brew/apt/dnf calls, no reads of the variable. Uninstall must succeed even if
  the package manager is unavailable — its job is to clean up this module's own side
  effects (config files, clones, downloaded files, build artefacts).

Execution order:
- `./install.sh`: runs `install()` for each module in `lib/modules.sh` (`DOTFILES_MODULES`)
- `./uninstall.sh`: runs `uninstall()` for each module

## Shell Script Standards

- **Strict mode**: every bash script begins with `#!/usr/bin/env bash`,
  `set -euo pipefail`, and `IFS=$'\n\t'` (`bootstrap-macos.sh` is POSIX `#!/bin/sh`).
- **Variables**: always quote with braces (`"${var}"`). Use `local` inside functions.
  Use `readonly` **only** in entry-point scripts (`install.sh`, `uninstall.sh`) — never
  in `lib/*.sh` or `modules/*.sh` (they must be safe to source multiple times).
  Module-local constants use an uppercase `_<MOD>_` prefix (e.g. `_FZF_MIN_VERSION`).
- **Function naming (`namespace::name`)**:
  - `lib/core.sh` → `core::`
  - `lib/detect.sh` → `detect::`
  - `lib/modules.sh` → `modules::`
  - `modules/<mod>.sh` → `install`, `uninstall`, and `_<mod>::` for module-local helpers
- **Idioms**:
  - `[[ ]]` instead of `[ ]` (in bash scripts)
  - `printf` instead of `echo`; in `modules/*.sh`, route all informational/error output
    through `core::log` / `core::summary` (raw `printf ... >&2` is only for interactive prompts)
  - `command -v` instead of `which`
  - `>/dev/null 2>&1` instead of `&>/dev/null`
  - Never use bare `cd`; guard directory changes with a subshell or `pushd`/`popd`
- **Formatting & lint**: `shfmt` reads `.editorconfig` (2-space indent, default case-arm
  alignment, trailing binary operators, no-space redirects). Code lines in shell
  scripts, CI YAML, and test Dockerfiles must not exceed 100 characters. Before
  committing shell changes, run:
  ```bash
  for f in install.sh uninstall.sh bootstrap-*.sh lib/*.sh modules/*.sh tests/*.sh; do
    bash -n "$f"
  done
  shellcheck install.sh uninstall.sh bootstrap-*.sh lib/*.sh modules/*.sh tests/*.sh
  shfmt -d install.sh uninstall.sh bootstrap-*.sh lib/*.sh modules/*.sh tests/*.sh
  python3 tests/check_line_length.py
  ```

## Testing

Integration tests and shell lint run in CI via GitHub Actions (`.github/workflows/test.yml`):
- **Lint**: `bash -n`, `shellcheck`, `shfmt -d`, `tests/check_line_length.py` on `ubuntu-latest`
- **macOS**: `macos-latest` runner
- **Ubuntu**: Docker container (`tests/Dockerfile.ubuntu`)
- **Fedora**: Docker container (`tests/Dockerfile.fedora`)

Test script: `tests/test_install.sh` — runs `install.sh`, verifies binaries/configs/blocks,
runs `uninstall.sh`, verifies cleanup. **Do NOT run locally** — it modifies the environment.

Manual trigger: `gh workflow run "Integration Tests"`

## Change Documentation & Language

- Save significant design/change docs to `docs/changes/YYYY-MM-DD-<slug>/`.
- All code, comments, and user-facing documentation must be written in **English**.
