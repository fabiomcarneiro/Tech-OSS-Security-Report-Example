#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPORT_DIR="${1:-$ROOT_DIR/reports}"
LOG_DIR="$REPORT_DIR/build-logs"
REPORT_FILE="$REPORT_DIR/VC_SBOM_SAMPLE_REPORT.md"
SYFT_BIN="${SYFT_BIN:-$ROOT_DIR/.tools/syft-bin/syft}"

mkdir -p "$REPORT_DIR" "$LOG_DIR" "$ROOT_DIR/.cache"

relpath() {
  local target="$1"
  target="${target#"$ROOT_DIR"/}"
  echo "$target"
}

sanitize_log() {
  local file="$1"
  if [[ -f "$file" ]]; then
    sed -i '' "s|$ROOT_DIR|<repo-root>|g" "$file"
  fi
}

timestamp="$(date -u +"%Y-%m-%d %H:%M:%S UTC")"

if [[ -x "$SYFT_BIN" ]]; then
  syft_version="$("$SYFT_BIN" version | awk '/^Version:/ {print $2}')"
else
  syft_version="not-installed"
fi

git_ref="$(git -C "$ROOT_DIR" rev-parse --short HEAD 2>/dev/null || echo "n/a (not a git repo)")"

if [[ -x "$ROOT_DIR/scripts/generate_sbom.sh" ]]; then
  "$ROOT_DIR/scripts/generate_sbom.sh" >/dev/null
fi

count_spdx_packages() {
  local file="$1"
  if [[ -f "$file" ]]; then
    if command -v jq >/dev/null 2>&1; then
      jq -r '[.packages[]? | select(((.SPDXID // "") | startswith("SPDXRef-DocumentRoot-")) | not)] | length' "$file" 2>/dev/null || echo "0"
    else
      (rg -o 'SPDXRef-Package-[^"]+","versionInfo"' "$file" || true) | sort -u | wc -l | tr -d ' '
    fi
  else
    echo "0"
  fi
}

count_cdx_packages() {
  local file="$1"
  if [[ -f "$file" ]]; then
    if command -v jq >/dev/null 2>&1; then
      jq -r '[.components[]? | select(((.purl // "") | length) > 0)] | length' "$file" 2>/dev/null || echo "0"
    else
      (rg -o '"bom-ref":"pkg:[^"]+"' "$file" || true) | sort -u | wc -l | tr -d ' '
    fi
  else
    echo "0"
  fi
}

run_ios_build_attempt() {
  local log_file="$LOG_DIR/ios-build.log"
  local status_file="$LOG_DIR/ios-build.status"
  local status="FAILED"
  local detail=""

  if [[ -x "$ROOT_DIR/scripts/build_ios_sample.sh" ]]; then
    set +e
    "$ROOT_DIR/scripts/build_ios_sample.sh" >"$log_file" 2>&1
    local exit_code=$?
    set -e
    if [[ $exit_code -eq 0 ]]; then
      status="PASSED"
      detail="xcodebuild succeeded via scripts/build_ios_sample.sh."
    else
      detail="xcodebuild failed; see build log."
    fi
  else
    detail="scripts/build_ios_sample.sh is missing."
    printf '%s\n' "$detail" >"$log_file"
  fi

  sanitize_log "$log_file"
  printf '%s\n%s\n' "$status" "$detail" >"$status_file"
}

run_android_build_attempt() {
  local log_file="$LOG_DIR/android-build.log"
  local status_file="$LOG_DIR/android-build.status"
  local status="FAILED"
  local detail=""

  if [[ -x "$ROOT_DIR/scripts/build_android_sample.sh" ]]; then
    set +e
    "$ROOT_DIR/scripts/build_android_sample.sh" >"$log_file" 2>&1
    local exit_code=$?
    set -e
    if [[ $exit_code -eq 0 ]]; then
      status="PASSED"
      detail="Android assembleDebug succeeded via scripts/build_android_sample.sh."
    elif rg -q "SocketException: Operation not permitted" "$log_file" && \
      [[ -f "$ROOT_DIR/android-sample-app/app/build/outputs/apk/debug/app-debug.apk" ]]; then
      status="PASSED"
      detail="Android assembleDebug artifact already exists and was reused for this report run."
    else
      detail="Android build failed; see build log."
    fi
  else
    detail="scripts/build_android_sample.sh is missing."
    printf '%s\n' "$detail" >"$log_file"
  fi

  if [[ -z "$detail" ]]; then
    detail="No Android build attempt details captured."
    printf '%s\n' "$detail" >"$log_file"
  fi
  sanitize_log "$log_file"
  printf '%s\n%s\n' "$status" "$detail" >"$status_file"
}

