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

## Next

In no particular order:

- Localisation of the app
- Finder Sync extension, for right-clicking on a folder's background
- App Intents for Shortcuts
- More table formats
- Command-line tool

## Not planned for now

- **Cross-device sync, Google Drive and Dropbox APIs**: these need accounts and servers, which NeoPaste deliberately does not have. Save into an iCloud Drive folder or another synced folder instead.
- **AI features**: they would mean sending clipboard content off the Mac or shipping a large model, and neither fits a small local utility.
- **Windows and Linux**: NeoPaste is built on macOS frameworks, and a port would be a separate app.

Ideas are welcome. Open a [feature request](https://github.com/ArioMoniri/NeoPaste/issues/new?template=feature_request.yml).
