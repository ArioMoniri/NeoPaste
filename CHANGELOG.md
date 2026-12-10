# Changelog

All notable changes to this project are documented here. The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [1.13.0] - 2026-12-10

### Added

- With a file selected in Finder, choose what saving does: save a new file next to it, or add the clipboard to it. It's in Settings → Location → When a file is selected, shown when Save into the frontmost Finder window is on. The two are always separate: the menu bar names the file and offers the other choice, and a new shortcut in Settings → Shortcuts does the other choice. When the clipboard can't go into the selected file, a new file is saved next to it and the message says so.
- Finder's right-click menu on a text, Markdown, CSV, RTF, code or PDF file has its own Add Clipboard to “file” item, separate from Paste as File. On a picture, Combine with Clipboard into a PDF makes a new PDF with both and leaves the picture as it is.
- Add to a PDF: a copied picture or PDF goes on as new pages. A picture and a copied one combine into a new PDF, and the menu's Append keeps adding pages to it, one copy at a time.

### Changed

- Settings has clearer panes: General, Saving, Location, Formats & Names, Batch Mode, Shortcuts, Privacy and About. Batch Mode has its own pane, everything about where files go is in Location, and Pause is in Privacy. Some labels are plainer, such as Subfolders, Image size and Stop after inactivity. Search and `neopaste://settings?tab=` links follow the new panes; old tab names still work.

## [1.12.1] - 2026-12-10

### Added

- The icon next to Paste as File in Finder's menu can follow what's on the clipboard, like the menu bar icon. Choose it in Settings → General.

### Fixed

- The Paste as File icon in Finder's menu is a thin grey glyph like Finder's own, sharp on Retina and other displays, in light and dark mode.

- Paste as File in Finder is in Settings → General, next to Open NeoPaste when I log in, as well as in the welcome window.
- The Paste as File switch keeps its knob while it turns on, and the welcome window's Back button no longer shows a stray focus ring.
- The welcome window's notification hint is no longer cut off.

## [1.12.0] - 2026-12-10

### Added

- Paste as File in Finder's right-click menu, in a window or on a folder. Turn it on with one switch in the welcome window or in Settings → Shortcuts, with no trip to System Settings. The App Store version opens System Settings to turn it on, and asks where to save, starting in that folder.

### Changed

- Haptic feedback in the direct-download version taps the trackpad itself, so you feel it after a save from a keyboard shortcut too, not only while a finger rests on the trackpad.

### Fixed

- Pop-up cards in Settings start below the window's close, minimise and zoom buttons, and open and close smoothly.

## [1.11.1] - 2026-12-10

### Added

- Haptic feedback, in Settings → General: a tap on a Force Touch trackpad after each save, a lighter one in Batch Mode and two when a save fails. You feel it while a finger rests on the trackpad. It's off by default and syncs through iCloud.

### Fixed

- Opening a setting from Settings search now scrolls to it even when it's far down a pane that hasn't been scrolled yet.
- The search field's focus ring no longer shows through pop-up cards in Settings.
- Saving from the Finder Services menu now plays the sound, as other saves do.

## [1.11.0] - 2026-12-09

### Added

- A NeoPaste widget for the desktop and Notification Center (macOS 14 and later). It shows whether NeoPaste is paused or in Batch Mode and what it saved last, and saves, pauses or starts Batch Mode with one click.
- Control Center and menu-bar controls on macOS 26: Save Clipboard, Review and Edit, Pause NeoPaste and Batch Mode.
- Widget and control buttons open NeoPaste if it isn't running, then do what you asked.
- Sync settings with iCloud, in Settings → General. Formats, file names, shortcuts, Batch Mode options, ignored apps and other choices stay the same on all your Macs; the save folder stays on each Mac. If iCloud already has different settings when you turn it on, NeoPaste asks which to keep.
- Choose where confirmations appear: at the notch, under the menu bar icon, top right or bottom centre, with a Preview button. Each slides in from its own edge, and Reduce Motion is respected.
- Search Settings from the sidebar (⌘F). It finds every setting in every pane, and the help pages, then jumps to the setting and highlights it.
- Siri and Shortcuts phrases in German, French, Spanish and Turkish.
- A privacy manifest for NeoPaste and its widget: no tracking and no data collected.

### Changed

