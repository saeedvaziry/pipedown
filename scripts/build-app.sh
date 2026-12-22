#!/usr/bin/env bash
# Builds "dist/AirPod Mute.app" for Apple silicon and Intel.
#
#   APP_VERSION            version to show, default 0.0.0
#   BUILD_NUMBER           must go up with each release, default 1
#   SIGN_IDENTITY          default: the Apple Development certificate, or ad-hoc if there is none
#   SPARKLE_PUBLIC_ED_KEY  turns updates on; without it the app does not check for updates
#   SPARKLE_FEED_URL       where the app looks for updates
set -euo pipefail
cd "$(dirname "$0")/.."

APP="dist/AirPod Mute.app"
FEED_URL="${SPARKLE_FEED_URL:-https://github.com/saeedvaziry/airpods-mute/releases/latest/download/appcast.xml}"
if [[ -z "${SIGN_IDENTITY:-}" ]]; then
    SIGN_IDENTITY="$(security find-identity -v -p codesigning | awk '/Apple Development/ { print $2; exit }')"
    SIGN_IDENTITY="${SIGN_IDENTITY:--}"
fi

BUILD=(swift build -c release --arch arm64 --arch x86_64)
"${BUILD[@]}"
BIN_DIR="$("${BUILD[@]}" --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Frameworks" "$APP/Contents/Resources"
cp "$BIN_DIR/AirPodMute" "$APP/Contents/MacOS/"
cp assets/AppIcon.icns "$APP/Contents/Resources/"
ditto .build/artifacts/sparkle/Sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework \
    "$APP/Contents/Frameworks/Sparkle.framework"

PLIST="$APP/Contents/Info.plist"
cp packaging/Info.plist "$PLIST"
plutil -replace CFBundleShortVersionString -string "${APP_VERSION:-0.0.0}" "$PLIST"
plutil -replace CFBundleVersion -string "${BUILD_NUMBER:-1}" "$PLIST"
if [[ -n "${SPARKLE_PUBLIC_ED_KEY:-}" ]]; then
    plutil -insert SUFeedURL -string "$FEED_URL" "$PLIST"
    plutil -insert SUPublicEDKey -string "$SPARKLE_PUBLIC_ED_KEY" "$PLIST"
    plutil -insert SUEnableAutomaticChecks -bool true "$PLIST"
fi

# Sign from the inside out. The hardened runtime needs a real certificate, and notarization needs a timestamp.
SIGN=(codesign --force --sign "$SIGN_IDENTITY")
[[ "$SIGN_IDENTITY" == "-" ]] || SIGN+=(--options runtime)
[[ "$SIGN_IDENTITY" == "Developer ID"* ]] && SIGN+=(--timestamp) || SIGN+=(--timestamp=none)
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
"${SIGN[@]}" "$SPARKLE/Versions/B/XPCServices/Installer.xpc"
"${SIGN[@]}" --preserve-metadata=entitlements "$SPARKLE/Versions/B/XPCServices/Downloader.xpc"
"${SIGN[@]}" "$SPARKLE/Versions/B/Autoupdate"
"${SIGN[@]}" "$SPARKLE/Versions/B/Updater.app"
"${SIGN[@]}" "$SPARKLE"
"${SIGN[@]}" --entitlements packaging/entitlements.plist "$APP"
codesign --verify --deep --strict "$APP"
echo "Built $APP"
