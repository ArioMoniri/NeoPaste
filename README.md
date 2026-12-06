<p align="center">
  <img src="docs/media/header.png" alt="NeoPaste — save your clipboard as a file" width="100%">
</p>

<p align="center">
  <a href="https://github.com/ArioMoniri/NeoPaste/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/ArioMoniri/NeoPaste?label=release&color=16a8a0"></a>
  <a href="https://github.com/ArioMoniri/NeoPaste/actions/workflows/build-check.yml"><img alt="Build" src="https://github.com/ArioMoniri/NeoPaste/actions/workflows/build-check.yml/badge.svg"></a>
  <img alt="macOS 13 or later" src="https://img.shields.io/badge/macOS-13%2B-1c2430">
  <a href="LICENSE"><img alt="License: PolyForm Noncommercial 1.0.0" src="https://img.shields.io/badge/license-PolyForm%20Noncommercial-1c2430"></a>
</p>

NeoPaste is a small menu-bar app for macOS. Copy something — text, code, a screenshot, a link, files — press **⇧⌘S**, and it is saved as a file in the folder you chose. No window to open and no dialog to click through, unless you want one.

<p align="center">
  <img src="docs/media/flow.svg" alt="Copy anything, press Shift-Command-S, and it becomes a file" width="760">
</p>

<p align="center">
  <img src="docs/media/demo.gif" alt="NeoPaste saving text, a link and a screenshot with one shortcut" width="860">
</p>

<p align="center">
  <a href="docs/media/neopaste-launch.mp4">Watch the 26-second launch video</a>
</p>

## Install

| | |
| --- | --- |
| **Download** | Get `NeoPaste-<version>.dmg` from the [latest release](https://github.com/ArioMoniri/NeoPaste/releases/latest), open it, and drag NeoPaste onto Applications. |
| **Homebrew** | `brew tap ariomoniri/neopaste https://github.com/ArioMoniri/NeoPaste` then `brew install --cask neopaste` |
| **Mac App Store** | In preparation. The link will be added here once the app is approved. |

NeoPaste needs macOS 13 Ventura or later and runs on Apple silicon and Intel Macs. On macOS 26 it uses Liquid Glass; on earlier versions it uses the standard system materials.

Each release also ships a `.sha256` file. To check a download:

```bash
shasum -a 256 -c NeoPaste-1.5.0.dmg.sha256
```

## Use

1. Copy anything.
2. Press **⇧⌘S** (you can change the shortcut on first launch or in Settings).
3. A small confirmation appears under the menu bar. Click it to show the file in Finder.

Everything else is in the menu-bar icon: save in a specific format, review and edit before saving, append to the last text file, or reopen something you saved.

## What it does

- **Understands what you copied.** Links become `.webloc`, tables become `.csv`, JSON, SVG, HTML, XML and Markdown get their own extension, and code snippets are saved as `.swift`, `.py`, `.js`, `.sh`, `.sql`, `.css` or `.c`.
- **Images your way.** PNG, JPEG, HEIC, TIFF, GIF, BMP or PDF, with a quality setting and an optional maximum size.
- **Files too.** Copied files are saved as a copy, a ZIP archive or a folder.
- **Batch Mode.** Switch it on and every copy is saved automatically into one dated folder. It switches itself off after ten idle minutes.
- **Review before saving.** Check or edit the text, name the file and pick the format first.
- **Tidy by default.** File-name templates (`{type} {date} {time} {n}`), subfolders by date or type, and saves never overwrite an existing file.
- **Automation.** A `neopaste://` URL scheme ([docs](docs/URL-SCHEME.md)) and a Finder Services entry, “Save Clipboard Here”.

## Permissions and privacy

NeoPaste asks for nothing at first launch. It asks once, in place, when you switch on a feature that needs it:

| Permission | Asked when | Used for |
| --- | --- | --- |
| Notifications | You turn on “Also post a notification” | A banner when a file is saved. The built-in confirmation works without it. |
| Finder automation | You turn on “Save into the frontmost Finder window” (direct download only) | Asking Finder which folder is open. |
| A folder | You choose a save folder | Writing files there. Downloads works out of the box. |

It never needs Accessibility or Full Disk Access.

Clipboard content stays on your Mac. There is no account and no analytics. Recent copies are kept in memory only and forgotten when you quit, and copies that password managers mark as secret are never kept or auto-saved. The direct-download build makes one kind of network request: the update check to GitHub, which you can turn off in Settings → About. The Mac App Store build makes none. Details are in [PRIVACY.md](PRIVACY.md).

## Build from source

You need Xcode 26 or later (the project uses the macOS 26 SDK and deploys back to macOS 13).

```bash
git clone https://github.com/ArioMoniri/NeoPaste.git
```

```bash
cd NeoPaste && xcodebuild -project NeoPaste.xcodeproj -scheme NeoPaste -configuration Debug build
```

The same target builds two variants; the Mac App Store one is sandboxed and has no updater. See [packaging/README.md](packaging/README.md) for how releases, the DMG and the App Store upload are produced.

## Project

- [Roadmap](ROADMAP.md) — what shipped and what may come next
- [Changelog](CHANGELOG.md)
- [Contributing](CONTRIBUTING.md) and the [Code of Conduct](CODE_OF_CONDUCT.md)
- [Support](SUPPORT.md) — how to get help or [report a problem](https://github.com/ArioMoniri/NeoPaste/issues/new/choose)
- [Security policy](SECURITY.md)
- [Website](https://neopaste.replit.app/)

## License

NeoPaste is free for personal and other non-commercial use under the [PolyForm Noncommercial License 1.0.0](LICENSE). Commercial use is not permitted; for a commercial license, contact the author. The name and logo are covered by [TRADEMARK.md](TRADEMARK.md).

## Author

Made by [Ario Moniri](https://github.com/ArioMoniri). If NeoPaste is useful to you, you can [buy me a coffee](https://buymeacoffee.com/ariomoniri).

NeoPaste uses [HotKey](https://github.com/soffes/HotKey) and [ZIPFoundation](https://github.com/weichsel/ZIPFoundation).
