#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' App/Resources/Info.plist 2>/dev/null || true)"
VERSION="${VERSION:-0.1.0}"
BUILD_DIR="$ROOT/.build/DerivedData"
APP="$BUILD_DIR/Build/Products/Release/AgentBar.app"
DIST="$ROOT/dist"
ZIP="$DIST/AgentBar-${VERSION}.zip"

mkdir -p "$DIST"
rm -f "$ZIP" "$DIST/AgentBar-${VERSION}.zip.sha256"

xcodegen generate
xcodebuild -project AgentBar.xcodeproj -scheme AgentBar -configuration Release \
  -destination 'platform=macOS' -derivedDataPath "$BUILD_DIR" build

if [ ! -d "$APP" ]; then
  echo "Release app missing: $APP" >&2
  exit 1
fi

# Embed helper tools next to the app executable when SwiftPM products exist.
HELPER_DIR="$ROOT/Packages/AgentBarCore/.build/release"
if [ -x "$HELPER_DIR/agentbar-hook" ]; then
  mkdir -p "$APP/Contents/MacOS"
  cp "$HELPER_DIR/agentbar-hook" "$APP/Contents/MacOS/agentbar-hook"
  cp "$HELPER_DIR/agentbar-run" "$APP/Contents/MacOS/agentbar-run"
fi

codesign --force --sign - "$APP" >/dev/null
ditto -c -k --keepParent "$APP" "$ZIP"
(
  cd "$DIST"
  shasum -a 256 "AgentBar-${VERSION}.zip" | awk '{print $1 "  " $2}' > "AgentBar-${VERSION}.zip.sha256"
)

echo "Wrote $ZIP"
echo "SHA-256 $(awk '{print $1}' "$DIST/AgentBar-${VERSION}.zip.sha256")"
echo "Signing: ad hoc. This is not a public installable build."
