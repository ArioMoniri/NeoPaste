#!/bin/bash
#
# Run xcodebuild, keep the full log, and show readable output.
#
#   scripts/ci-xcodebuild.sh <log-name> <xcodebuild arguments...>
#
# The raw log goes to $XCODEBUILD_LOG_DIR/<log-name>.log (default: build/logs).
# Output is piped through xcbeautify when it is installed, otherwise printed
# as is. The exit status is xcodebuild's.
#
# On failure inside GitHub Actions the last 200 error lines (or, if none can be
# picked out, the last 200 log lines) are appended to the job summary so the
# failure is readable from the check-run page.

set -uo pipefail

if [ "$#" -lt 2 ]; then
  echo "usage: $0 <log-name> <xcodebuild arguments...>" >&2
  exit 64
fi

LOG_NAME="$1"
shift

LOG_DIR="${XCODEBUILD_LOG_DIR:-build/logs}"
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/$LOG_NAME.log"

echo "+ xcodebuild $*"

if command -v xcbeautify >/dev/null 2>&1; then
  if [ -n "${GITHUB_ACTIONS:-}" ] && xcbeautify --renderer github-actions </dev/null >/dev/null 2>&1; then
    xcodebuild "$@" 2>&1 | tee "$LOG_FILE" | xcbeautify --renderer github-actions
  else
    xcodebuild "$@" 2>&1 | tee "$LOG_FILE" | xcbeautify
  fi
else
  xcodebuild "$@" 2>&1 | tee "$LOG_FILE"
fi
STATUS="${PIPESTATUS[0]}"

if [ "$STATUS" -ne 0 ] && [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  ERRORS="$(grep -E '(error|fatal error):|\*\* [A-Z ]+ FAILED \*\*|^(Undefined symbols|ld: |Testing failed|The following build commands failed)|✘|recorded an issue|[Tt]est .* failed' "$LOG_FILE" | tail -n 200)"
  {
    echo "### xcodebuild failed: $LOG_NAME (exit $STATUS)"
    echo
    echo '```'
    if [ -n "$ERRORS" ]; then
      printf '%s\n' "$ERRORS"
    else
      tail -n 200 "$LOG_FILE"
    fi
    echo '```'
    echo
    echo "The full log is in the \`xcodebuild-logs\` artifact."
  } >> "$GITHUB_STEP_SUMMARY"
fi

exit "$STATUS"
