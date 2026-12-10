<p align="center">
  <img src="docs/media/banner.svg" alt="NeoPaste – save the clipboard as a file on your Mac with one shortcut" width="100%">
</p>

<h1 align="center">📋➜📄 NeoPaste</h1>

<p align="center"><b>Save whatever you copied as a file on your Mac, with one shortcut.</b><br>
<sub>Text · code · screenshots · tables · links · files &nbsp;—&nbsp; free · private · macOS 13 to 26 · Apple silicon &amp; Intel</sub></p>

<p align="center">
  <a href="https://github.com/ArioMoniri/NeoPaste/releases/download/v1.12.1/NeoPaste-1.12.1.dmg"><img src="docs/media/badges/download-dmg.svg" alt="Download the Mac DMG" height="80"></a>
  &nbsp;&nbsp;
  <a href="#-install"><img src="docs/media/badges/mac-app-store.svg" alt="Download on the Mac App Store" height="80"></a>
  &nbsp;&nbsp;
  <a href="#-install"><img src="docs/media/badges/homebrew.svg" alt="Install with Homebrew" height="80"></a>
</p>

<p align="center">
  <a href="https://github.com/ArioMoniri/NeoPaste/releases"><img alt="Total downloads" height="39" src="https://img.shields.io/github/downloads/ArioMoniri/NeoPaste/total?label=total%20downloads&color=22c55e&logo=icloud&labelColor=1f2937&logoColor=white&style=flat"></a>
  &nbsp;&nbsp;
  <a href="https://github.com/ArioMoniri/NeoPaste/releases/latest"><img alt="Latest release" height="39" src="https://img.shields.io/github/v/release/ArioMoniri/NeoPaste?label=latest%20release&color=14b8a6&logo=git&labelColor=1f2937&logoColor=white&style=flat"></a>
  &nbsp;&nbsp;
  <a href="https://github.com/ArioMoniri/NeoPaste/stargazers"><img alt="GitHub stars" height="39" src="https://img.shields.io/github/stars/ArioMoniri/NeoPaste?label=github%20stars&color=eab308&logo=github&labelColor=1f2937&logoColor=white&style=flat"></a>
</p>

<p align="center">
  <a href="https://github.com/ArioMoniri/NeoPaste/actions/workflows/build-check.yml"><img alt="Build" height="38" src="https://img.shields.io/github/actions/workflow/status/ArioMoniri/NeoPaste/build-check.yml?label=build&logo=githubactions&labelColor=1f2937&logoColor=white&style=flat"></a>
  &nbsp;&nbsp;
  <a href="#-install"><img alt="Homebrew cask" height="38" src="https://img.shields.io/badge/brew-neopaste-f59e0b?logo=homebrew&labelColor=1f2937&logoColor=white&style=flat"></a>
  &nbsp;&nbsp;
  <img alt="macOS 13 or later, Apple silicon and Intel" height="38" src="https://img.shields.io/badge/macOS_13+-Apple_silicon_%7C_Intel-8b5cf6?logo=apple&labelColor=1f2937&logoColor=white&style=flat">
</p>

<p align="center">
  <img src="docs/media/demo.gif" alt="Formatted text saved as a file with a shortcut, a copied table saved as JSON from the menu bar, then a screenshot rotated in Review and Edit and saved as PNG" width="860"><br>
  <sub>🎬 <a href="docs/media/neopaste-launch.mp4">Watch the 37-second video</a></sub>
</p>

---

## ⚡ How it works

> **1.** Copy anything &nbsp; ➜ &nbsp; **2.** Press <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>⌘</kbd> <kbd>V</kbd> &nbsp; ➜ &nbsp; **3.** ✅ It's a file in your folder

NeoPaste picks the right file type for what you copied:

