#!/bin/bash
#
# Select the newest stable Xcode installed on a GitHub-hosted macOS runner.
# (Runner images keep several versions as /Applications/Xcode_<version>.app.)

set -euo pipefail

XCODE_APP="$(
  ls -d /Applications/Xcode_*.app 2>/dev/null \
    | grep -Eiv 'beta|release_candidate|_rc' \
    | sort -V \
    | tail -n 1 || true
)"

if [ -n "$XCODE_APP" ]; then
  sudo xcode-select -s "$XCODE_APP/Contents/Developer"
else
  echo "No /Applications/Xcode_*.app found; keeping the current selection."
fi

xcode-select -p
xcodebuild -version
