#!/bin/sh
set -eu
stage=$(mktemp -d /private/tmp/Noctra.XXXXXXXX)
echo "$stage"
app="$stage/Noctra.app"
cd "$(dirname "$0")"
if [ "$#" -eq 0 ]; then
  swift build -c release --arch arm64 --arch x86_64
  set -- "$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/Noctra"
fi
case "$(lipo "$1" -archs)" in "x86_64 arm64"|"arm64 x86_64") ;; *) exit 2 ;; esac
mkdir -p "$app/Contents/MacOS" "$app/Contents/Library/LaunchDaemons" "$app/Contents/Resources"
mkdir -p "$app/Contents/Library/LaunchServices"
guard="$app/Contents/Library/LaunchServices/NoctraGuard"
for arch in arm64 x86_64; do
  xcrun swiftc -O -whole-module-optimization -target "$arch-apple-macos14.0" -D NOCTRA_GUARD Guard/Entry.swift Sources/Noctra/SleepService.swift Sources/Noctra/Lid.swift Sources/Noctra/Power.swift -o "$stage/guard-$arch"
done
lipo -create "$stage/guard-arm64" "$stage/guard-x86_64" -output "$guard"
codesign --force --options runtime --identifier local.noctra.guard --sign "${DEVELOPER_ID:--}" "$guard"
codesign --verify --strict "$guard"
cp Packaging/local.noctra.guard.plist "$app/Contents/Library/LaunchDaemons/"
plutil -lint Packaging/local.noctra.guard.plist
cp Packaging/Info.plist "$app/Contents/"
cp Packaging/local.noctra.sleep.plist "$app/Contents/Library/LaunchDaemons/"
cp Packaging/Noctra.icns "$app/Contents/Resources/"
cp "$1" "$app/Contents/MacOS/Noctra"
plutil -lint "$app/Contents/Library/LaunchDaemons/local.noctra.sleep.plist"
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
if [ "${NOCTRA_UPDATES:-0}" = 1 ]; then
  : "${DEVELOPER_ID:?}" "${SPARKLE_PUBLIC_KEY:?}" "${GITHUB_REPOSITORY:?}"
  fw="${SPARKLE_FRAMEWORK:-$(dirname "$1")/Sparkle.framework}"
  otool -L "$1" | grep -q '@rpath/Sparkle.framework/'
  mkdir -p "$app/Contents/Frameworks"
  ditto "$fw" "$app/Contents/Frameworks/Sparkle.framework"
  fw="$app/Contents/Frameworks/Sparkle.framework"
  for component in "$fw"/Versions/B/XPCServices/*.xpc "$fw"/Versions/B/Autoupdate "$fw"/Versions/B/Updater.app "$fw"; do
    codesign --force --options runtime --timestamp --preserve-metadata=entitlements --sign "$DEVELOPER_ID" "$component"
  done
  plutil -insert SUFeedURL -string "https://github.com/$GITHUB_REPOSITORY/releases/latest/download/appcast.xml" "$app/Contents/Info.plist"
  plutil -insert SUPublicEDKey -string "$SPARKLE_PUBLIC_KEY" "$app/Contents/Info.plist"
  plutil -insert SUEnableAutomaticChecks -bool YES "$app/Contents/Info.plist"
fi
if [ -n "${DEVELOPER_ID:-}" ]; then
  codesign --force --options runtime --timestamp --sign "$DEVELOPER_ID" "$app"
else
  codesign --force --options runtime --sign - "$app"
fi
codesign --verify --strict --verbose "$app"
ditto -c -k --keepParent --norsrc "$app" "${OUT_DIR:-.}/Noctra-$version.zip"
ditto -x -k "${OUT_DIR:-.}/Noctra-$version.zip" "$stage/check"
codesign --verify --strict --verbose "$stage/check/Noctra.app"
