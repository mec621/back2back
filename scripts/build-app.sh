#!/bin/bash
# Builds build/Back2Back.app (Apple silicon and Intel) and build/Back2Back.zip.
# Needs only the Xcode Command Line Tools: xcode-select --install
set -euo pipefail
cd "$(dirname "$0")/.."

APP="build/Back2Back.app"
rm -rf build
mkdir -p "$APP/Contents/MacOS"

swift build -c release --triple arm64-apple-macosx14.0
swift build -c release --triple x86_64-apple-macosx14.0
lipo -create \
  .build/arm64-apple-macosx/release/Back2Back \
  .build/x86_64-apple-macosx/release/Back2Back \
  -output "$APP/Contents/MacOS/Back2Back"

cp App/Info.plist "$APP/Contents/Info.plist"
mkdir -p "$APP/Contents/Resources"
cp App/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

# Sign with the sandbox entitlements and the hardened runtime.
# SIGN_IDENTITY defaults to "-" (ad-hoc). Set it to a Developer ID to sign for real.
codesign --force --options runtime \
  --entitlements App/Back2Back.entitlements \
  --sign "${SIGN_IDENTITY:--}" "$APP"
codesign --verify --strict "$APP"

ditto -c -k --keepParent "$APP" build/Back2Back.zip
echo "Built $APP"
shasum -a 256 build/Back2Back.zip