- Clearer setting names: Image format, Text format, Image quality, What Batch Mode saves and Position on screen.

## [1.10.0] - 2026-12-09

### Added

- New Shortcuts actions: Add Clipboard to Last Text File, Replace Last Saved File, Pause or Resume NeoPaste and Review and Edit Clipboard. They use what is on the clipboard at that moment, even right after a Copy to Clipboard step, and stop the shortcut with a message when they can't do their job. Save Clipboard as a File has a Format menu with every format NeoPaste can save.
- Save, add, replace, pause, review and Batch Mode also show up in Spotlight and work with Siri (English phrases).
- A NeoPaste Focus filter: in System Settings → Focus, add it to a Focus and turn on Pause NeoPaste to stop keeping copies while that Focus is on. Ending the Focus never undoes a pause or resume you made yourself.
- Copies that look like a one-time code from Messages or Mail, a payment card number, an API key or a private key stay out of Recent Copies and Batch Mode. The menu still shows them and Save still works. Batch Mode says when it leaves one out. Turn it off in Settings → Privacy → Skip codes, keys and card numbers.
- Recent Saves has Share Last Save, to send the newest file with AirDrop, Mail, Messages and other services.

### Changed

- With Reduce Transparency on, floating panels and pop-up cards use a solid background on macOS 13 to 15. With Increase Contrast on, cards and panels get a stronger outline.
- Apps to ignore apply only to copies made on this Mac. A copy that arrives from an iPhone or iPad through Universal Clipboard is kept even if an ignored app is in front.

## [1.9.1] - 2026-12-09

### Changed

- Help and Support, Privacy Policy, Security, Roadmap, What's New and the report form now open as a card over Settings instead of a separate window. Settings dims behind it; press Esc, click the close button or click outside to go back. Opened from the menu bar with Settings closed, they still get a window of their own.
- Cards, code blocks and tables have a fine outline, so they stand apart from the background in light and dark appearance.

## [1.9.0] - 2026-12-09

### Added

- Append to or replace any file you choose, from the menu (Append to Other File…, Replace Other File…), `neopaste append FILE` / `neopaste replace FILE`, or neopaste:// links. Append suits the file: text gets a blank line, CSV gets new rows without repeating the header, and RTF keeps its styling. NeoPaste refuses JSON, HTML and XML rather than break them. Replace moves the old file to the Trash first, so you can always get it back.
- Drag the file icon in Review and Edit to a Finder window, the Desktop or another app to drop the clipboard there as a file.
- Settings → General has Batch Mode Start/Stop with a count, and a Pause switch.
- Recent Copies items say Save. Hold ⌥ to put a copy back on the clipboard instead.
- If an update fails to install, an Open Release Page button lets you download it yourself.

### Changed

- The default Save shortcut for new installs is ⌃⌥⌘V, so ⇧⌘S works again for Save As and Duplicate in other apps. Shortcuts you already set are kept. The recorder warns you when you pick a shortcut most apps use, such as ⌘S or ⌘P.
- Batch Mode runs until you stop it. If you set a time limit, any copy restarts it, and when it does stop you get a warning you can't miss.
- Batch Mode's start message says where it saves and what it saves, and says when it turned Pause off for you. Copies it skips get a short note, and the end-of-run summary counts copies that couldn't be saved.
- Batch Mode files no longer crowd out Recent Saves or take over Append and Replace. The run's folder or document is added once, when you stop.
- Pressing Save on something Batch Mode already saved says so instead of saving it twice.
- While Batch Mode runs, the menu shows one Stop Batch Mode (N saved) item, and the batch document opens as a read-only Quick Look preview.
- The menu bar icon stays visible while Batch Mode or Pause is on, even if you turned it off. It can't be turned off until a Save shortcut is set.
- Collecting into one document stays fast on long runs, and a picture or PDF copied in Finder goes into the document itself.
- Short comma-separated text such as an address is no longer saved as CSV, and a range copied from Numbers or Excel can be saved as CSV or JSON.
- A neopaste:// link that would change a file you name asks first, since any web page can open such a link.
- The welcome guide says where the menu bar icon is and mentions Batch Mode.

### Fixed

