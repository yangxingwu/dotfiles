#!/usr/bin/env python3
"""Fail if any code line exceeds 100 characters."""

from pathlib import Path

LIMIT = 100
PATTERNS = (
    "install.sh",
    "uninstall.sh",
    "bootstrap-*.sh",
    "lib/*.sh",
    "modules/*.sh",
    "tests/*.sh",
    "tests/*.py",
    ".github/workflows/*.yml",
    "tests/Dockerfile*",
)


def main() -> int:
    root = Path(".")
    violations = []
    for pattern in PATTERNS:
        for path in sorted(root.glob(pattern)):
            if not path.is_file():
                continue
            text = path.read_text(encoding="utf-8")
            for number, line in enumerate(text.splitlines(), 1):
                width = len(line)
                if width > LIMIT:
                    violations.append(f"{path}:{number}:{width}")

    if violations:
        print("Lines longer than 100 characters:")
        print("\n".join(violations))
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
