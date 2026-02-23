#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IOS_DIR="$ROOT_DIR/ios-sample-app"
XCODEGEN_DIR="$ROOT_DIR/.tools/xcodegen"
XCODEGEN_BIN="$XCODEGEN_DIR/xcodegen/bin/xcodegen"

mkdir -p "$XCODEGEN_DIR"

if [[ ! -x "$XCODEGEN_BIN" ]]; then
  echo "Downloading XcodeGen..."
  curl -sS -L https://api.github.com/repos/yonaskolb/XcodeGen/releases/latest -o "$XCODEGEN_DIR/latest.json"
  version="$(rg -o '\"tag_name\"\\s*:\\s*\"[^\"]+\"' "$XCODEGEN_DIR/latest.json" | head -n1 | sed -E 's/.*\"([^\"]+)\"/\1/')"
  curl -fL "https://github.com/yonaskolb/XcodeGen/releases/download/${version}/xcodegen.zip" -o "$XCODEGEN_DIR/xcodegen.zip"
  rm -rf "$XCODEGEN_DIR/xcodegen"
  unzip -o "$XCODEGEN_DIR/xcodegen.zip" -d "$XCODEGEN_DIR" >/dev/null
fi

cd "$IOS_DIR"
"$XCODEGEN_BIN" generate

mkdir -p .cache/home .cache/xcode
HOME="$IOS_DIR/.cache/home" CFFIXED_USER_HOME="$IOS_DIR/.cache/home" \
  xcodebuild \
  -project SampleIOSApp.xcodeproj \
  -scheme SampleIOSApp \
  -configuration Debug \
  -destination "generic/platform=iOS" \
  -derivedDataPath "$IOS_DIR/.cache/xcode" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  build

echo "iOS build succeeded: ios-sample-app/.cache/xcode/Build/Products/Debug-iphoneos/SampleIOSApp.app"
