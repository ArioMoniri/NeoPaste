#!/bin/bash
#
# Build the NeoPaste distribution disk image.
#
#   scripts/make-dmg.sh <path/to/NeoPaste.app> <version> <output-dir>
#
# Produces <output-dir>/NeoPaste-<version>.dmg and
#          <output-dir>/NeoPaste-<version>.dmg.sha256
#
# Optional environment:
#   CODESIGN_IDENTITY   If set, the finished DMG is signed with this identity
#                       (e.g. "Developer ID Application: Name (TEAMID)").
#   CODESIGN_KEYCHAIN   Keychain to look the identity up in (optional).
#   DMG_FORMAT          UDZO (default, zlib) or ULFO (lzfse, smaller/faster).
#   DMG_TITLEBAR_HEIGHT Points added to the window height for the title bar
#                       (default 28). Finder's window bounds include the title
#                       bar, the background image does not.
#
# macOS only (hdiutil, tiffutil, osascript). Works without a logged-in GUI
# session too: the Finder layout step is retried and, if it keeps failing,
# skipped with a warning. The image is still valid then, just not laid out.

set -euo pipefail

if [ "$#" -ne 3 ]; then
  echo "usage: $0 <path/to/NeoPaste.app> <version> <output-dir>" >&2
  exit 64
fi

APP_PATH="${1%/}"
VERSION="$2"
OUT_DIR="$3"

VOLUME_NAME="NeoPaste"
DMG_FORMAT="${DMG_FORMAT:-UDZO}"
TITLEBAR_HEIGHT="${DMG_TITLEBAR_HEIGHT:-28}"

# Layout, in points. Keep in sync with scripts/render-dmg-background.py.
WINDOW_WIDTH=660
WINDOW_HEIGHT=480
WINDOW_X=200
WINDOW_Y=120
ICON_SIZE=112
TEXT_SIZE=13
APP_ICON_X=170
APP_ICON_Y=198
APPS_ICON_X=490
APPS_ICON_Y=198

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BACKGROUND_1X="$REPO_ROOT/packaging/dmg-background.png"
BACKGROUND_2X="$REPO_ROOT/packaging/dmg-background@2x.png"

log()  { echo "==> $*"; }
warn() { echo "warning: $*" >&2; if [ -n "${GITHUB_ACTIONS:-}" ]; then echo "::warning::$*"; fi; }
die()  { echo "error: $*" >&2; exit 1; }

[ "$(uname -s)" = "Darwin" ] || die "make-dmg.sh only runs on macOS"
[ -d "$APP_PATH" ] || die "app bundle not found: $APP_PATH"
[ -f "$BACKGROUND_1X" ] || die "missing $BACKGROUND_1X (run scripts/render-dmg-background.py)"
[ -f "$BACKGROUND_2X" ] || die "missing $BACKGROUND_2X (run scripts/render-dmg-background.py)"

APP_NAME="$(basename "$APP_PATH")"
DMG_NAME="NeoPaste-${VERSION}.dmg"

mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"
FINAL_DMG="$OUT_DIR/$DMG_NAME"

# --- Locate the app icon -----------------------------------------------------
ICON_PATH="$APP_PATH/Contents/Resources/AppIcon.icns"
if [ ! -f "$ICON_PATH" ]; then
  # Fall back to whatever CFBundleIconFile names.
  ICON_FILE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconFile' "$APP_PATH/Contents/Info.plist" 2>/dev/null || true)"
  if [ -n "$ICON_FILE" ]; then
    ICON_PATH="$APP_PATH/Contents/Resources/${ICON_FILE%.icns}.icns"
  fi
fi

# --- Work area ---------------------------------------------------------------
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/neopaste-dmg.XXXXXX")"

if [ ! -f "$ICON_PATH" ]; then
  # Recent Xcode versions compile the icon into Assets.car only. Build the
  # .icns from the asset catalog's source images instead (they already use
  # iconutil's file names).
  ICONSET_SRC="$REPO_ROOT/NeoPaste/Assets.xcassets/AppIcon.appiconset"
  ICON_PATH=""
  if [ -d "$ICONSET_SRC" ]; then
    mkdir -p "$WORK_DIR/AppIcon.iconset"
    cp "$ICONSET_SRC"/icon_*.png "$WORK_DIR/AppIcon.iconset/"
    if iconutil -c icns "$WORK_DIR/AppIcon.iconset" -o "$WORK_DIR/AppIcon.icns" 2>/dev/null; then
      ICON_PATH="$WORK_DIR/AppIcon.icns"
    fi
  fi
  [ -n "$ICON_PATH" ] || warn "could not find or build an .icns; the DMG will use default icons"
fi
STAGE_DIR="$WORK_DIR/stage"
RW_DMG="$WORK_DIR/rw.dmg"
DEVICE=""

