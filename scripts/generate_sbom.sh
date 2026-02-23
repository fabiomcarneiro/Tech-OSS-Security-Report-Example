#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SYFT_BIN="${SYFT_BIN:-$ROOT_DIR/.tools/syft-bin/syft}"
OUT_DIR="${1:-$ROOT_DIR/sbom-reports}"

if [[ ! -x "$SYFT_BIN" ]]; then
  echo "Syft binary not found or not executable: $SYFT_BIN"
  echo "Install locally first (example in SYFT_SBOM_GUIDE.md)."
  exit 1
fi

mkdir -p "$OUT_DIR"
mkdir -p "$ROOT_DIR/.cache/syft"

sanitize_output() {
  local file="$1"
  if [[ -f "$file" ]]; then
    sed -i '' "s|$ROOT_DIR|<repo-root>|g" "$file"
  fi
}

run_syft() {
  local target="$1"
  local basename="$2"
  local source_name="$3"
  local source_version="$4"
  local out_spdx="$OUT_DIR/$basename.spdx.json"
  local out_cdx="$OUT_DIR/$basename.cyclonedx.json"

  SYFT_CHECK_FOR_APP_UPDATE=false XDG_CACHE_HOME="$ROOT_DIR/.cache" \
    "$SYFT_BIN" scan "dir:$target" \
    --source-name "$source_name" \
    --source-version "$source_version" \
    -o "spdx-json=$out_spdx"
  SYFT_CHECK_FOR_APP_UPDATE=false XDG_CACHE_HOME="$ROOT_DIR/.cache" \
    "$SYFT_BIN" scan "dir:$target" \
    --source-name "$source_name" \
    --source-version "$source_version" \
    -o "cyclonedx-json=$out_cdx"

  sanitize_output "$out_spdx"
  sanitize_output "$out_cdx"
}

IOS_VERSION="${IOS_VERSION:-1.0.0}"
ANDROID_VERSION="${ANDROID_VERSION:-1.0.0}"
SPRING_VERSION="${SPRING_VERSION:-0.0.1-SNAPSHOT}"

run_syft "$ROOT_DIR/ios-sample-app" "ios-sample-app" "ios-sample-app" "$IOS_VERSION"
run_syft "$ROOT_DIR/android-sample-app" "android-sample-app" "android-sample-app" "$ANDROID_VERSION"
run_syft "$ROOT_DIR/spring-boot-api" "spring-boot-api" "spring-boot-api" "$SPRING_VERSION"

echo "SBOM reports generated in: $OUT_DIR"
ls -lh "$OUT_DIR"
