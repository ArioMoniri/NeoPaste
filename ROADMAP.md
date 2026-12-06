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
- `neopaste://` URL scheme (see [docs/URL-SCHEME.md](docs/URL-SCHEME.md))
- Finder Services entry "Save Clipboard Here"
- Safer updater in the direct build, with checksum and signature verification
- Mac App Store build
- Homebrew cask
- Designed DMG

## Coming in the next release

Already on `main`:

- Review and Edit that edits: rotate, flip, crop and resize images; style rich text; clean up plain text; trim a list of copied files
- Menu-bar icon that can follow what is on the clipboard
- After saving: put the saved file on the clipboard, clear the clipboard, or open the file
- Text in an image saved as a `.txt` file, read on the Mac
- `{text}` in file-name templates: the first words of the copied text
- Batch Mode: ask for a folder when it starts, and save only text, only images or only files
- Finder saves that follow the selection
- New Settings layout and a taller DMG window

## Next

Roughly in this order. The list comes from comparing NeoPaste with tools that do the same job on macOS, Windows and Linux (PasteIntoFile, PowerToys Advanced Paste, Paste As File, Clipboard to File, Dolphin's "Paste Clipboard Contents").

- Copy a file's contents back to the clipboard (the reverse of a save)
- Replace the last saved file instead of making a new one
- HTML to Markdown, and CSV to JSON
- More formats: web archive, ICS calendar events, ICO
- Pause, and a list of apps whose copies are never kept
- Hold a modifier key to change one save (ask where, pick a format)
- Remember the last format used for each kind of content
- App Intents for Shortcuts
- Command-line tool
- Finder Sync extension, for right-clicking on a folder's background
- Localisation of the app

## Not planned for now

- **Cross-device sync, Google Drive and Dropbox APIs**: these need accounts and servers, which NeoPaste deliberately does not have. Save into an iCloud Drive folder or another synced folder instead.
- **AI features**: they would mean sending clipboard content off the Mac or shipping a large model, and neither fits a small local utility.
- **Windows and Linux**: NeoPaste is built on macOS frameworks, and a port would be a separate app.

Ideas are welcome. Open a [feature request](https://github.com/ArioMoniri/NeoPaste/issues/new?template=feature_request.yml).
