---
title: NeoPaste automation – save the clipboard to a file from Terminal, Shortcuts and URLs
description: Use the neopaste command (a pbpaste to file that also handles images), Shortcuts actions, neopaste:// URLs and Finder services to save the Mac clipboard as a file.
---

# Automation

NeoPaste can be driven without its menu in four ways. They all do the same thing as the matching menu item, and they start NeoPaste if it is not running.

| Way | Best for |
| --- | --- |
| [Shortcuts actions](#shortcuts-actions) | The Shortcuts app, Siri, Spotlight, Focus and other automations |
| [Command line](#command-line) | Terminal and shell scripts |
| [URLs](#urls) | Launchers such as Raycast and Alfred, and anything that can open a link |
| [Finder services](#finder-services) | Working on a folder or file you can see in Finder |

## Shortcuts actions

Open the Shortcuts app, add an action and search for NeoPaste.

| Action | What it does | Result |
| --- | --- | --- |
| Save Clipboard as a File | Saves the clipboard in the save folder. An optional Format, for example `png` or `md`. | The saved file, for the next action to use |
| Copy a File’s Contents | Puts the text, image or PDF inside a file on the clipboard | Nothing |
| Set Batch Mode | Turns Batch Mode on or off. **Into One Document** collects the run in one file; leave it empty to follow Settings | Nothing |

## Command line

The `neopaste` tool is inside the app at `NeoPaste.app/Contents/Resources/neopaste`.

- **Homebrew** links it for you when you install the cask.
- **Otherwise**, open Settings → Shortcuts and click **Copy Install Command**, then paste the command into Terminal. It links the tool into `/usr/local/bin`.

| Command | What it does |
| --- | --- |
| `neopaste save` | Saves the clipboard now |
| `neopaste save --format png` | Saves it in the given format |
| `neopaste save --to ~/Desktop` | Saves it into the given folder (DMG and Homebrew version) |
| `neopaste save --ask` | Shows the save panel |
| `… \| neopaste save -` | Puts standard input on the clipboard, then saves it |
| `neopaste append FILE` | Adds the clipboard to the end of a file. Without a file, adds to the last text file saved or added to. See [Appending](#appending) |
| `neopaste replace FILE` | Moves a file to the Trash and saves the clipboard in its place, under the same name. Without a file, replaces the last saved file |
| `neopaste copy FILE` | Puts the file's text, image or PDF on the clipboard |
| `neopaste batch on` / `off` | Turns Batch Mode on or off. Without a word, switches it |
| `neopaste batch on --document [FORMAT]` | Starts a run that collects every copy in one document: `rtfd`, `html`, `md` or `txt`. Without a format, the one chosen in Settings |
| `neopaste batch on --files` | Starts a run that saves each copy as its own file, whatever Settings say |
| `neopaste pause on` / `off` | Stops or resumes keeping copies. Without a word, switches |
| `neopaste review` | Opens Review and Edit |
| `neopaste settings` | Opens Settings |

```bash
git diff | neopaste save - --format txt --to ~/Desktop
```

```bash
screencapture -c -i && neopaste save --format png
```

## URLs

| URL | What it does |
| --- | --- |
| `neopaste://save` | Saves the clipboard now, in the default format |
| `neopaste://save?format=png` | Saves it in the given format |
| `neopaste://save?folder=/Users/me/Desktop` | Saves it into the given folder (DMG and Homebrew version) |
| `neopaste://save?ask=1` | Shows the save panel |
| `neopaste://append?path=/Users/me/notes.md` | Adds the clipboard to the end of the file. Without `path`, adds to the last text file saved or added to |
| `neopaste://replace?path=/Users/me/notes.md` | Moves the file to the Trash and saves the clipboard in its place. Without `path`, replaces the last saved file |
| `neopaste://copy?path=/Users/me/notes.txt` | Puts the file's contents on the clipboard. Without `path`, asks for a file |
| `neopaste://batch?on=1` | Turns Batch Mode on (`on=0` turns it off; without `on`, switches it) |
| `neopaste://batch?on=1&into=document&format=html` | Starts a run into one document. `into` is `files` or `document`; `format` is `rtfd`, `html`, `md` or `txt` and implies `into=document` |
| `neopaste://pause?on=1` | Stops keeping copies (`on=0` resumes; without `on`, switches) |
| `neopaste://review` | Opens Review and Edit |
| `neopaste://settings` | Opens Settings |

Query values must be percent-encoded: a space is `%20`. The command-line tool does this for you.

```bash
open "neopaste://save?format=md"
```

Keep the quotes in a shell, since `?` and `&` mean something to it. In Shortcuts the "Open URLs" action works too, and Raycast and Alfred can open these as quicklinks.

## Formats

`format` accepts any format that fits what is on the clipboard:

| The clipboard holds | Formats |
| --- | --- |
| An image | `png`, `jpg`, `heic`, `tiff`, `gif`, `bmp`, `pdf`, `ico`, `ocr` |
| Text | `txt`, `md`, `rtf`, `html`, `pdf` |
| Rich text | `rtf`, `txt`, `md`, `html`, `pdf`, `webarchive` |
| HTML | the text formats and `webarchive`; `md` converts it to Markdown |
| A table | `csv`, `json`, and the text formats |
| Something recognised | its own format: `json`, `svg`, `xml`, `webloc`, `ics`, `vcf`, or a code extension |
| Files | `copy` or `zip` for one file; `zip` or `folder` for several |

`ocr` saves the text found in a copied image as a `.txt` file. A format that does not fit the content is refused, and NeoPaste says so.

Files are saved to the same place, and with the same naming rules, as a save from the menu bar.

## Appending

Append adds to the end of a file in a way that suits it:

| The file | What is added |
| --- | --- |
| Text, Markdown, a log or code | The clipboard's text, after a blank line |
| CSV | The copied rows, one per line. A header row the file already starts with is left out, and rows copied from a spreadsheet are turned into CSV |
| RTF or RTFD | The copied text with its styling. An RTFD document also takes images |
| JSON, HTML, XML, SVG and anything that isn't text | Nothing: adding to the end would break the file, so NeoPaste refuses and says so |

Replace never loses the old file: it goes to the Trash first, so you can put it back from there.

The App Store version may only write where you have given it access. A file it has not been given before is shown in a panel first: choose it there, and NeoPaste remembers it for later.

## Finder services

| Right-click | Choose | What it does |
| --- | --- | --- |
| A folder | Services → Save Clipboard Here | Saves the clipboard into that folder |
| A text file, image or PDF | Services → Copy Contents to Clipboard | Puts what is inside the file on the clipboard |

If a service is missing, turn it on in System Settings → Keyboard → Keyboard Shortcuts → Services.
