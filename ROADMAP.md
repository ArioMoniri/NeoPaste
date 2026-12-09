# Roadmap

This is where NeoPaste stands and where it is likely to go. It is maintained by one person, so nothing under "Next" has a promised date.

## Shipped in 1.5.0

- Redesigned onboarding, with permissions asked only when a feature needs them
- Redesigned Settings
- Save HUD and optional notifications
- Batch Mode: auto-save every copy into a dated folder
- Save All for recent clipboard items
- Review & Edit window before saving
- Image compression (quality and maximum size)
- Light, dark and system appearance
- File-name templates and subfolders by date or type
- Smart formats: links as `.webloc`, JSON, CSV, SVG, HTML, XML and Markdown
- BMP, image to PDF and text to PDF
- Append to the last text file
- `neopaste://` URL scheme (see [docs/AUTOMATION.md](docs/AUTOMATION.md))
- Finder Services entry "Save Clipboard Here"
- Safer updater in the direct build, with checksum and signature verification
- Mac App Store build
- Homebrew cask
- Designed DMG

## Shipped in 1.6.0

- Review and Edit that edits: rotate, flip, crop and resize images; style rich text; clean up plain text; trim a list of copied files
- Menu-bar icon that can follow what is on the clipboard
- After saving: put the saved file on the clipboard, clear the clipboard, or open the file
- Text in an image saved as a `.txt` file, read on the Mac
- `{text}` in file-name templates: the first words of the copied text
- Batch Mode: ask for a folder when it starts, and save only text, only images or only files
- Finder saves that follow the selection
- New Settings layout and a taller DMG window
- Copy a file's contents back to the clipboard (the reverse of a save)
- Replace the last saved file instead of making a new one
- HTML and rich text to Markdown, and tables to JSON
- More formats: web archive, calendar events, contact cards, Windows icons
- Pause, and a list of apps whose copies are never kept
- Hold a modifier key to change one save (ask where, review first)
- Remember the last format used for each kind of content
- Actions for the Shortcuts app
- Command-line tool
- French, German, Spanish and Turkish

## Shipped in 1.7.0

- Batch Mode into one document: rich text with images, a self-contained web page, Markdown or plain text, updated after every copy
- Labels with the time and source app, skipping repeated copies, and a choice of idle timeout
- Batch options from the command line, URLs and Shortcuts

## Shipped in 1.8.0

- Release notes, help pages and a report form inside the app, read live from this repository
- Crash reports, written on the Mac and sent only if you agree

## Shipped in 1.9 to 1.11

- Append to or replace any file, and drag the clipboard out of Review and Edit as a file
- Help pages and release notes as cards inside Settings
- More Shortcuts actions, Spotlight and Siri phrases in five languages, and a Focus filter that pauses NeoPaste
- One-time codes, card numbers and keys kept out of Recent Copies and Batch Mode
- Share Last Save
- A desktop widget, and Control Center and menu-bar controls on macOS 26
- Settings sync with iCloud
- A choice of where confirmations appear, and Settings search
- A privacy manifest

## Next

Nothing is queued. The list that was here came from comparing NeoPaste with tools that do the same job on macOS, Windows and Linux (PasteIntoFile, PowerToys Advanced Paste, Paste As File, Clipboard to File, Dolphin's "Paste Clipboard Contents"), and all but one item on it is now built. New ideas go through [feature requests](https://github.com/ArioMoniri/NeoPaste/issues/new?template=feature_request.yml).

Open for help:

- **More languages, and corrections to the four translations.** They live in `packaging/translations.txt`, one block per sentence. A fluent speaker's review is welcome.

## Not planned for now

- **Finder Sync extension** (a menu item when right-clicking a folder's background): it is a second, sandboxed program inside the app that needs its own signing in both the direct and the App Store build, and it cannot write outside the folders the user has granted. "Save into the frontmost Finder window" and the Finder service on a folder already cover the same job without it.
- **Syncing saved files, Google Drive and Dropbox APIs**: these need accounts and servers, which NeoPaste deliberately does not have. Settings already sync through your own iCloud; for files, save into an iCloud Drive folder or another synced folder.
- **AI features**: they would mean sending clipboard content off the Mac or shipping a large model, and neither fits a small local utility.
- **Windows and Linux**: NeoPaste is built on macOS frameworks, and a port would be a separate app.

Ideas are welcome. Open a [feature request](https://github.com/ArioMoniri/NeoPaste/issues/new?template=feature_request.yml).