detach() {
  [ -n "$DEVICE" ] || return 0
  local attempt
  for attempt in 1 2 3 4 5; do
    if hdiutil detach "$DEVICE" >/dev/null 2>&1; then DEVICE=""; return 0; fi
    sleep $((attempt * 2))
  done
  hdiutil detach "$DEVICE" -force >/dev/null 2>&1 || true
  DEVICE=""
}

cleanup() {
  detach
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

# --- Stage the contents ------------------------------------------------------
log "Staging $APP_NAME"
mkdir -p "$STAGE_DIR/.background"
ditto "$APP_PATH" "$STAGE_DIR/$APP_NAME"
ln -s /Applications "$STAGE_DIR/Applications"

# One multi-representation TIFF so Finder picks the 2x image on Retina displays.
tiffutil -cathidpicheck "$BACKGROUND_1X" "$BACKGROUND_2X" \
  -out "$STAGE_DIR/.background/background.tiff" >/dev/null

if [ -n "$ICON_PATH" ]; then
  cp "$ICON_PATH" "$STAGE_DIR/.VolumeIcon.icns"
fi

# --- Create and mount a read-write image -------------------------------------
STAGE_MB="$(du -sm "$STAGE_DIR" | awk '{print $1}')"
RW_SIZE_MB=$((STAGE_MB + 20))  # head room for .DS_Store and filesystem overhead

log "Creating read-write image (${RW_SIZE_MB} MB)"
hdiutil create -quiet -ov \
  -srcfolder "$STAGE_DIR" \
  -volname "$VOLUME_NAME" \
  -fs HFS+ \
  -format UDRW \
  -size "${RW_SIZE_MB}m" \
  "$RW_DMG"

log "Mounting"
ATTACH_OUTPUT="$(hdiutil attach "$RW_DMG" -readwrite -noverify -noautoopen)"
DEVICE="$(printf '%s\n' "$ATTACH_OUTPUT" | awk 'NR==1 {print $1}')"
MOUNT_POINT="$(printf '%s\n' "$ATTACH_OUTPUT" | sed -n 's|^.*\(/Volumes/.*\)$|\1|p' | head -n 1)"
[ -n "$DEVICE" ] || die "could not determine the attached device"
[ -d "$MOUNT_POINT" ] || die "could not determine the mount point"
# If another "NeoPaste" volume is mounted this one becomes "NeoPaste 1";
# Finder has to be addressed by the name it actually got.
MOUNTED_NAME="$(basename "$MOUNT_POINT")"

# --- Volume icon -------------------------------------------------------------
apply_volume_icon() {
  # hdiutil does not always carry .VolumeIcon.icns over from the source folder,
  # so place it on the mounted volume directly.
  if [ -n "$ICON_PATH" ] && [ ! -f "$MOUNT_POINT/.VolumeIcon.icns" ]; then
    cp "$ICON_PATH" "$MOUNT_POINT/.VolumeIcon.icns" || warn "could not copy the volume icon"
  fi
  if [ -f "$MOUNT_POINT/.VolumeIcon.icns" ]; then
    # The "has custom icon" flag on the volume root makes Finder use
    # .VolumeIcon.icns for the mounted disk.
    if command -v SetFile >/dev/null 2>&1; then
      SetFile -a C "$MOUNT_POINT" || warn "SetFile failed; the mounted volume will show a generic icon"
    elif xcrun --find SetFile >/dev/null 2>&1; then
      xcrun SetFile -a C "$MOUNT_POINT" || warn "SetFile failed; the mounted volume will show a generic icon"
    else
      # SetFile ships with the Xcode command line tools. Without it, write the
      # same flag (kHasCustomIcon, 0x0400, at offset 8 of the FinderInfo) directly.
      xattr -wx com.apple.FinderInfo \
        "0000000000000000040000000000000000000000000000000000000000000000" \
        "$MOUNT_POINT" || warn "could not flag the volume icon; the mounted volume will show a generic icon"
    fi
  fi
}
apply_volume_icon

# --- Finder window layout ----------------------------------------------------
layout_window() {
  osascript <<APPLESCRIPT
with timeout of 60 seconds
  tell application "Finder"
    tell disk "$MOUNTED_NAME"
      open
      delay 1
      set theWindow to container window
      set current view of theWindow to icon view
      set toolbar visible of theWindow to false
      set statusbar visible of theWindow to false
      try
        set pathbar visible of theWindow to false
      end try
      try
        set sidebar width of theWindow to 0
      end try
      set bounds of theWindow to {$WINDOW_X, $WINDOW_Y, $((WINDOW_X + WINDOW_WIDTH)), $((WINDOW_Y + WINDOW_HEIGHT + TITLEBAR_HEIGHT))}
      set theOptions to icon view options of theWindow
      set arrangement of theOptions to not arranged
      set icon size of theOptions to $ICON_SIZE
      set text size of theOptions to $TEXT_SIZE
      set background picture of theOptions to file ".background:background.tiff"
      set position of item "$APP_NAME" of theWindow to {$APP_ICON_X, $APP_ICON_Y}
      set position of item "Applications" of theWindow to {$APPS_ICON_X, $APPS_ICON_Y}
      update without registering applications
      delay 1
      close
      open
      delay 2
      close
    end tell
  end tell
end timeout
APPLESCRIPT
}

log "Applying Finder layout"
LAYOUT_DONE=0
for attempt in 1 2 3; do
  if layout_window; then
    LAYOUT_DONE=1
    break
  fi
  echo "Finder layout attempt $attempt failed; retrying" >&2
  sleep $((attempt * 5))
done
if [ "$LAYOUT_DONE" -ne 1 ]; then
  warn "Finder layout could not be applied (no GUI session, or Finder automation not permitted). The DMG is usable but opens with the default view."
fi

# Give Finder a moment to flush .DS_Store, then tidy up.
sync
sleep 2
if [ "$LAYOUT_DONE" -eq 1 ] && [ ! -f "$MOUNT_POINT/.DS_Store" ]; then
  warn "Finder did not write .DS_Store; the window layout may be missing"
fi
# Finder can drop the volume icon while it rewrites the window layout, so set it again last.
apply_volume_icon
rm -rf "$MOUNT_POINT/.fseventsd" "$MOUNT_POINT/.Trashes" 2>/dev/null || true
chmod -Rf go-w "$MOUNT_POINT" 2>/dev/null || true
sync

log "Unmounting"
detach

# --- Compress ----------------------------------------------------------------
log "Compressing ($DMG_FORMAT)"
rm -f "$FINAL_DMG"
if [ "$DMG_FORMAT" = "UDZO" ]; then
  hdiutil convert "$RW_DMG" -quiet -format UDZO -imagekey zlib-level=9 -o "$FINAL_DMG"
else
  hdiutil convert "$RW_DMG" -quiet -format "$DMG_FORMAT" -o "$FINAL_DMG"
fi

# --- Sign (optional) ---------------------------------------------------------
# Signing comes before the custom file icon: the signature lives in the data
# fork, the icon in the resource fork, so neither disturbs the other.
if [ -n "${CODESIGN_IDENTITY:-}" ]; then
  log "Signing DMG"
  if [ -n "${CODESIGN_KEYCHAIN:-}" ]; then
    codesign --force --timestamp --keychain "$CODESIGN_KEYCHAIN" --sign "$CODESIGN_IDENTITY" "$FINAL_DMG"
  else
    codesign --force --timestamp --sign "$CODESIGN_IDENTITY" "$FINAL_DMG"
  fi
fi

# --- Checksum ----------------------------------------------------------------
# Format expected by the in-app updater: "<hex>  NeoPaste-<version>.dmg".
# The hash covers the data fork only, so the icon set below does not change it.
# Stapling a notarization ticket DOES change the file: rerun
# `shasum -a 256` afterwards (release.yml does).
(cd "$OUT_DIR" && shasum -a 256 "$DMG_NAME" > "$DMG_NAME.sha256")

# --- Custom icon on the .dmg file itself -------------------------------------
# Gives the .dmg file the app's icon in Finder. NSWorkspace stores a custom
# file icon in the file's resource fork plus a FinderInfo extended attribute,
# i.e. outside the file's data. It therefore only survives transports that
# preserve those (AirDrop, a copy between APFS/HFS+ volumes, an archive made
# with ditto). A plain HTTP download - including from GitHub Releases - carries
# the data fork only and arrives with the generic disk-image icon. That is why
# the volume icon inside the image is set as well: it is part of the image and
# always shows once the DMG is mounted.
if [ -n "$ICON_PATH" ]; then
  log "Setting the DMG file icon"
  osascript -l JavaScript -e '
    function run(argv) {
      ObjC.import("AppKit");
      var icon = $.NSImage.alloc.initWithContentsOfFile(argv[0]);
      if (icon.isNil()) { throw new Error("cannot load " + argv[0]); }
      if (!$.NSWorkspace.sharedWorkspace.setIconForFileOptions(icon, argv[1], 0)) {
        throw new Error("setIcon failed for " + argv[1]);
      }
    }' "$ICON_PATH" "$FINAL_DMG" >/dev/null \
    || warn "could not set the custom icon on $DMG_NAME (cosmetic only)"
fi

log "Done"
echo "$FINAL_DMG"
cat "$FINAL_DMG.sha256"
