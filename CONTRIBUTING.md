# Contributing to NeoPaste

Thank you for considering contributing to NeoPaste. Bug reports, ideas, code and translations are all welcome. This page covers what you need to get started.

## Building

You need:

- a Mac running macOS 13 or later
- Xcode 16 or later

Then:

1. Fork the repository and clone your fork.
2. Open `NeoPaste.xcodeproj` in Xcode.
3. Select the `NeoPaste` scheme and run it (⌘R).

NeoPaste is a menu-bar app, so look for its icon in the menu bar after it launches.

There are two variants of the app. The direct-download build is the default. The Mac App Store variant builds with the `APPSTORE` compilation condition, which leaves out the updater and Finder automation. If your change touches code inside `#if APPSTORE` or `#if !APPSTORE`, check that both variants still build.

## Project layout

| Path | What is in it |
| --- | --- |
| `NeoPaste/App` | App entry point and app-level wiring (menu bar, lifecycle) |
| `NeoPaste/Core` | The logic: clipboard reading, formats, saving, settings, updates |
| `NeoPaste/UI` | Views and windows |
| `NeoPasteTests` | Unit tests |

## Running tests

In Xcode, press ⌘U with the `NeoPaste` scheme selected. From Terminal:

```bash
xcodebuild test -project NeoPaste.xcodeproj -scheme NeoPaste -destination 'platform=macOS'
```

Please add or update tests when you change anything in `NeoPaste/Core`.

## Coding conventions

- The app is SwiftUI with AppKit where SwiftUI falls short. Follow the style of the code around your change.
- No new permissions or entitlements without discussing them in an issue first. Asking for less is a feature of this app.
- No new network requests. The App Store build makes none, and the direct build only checks for updates.
- User-facing copy is in sentence case, without emoji.
- Respect Reduce Motion: animations need a reduced or static alternative when the system setting is on.
- Check new UI in light and dark appearance.
- New Swift files start with the license header. Run `python3 .github/scripts/add_license_header.py` from the repository root to add it; a check runs on every pull request.

## Branches and pull requests

1. Create a branch from `main`, for example `fix/zip-missing-files`.
2. Keep the change focused. Separate unrelated fixes into separate pull requests.
3. Add a line to `CHANGELOG.md` for anything a user would notice.
4. Open a pull request against `main` and fill in the template: what changed, the linked issue, how you tested it and on which macOS version, and screenshots for UI changes.

For larger changes, please open an issue first so we can agree on the approach before you spend time on it.

## Contributor License Agreement (CLA)

Contributors are prompted to sign the CLA through [CLA assistant](https://cla-assistant.io/) before their first contribution is accepted. By contributing to this project, you agree that:

1. Your contributions are governed by the terms of the CLA you signed via the CLA assistant.
2. You license your contributions to the author, Ariorad Moniri, so that they can be distributed as part of NeoPaste under the project's license.
3. You have the right to grant this license for your contributions.
4. You acknowledge that the trademarks of "NeoPaste" (including the name, logo, and branding) remain the exclusive property of Ariorad Moniri and cannot be used without explicit permission.

## What the license means for your contribution

From version 1.5.0, NeoPaste is under the [PolyForm Noncommercial License 1.0.0](LICENSE). It is a source-available license, not an open-source one: anyone may use and modify the code for non-commercial purposes, and commercial use needs the author's written permission. Your contribution is distributed under the same terms, and the CLA lets the author also grant those commercial permissions for the project as a whole. If that does not suit you, please do not submit code. [LICENSING.md](LICENSING.md) has a plain-language summary.

## Reporting bugs and suggesting ideas

- Bugs: use the [bug report form](https://github.com/ArioMoniri/NeoPaste/issues/new?template=bug_report.yml). Include your macOS version, NeoPaste version, which build you use, and steps to reproduce.
- Ideas: check [ROADMAP.md](ROADMAP.md), then use the [feature request form](https://github.com/ArioMoniri/NeoPaste/issues/new?template=feature_request.yml).
- Security problems: do not open a public issue. See [SECURITY.md](SECURITY.md).

## Translations

Translations are managed on Crowdin: <https://crowdin.com/project/neopaste>. The project currently covers the website. The app itself is not localised yet; that is on the roadmap.

## Community

Be respectful in all interactions and follow the [Code of Conduct](CODE_OF_CONDUCT.md).