- Review and Edit no longer loses your edits. The window closes only after a save works, Save As opens as a sheet you can cancel, and closing with unsaved changes asks first. Crop starts with a frame already in place.
- Closing the welcome window no longer brings it back at every launch.
- Copy, paste and undo shortcuts work in every NeoPaste window.
- If your save folder goes missing, NeoPaste tells you once that it is saving to Downloads.
- VoiceOver reads out saves, errors and Batch Mode changes, says when NeoPaste is paused, and reads the update banner only once. Holding VoiceOver's ⌃⌥ keys no longer turns Save into Ask Where. Keyboard focus rings are back in the Settings sidebar and the About list.
- Save banners and notifications appear in your language.
- Quitting during Batch Mode ends the run cleanly.

## [1.8.5] - 2026-12-09

### Added

- Settings → General → Show NeoPaste in the menu bar. Turn it off to work with the keyboard shortcuts alone; the hidden-icon note doesn't appear then. Open NeoPaste again from Applications or Spotlight to get back to Settings.

## [1.8.4] - 2026-12-09

### Changed

- The Software Update window that opens by itself when an update is out now appears in front of other apps, on the screen and Space you're using. From macOS 14, an app in the background can't bring itself forward, so it could open behind your windows and go unseen.
- The update banner in Settings → About takes its colour from how far behind the latest release your copy is: green when up to date, then amber, red and purple. It's still a moving gradient, and its tones shimmer while the pointer is over it.
- Banner text that doesn't fit now scrolls in a loop instead of being cut off.

### Fixed

- The hidden-icon note now opens Thaw 2's settings. It used a link only Thaw 3 knows, so nothing happened. For Ice and Bartender, which can't be opened to their settings from outside, it says where to go: Layout in Thaw, Menu Bar Layout in Ice, Menu Bar Items in Bartender.

## [1.8.3] - 2026-12-08

### Added

- When a menu bar manager such as Thaw, Ice or Bartender keeps the NeoPaste icon hidden, NeoPaste says so and opens that app for you; with Thaw, straight to its layout editor, where one drag to Visible brings the icon back for good.

## [1.8.2] - 2026-12-07

### Changed

- Reports sent from Settings → About are now filed in the NeoPaste project directly, with no email or GitHub account needed.

## [1.8.1] - 2026-12-07

### Changed

- **Updates open by themselves.** When a new version is found, the Software Update window opens with its release notes and an Install and Relaunch button, instead of only a brief banner. It opens again at most once a day until you update. **Skip This Version** stops the reminders for that version.
- Reports that can't be filed directly open as an email to the developer.
- **Check Now** shows the check happening: the icon turns while NeoPaste asks for the latest version, then the result slides in and the seal pops. "Last checked now" reads "Checked just now".

### Added

- **Can't see the menu bar icon? Bring It Back** in Settings → General puts the icon back at the left of the menu-bar icons. Settings opens whenever you open NeoPaste again from Spotlight or Finder, even with the icon hidden.

## [1.8.0] - 2026-12-07

### Added

- **Release notes, help and reports inside the app.** Settings → About shows every release's notes, the help pages (Help and Support, Privacy Policy, Security, Roadmap) and a form to report a problem or suggest a feature. All of it is read live from the NeoPaste project on GitHub and shown in NeoPaste's own windows, and the last copy is kept for when you're offline. Links between these pages stay in the app.
- **Report a problem without leaving NeoPaste.** The form asks the same questions as the project's issue forms and fills in the NeoPaste and macOS versions. A report is filed for you; when that isn't possible, it opens as an email ready to send, or is copied to the clipboard.
- **Crash reports.** If NeoPaste quits unexpectedly, the next launch offers to send a short report: the version, the kind of crash and where in the code it happened, never what was on your clipboard. Reports stay on your Mac unless you choose to send them.

### Changed

- The Mac App Store version can now go online, only when you open release notes, a help page or the report form.

### Fixed

- NeoPaste could quit after you cancelled the open or save panel of **Copy a File's Contents**, **Save As** or a Batch Mode choice and then clicked the menu-bar icon.
- The menu-bar icon could stay hidden after a crash. It is now always shown at launch and keeps its place in the menu bar.

## [1.7.0] - 2026-12-07

### Added

