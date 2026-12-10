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
| Save Clipboard as a File | Saves the clipboard in the save folder. **Format** is a menu of every format NeoPaste knows ([Formats](#formats)); leave it empty for the usual one. A format that doesn't fit the clipboard makes the action fail. | The saved file, for the next action to use |
| Add Clipboard to Last Text File | Adds the clipboard to the end of the last text file saved or added to, as the menu's Append does | Nothing |
| Replace Last Saved File | Moves the last saved file to the Trash and saves the clipboard in its place, under the same name | Nothing |
| Copy a File’s Contents | Puts the text, image or PDF inside a file on the clipboard | Nothing |
| Set Batch Mode | Turns Batch Mode on or off. **Into One Document** collects the run in one file; leave it empty to follow Settings | Nothing |
| Pause or Resume NeoPaste | Pauses or resumes keeping copies (Recent Copies and Batch Mode) | Nothing |
| Review and Edit Clipboard | Opens the clipboard in Review and Edit | Nothing |

Each action reads the clipboard the moment it runs, so a **Copy to Clipboard** step just before it is picked up. When an action can't do its job (the clipboard is empty, there is no file to add to or replace, the clipboard doesn't fit the file, or the file can't be written), it fails with a message, so the shortcut stops instead of carrying on as if it had worked.

All of them except Copy a File’s Contents also show up in Spotlight and can be run with Siri, with phrases such as "Save the clipboard with NeoPaste", "Pause NeoPaste" and "Replace my last save with NeoPaste". The Siri phrases work in English, German, French, Spanish and Turkish.

### Focus filter

NeoPaste can pause itself while a Focus is on, for example during a screen share. Open System Settings → Focus, pick a Focus, click **Add Filter**, choose NeoPaste and turn on **Pause NeoPaste**. When the Focus ends, NeoPaste resumes, unless you paused or resumed it yourself in the meantime: then your choice stays.

### Widget and Control Center

On macOS 14 and later, add the NeoPaste widget from the desktop's **Edit Widgets** menu or from Notification Center. It shows whether NeoPaste is paused or in Batch Mode and what it saved last, with buttons to save, pause and start Batch Mode. On macOS 26, Control Center and the menu bar also offer NeoPaste controls: Save Clipboard, Review and Edit, Pause NeoPaste and Batch Mode. If NeoPaste isn't running, a button opens it and then does what you asked.

The widget sends its commands to NeoPaste as local system notifications. Like `neopaste://` links, any app on your Mac could send the same ones; they can only do what the menu does.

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
| `neopaste://settings` | Opens Settings. `?tab=` picks a pane: `general`, `saving`, `location`, `formats`, `batch`, `shortcuts`, `privacy` or `about` |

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

## Finder

Right-click in a Finder window, on a folder or on a file, and choose **Paste as File** to save the clipboard there as a new file. Turn it on with the switch in the welcome window or in Settings → Location → Paste as File in Finder. The App Store version can't switch it on by itself: its Turn On… button opens System Settings → General → Login Items & Extensions, where you switch on NeoPaste under Finder. It asks where to save, starting in that folder.

On a single text, Markdown, CSV, RTF, code or PDF file, a separate **Add Clipboard to “file”** item adds the clipboard to that file instead: text at the end, or a copied picture or PDF as new pages of a PDF. On a picture, **Combine with Clipboard into a PDF** makes a new PDF next to it with the picture and the clipboard, and leaves the picture as it is. These two are in the direct-download version only.

### A file selected in Finder

With **Save into the frontmost Finder window** on (Settings → Location, direct-download version), **When a file is selected** decides what saving does when one file is selected in Finder: **Save a new file next to it** (the default) or **Add the clipboard to it**. The other choice is always at hand: with Finder in front, the menu bar names the selected file, such as Add to “notes.txt” or Save New File Next to “notes.txt”, and you can record a shortcut for it in Settings → Shortcuts. When the clipboard can't go into the selected file, such as a picture onto a .txt file, a new file is saved next to it and the message says so.

### Finder services

| Right-click | Choose | What it does |
| --- | --- | --- |
| A folder | Services → Save Clipboard Here | Saves the clipboard into that folder |
| A text file, image or PDF | Services → Copy Contents to Clipboard | Puts what is inside the file on the clipboard |

If a service is missing, turn it on in System Settings → Keyboard → Keyboard Shortcuts → Services.