| You copy | You get |
| :-- | :-- |
| 📝 Text | `.txt` · `.md` · `.rtf` · `.html` · `.pdf` |
| 💻 Code | `.swift` · `.py` · `.js` · `.sh` · `.sql` · `.css` · `.c` |
| 🧾 JSON, HTML, XML, SVG | `.json` · `.html` · `.xml` · `.svg` |
| 📊 A table | `.csv` or `.json` |
| 🔗 A link, 📅 an event, 👤 a contact | `.webloc` · `.ics` · `.vcf` |
| 🖼️ A screenshot or image | `.png` · `.jpg` · `.heic` · `.tiff` · `.gif` · `.pdf` … or the text in it |
| 📁 Files from Finder | a copy · a `.zip` · a folder |

> [!TIP]
> 📸 **Screenshots:** press <kbd>⌃</kbd><kbd>⇧</kbd><kbd>⌘</kbd><kbd>4</kbd> (the Control key sends it to the clipboard), then <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>V</kbd>. Done: a `.png` in your folder.

## ✨ Highlights

| | |
| :-- | :-- |
| 🎯 **One shortcut, no dialog** | A small confirmation appears at the notch, under the icon or in a corner — you choose; click it to see the file in Finder. |
| ✏️ **Review and Edit** | Crop, rotate or resize an image, edit text, pick the name and format — or drag the clipboard out as a file. |
| ➕ **Append &amp; Replace** | Add to the end of any text, Markdown, CSV or RTF file, or replace a file (the old one goes to the Trash). |
| 📚 **Batch Mode** | Save every copy, one file each or all in one growing document, until you stop it. |
| ⌨️ **No menu bar needed** | Turn the icon off and work with shortcuts alone. |
| 🧩 **Widget &amp; Control Center** | A desktop widget, plus Control Center and menu-bar controls on macOS 26: save, pause or start Batch Mode in one click. |
| ☁️ **iCloud settings sync** | The same formats, names and shortcuts on all your Macs. Settings search (<kbd>⌘</kbd><kbd>F</kbd>) finds any option. |
| 🤖 **Automation** | Shortcuts, Spotlight and Siri actions, a Focus filter, a `neopaste` command, `neopaste://` links and Finder services. |
| 🔒 **Private** | Your clipboard never leaves your Mac. Codes, keys and card numbers are skipped. No account, no analytics. |
| 🌍 **5 languages** | English, Deutsch, Français, Español, Türkçe. |

## 📦 Install

