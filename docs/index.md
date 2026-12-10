---
title: Save the clipboard as a file on Mac – NeoPaste
description: NeoPaste is a free menu-bar app for macOS 13 and later that saves your clipboard as a file with one shortcut. Paste text, code, screenshots, tables and links straight into .txt, .md, .png, .csv, .json, .pdf and more – a Mac alternative to PowerToys Advanced Paste and Paste Into File.
permalink: /
---

<p align="center"><img src="media/banner.svg" alt="NeoPaste – save your clipboard as a file" width="100%"></p>

# Save the clipboard as a file on Mac

NeoPaste saves whatever is on your Mac clipboard as a file with one shortcut. Copy anything, press **⌃⌥⌘V**, and it is written to your folder as `.txt`, `.md`, `.png`, `.csv`, `.json`, `.pdf` or whatever fits what you copied. No app to open, no save dialog: a small confirmation appears at the top of the screen, and a click shows the file in Finder.

<p align="center">
  <a href="https://github.com/ArioMoniri/NeoPaste/releases/latest"><img src="media/badges/download-dmg.svg" alt="Download the Mac DMG" height="80"></a>
  &nbsp;
  <a href="https://github.com/ArioMoniri/NeoPaste#-install"><img src="media/badges/homebrew.svg" alt="Install with Homebrew" height="80"></a>
</p>

`brew install --cask neopaste` · [Source on GitHub](https://github.com/ArioMoniri/NeoPaste)

Free, for macOS 13 Ventura to macOS 26 Tahoe, on Apple silicon and Intel.

![On a Mac, formatted text is saved as a file with a keyboard shortcut, a copied table is saved as JSON from the menu bar, then a screenshot is rotated in Review and Edit and saved as PNG](media/demo.gif)

## Paste the clipboard into a file: what you get

NeoPaste looks at what you copied and picks the file type. **Save As** in the menu bar lets you choose another one for a single save.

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

Files are named from a template you can change, like `Text_2026-12-06_17.12.12.txt`, and a save never overwrites an existing file.

## Save a screenshot from the clipboard as a PNG

macOS copies a screenshot to the clipboard when you add Control: **⌃⇧⌘4** for an area, **⌃⇧⌘3** for the whole screen. Press **⌃⌥⌘V** next and NeoPaste saves it as a `.png`. **Save As** offers JPEG, HEIC, TIFF, GIF, BMP, PDF or ICO, or the text in the image as a `.txt` file. **Review and Edit** lets you crop, rotate or resize it first.

## Review, append and replace

- **Review and Edit** shows the clipboard before it is saved: rotate, flip, crop or resize an image, edit text, then name the file and pick the format. You can also drag the clipboard out of the window as a file, into Finder or another app.
- **Append** adds the copied text to the end of a text file, and **Replace** writes the clipboard over a file. Both work on the file you saved last or on any file you pick. Replace moves the old version to the Trash first.
- **Copy a File’s Contents** does the reverse: it puts a file’s text, image or PDF on the clipboard.

## Save every copy with Batch Mode

Turn on Batch Mode and every copy is saved, each as its own file in a dated folder, or all of them in one document that grows as you copy: rich text with images, a web page, Markdown or plain text. It runs until you stop it; an automatic stop after a quiet period is optional.

## Work from the keyboard, Terminal or Shortcuts

The menu-bar icon can be turned off in Settings → General, and you work with the keyboard shortcuts alone. NeoPaste also has Shortcuts actions, `neopaste://` URLs, Finder right-click items (**Paste as File**, and **Add Clipboard to “file”** for text files and PDFs), Finder services and a `neopaste` command, a `pbpaste` to file that also handles images:

```bash
neopaste save --format md
git diff | neopaste save - --to ~/Desktop
screencapture -c -i && neopaste save --format png
```

Full reference: [Automation](AUTOMATION.md).

## Private by design

Clipboard content stays on your Mac. There is no account and no analytics. Recent copies are held in memory only, copies that password managers mark as secret are never kept or saved automatically, nor are copies that look like one-time codes, card numbers or keys, and you can list apps whose copies are ignored.

## NeoPaste vs pbpaste, PowerToys Advanced Paste, Paste Into File and clipboard-to-file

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

Right-click in a Finder window or on a folder and choose Paste as File, or press ⌃⌥⌘V to save into your save folder. The direct-download version can also save into the frontmost Finder window.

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

No. There is no account and no analytics. Recent copies are kept in memory only. Copies marked secret by password managers, and copies that look like one-time codes, card numbers or keys, are never kept or saved automatically.

### Which Macs does it run on?

macOS 13 Ventura through macOS 26 Tahoe, on Apple silicon and Intel.

[Automation reference](AUTOMATION.md) · [Privacy](https://github.com/ArioMoniri/NeoPaste/blob/main/PRIVACY.md) · [Changelog](https://github.com/ArioMoniri/NeoPaste/blob/main/CHANGELOG.md) · [Support](https://github.com/ArioMoniri/NeoPaste/blob/main/SUPPORT.md)
