# Privacy policy for NeoPaste

**Effective date:** 2026-12-06

NeoPaste does not collect, store or share any personal information. There are no accounts, no analytics and no tracking.

## Clipboard content

- Clipboard content is processed locally on your Mac. It is only written to the place where you save it.
- Reading the text in an image uses Apple’s Vision framework on your Mac. The image is not sent anywhere.
- Recent clipboard items are kept in memory only and are cleared when you quit NeoPaste.
- Items that a password manager marks as concealed are never saved automatically and are never kept in the recent items.

## Preferences

Your settings are stored locally in macOS defaults on your Mac. They are not sent anywhere.

## Network

- **Direct-download build** (including Homebrew): asks GitHub's public API for the latest release, to check for updates. No information about you or your clipboard is included, but as with any web request GitHub sees your IP address; [GitHub's privacy statement](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement) applies to that. You can turn the update check off in Settings → About.
- **Mac App Store build**: makes no network requests. Updates come through the App Store.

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

Questions about this policy can be asked in a [GitHub issue](https://github.com/ArioMoniri/NeoPaste/issues).
