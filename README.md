<p align="center">
  <img src="docs/media/header.png" alt="NeoPaste – save the clipboard as a file on your Mac with one shortcut" width="100%">
</p>

<h1 align="center">NeoPaste: save the clipboard as a file on your Mac</h1>

<h3 align="center">Paste whatever you copied straight into a file on macOS with one shortcut: text, code, screenshots, tables, links and files.</h3>

<p align="center">
  <a href="https://github.com/ArioMoniri/NeoPaste/releases/download/v1.9.1/NeoPaste-1.9.1.dmg"><img src="docs/media/badges/download-dmg.svg" alt="Download the Mac DMG" height="48"></a>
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
  <img src="docs/media/demo.gif" alt="On a Mac, formatted text is saved as a file with a keyboard shortcut, a copied table is saved as JSON from the menu bar, then a screenshot is rotated in Review and Edit and saved as PNG" width="860">
</p>

<p align="center">
  <a href="docs/media/neopaste-launch.mp4">Watch the 37-second video</a>
</p>

<p align="center">
  <a href="#save-the-clipboard-as-a-file-on-mac">What it does</a> ·
  <a href="#install">Install</a> ·
  <a href="#how-to-paste-the-clipboard-into-a-file">Use</a> ·
  <a href="#settings">Settings</a> ·
  <a href="#automation-shortcuts-terminal-pbpaste-to-file-and-urls">Automation</a> ·
  <a href="#how-neopaste-compares">Compare</a> ·
  <a href="#faq">FAQ</a> ·
  <a href="#permissions-and-privacy">Privacy</a> ·
  <a href="#build-from-source">Build</a>
</p>

## Save the clipboard as a file on Mac

NeoPaste is a free menu-bar app for macOS 13 and later that saves the clipboard as a file. Copy anything, press **⌃⌥⌘V**, and NeoPaste writes it to your folder in the right format (a `.png` for a screenshot, `.csv` for a table, `.txt` or `.md` for text, `.json` for JSON, `.webloc` for a link) and shows a small confirmation at the top of the screen. No app to open, no save dialog. It does on a Mac what Paste Into File or the “paste as file” part of PowerToys Advanced Paste do on Windows, and it handles what `pbpaste > file` cannot: images, rich text and copied files.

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
    A["Copy anything<br/>⌘C"] --> B["Press ⌃⌥⌘V"]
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