| | How | Updates |
| :-- | :-- | :-- |
| 💿 **Download** | [**Latest DMG**](https://github.com/ArioMoniri/NeoPaste/releases/download/v1.12.1/NeoPaste-1.12.1.dmg) → drag to Applications. Signed &amp; notarized. | In the app |
| 🍺 **Homebrew** | `brew tap ariomoniri/neopaste https://github.com/ArioMoniri/NeoPaste`<br>`brew install --cask neopaste` | `brew upgrade --cask neopaste` |
| 🛍️ **Mac App Store** | Waiting for Apple's review. Sandboxed. | By the App Store |

<details>
<summary>🔐 <b>Check the download</b> (optional)</summary>

<br>

Each release has a `.sha256` file next to the DMG. With both in one folder:

```bash
shasum -a 256 -c NeoPaste-*.dmg.sha256
```

Confirm it is signed and notarized:

```bash
spctl --assess --type open --context context:primary-signature -v NeoPaste-*.dmg
```

</details>

## 🧭 Using it

<details>
<summary>🍔 <b>The menu</b> — Save Now, Save As, Review and Edit, Append, Replace, Batch Mode…</summary>

<br>

| Menu item | What it does |
| :-- | :-- |
| 💾 Save Now | Save in the usual format. Hold <kbd>⌥</kbd> to pick the place, <kbd>⇧</kbd> to review first. |
| 🎨 Save As | Pick the format for this save. For an image this includes the text in it. |
| ✏️ Review and Edit | Edit before saving, or drag the clipboard out as a file. |
| ➕ Append | Add the copied text to the end of the last text file, or any file you pick. |
| ♻️ Replace | Write the clipboard over a file, same name and place. The old one goes to the Trash. |
| 📋 Copy a File's Contents | The reverse: put a file's text, image or PDF on the clipboard. |
| 📚 Batch Mode | Save every copy until you stop it, as files in a dated folder or one document. |
| ⏸️ Pause | Stop keeping copies until you switch it back. |
| 🕘 Recent Saves | Reopen something you saved, or **Share Last Save** with AirDrop, Mail or Messages. |

Also: right-click in a Finder window or on a folder → **Paste as File** (turn it on in Settings → Location). On a text file or PDF, **Add Clipboard to “file”** adds to it instead.

</details>

<details>
<summary>⚙️ <b>Settings</b> — folder, file names, formats, Batch Mode, apps to ignore</summary>

<br>

| Setting | Options |
| :-- | :-- |
| 📂 Save folder | Downloads, any folder, or the frontmost Finder window (DMG version). Subfolders by date or type. |
| 🏷️ File names | A template from `{type}` `{date}` `{time}` `{n}` `{text}`, like `Text_2026-12-06_17.12.12.txt`. Never overwrites. |
| 🖼️ Images | Format, quality and a maximum size. |
| 📝 Text | Plain text, Markdown, RTF, HTML or PDF. |
| ✅ After saving | Leave the clipboard, put the file on it, or clear it. Optionally open the file. |
| 📚 Batch Mode | File per copy or one document, labels, skip repeats, filter by kind, optional auto-stop. |
| 🎛️ Menu bar icon | Fixed, showing what's on the clipboard, or off. |
| 🙈 Apps to ignore | Copies from these apps are never kept or saved. |
| 📍 Confirmations | At the notch, under the menu bar icon, top right, bottom centre, or as a notification. |
| 👆 Haptic feedback | A tap on the trackpad after each save, even from a keyboard shortcut; a lighter one in Batch Mode, two when a save fails. |
| ☁️ Sync | Keep settings the same on all your Macs through iCloud. The save folder stays per Mac. |

</details>

<details>
<summary>🤖 <b>Automation</b> — Shortcuts, Terminal (<code>pbpaste</code> to file), URLs</summary>

<br>

| Way | What you get |
| :-- | :-- |
| 🔀 Shortcuts, Spotlight &amp; Siri | Save, Add to Last Text File, Replace Last Save, Pause or Resume, Review and Edit, Copy a File's Contents, Set Batch Mode |
| 🌙 Focus | Add the NeoPaste filter to a Focus to pause it while that Focus is on |
| 🧩 Widget &amp; controls | Desktop widget; Control Center and menu-bar controls on macOS 26 |
| 🖥️ Terminal | `neopaste save`, `neopaste append notes.md`, `neopaste batch on --document html` |
| 🔗 URLs | `neopaste://save`, `append`, `replace`, `copy`, `batch`, `pause` |
| 🗂️ Finder | Right-click → **Paste as File**; Services → **Save Clipboard Here** / **Copy Contents to Clipboard** |

`neopaste` is `pbpaste > file` that also handles images, rich text and files:

```bash
screencapture -c -i && neopaste save --format png
git diff | neopaste save - --to ~/Desktop
```

📖 Full reference: [docs/AUTOMATION.md](docs/AUTOMATION.md)

</details>

<details>
<summary>🆚 <b>Compared with</b> pbpaste, Preview, PowerToys Advanced Paste, Paste Into File</summary>

<br>

| | NeoPaste | `pbpaste > file` | Preview → New from Clipboard | PowerToys Advanced Paste | Paste Into File |
| :-- | :-: | :-: | :-: | :-: | :-: |
| Platform | 🍎 macOS | 🍎 macOS | 🍎 macOS | 🪟 Windows | 🪟 Windows |
| Text and code | ✅ type picked for you | ✅ plain | ❌ | ✅ | ✅ |
| Images and screenshots | ✅ 8 formats | ❌ | ✅ then Save | ✅ .png | ✅ |
| Tables, links, contacts | ✅ | ❌ | ❌ | ❌ | ✅ some |
| Copied files | ✅ | ❌ | ❌ | ❌ | ✅ |
| One key, no dialog | ✅ | script | ❌ | ❌ | ✅ |
| Save every copy | ✅ Batch Mode | ❌ | ❌ | ❌ | ✅ |
| Append or replace a file | ✅ | text only | ❌ | ❌ | ✅ |
| Stays on your computer | ✅ | ✅ | ✅ | ✅ (except AI paste) | ✅ |

On Windows, Paste Into File and PowerToys are great. NeoPaste is that for the Mac.

</details>

<details>
<summary>❓ <b>FAQ</b></summary>

<br>

**How do I save the clipboard as a file on a Mac?**
Install NeoPaste, copy something, press <kbd>⌃⌥⌘V</kbd>. Without an app, `pbpaste > note.txt` saves copied text, and Preview → File → New from Clipboard opens a copied image.

**Is there a Paste Into File or PowerToys Advanced Paste for Mac?**
Yes, NeoPaste covers the "paste as a file" part on macOS. It has no AI transforms.

**How do I use pbpaste to save images too?**
`neopaste save` writes whatever is on the clipboard, images included; `--format png` or `--format md` picks the type.

**Can I add the clipboard to a file I already have?**
Yes: Append adds to the end of a text, Markdown, CSV or RTF file; Replace writes over a file and moves the old one to the Trash.

**Can it save every copy automatically?**
Yes, Batch Mode, until you stop it.

**Does my clipboard leave my Mac?**
No. No account, no analytics. Recent copies live in memory only, and copies password managers mark as secret are never kept.

**I can't see the menu bar icon.**
It may be off (Settings → General) or hidden by a menu bar manager such as Thaw, Ice or Bartender. Open NeoPaste again from Applications or Spotlight to reach Settings.

</details>

<details>
<summary>🔒 <b>Permissions and privacy</b></summary>

<br>

None at first launch. NeoPaste asks only when you turn on a feature that needs it: 🔔 notifications, 📂 a save folder, or 🗂️ Finder automation (DMG version, to save into the open Finder window). It never asks for Accessibility or Full Disk Access.

It goes online only to read release notes and help pages, to send a report you write, to sync settings through your iCloud if you turn that on, and (DMG version) to check for updates. None of that includes clipboard content. Details: [PRIVACY.md](PRIVACY.md).

</details>

<details>
<summary>🛠️ <b>Build from source</b></summary>

<br>

Requires Xcode 26 or later.

```bash
git clone https://github.com/ArioMoniri/NeoPaste.git && cd NeoPaste
xcodebuild -project NeoPaste.xcodeproj -scheme NeoPaste -configuration Debug build
xcodebuild test -project NeoPaste.xcodeproj -scheme NeoPaste -destination 'platform=macOS'
```

The App Store variant: add `NEOPASTE_VARIANT_FLAGS=APPSTORE NEOPASTE_ENTITLEMENTS=NeoPaste/NeoPasteAppStore.entitlements`. Releases: [packaging/README.md](packaging/README.md).

</details>

## 🤝 Project

🐞 [Report a bug or ask for a feature](https://github.com/ArioMoniri/NeoPaste/issues/new/choose) · 📜 [Changelog](CHANGELOG.md) · 🗺️ [Roadmap](ROADMAP.md) · 🙌 [Contributing](CONTRIBUTING.md) · 💬 [Support](SUPPORT.md) · 🛡️ [Security](SECURITY.md) · 🌐 [Website](https://ariomoniri.github.io/NeoPaste/)

<sub>Copyright © 2025–2026 Ariorad Moniri · [PolyForm Noncommercial 1.0.0](LICENSE): free for personal and non-commercial use; commercial use needs a license ([in plain words](LICENSING.md)) · Name and logo: [TRADEMARK.md](TRADEMARK.md) · Uses [HotKey](https://github.com/soffes/HotKey) and [ZIPFoundation](https://github.com/weichsel/ZIPFoundation).</sub>

<p align="center">Made with 💚 by <a href="https://github.com/ArioMoniri">Ariorad Moniri</a> · <a href="https://buymeacoffee.com/ariomoniri">☕ Buy me a coffee</a></p>
