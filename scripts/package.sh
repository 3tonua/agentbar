#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

VERSION="0.1.0"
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

swift build --package-path "$ROOT/Packages/AgentBarCore" -c release --product agentbar-hook
swift build --package-path "$ROOT/Packages/AgentBarCore" -c release --product agentbar-run
HELPER=""
for candidate in \
  "$ROOT/Packages/AgentBarCore/.build/release" \
  "$ROOT/Packages/AgentBarCore/.build/arm64-apple-macosx/release" \
  "$ROOT/Packages/AgentBarCore/.build/out/Products/Release"
do
  if [ -x "$candidate/agentbar-hook" ] && [ -x "$candidate/agentbar-run" ]; then
    HELPER="$candidate"
    break
  fi
done
if [ -z "$HELPER" ]; then
  echo "Helper tools were not built." >&2
  exit 1
fi
mkdir -p "$APP/Contents/MacOS"
cp "$HELPER/agentbar-hook" "$APP/Contents/MacOS/agentbar-hook"
cp "$HELPER/agentbar-run" "$APP/Contents/MacOS/agentbar-run"

codesign --force --sign - "$APP" >/dev/null
ditto -c -k --keepParent "$APP" "$ZIP"
(
  cd "$DIST"
  shasum -a 256 "AgentBar-${VERSION}.zip" | awk '{print $1 "  " $2}' > "AgentBar-${VERSION}.zip.sha256"
)

echo "Wrote $ZIP"
echo "SHA-256 $(awk '{print $1}' "$DIST/AgentBar-${VERSION}.zip.sha256")"
echo "Signing: ad hoc. This is not a public installable build."
