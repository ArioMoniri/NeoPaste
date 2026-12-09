# Privacy policy for NeoPaste

**Effective date:** 2026-12-09

NeoPaste does not collect, store or share any personal information. There are no accounts, no analytics and no tracking. The only things that ever leave your Mac are a report or crash report you choose to send, and your settings if you turn on iCloud sync, described below.

## Clipboard content

- Clipboard content is processed locally on your Mac. It is only written to the place where you save it.
- Reading the text in an image uses Apple’s Vision framework on your Mac. The image is not sent anywhere.
- Recent clipboard items are kept in memory only and are cleared when you quit NeoPaste.
- Items that a password manager marks as concealed are never saved automatically and are never kept in the recent items.
- Unless you turn this off in Settings → Privacy, items that look like a one-time code copied in Messages or Mail, a payment card number, an API key or a private key are not saved automatically and not kept in the recent items either. The check runs on your Mac.
- Apps you choose to ignore apply to copies made on your Mac. Items that arrive from your iPhone or iPad through Universal Clipboard are treated like any other copy, whichever app is in front.

## Preferences

Your settings are stored locally in macOS defaults on your Mac. They are not sent anywhere, unless you turn on "Sync settings with iCloud" in Settings → General (off by default). Then your choices, such as formats, file names, shortcuts and ignored apps, are kept in your own iCloud account so your other Macs can use them: in iCloud key-value storage for the Mac App Store build, and in a NeoPaste folder in iCloud Drive for the direct download. The save folder is never synced. Apple's iCloud terms apply; NeoPaste's developer has no access to them.

## Network

NeoPaste sends no information about you or your clipboard over the network. As with any web request, the server it talks to sees your IP address.

- **Update check** (direct-download build only, including Homebrew): asks GitHub's public API for the latest release. Updates of the Mac App Store build come through the App Store. You can turn the update check off in Settings → About.
- **Release notes and help pages** (both builds): when you open What's New, the release notes or a help page in Settings → About, NeoPaste reads them from the NeoPaste project on GitHub. A copy is kept on your Mac for when you're offline.
- **Reports** (both builds): when you send a report from Settings → About, its title, your answers and the NeoPaste and macOS versions go to NeoPaste's relay service, which files them as a public issue in the NeoPaste project on GitHub. The relay keeps nothing. If it can't be reached, the report opens in Mail for you to send, or is copied to the clipboard. A report sent by email goes from your own Mail app, so the developer sees your email address. Nothing is sent until you press Send.

[GitHub's privacy statement](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement) applies to requests made to GitHub.

## Crash reports

If NeoPaste quits unexpectedly, it writes a short report on your Mac: the NeoPaste and macOS versions, the kind of crash and where in NeoPaste's code it happened. It never holds clipboard content. On the next launch NeoPaste asks whether to send it; if you agree, it opens in the report form for you to read before sending. If you don't, it is deleted.

## Permissions

NeoPaste asks for a permission only when a feature needs it.

| Permission | Why | Required |
| --- | --- | --- |
| Notifications | To tell you when a file was saved | No, optional |
| Folder access | To save files into the folder you pick | Only for the folder you pick |
| Finder automation | To find the frontmost Finder window, only if you turn on "Save into the frontmost Finder window" | No, optional; direct-download build only |

## Children

NeoPaste is not directed at children and collects no information from them, as it collects none from anyone.

## Changes to this policy

If this policy changes, the new version will be published in this file with a new effective date, and the change will be mentioned in the release notes.

## Contact

Questions about this policy can be asked through Settings → About → Report a Problem or Suggest a Feature, or in a [GitHub issue](https://github.com/ArioMoniri/NeoPaste/issues).
