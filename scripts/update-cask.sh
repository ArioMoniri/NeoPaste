#!/bin/bash
#
# Set the version and sha256 in the Homebrew cask.
#
#   scripts/update-cask.sh <version> <sha256> [cask-file]

set -euo pipefail

if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
  echo "usage: $0 <version> <sha256> [cask-file]" >&2
  exit 64
fi

VERSION="${1#v}"
SHA256="$2"
CASK="${3:-$(cd "$(dirname "$0")/.." && pwd)/Casks/neopaste.rb}"

[ -f "$CASK" ] || { echo "error: $CASK not found" >&2; exit 1; }

if ! printf '%s' "$VERSION" | grep -Eq '^[0-9]+(\.[0-9]+)*$'; then
  echo "error: '$VERSION' is not a plain dotted version" >&2
  exit 1
fi
if ! printf '%s' "$SHA256" | grep -Eq '^[0-9a-f]{64}$'; then
  echo "error: '$SHA256' is not a lowercase sha256 hex digest" >&2
  exit 1
fi

VERSION="$VERSION" SHA256="$SHA256" perl -pi -e '
  s/^(\s*version\s+).*$/$1"$ENV{VERSION}"/;
  s/^(\s*sha256\s+).*$/$1"$ENV{SHA256}"/;
' "$CASK"

grep -q "version \"$VERSION\"" "$CASK" || { echo "error: version line not updated in $CASK" >&2; exit 1; }
grep -q "sha256 \"$SHA256\"" "$CASK" || { echo "error: sha256 line not updated in $CASK" >&2; exit 1; }

# The README's download button links straight to the DMG of the current release.
README="$(dirname "$CASK")/../README.md"
if [ -f "$README" ]; then
  VERSION="$VERSION" perl -pi -e '
    s{releases/download/v[0-9.]+/NeoPaste-[0-9.]+\.dmg}{releases/download/v$ENV{VERSION}/NeoPaste-$ENV{VERSION}.dmg}g;
  ' "$README"
fi

echo "Updated $CASK to $VERSION ($SHA256)"
