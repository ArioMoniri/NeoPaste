#!/bin/bash
#
# Print the CHANGELOG.md section for one version (without its heading).
#
#   scripts/changelog-section.sh <version> [changelog-file]
#
# Matches level-2 headings such as "## [1.5.0] - 2026-01-01", "## 1.5.0" or
# "## v1.5.0" and prints everything up to the next level-2 heading. Leading and
# trailing blank lines and "---" separators are dropped.
# Exits 1 (printing nothing) when the version has no section.

set -euo pipefail

if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then
  echo "usage: $0 <version> [changelog-file]" >&2
  exit 64
fi

VERSION="${1#v}"
CHANGELOG="${2:-$(cd "$(dirname "$0")/.." && pwd)/CHANGELOG.md}"

[ -f "$CHANGELOG" ] || { echo "error: $CHANGELOG not found" >&2; exit 1; }

awk -v version="$VERSION" '
  /^##[ \t]/ {
    if (found) { exit }
    heading = $0
    sub(/^##[ \t]+/, "", heading)
    sub(/^\[/, "", heading)
    sub(/^[vV]/, "", heading)
    # The version is the heading up to the first "]", space or tab.
    sub(/\].*$/, "", heading)
    sub(/[ \t].*$/, "", heading)
    if (heading == version) { found = 1 }
    next
  }
  found { lines[++count] = $0 }
  END {
    first = 1
    last = count
    while (first <= last && lines[first] ~ /^[ \t\r]*(---+)?[ \t\r]*$/) { first++ }
    while (last >= first && lines[last] ~ /^[ \t\r]*(---+)?[ \t\r]*$/) { last-- }
    for (i = first; i <= last; i++) { print lines[i] }
    if (!found || first > last) { exit 1 }
  }
' "$CHANGELOG"
