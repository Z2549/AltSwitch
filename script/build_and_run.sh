#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-run}"
CONFIGURATION="${ALTSWITCH_CONFIGURATION:-debug}"
APP_NAME="AltSwitch"
BUNDLE_ID="com.altswitch.mac"
MIN_SYSTEM_VERSION="14.0"
VERSION="0.1.0"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
APP_CONTENTS="$APP_BUNDLE/Contents"
APP_MACOS="$APP_CONTENTS/MacOS"
APP_RESOURCES="$APP_CONTENTS/Resources"
APP_BINARY="$APP_MACOS/$APP_NAME"
INFO_PLIST="$APP_CONTENTS/Info.plist"

cd "$ROOT_DIR"

pkill -x "$APP_NAME" >/dev/null 2>&1 || true

swift build -c "$CONFIGURATION" --product "$APP_NAME"
BUILD_BINARY="$(swift build -c "$CONFIGURATION" --show-bin-path)/$APP_NAME"

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_MACOS" "$APP_RESOURCES"
cp "$BUILD_BINARY" "$APP_BINARY"
chmod +x "$APP_BINARY"
if [[ -f "$ROOT_DIR/Resources/AppIcon.icns" ]]; then
  cp "$ROOT_DIR/Resources/AppIcon.icns" "$APP_RESOURCES/AppIcon.icns"
fi
# App-level localization folders (InfoPlist.strings).
for lproj in "$ROOT_DIR"/Resources/*.lproj; do
  [[ -d "$lproj" ]] && cp -R "$lproj" "$APP_RESOURCES/"
done
# SwiftPM resource bundles (localization tables for AltSwitchCore, etc.).
BUILD_DIR="$(dirname "$BUILD_BINARY")"
for bundle in "$BUILD_DIR"/*.bundle; do
  [[ -d "$bundle" ]] && cp -R "$bundle" "$APP_RESOURCES/"
done

cat >"$INFO_PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleLocalizations</key>
  <array>
    <string>en</string>
    <string>zh-Hans</string>
    <string>zh-Hant</string>
    <string>ja</string>
    <string>ko</string>
    <string>de</string>
    <string>fr</string>
    <string>es</string>
  </array>
  <key>CFBundleExecutable</key>
  <string>$APP_NAME</string>
  <key>CFBundleIdentifier</key>
  <string>$BUNDLE_ID</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>$APP_NAME</string>
  <key>CFBundleDisplayName</key>
  <string>$APP_NAME</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleShortVersionString</key>
  <string>$VERSION</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>$MIN_SYSTEM_VERSION</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
  <key>NSScreenCaptureUsageDescription</key>
  <string>AltSwitch needs Screen Recording permission to show live window thumbnails in the switcher.</string>
</dict>
</plist>
PLIST

# Prefer a stable local codesigning identity (ALTSWITCH_SIGN_IDENTITY or the first
# valid identity in the keychain). A certificate-based signature keeps the designated
# requirement stable across rebuilds, so Accessibility permission survives recompiles.
# With ad-hoc signing the requirement is a cdhash, which changes after every edit.
SIGNING_IDENTITY="${ALTSWITCH_SIGN_IDENTITY:-}"
if [[ -z "$SIGNING_IDENTITY" ]]; then
  SIGNING_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null | awk -F '"' '/^[[:space:]]*[0-9]+\)/ {print $2; exit}')"
fi
if [[ -n "$SIGNING_IDENTITY" ]]; then
  if ! codesign --force --sign "$SIGNING_IDENTITY" --identifier "$BUNDLE_ID" "$APP_BUNDLE" >/dev/null 2>&1; then
    echo "warning: codesign with '$SIGNING_IDENTITY' failed; falling back to ad-hoc" >&2
    codesign --force --sign - --identifier "$BUNDLE_ID" "$APP_BUNDLE" >/dev/null 2>&1 || true
  fi
else
  codesign --force --sign - --identifier "$BUNDLE_ID" "$APP_BUNDLE" >/dev/null 2>&1 || {
    echo "warning: ad-hoc codesign failed; the app may still run but permissions may not persist" >&2
  }
fi

open_app() {
  /usr/bin/open -n "$APP_BUNDLE"
}

case "$MODE" in
  run)
    open_app
    ;;
  --debug|debug)
    lldb -- "$APP_BINARY"
    ;;
  --logs|logs)
    open_app
    /usr/bin/log stream --info --style compact --predicate "process == \"$APP_NAME\""
    ;;
  --telemetry|telemetry)
    open_app
    /usr/bin/log stream --info --style compact --predicate "subsystem == \"$BUNDLE_ID\""
    ;;
  --verify|verify)
    open_app
    sleep 2
    pgrep -x "$APP_NAME" >/dev/null
    echo "$APP_NAME is running (pid $(pgrep -x "$APP_NAME" | head -1))"
    ;;
  --install|install)
    INSTALL_APP="/Applications/$APP_NAME.app"
    if [[ ! -w "/Applications" ]]; then
      echo "error: /Applications is not writable by this user" >&2
      exit 1
    fi
    pkill -x "$APP_NAME" >/dev/null 2>&1 || true
    sleep 0.3
    rm -rf "$INSTALL_APP"
    ditto "$APP_BUNDLE" "$INSTALL_APP"
    echo "Installed $APP_NAME to $INSTALL_APP"
    /usr/bin/open -n "$INSTALL_APP"
    ;;
  *)
    echo "usage: $0 [run|--debug|--logs|--telemetry|--verify|--install]" >&2
    exit 2
    ;;
esac
