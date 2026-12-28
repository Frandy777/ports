#!/bin/bash
#
# Builds Ports.app. There is no Xcode project: SwiftPM compiles the binary and
# this script assembles the bundle around it.
#
#   ./build.sh              build ./build/Ports.app
#   ./build.sh --install    build, then move it into /Applications and launch it
#   ./build.sh --arm64      skip the universal slice (faster while developing)
#
set -euo pipefail

APP_NAME="Ports"
BUNDLE_ID="com.frandiex.ports"
VERSION="1.0.0"
MIN_MACOS="27.0"

cd "$(dirname "$0")"
ROOT="$PWD"
BUILD_DIR="$ROOT/build"
APP="$BUILD_DIR/$APP_NAME.app"

INSTALL=0
ARCH_FLAGS=(--arch arm64 --arch x86_64)
for arg in "$@"; do
  case "$arg" in
    --install) INSTALL=1 ;;
    --arm64)   ARCH_FLAGS=(--arch arm64) ;;
    *) echo "unknown option: $arg" >&2; exit 1 ;;
  esac
done

step() { printf '\033[1;34m==>\033[0m %s\n' "$1"; }

# ---------------------------------------------------------------- compile ---
# SwiftPM stamps LC_BUILD_VERSION's `sdk` field with the deployment target
# rather than the SDK it actually linked against. macOS decides whether an app
# gets the Liquid Glass design from that field, so whenever the deployment
# target trails the SDK, a plain `swift build` produces a binary the window
# server dresses in legacy chrome. Xcode records the real SDK; do the same here
# — the binary still runs back to $MIN_MACOS.
SDK_VERSION="$(xcrun --show-sdk-version)"
LINK_FLAGS=(-Xlinker -platform_version -Xlinker macos -Xlinker "$MIN_MACOS" -Xlinker "$SDK_VERSION")

step "Compiling $APP_NAME (deployment $MIN_MACOS, SDK $SDK_VERSION)"
swift build -c release "${ARCH_FLAGS[@]}" "${LINK_FLAGS[@]}"
BIN_PATH="$(swift build -c release "${ARCH_FLAGS[@]}" "${LINK_FLAGS[@]}" --show-bin-path)/$APP_NAME"
[ -f "$BIN_PATH" ] || { echo "binary not found at $BIN_PATH" >&2; exit 1; }

# ----------------------------------------------------------------- bundle ---
step "Assembling $APP_NAME.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_PATH" "$APP/Contents/MacOS/$APP_NAME"
printf 'APPL????' > "$APP/Contents/PkgInfo"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>          <string>en</string>
	<key>CFBundleExecutable</key>                 <string>$APP_NAME</string>
	<key>CFBundleIdentifier</key>                 <string>$BUNDLE_ID</string>
	<key>CFBundleInfoDictionaryVersion</key>      <string>6.0</string>
	<key>CFBundleName</key>                       <string>$APP_NAME</string>
	<key>CFBundleDisplayName</key>                <string>$APP_NAME</string>
	<key>CFBundlePackageType</key>                <string>APPL</string>
	<key>CFBundleShortVersionString</key>         <string>$VERSION</string>
	<key>CFBundleVersion</key>                    <string>$VERSION</string>
	<key>CFBundleIconFile</key>                   <string>AppIcon</string>
	<key>LSMinimumSystemVersion</key>             <string>$MIN_MACOS</string>
	<key>NSHumanReadableCopyright</key>           <string>Ports — dev servers in your menu bar.</string>
	<!-- Menu bar only: no Dock tile, no windows. -->
	<key>LSUIElement</key>                        <true/>
	<key>NSSupportsSuddenTermination</key>        <true/>
</dict>
</plist>
PLIST

# ----------------------------------------------------------------- assets ---
step "Compiling framework logos"
CATALOG="$BUILD_DIR/Assets.xcassets"
rm -rf "$CATALOG"
mkdir -p "$CATALOG"
printf '{"info":{"author":"ports","version":1}}' > "$CATALOG/Contents.json"

while IFS= read -r svg; do
  name="$(basename "$svg" .svg)"
  mkdir -p "$CATALOG/$name.imageset"
  if grep -q '<filter' "$svg"; then
    # CoreSVG ignores <filter>/<feGaussianBlur>, so rasterize via WebKit.
    swift "$ROOT/Tools/RenderSVG.swift" "$svg" "$CATALOG/$name.imageset/$name.png"
    cat > "$CATALOG/$name.imageset/Contents.json" <<JSON
{
  "images" : [ { "filename" : "$name.png", "idiom" : "universal" } ],
  "info" : { "author" : "ports", "version" : 1 },
  "properties" : { "template-rendering-intent" : "original" }
}
JSON
  else
    cp "$svg" "$CATALOG/$name.imageset/"
    cat > "$CATALOG/$name.imageset/Contents.json" <<JSON
{
  "images" : [ { "filename" : "$name.svg", "idiom" : "universal" } ],
  "info" : { "author" : "ports", "version" : 1 },
  "properties" : { "preserves-vector-representation" : true, "template-rendering-intent" : "original" }
}
JSON
  fi
done < <(find "$ROOT/Assets" -type f -name '*.svg' | sort)

xcrun actool "$CATALOG" \
  --compile "$APP/Contents/Resources" \
  --platform macosx \
  --minimum-deployment-target "$MIN_MACOS" \
  --output-format human-readable-text > /dev/null
rm -rf "$CATALOG"

# ------------------------------------------------------------------- icon ---
step "Rendering app icon"
ICONSET="$BUILD_DIR/AppIcon.iconset"
rm -rf "$ICONSET"
swift "$ROOT/Tools/GenerateIcon.swift" "$ICONSET"
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET"

# ------------------------------------------------------------------- sign ---
# Ad-hoc signature. Enough for Gatekeeper to run it locally and for macOS to
# keep a stable identity for the login item.
step "Signing (ad-hoc)"
codesign --force --sign - --identifier "$BUNDLE_ID" "$APP" 2>/dev/null

step "Built $APP"

if [ "$INSTALL" -eq 1 ]; then
  step "Installing to /Applications"
  osascript -e 'quit app "Ports"' 2>/dev/null || true
  rm -rf "/Applications/$APP_NAME.app"
  cp -R "$APP" "/Applications/$APP_NAME.app"
  open "/Applications/$APP_NAME.app"
  step "Running — look for the socket icon in your menu bar"
fi