- **Batch Mode can fill one document.** Instead of a file for each copy, a run can collect everything you copy, in order, in a single file that updates as you go: rich text with pictures in line (`.rtfd`, opens in TextEdit, Pages and Word), one self-contained web page (`.html`, pictures and PDFs inside), Markdown with its pictures in a folder beside it, or plain text. Settings → Saving → Batch Mode → Put copies in.
- Each copy in a batch document can be labelled with the time and the app it came from, for example “14:03:22 · Safari”.
- **Skip repeated copies**: copying the same thing twice in a row saves it once.
- **Turn off when idle**: Batch Mode stops after 10 minutes, 30 minutes, an hour, or never.
- **Start a run any way you like, on the spot**: the menu's **Start Batch Mode Into** lists a file for each copy and every document type, without changing Settings. A second global shortcut, **Batch Mode into one document**, starts and stops a one-document run (Settings → Shortcuts).
- While Batch Mode runs, the menu offers **Open Batch Document** or **Show Batch Folder**.
- Automation can choose for one run: `neopaste batch on --document html`, `neopaste://batch?on=1&into=document&format=md`, and an “Into One Document” option on the Set Batch Mode action in Shortcuts.

### Changed

- The end-of-run message names the document and how many items went into it.

## [1.6.1] - 2026-12-07

### Changed

- **Update window**: release notes are grouped by kind, each change on its own row, with a clear header and an “Install and Relaunch” button.
- **Updates are found sooner**: NeoPaste checks every time it opens, every few hours, and after the Mac wakes. A found update is announced again once a day until it is installed.
- The update banner names the first change and how many more there are, instead of cutting two lines short.
- **One choice for how a save is confirmed**: at the top of the screen, in Notification Center, both, or nowhere. Settings → General → Confirmation.

### Fixed

- After a restart, an update found earlier was forgotten for up to a day, so neither the banner nor the menu item appeared.
- In Settings, the close, minimise and zoom buttons sat on the edge of the sidebar instead of inside it.
- A focus ring was drawn around the selected sidebar item and the release-notes link.

## [1.6.0] - 2026-12-07

### Added

- **Copy a File’s Contents**: the reverse of a save. Puts a file’s text, image or PDF on the clipboard, from the menu, from Finder ▸ Services ▸ “Copy Contents to Clipboard”, or with `neopaste://copy`.
- HTML and rich text can be saved as Markdown, with headings, emphasis, links and lists kept. A copied table can be saved as JSON, one object per row.
- When an update is found, a banner names the new version and its first two changes; clicking it opens the full release notes.
- On Macs with a notch, the save confirmation grows out of the notch instead of sitting under the menu bar.
- Review and Edit can now really edit: rotate, flip, crop and resize images with undo; change rich text and keep its formatting (bold, italic, underline, size); clean up plain text (trim, sort, remove duplicate or empty lines); and remove items from a list of copied files.
- The menu-bar icon can follow the clipboard: a photo for an image, lines for text, a link, a document for files. Settings → General → “Menu bar icon shows”.
- Batch Mode can ask for a folder each time it starts. Settings → Saving → Batch Mode.
- With “Save into the frontmost Finder window” on, a selected folder is saved into, and a selected file or app is saved next to.
- After saving, NeoPaste can put the saved file on the clipboard, so ⌘V in Finder, Mail or a chat pastes the file itself. It can also clear the clipboard or open the file. Settings → Saving → After Saving.
- Save As → “Text in the Image” reads the text in a copied image and saves it as a `.txt` file. The image never leaves the Mac. Also available as `neopaste://save?format=ocr`.
- `{text}` in the file-name template: the first words of the copied text.
- Batch Mode can save only text, only images or only files.
- **Replace the last save**: writes the clipboard over the file you saved last, keeping its name and place.
- New formats: web archive for HTML and rich text, Windows icon (`.ico`) for images, and calendar events (`.ics`) and contact cards (`.vcf`) are recognised.
- **Pause** in the menu: while it is on, copies are not added to Recent Copies and Batch Mode saves nothing.
- **Apps to ignore** in Settings → Privacy: copies made while one of these apps is in front are never kept or auto-saved.
- Hold ⌥ while choosing Save Now or a format to pick where the file goes; hold ⇧ to review and edit first. A second shortcut, “Save and ask where”, can be set in Settings → Shortcuts.
- “Remember the format I chose last” in Settings → Saving.
- Actions for the Shortcuts app: Save Clipboard as a File, Copy a File’s Contents and Set Batch Mode.
- A `neopaste` command-line tool inside the app, linked automatically by Homebrew.
- `neopaste://save` accepts `folder=` and `ask=1`; new `neopaste://replace`, `neopaste://copy` and `neopaste://pause`.
- NeoPaste is available in French, German, Spanish and Turkish.

