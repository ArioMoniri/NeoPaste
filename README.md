<p align="center">
  <img src="docs/media/header.png" alt="NeoPaste" width="100%">
</p>

<h3 align="center">Save whatever is on your clipboard as a file, with one shortcut.</h3>

<p align="center">
  <a href="https://github.com/ArioMoniri/NeoPaste/releases/download/v1.8.3/NeoPaste-1.8.3.dmg"><img src="docs/media/badges/download-dmg.svg" alt="Download the Mac DMG" height="48"></a>
  &nbsp;
  <a href="#mac-app-store"><img src="docs/media/badges/mac-app-store.svg" alt="Download on the Mac App Store" height="48"></a>
  &nbsp;
  <a href="#homebrew"><img src="docs/media/badges/homebrew.svg" alt="Install with Homebrew" height="48"></a>
</p>

<p align="center">
  <a href="https://github.com/ArioMoniri/NeoPaste/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/ArioMoniri/NeoPaste?label=latest&color=16a8a0"></a>
  <a href="https://github.com/ArioMoniri/NeoPaste/actions/workflows/build-check.yml"><img alt="Build" src="https://github.com/ArioMoniri/NeoPaste/actions/workflows/build-check.yml/badge.svg"></a>
  <img alt="macOS 13 or later" src="https://img.shields.io/badge/macOS-13%20Ventura%20or%20later-1c2430">
  <img alt="Apple silicon and Intel" src="https://img.shields.io/badge/Apple%20silicon%20%2B%20Intel-universal-1c2430">
</p>

<p align="center">
  <img src="docs/media/demo.gif" alt="Formatted text is saved as a file with Shift-Command-S, a copied table is saved as JSON from the menu bar, then an image is rotated in Review and Edit and saved" width="860">
</p>

<p align="center">
  <a href="docs/media/neopaste-launch.mp4">Watch the 37-second video</a>
</p>

<p align="center">
  <a href="#what-it-does">What it does</a> ·
  <a href="#install">Install</a> ·
  <a href="#use">Use</a> ·
  <a href="#settings">Settings</a> ·
  <a href="#automation">Automation</a> ·
  <a href="#permissions-and-privacy">Permissions and privacy</a> ·
  <a href="#build-from-source">Build</a>
</p>

## What it does

You copied something and you want it as a file. Normally that means opening an app, pasting, and going through a save dialog. With NeoPaste you press **⇧⌘S**: the file is written to your folder and a small confirmation appears at the top of the screen.

NeoPaste looks at what you copied and picks the file type:

| You copy | You get |
| --- | --- |
| Text | `.txt` (or `.md`, `.rtf`, `.html`, `.pdf`) |
| Rich text or a web page’s HTML | `.rtf` or `.html` (or Markdown, or a web archive) |
| Code | `.swift`, `.py`, `.js`, `.sh`, `.sql`, `.css`, `.c` |
| JSON, HTML, XML, SVG | `.json`, `.html`, `.xml`, `.svg` |
| A table | `.csv` (or JSON, one object per row) |
| A link, a calendar event, a contact | `.webloc`, `.ics`, `.vcf` |
| A screenshot or image | `.png` (or JPEG, HEIC, TIFF, GIF, BMP, PDF, ICO, or the text in it) |
| Files in Finder | A copy, a `.zip`, or a folder |

<details>
<summary><b>The same thing as a diagram</b></summary>

<br>

```mermaid
flowchart LR
    A["Copy anything<br/>⌘C"] --> B["Press ⇧⌘S"]
    B --> C{"What is it?"}
    C -->|text or code| D[".txt .md .py .swift …"]
    C -->|image| E[".png .jpg .heic .pdf …"]
    C -->|link| F[".webloc"]
    C -->|files| G["copy, .zip or folder"]
    D & E & F & G --> H["Saved in your folder<br/>confirmation on screen"]
```

</details>

## Install

Requires macOS 13 Ventura or later, on Apple silicon or Intel.

