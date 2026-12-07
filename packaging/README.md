# Packaging and release guide

For maintainers. NeoPaste ships in two variants built from the same target:

| Variant | Workflow | Result |
| --- | --- | --- |
| Direct download (Developer ID, notarized, not sandboxed) | `.github/workflows/release.yml` | `NeoPaste-<version>.dmg` + `.sha256` on the GitHub Release, Homebrew cask updated |
| Mac App Store (sandboxed, `APPSTORE` compilation condition) | `.github/workflows/appstore.yml` | Build uploaded to App Store Connect, optional metadata upload and review submission |

`.github/workflows/build-check.yml` builds both variants and runs the unit tests on every push to `main` and every pull request. It needs no secrets.

## Repository secrets

Add these under **Settings > Secrets and variables > Actions > Repository secrets**.

| Secret | Used by | What it is |
| --- | --- | --- |
| `ASC_KEY_ID` | appstore.yml, release.yml (notarization) | Key ID of an App Store Connect API key, e.g. `2X9R4HXF34` |
| `ASC_ISSUER_ID` | appstore.yml, release.yml (notarization) | Issuer ID shown above the key list (a UUID) |
| `ASC_PRIVATE_KEY` | appstore.yml, release.yml (notarization) | Full contents of the downloaded `AuthKey_<KEYID>.p8`, including the `BEGIN`/`END` lines |
| `DEVELOPER_ID_P12_BASE64` | release.yml | Base64 of a `.p12` holding the "Developer ID Application" certificate and its private key |
| `DEVELOPER_ID_P12_PASSWORD` | release.yml | Password chosen when exporting that `.p12` |

`GITHUB_TOKEN` is provided by GitHub Actions; nothing to configure.

### App Store Connect API key

Create a **Team** key at App Store Connect > Users and Access > Integrations > App Store Connect API (not an Individual key). The **App Manager** role covers uploading builds, metadata, screenshots, review submission and notarization. Cloud-managed signing, which `appstore.yml` relies on so that no certificates have to be stored, may need the **Admin** role: if the archive or export step fails with a message about not being allowed to create certificates or cloud-managed distribution certificates, recreate the key as Admin.

The `.p8` file can be downloaded only once.

### Developer ID certificate

1. Create a "Developer ID Application" certificate (Xcode > Settings > Accounts > Manage Certificates, or the developer portal). Only the Account Holder can create one.
2. In Keychain Access, select the certificate together with its private key, choose Export, and save it as `cert.p12` with a password.
3. Copy it as base64 and paste it into `DEVELOPER_ID_P12_BASE64`:

   ```sh
   base64 -i cert.p12 | pbcopy
   ```

4. Put the export password into `DEVELOPER_ID_P12_PASSWORD`.

### What happens when secrets are missing

- `release.yml` without the Developer ID secrets: the DMG is ad-hoc signed and published as a **pre-release** titled "unsigned preview build". The cask is not updated.
- `release.yml` with Developer ID but without the `ASC_*` secrets: signed but not notarized; also published as a preview.
- `appstore.yml` without the `ASC_*` secrets: fails immediately and lists the missing ones.

## One-time manual steps

These cannot be done with an API key and have to be done once in the browser:

1. **Agreements.** In App Store Connect > Business, the Account Holder accepts the current agreements. A paid price also needs the Paid Applications agreement, with tax and banking details.
2. **Bundle ID.** Register `com.Falcon.NeoPaste` under Certificates, Identifiers & Profiles if it does not exist yet (Xcode may already have done this).
3. **App record.** App Store Connect > Apps > "+" > New App: platform macOS, name "NeoPaste", primary language English (U.S.), bundle ID `com.Falcon.NeoPaste`, any SKU (for example `neopaste-mac`).
4. **App Privacy.** On the app's App Privacy page answer the questionnaire and publish it. Since 1.8.0 NeoPaste sends data only when the user chooses to send a report: declare **Diagnostics → Crash Data** and **Other Data → Other User Content** (the report text), both *not linked to the user*, *not used for tracking*, purpose *App Functionality*. Nothing else is collected.
5. **Price.** Under Pricing and Availability choose the price and the countries. (The workflow does not set the price.) The app itself never mentions a price: the only "free" wording, the license line in Settings → About, appears in the direct-download build only.
6. **Age rating.** Fill in the age rating questionnaire (all "None").
7. **Review contact.** Under App Review Information enter a contact name, phone number and email. (`fastlane/metadata/review_information/notes.txt` is uploaded automatically; contact details are deliberately not kept in the repository.)
8. **Screenshots.** At least one macOS screenshot is required before a version can be submitted. Put PNGs of 1280x800, 1440x900, 2560x1600 or 2880x1800 into `fastlane/screenshots/en-US/`, or upload them in the browser. While the folder is empty the workflow leaves the screenshots on App Store Connect untouched.