### Changed

- Settings has a larger window with the window buttons inside the sidebar panel, and each pane has a header that says what it holds.
- The update status in Settings → About is a colourful banner that reacts to the pointer.
- The demo GIF, the launch video and the App Store preview are a new Recordly recording with step captions.
- The disk image window is taller, so the shortcut line is no longer cut off when Finder shows its path bar and status bar.

## [1.5.0] - 2026-12-06

### Added

- Batch Mode: auto-save every copy into a dated folder.
- Save All for recent clipboard items.
- Review & Edit window before saving.
- Save HUD and optional notifications.
- Image compression, with quality and maximum size settings.
- Light, dark and system appearance.
- File-name templates and subfolders by date or type.
- Smart formats: links as `.webloc`, JSON, CSV, SVG, HTML, XML and Markdown.
- BMP, image to PDF and text to PDF.
- Append to the last text file.
- `neopaste://` URL scheme for scripts and Shortcuts (see `docs/AUTOMATION.md`).
- Finder Services entry "Save Clipboard Here".
- Mac App Store build.
- Homebrew cask.
- Designed DMG.

### Changed

- The license is now PolyForm Noncommercial 1.0.0. Versions 1.4.0 and earlier remain under Apache 2.0.
- Redesigned onboarding; permissions are asked only when a feature needs them.
- Redesigned Settings.

### Fixed

- Launch is no longer blocked by permission prompts, and NeoPaste no longer requests Accessibility.
- Launch no longer clears the clipboard.
- Only a single menu-bar icon is shown.
- The chosen save folder is honoured.
- Files copied in Finder are detected as files.
- ZIP archives contain every file.
- File names are unique, so nothing is overwritten silently.
- Retina screenshots keep their resolution.
- The default shortcut ⌘⇧S is registered correctly.

### Removed

- AppleScript-driven preview via Preview and TextEdit.
- Unused entitlements.
- The Sparkle appcast.

### Security

- File paths are no longer interpolated into shell or AppleScript strings.
- The updater in the direct build verifies the download's checksum and code signature before installing.

## [1.4.0] - 2025-01-16

### Added

- **Quick Preview Clipboard Mode**: Accessible from the menu bar, allowing users to preview clipboard content before pasting.
- **Edit Before Pasting**: Users can now edit text or images in the clipboard prior to pasting, providing greater flexibility.
- **Help Tab in Preferences**: Enhanced accessibility with links to GitHub resources directly within the app.
- **Updates Tab**: Automatically checks for new releases on GitHub and provides an option to update the app seamlessly.
- **Recent Files Section**: Easily access and open recent files from the menu bar.
- **Paste with Preview and Edit Functionality**: Review and modify content before saving it.
- **Settings Options for Saving**: Choose whether to use shortcuts or menu bar save buttons for direct saving or saving with a dialogue.
- **Permissions Tab in Settings**: Monitor and manage app permissions directly.

### Changed

- **Enhanced Preferences Page UI/UX**: Redesigned for better navigation and user experience, making it easier to access settings and features.
- **UI/UX Enhancements Across the App**: Provides a more intuitive and user-friendly interface.

### Fixed

- **Clipboard Content Capture Fix**: Resolved issue with clipboard not capturing new content.

## [1.3.0] - 2025-01-13

Version 1.2.0 was skipped to mark the significant leap of this version.

### Added

- Introduced **active Finder tab pasting**: Automatically paste clipboard contents into the currently active Finder tab.
- Added publishing support for **Homebrew** to simplify installation for macOS users.

### Changed

- Enhanced user interface and streamlined pasting operations for better usability.

## [1.1.0] - 2025-01-12

### Added

- View recent saved files via the menu bar icon for quicker access.

### Changed

- Enhanced security by requesting fewer system permissions.

### Fixed

- Fixed the fading-out issue of menu bar icon saving options.

## [1.0.0] - 2025-01-08

### Added

- Initial release of NeoPaste.
- Clipboard monitoring and detection.
- Multi-format content support (images, text, and code snippets).
- Instant file-saving functionality.