| Way | How | Updates |
| --- | --- | --- |
| [Download](#download) | Open the DMG, drag NeoPaste to Applications | In the app |
| [Homebrew](#homebrew) | `brew install --cask neopaste` | `brew upgrade` |
| [Mac App Store](#mac-app-store) | Waiting for Apple’s review | By the App Store |

### Download

[**Download NeoPaste 1.5.0 (DMG)**](https://github.com/ArioMoniri/NeoPaste/releases/download/v1.8.3/NeoPaste-1.8.3.dmg), open it, and drag NeoPaste onto Applications. The app is signed and notarized, and it updates itself from then on.

<details>
<summary><b>Which Macs it runs on</b> — macOS 13 to 26, Apple silicon and Intel</summary>

<br>

| Your Mac | What to download |
| --- | --- |
| macOS 13 Ventura, 14 Sonoma, 15 Sequoia, 26 Tahoe | The current release above. One download covers all of them. |
| Apple silicon or Intel | The same file. It is a universal app. |
| macOS 12 or earlier | Not supported. |

On macOS 26 the app uses Liquid Glass. On macOS 13–15 it uses the standard system look; the features are the same. Every version is kept on the [releases page](https://github.com/ArioMoniri/NeoPaste/releases).

</details>

<details>
<summary><b>Check the download</b> (optional)</summary>

<br>

Each release has a `.sha256` file next to the DMG. With both in the same folder:

```bash
shasum -a 256 -c NeoPaste-1.5.0.dmg.sha256
```

```text
NeoPaste-1.5.0.dmg: OK
```

To confirm the app is signed and notarized:

```bash
spctl --assess --type open --context context:primary-signature -v NeoPaste-1.5.0.dmg
```

</details>

### Homebrew

```bash
brew tap ariomoniri/neopaste https://github.com/ArioMoniri/NeoPaste
brew install --cask neopaste
```

To update or remove it later:

```bash
brew upgrade --cask neopaste
```

```bash
brew uninstall --cask neopaste
```

### Mac App Store

Waiting for Apple’s review; the button above will link to the store once it is approved. The store version is sandboxed and is updated by the App Store.

## Use

1. Copy anything.
2. Press **⇧⌘S**. You can pick a different shortcut on first launch or in Settings.
3. Click the confirmation to show the file in Finder.

Everything else is in the menu-bar menu:

| Menu item | What it does |
| --- | --- |
| Save Now | Save in the usual format. Hold **⌥** while choosing it to pick the place, **⇧** to review first. |
| Save As | Choose the format for this one save. For an image this includes the text in it, as a `.txt` file. |
| Review and Edit | Rotate, flip, crop or resize an image, edit text, then name the file and pick the format. |
| Append to last text file | Add the copied text to the file you saved before. |
| Replace last save | Write the clipboard over the file you saved last, keeping its name and place. |
| Copy a File’s Contents | The reverse of a save: put a file’s text, image or PDF on the clipboard. |
| Batch Mode | Save every copy automatically, each as its own file in a dated folder, or all of them into one document that grows as you copy. **Start Batch Mode Into** picks the way for one run. Two shortcuts can be set: one that follows Settings and one that always collects into a document. |
| Pause | Stop adding copies to Recent Copies and stop Batch Mode saving, until you switch it back. |
| Recent Saves | Reopen something you saved. |

## Settings

| Setting | Options |
| --- | --- |
| Save folder | Downloads by default, or any folder you choose. Optionally the frontmost Finder window, or the folder selected in it (DMG version). |
| Subfolders | None, by date, or by type. |
| File names | A template built from `{type}`, `{date}`, `{time}`, `{n}` and `{text}` (the first words of copied text). |
| Images | Format, quality for JPEG and HEIC, and a maximum size. |
| Text | Plain text, Markdown, RTF, HTML or PDF; smart formats can be switched off. |
| After saving | Leave the clipboard, put the saved file on it, or clear it. Optionally open the file. |
| Batch Mode | A file per copy or one document (rich text with images, web page, Markdown or plain text); label copies with time and app; skip repeats; save everything or only text, images or files; ask for a folder; stop after 10 min, 30 min, an hour or never. |
| Menu-bar icon | Always the same, or showing what is on the clipboard. |
| Formats | Optionally remember the format you picked last for images and for text. |
| Apps to ignore | Copies made in these apps are never kept or auto-saved (Settings → Privacy). |
| Language | English, French, German, Spanish and Turkish, following the language of your Mac. |

With the default template a save is named like this:

```text
Text_2026-12-06_17.12.12.txt
Image_2026-12-06_17.12.24.png
Link_2026-12-06_17.12.18.webloc
```

A save never overwrites an existing file.

## Automation

There are four ways to drive NeoPaste without the menu:

| Way | What you get |
| --- | --- |
| Shortcuts app | Three actions: **Save Clipboard as a File** (returns the file), **Copy a File’s Contents** and **Set Batch Mode** |
| Command line | The `neopaste` tool: `neopaste save`, `neopaste copy notes.txt`, `neopaste batch on --document html` |
| URLs | `neopaste://save`, `neopaste://replace`, `neopaste://copy`, `neopaste://batch`, `neopaste://pause` |
| Finder services | Right-click a folder → Services → **Save Clipboard Here**; a file → **Copy Contents to Clipboard** |

The command-line tool ships inside the app. Homebrew links it for you; otherwise Settings → Shortcuts → **Copy Install Command** gives you the one line to run.

```bash
neopaste save --format md
```

```bash
git diff | neopaste save - --to ~/Desktop
```

```bash
screencapture -c -i && neopaste save --format png
```

Full reference: [docs/AUTOMATION.md](docs/AUTOMATION.md).

## Permissions and privacy

None at first launch. NeoPaste asks once, at the moment you turn on a feature that needs it.

| Permission | When it is asked | Why |
| --- | --- | --- |
| Notifications | You turn on “Also post a notification” | A system banner when a file is saved. The built-in confirmation works without it. |
| Finder automation | You turn on “Save into the frontmost Finder window” (DMG version only) | To ask Finder which folder is open. |
| A folder | You choose a save folder other than Downloads | To write files there. |

It never asks for Accessibility or Full Disk Access.

What happens to your data:

- Clipboard content stays on your Mac. There is no account and no analytics.
- Recent copies are held in memory only and are gone when you quit.
- Copies that password managers mark as secret are never kept or auto-saved.
- NeoPaste goes online only to read release notes and help pages when you open them, to send a report you write, and (DMG version only) to check for updates, which you can turn off in Settings → About. None of these include clipboard content.
- If NeoPaste crashes, a short technical report is saved on your Mac, and the next launch asks whether to send it.

## Help, release notes and reports

Settings → About has everything in one place, inside the app: the notes for every release, the help pages (Help and Support, Privacy Policy, Security, Roadmap) and a form to report a problem or suggest a feature. They are read live from this repository, so they are always current, and the last copy is kept for when you're offline. A report from the app is filed here as an issue through a small relay service ([relay/](relay/)); if that can't be reached, it opens as an email instead.

Details: [PRIVACY.md](PRIVACY.md).

## Build from source

<details>
<summary>Requires Xcode 26 or later</summary>

<br>

```bash
git clone https://github.com/ArioMoniri/NeoPaste.git
```

```bash
cd NeoPaste && xcodebuild -project NeoPaste.xcodeproj -scheme NeoPaste -configuration Debug build
```

Run the unit tests:

```bash
xcodebuild test -project NeoPaste.xcodeproj -scheme NeoPaste -destination 'platform=macOS'
```

The same target builds two variants. The App Store one is sandboxed and has no updater:

```bash
xcodebuild -project NeoPaste.xcodeproj -scheme NeoPaste -configuration Release build \
  NEOPASTE_VARIANT_FLAGS=APPSTORE \
  NEOPASTE_ENTITLEMENTS=NeoPaste/NeoPasteAppStore.entitlements
```

How releases, the DMG and the App Store upload are produced: [packaging/README.md](packaging/README.md).

</details>

## Project

| | |
| --- | --- |
| Report a bug or ask for a feature | [New issue](https://github.com/ArioMoniri/NeoPaste/issues/new/choose) |
| What changed in each version | [CHANGELOG.md](CHANGELOG.md) |
| What may come next | [ROADMAP.md](ROADMAP.md) |
| Contributing | [CONTRIBUTING.md](CONTRIBUTING.md), [Code of Conduct](CODE_OF_CONDUCT.md) |
| Getting help | [SUPPORT.md](SUPPORT.md) |
| Reporting a vulnerability | [SECURITY.md](SECURITY.md) |
| Website | [neopaste.replit.app](https://neopaste.replit.app/) |

## License

Copyright © 2025–2026 Ariorad Moniri.

NeoPaste is licensed under the [PolyForm Noncommercial License 1.0.0](LICENSE): you may use, study and modify it for personal and other non-commercial purposes. Commercial use needs a separate license from the author. The name and logo are covered by [TRADEMARK.md](TRADEMARK.md).

NeoPaste uses [HotKey](https://github.com/soffes/HotKey) and [ZIPFoundation](https://github.com/weichsel/ZIPFoundation).

Made by [Ariorad Moniri](https://github.com/ArioMoniri). If NeoPaste is useful to you, you can [buy me a coffee](https://buymeacoffee.com/ariomoniri).