## Cutting a release

1. Add a `## [X.Y.Z] - YYYY-MM-DD` section to `CHANGELOG.md` and update `fastlane/metadata/en-US/release_notes.txt`. Merge to `main`.
2. Direct download: tag and push.

   ```sh
   git tag vX.Y.Z
   git push origin vX.Y.Z
   ```

   `release.yml` archives the app (`MARKETING_VERSION=X.Y.Z`, build number = workflow run number), signs, builds the DMG with `scripts/make-dmg.sh`, notarizes and staples it, creates or updates the GitHub Release `vX.Y.Z` with `NeoPaste-X.Y.Z.dmg` and `NeoPaste-X.Y.Z.dmg.sha256` (body = the changelog section), and commits the new version and checksum to `Casks/neopaste.rb` on `main`. It can also be started by hand (Actions > Release (direct download) > Run workflow) with a version.

   If `main` is protected the cask commit is skipped with a warning; run `scripts/update-cask.sh X.Y.Z <sha256>` and commit the result.
3. Mac App Store: Actions > Mac App Store > Run workflow, enter the version. Leave `upload_metadata` on to push `fastlane/metadata` and screenshots; tick `submit_for_review` to send the version to App Review (it is released automatically once approved).

## Homebrew

```sh
brew tap ariomoniri/neopaste https://github.com/ArioMoniri/NeoPaste
brew install --cask neopaste
```

`Casks/neopaste.rb` keeps `sha256 :no_check` until the first signed release fills in the real checksum.

## Building a DMG locally

```sh
xcodebuild archive -project NeoPaste.xcodeproj -scheme NeoPaste -configuration Release \
  -archivePath build/NeoPaste.xcarchive MARKETING_VERSION=X.Y.Z CURRENT_PROJECT_VERSION=1
scripts/make-dmg.sh build/NeoPaste.xcarchive/Products/Applications/NeoPaste.app X.Y.Z dist
```

The first run asks for permission to let the terminal control Finder (needed for the window layout). Set `CODESIGN_IDENTITY="Developer ID Application: ..."` to sign the DMG.

The window background is generated: edit `scripts/render-dmg-background.py`, run it (needs Pillow), and commit the two PNGs in this folder. Icon positions in `scripts/make-dmg.sh` and the arrow/caption in the background must stay in sync.

About icons: the mounted volume shows the app icon (`.VolumeIcon.icns` inside the image). The script also puts the app icon on the `.dmg` file itself, but that icon is stored in the file's resource fork and extended attributes, which a plain HTTP download does not carry. A DMG downloaded from GitHub Releases therefore shows the generic disk-image icon until it is mounted; the custom file icon is visible only on copies that keep extended attributes (the build machine, AirDrop, a copy between Mac volumes).

## Files

| Path | Purpose |
| --- | --- |
| `scripts/make-dmg.sh` | Builds, lays out, optionally signs and checksums the DMG |
| `scripts/render-dmg-background.py` | Renders `packaging/dmg-background.png` and `@2x` |
| `scripts/changelog-section.sh` | Prints one version's section of `CHANGELOG.md` |
| `scripts/update-cask.sh` | Sets version and sha256 in `Casks/neopaste.rb` |
| `scripts/ci-select-xcode.sh` | Selects the newest stable Xcode on a GitHub runner |
| `scripts/ci-xcodebuild.sh` | Runs xcodebuild, keeps the log, writes failures to the job summary |
| `packaging/ExportOptions-AppStore.plist` | Export options for the App Store upload |
| `fastlane/` | `deliver` configuration, App Store metadata and screenshots |
