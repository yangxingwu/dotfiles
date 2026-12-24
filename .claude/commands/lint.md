Run shellcheck on all shell scripts in this project and report results.

```bash
shellcheck install.sh uninstall.sh bootstrap-*.sh lib/*.sh modules/*.sh tests/*.sh .claude/hooks/*.sh
```

If shellcheck reports issues, list each one and describe what needs fixing. If all pass,
confirm with "All shell scripts pass shellcheck."
