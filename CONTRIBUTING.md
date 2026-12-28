# Contributing

## Development Environment

Install required lint/format tools:

```bash
# macOS
brew install shellcheck shfmt

# Linux (apt)
sudo apt-get install -y shellcheck shfmt
```

## Adding a New Module

1. Create `modules/<name>.sh` implementing the module interface contract documented in
   `AGENTS.md` (`MODULE_NAME`, `MODULE_DESC`, `MODULE_PLATFORM`, optional `MODULE_DEPS`,
   `install()`, `uninstall()`).
2. Add `<name>` to `DOTFILES_MODULES` in `lib/modules.sh`.
3. Create `docs/modules/<name>.md` documenting its hooks and notes.
4. Add verification assertions to `tests/test_install.sh`.

## Code Style & Checks

See `AGENTS.md` for full shell scripting standards. Formatting uses `shfmt` with
`.editorconfig`. Code lines must not exceed 100 characters.

Before opening a PR, run:

```bash
for f in install.sh uninstall.sh bootstrap-*.sh lib/*.sh modules/*.sh tests/*.sh; do
  bash -n "$f"
done
shellcheck install.sh uninstall.sh bootstrap-*.sh lib/*.sh modules/*.sh tests/*.sh
shfmt -d install.sh uninstall.sh bootstrap-*.sh lib/*.sh modules/*.sh tests/*.sh
python3 tests/check_line_length.py
```

CI runs these checks automatically in `.github/workflows/test.yml`.

## Commit Conventions

Use [Conventional Commits](https://www.conventionalcommits.org/) with single-purpose
commits:

```
feat(fzf): install fzf via go install with >= 0.48.0 version gate
fix(sheldon): load compinit and fzf-tab before widget-wrapping plugins
style(fzf): drop trailing space in FZF_ALT_C_OPTS
docs(sheldon): document plugin load order and inline compinit
ci: add shell lint job (bash -n, shellcheck, shfmt)
```

## Change Documentation

Record larger design/architecture changes under `docs/changes/YYYY-MM-DD-<slug>/`.
