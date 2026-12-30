#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$ROOT/build"
ARCHIVE="$BUILD_DIR/Calculadora.xcarchive"
IPA="$BUILD_DIR/Calculadora-unsigned.ipa"

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"
command -v xcodebuild >/dev/null || { echo 'xcodebuild is required on macOS' >&2; exit 127; }

xcodebuild \
  -project "$ROOT/ThreeOneOSFive.xcodeproj" \
  -scheme Calculadora \
  -configuration Release \
  -sdk iphoneos \
  -archivePath "$ARCHIVE" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY='' \
  archive

APP="$ARCHIVE/Products/Applications/Calculadora.app"
test -d "$APP"
# Restore the bundled packages; the library copies all of them into private
# Application Support on first launch.
find "$APP" -type f \( -iname '*.3105' -o -iname '*.tefvx' -o -iname '*.cryptroic' \) -delete
rm -rf "$APP/Patches" "$APP/Resources/Patches" "$APP/ThreeOneOSFive/Patches"
PATCH_DIR="$APP/Patches"
mkdir -p "$PATCH_DIR"
PATCH_SOURCE="$ROOT/ThreeOneOSFive/Patches"
PATCH_FILES=(
  "Cryptroic File (14).3105" "Cryptroic File (15).3105" "Cryptroic File (16).3105"
  "Cryptroic File (11).3105" "Cryptroic File (13).3105"
  "Cryptroic File (9).3105" "OGIOS File (16).3105"
  "AIMFFTH.3105" "Cryptroic File (5).3105" "AIMFFM.3105"
  "Cryptroic File (7).3105" "OGIOS File (7).3105"
  "Cryptroic File (3).3105" "Cryptroic File (1).3105"
  "Cryptroic File (6).3105" "Cryptroic File (4).3105"
  "OGIOS File (6).3105" "Cryptroic File (2).3105"
  "HS NECK + ANTENA.3105" "DRAG.3105" "AIM BODY + ANTENA.3105"
)
for patch in "${PATCH_FILES[@]}"; do
  test -s "$PATCH_SOURCE/$patch" || { echo "Missing bundled patch: $patch" >&2; exit 1; }
  cp "$PATCH_SOURCE/$patch" "$PATCH_DIR/$patch"
done
PATCH_COUNT="$(find "$PATCH_DIR" -maxdepth 1 -type f -iname '*.3105' | wc -l | tr -d '[:space:]')"
if [ "$PATCH_COUNT" -ne "${#PATCH_FILES[@]}" ]; then
  echo "Expected ${#PATCH_FILES[@]} bundled .3105 patches, found $PATCH_COUNT" >&2
  exit 1
fi

/usr/libexec/PlistBuddy -c "Set :CFBundleExecutable Calculadora" "$APP/Info.plist" || true
/usr/libexec/PlistBuddy -c "Set :CFBundlePackageType APPL" "$APP/Info.plist" || true
mkdir -p "$BUILD_DIR/Payload"
cp -R "$APP" "$BUILD_DIR/Payload/"
(
  cd "$BUILD_DIR"
  /usr/bin/zip -qry "$IPA" Payload
  rm -rf Payload
)
echo "$IPA"
