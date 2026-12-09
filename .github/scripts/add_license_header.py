#!/usr/bin/env python3
"""Add or check the NeoPaste license header in Swift source files.

Usage:
    python3 .github/scripts/add_license_header.py           # add or replace headers
    python3 .github/scripts/add_license_header.py --check   # list files missing it, exit 1

Run it from the repository root. A file that already mentions
"PolyForm Noncommercial" near the top is left alone. An old Apache 2.0 header
block at the top of a file is replaced rather than stacked on.
"""

import sys
from pathlib import Path

LICENSE_HEADER = """//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//
"""

MARKER = "PolyForm Noncommercial"
OLD_MARKER = "Licensed under the Apache License"
SOURCE_DIRS = ("NeoPaste", "NeoPasteTests", "NeoPasteWidgets")
# The marker must appear near the top of the file to count as a header.
HEADER_WINDOW = 12


def swift_files(root: Path):
    for directory in SOURCE_DIRS:
        base = root / directory
        if base.is_dir():
            yield from sorted(base.rglob("*.swift"))


def has_header(text: str) -> bool:
    return MARKER in "\n".join(text.splitlines()[:HEADER_WINDOW])


def strip_old_header(text: str) -> str:
    """Remove a leading Apache 2.0 comment block, if there is one."""
    lines = text.splitlines(keepends=True)
    start = 0
    while start < len(lines) and not lines[start].strip():
        start += 1
    end = start
    while end < len(lines) and lines[end].lstrip().startswith("//"):
        end += 1
    block = lines[start:end]
    if not any(OLD_MARKER in line for line in block):
        return text
    # The Apache block ends at "limitations under the License." plus an
    # optional bare "//" line. Anything after that (for example Xcode's own
    # file comment) is kept.
    cut = end
    for index, line in enumerate(block):
        if "limitations under the License" in line:
            cut = start + index + 1
            if cut < end and lines[cut].strip() == "//":
                cut += 1
            break
    rest = lines[cut:]
    while rest and not rest[0].strip():
        rest.pop(0)
    return "".join(rest)


def add_header(text: str) -> str:
    return LICENSE_HEADER + "\n" + strip_old_header(text)


def main(argv) -> int:
    check_only = "--check" in argv
    root = Path.cwd()
    missing = []
    for path in swift_files(root):
        text = path.read_text(encoding="utf-8")
        if has_header(text):
            continue
        missing.append(path.relative_to(root))
        if not check_only:
            path.write_text(add_header(text), encoding="utf-8")

    if not missing:
        print("All Swift files have the license header.")
        return 0

    if check_only:
        print("These Swift files are missing the license header:\n")
        for path in missing:
            print(f"  {path}")
        print("\nEach file should start with these lines, followed by a blank line:\n")
        print(LICENSE_HEADER)
        print("To add it, run this from the repository root and commit the result:\n")
        print("  python3 .github/scripts/add_license_header.py")
        return 1

    for path in missing:
        print(f"Added license header to {path}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