[**Download NeoPaste 1.8.5 (DMG)**](https://github.com/ArioMoniri/NeoPaste/releases/download/v1.9.1/NeoPaste-1.9.1.dmg), open it, and drag NeoPaste onto Applications. The app is signed and notarized, and it updates itself from then on.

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
shasum -a 256 -c NeoPaste-1.8.5.dmg.sha256
```

```text
NeoPaste-1.8.5.dmg: OK
```

To confirm the app is signed and notarized:

```bash
spctl --assess --type open --context context:primary-signature -v NeoPaste-1.8.5.dmg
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

## How to paste the clipboard into a file

1. Copy anything.
2. Press **⌃⌥⌘V**. You can pick a different shortcut on first launch or in Settings. A shortcut you set in an earlier version is kept.
3. Click the confirmation to show the file in Finder.

You can also right-click a folder in Finder and choose Services → **Save Clipboard Here**.

Everything else is in the menu-bar menu:

| Menu item | What it does |
| --- | --- |
| Save Now | Save in the usual format. Hold **⌥** while choosing it to pick the place, **⇧** to review first. |
| Save As | Choose the format for this one save. For an image this includes the text in it, as a `.txt` file. |
| Review and Edit | Rotate, flip, crop or resize an image, edit text, then name the file and pick the format. You can also drag the clipboard out of the window as a file, into Finder or another app. |
| Append | Add the copied text to the end of a text file: the one you saved last, or any file you pick. |
| Replace | Write the clipboard over a file, keeping its name and place: the one you saved last, or any file you pick. The old version goes to the Trash, so you can get it back. |
| Copy a File’s Contents | The reverse of a save: put a file’s text, image or PDF on the clipboard. |
| Batch Mode | Save every copy automatically, each as its own file in a dated folder, or all of them into one document that grows as you copy. It runs until you stop it. **Start Batch Mode Into** picks the way for one run. Two shortcuts can be set: one that follows Settings and one that always collects into a document. |
| Pause | Stop adding copies to Recent Copies and stop Batch Mode saving, until you switch it back. |
| Recent Saves | Reopen something you saved. |

### Save a screenshot from the clipboard

macOS copies a screenshot to the clipboard when you add Control: **⌃⇧⌘4** for an area, **⌃⇧⌘3** for the whole screen. Press **⌃⌥⌘V** next and NeoPaste saves it as a `.png` in your folder. Use **Save As** to pick JPEG, HEIC, TIFF, GIF, BMP, PDF or ICO, or to save the text in the image as a `.txt` file. **Review and Edit** lets you crop, rotate or resize it first. From Terminal:

```bash
screencapture -c -i && neopaste save --format png
```

### Without the menu-bar icon

You can turn the icon off in Settings → General and work with the keyboard shortcuts alone. To get back to Settings, open NeoPaste again from Applications or Spotlight.

## Settings

| Setting | Options |
| --- | --- |
| Save folder | Downloads by default, or any folder you choose. Optionally the frontmost Finder window, or the folder selected in it (DMG version). |
| Subfolders | None, by date, or by type. |
| File names | A template built from `{type}`, `{date}`, `{time}`, `{n}` and `{text}` (the first words of copied text). |
| Images | Format, quality for JPEG and HEIC, and a maximum size. |
| Text | Plain text, Markdown, RTF, HTML or PDF; smart formats can be switched off. |
| After saving | Leave the clipboard, put the saved file on it, or clear it. Optionally open the file. |
| Batch Mode | A file per copy or one document (rich text with images, web page, Markdown or plain text); label copies with time and app; skip repeats; save everything or only text, images or files; ask for a folder. It runs until you stop it, or it can stop by itself after 10 minutes, 30 minutes or an hour without a copy. |
| Menu-bar icon | Always the same, or showing what is on the clipboard. It can be turned off (Settings → General). |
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

## Automation: Shortcuts, Terminal (pbpaste to file) and URLs

There are four ways to drive NeoPaste without the menu:

| Way | What you get |
| --- | --- |
| Shortcuts app | Three actions: **Save Clipboard as a File** (returns the file), **Copy a File’s Contents** and **Set Batch Mode** |
| Command line | The `neopaste` tool: `neopaste save`, `neopaste copy notes.txt`, `neopaste batch on --document html` |
| URLs | `neopaste://save`, `neopaste://replace`, `neopaste://copy`, `neopaste://batch`, `neopaste://pause` |
| Finder services | Right-click a folder → Services → **Save Clipboard Here**; a file → **Copy Contents to Clipboard** |

The `neopaste` command works like `pbpaste > file`, but it also saves images, rich text and copied files. It ships inside the app. Homebrew links it for you; otherwise Settings → Shortcuts → **Copy Install Command** gives you the one line to run.

```bash
neopaste save --format md
```

```bash
git diff | neopaste save - --to ~/Desktop
```

Full reference: [docs/AUTOMATION.md](docs/AUTOMATION.md).

## How NeoPaste compares

| | NeoPaste | `pbpaste > file` | Preview → New from Clipboard | PowerToys Advanced Paste | Paste Into File | clipboard-to-file (web) |
| --- | --- | --- | --- | --- | --- | --- |
| Platform | macOS 13+ | macOS (built in) | macOS (built in) | Windows | Windows | Browser |
| Text and code | Yes, file type picked from the content | Plain text (or RTF) | No | Yes (.txt, .html) | Yes | Yes |
| Images and screenshots | PNG, JPEG, HEIC, TIFF, GIF, BMP, PDF, ICO | No | Yes, then Save | Yes (.png) | Yes | Depends on the site |
| Tables, links, contacts, events | .csv or .json, .webloc, .vcf, .ics | No | No | No | CSV, URL | Depends on the site |
| Copied files | A copy, a .zip or a folder | No | No | No | Yes | No |
| Save with one key | Yes (⌃⌥⌘V), no dialog | With a script | No | From its paste menu | Yes | No |
| Save every copy automatically | Batch Mode | No | No | No | Batch mode | No |
| Append to or replace a file | Yes, any file you pick | `>>` and `>`, text only | No | No | Yes | No |
| Scriptable | Shortcuts, command line, URLs, Finder services | Yes | No | No | Command line | No |
| Content stays on your computer | Yes | Yes | Yes | Yes, except the optional AI paste | Yes | Depends on the site |
| Price and license | Free; source available (PolyForm Noncommercial) | Free | Free | Free, MIT | Free, MIT | Depends on the site |

On Windows, Paste Into File and PowerToys Advanced Paste are good choices. NeoPaste is for people who want that on a Mac.

## FAQ

### How do I save the clipboard as a file on a Mac?

Install NeoPaste, copy something, and press ⌃⌥⌘V. The clipboard is saved as a file in Downloads (or a folder you choose), named like `Text_2026-12-06_17.12.12.txt`. Without an app, `pbpaste > note.txt` in Terminal saves copied text, and Preview → File → New from Clipboard opens a copied image that you can then save.

### How do I paste into a file on a Mac, like Paste Into File on Windows?

Right-click a folder in Finder and choose Services → Save Clipboard Here, or press ⌃⌥⌘V to save into your save folder. The direct-download version can also save into the frontmost Finder window.

### Is there a PowerToys Advanced Paste alternative for Mac?

Yes: PowerToys is Windows-only, and NeoPaste covers its “paste as file” part on macOS. Text becomes .txt, .md, .rtf, .html or .pdf, an image becomes .png or another image format, and a table becomes .csv or .json. NeoPaste has no AI transforms.

### How do I use pbpaste to save to a file, including images?

`pbpaste > file.txt` only handles text, so use NeoPaste’s command-line tool: `neopaste save` writes whatever is on the clipboard, images included, and `neopaste save --format png` or `--format md` picks the type. `some-command | neopaste save -` puts standard input on the clipboard and then saves it.

### How do I save a screenshot from the clipboard on a Mac?

Take it with ⌃⇧⌘4 so it goes to the clipboard, then press ⌃⌥⌘V. It is saved as PNG unless you choose another format.

### Can I add the clipboard to a file I already have?

Yes. Append adds the copied text to the end of a text file, and Replace writes the clipboard over a file: the one you saved last, or any file you pick. Replace moves the old version to the Trash first.

### Can it save every copy automatically?

Yes. Batch Mode saves each copy as its own file in a dated folder, or collects all of them into one growing document (rich text with images, web page, Markdown or plain text). It runs until you stop it; an automatic stop after a quiet period is optional.

### Does my clipboard leave my Mac?

No. There is no account and no analytics. Recent copies are kept in memory only, and copies marked secret by password managers are never kept or saved automatically.

### Which Macs does it run on?

macOS 13 Ventura through macOS 26 Tahoe, on Apple silicon and Intel.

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
| Website | [ariomoniri.github.io/NeoPaste](https://ariomoniri.github.io/NeoPaste/) |

## License

Copyright © 2025–2026 Ariorad Moniri.

NeoPaste is licensed under the [PolyForm Noncommercial License 1.0.0](LICENSE): you may use, study and modify it for personal and other non-commercial purposes. Commercial use needs a separate license from the author. The name and logo are covered by [TRADEMARK.md](TRADEMARK.md).

NeoPaste uses [HotKey](https://github.com/soffes/HotKey) and [ZIPFoundation](https://github.com/weichsel/ZIPFoundation).

Made by [Ariorad Moniri](https://github.com/ArioMoniri). If NeoPaste is useful to you, you can [buy me a coffee](https://buymeacoffee.com/ariomoniri).
