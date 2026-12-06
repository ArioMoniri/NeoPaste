# Security policy

## Supported versions

Only the latest release is supported. Security fixes go into a new release, not into older ones.

## Reporting a vulnerability

Please report security problems privately, not in a public issue.

1. Go to the [Security tab](https://github.com/ArioMoniri/NeoPaste/security) of the repository.
2. Choose "Report a vulnerability" to open a private security advisory.
3. Describe the problem, how to reproduce it, the NeoPaste version and build (direct download, Mac App Store or Homebrew), and your macOS version.

NeoPaste is maintained by one person in his spare time. You can expect a first reply within a week. If the report is confirmed, I will work on a fix, keep you informed, and credit you in the release notes unless you prefer otherwise.

## Scope notes

A few facts about how NeoPaste works, to help you judge what counts as a problem:

- Clipboard content never leaves the Mac. It is processed locally and only written to the place you save it.
- The direct-download build contacts `api.github.com` only to check for updates. Before installing an update it verifies the download's checksum and code signature.
- The Mac App Store build makes no network requests.
- NeoPaste has no accounts, no analytics and no servers of its own.

Anything that breaks one of these statements is in scope. So is anything that lets clipboard content or a file path cause code to run, or a file to be written outside the folder the user chose.