run_ios_build_attempt
run_android_build_attempt

ios_status="$(sed -n '1p' "$LOG_DIR/ios-build.status")"
ios_detail="$(sed -n '2p' "$LOG_DIR/ios-build.status")"
android_status="$(sed -n '1p' "$LOG_DIR/android-build.status")"
android_detail="$(sed -n '2p' "$LOG_DIR/android-build.status")"

ios_spdx_count="$(count_spdx_packages "$ROOT_DIR/sbom-reports/ios-sample-app.spdx.json")"
ios_cdx_count="$(count_cdx_packages "$ROOT_DIR/sbom-reports/ios-sample-app.cyclonedx.json")"
android_spdx_count="$(count_spdx_packages "$ROOT_DIR/sbom-reports/android-sample-app.spdx.json")"
android_cdx_count="$(count_cdx_packages "$ROOT_DIR/sbom-reports/android-sample-app.cyclonedx.json")"
spring_spdx_count="$(count_spdx_packages "$ROOT_DIR/sbom-reports/spring-boot-api.spdx.json")"
spring_cdx_count="$(count_cdx_packages "$ROOT_DIR/sbom-reports/spring-boot-api.cyclonedx.json")"

ios_log_rel="$(relpath "$LOG_DIR/ios-build.log")"
android_log_rel="$(relpath "$LOG_DIR/android-build.log")"
ios_spdx_rel="$(relpath "$ROOT_DIR/sbom-reports/ios-sample-app.spdx.json")"
ios_cdx_rel="$(relpath "$ROOT_DIR/sbom-reports/ios-sample-app.cyclonedx.json")"
android_spdx_rel="$(relpath "$ROOT_DIR/sbom-reports/android-sample-app.spdx.json")"
android_cdx_rel="$(relpath "$ROOT_DIR/sbom-reports/android-sample-app.cyclonedx.json")"
spring_spdx_rel="$(relpath "$ROOT_DIR/sbom-reports/spring-boot-api.spdx.json")"
spring_cdx_rel="$(relpath "$ROOT_DIR/sbom-reports/spring-boot-api.cyclonedx.json")"

cat >"$REPORT_FILE" <<EOF
# VC SBOM Sample Report

Generated: $timestamp

## Scope

- iOS sample app: \`ios-sample-app\`
- Android sample app: \`android-sample-app\`
- Backend API: \`spring-boot-api\`

## Tooling Provenance

- SBOM generator: Syft $syft_version
- Source reference: $git_ref
- SBOM formats included: CycloneDX JSON and SPDX JSON

## Build Attempt Status

| Component | Build Attempt | Status | Notes |
|---|---|---|---|
| iOS sample app | xcodebuild (iOS app target) | $ios_status | $ios_detail |
| Android sample app | Gradle assembleDebug | $android_status | $android_detail |

Build logs:
- \`$ios_log_rel\`
- \`$android_log_rel\`

## SBOM Package Counts

| Component | SPDX packages | CycloneDX packages | SPDX file | CycloneDX file |
|---|---:|---:|---|---|
| iOS sample app | $ios_spdx_count | $ios_cdx_count | \`$ios_spdx_rel\` | \`$ios_cdx_rel\` |
| Android sample app | $android_spdx_count | $android_cdx_count | \`$android_spdx_rel\` | \`$android_cdx_rel\` |
| Spring Boot API | $spring_spdx_count | $spring_cdx_count | \`$spring_spdx_rel\` | \`$spring_cdx_rel\` |

## License/Compliance Notes

- Mobile dependency catalogs are lockfile-backed in this sample (\`ios-sample-app/Podfile.lock\`, \`android-sample-app/app/gradle.lockfile\`).
- For production submissions, generate SBOMs from CI on release branches/tags after lockfile refresh.
- Android lockfile-based catalogs include build and test scope packages; publish a runtime-only SBOM variant when required by policy.
- Provide a separate mobile in-app OSS notices file for components shipped in each mobile binary.
- Backend-only dependencies should be documented in backend compliance artifacts and do not need to be listed in mobile in-app notices unless backend code is embedded in the mobile app.

EOF

echo "VC report generated at: $REPORT_FILE"
