#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPORT_DIR="$ROOT_DIR/reports"
SBOM_DIR="$ROOT_DIR/sbom-reports"
BUNDLE_DIR="${1:-$REPORT_DIR/vc-package}"

count_spdx_packages() {
  local file="$1"
  if [[ -f "$file" ]] && command -v jq >/dev/null 2>&1; then
    jq -r '[.packages[]? | select(((.SPDXID // "") | startswith("SPDXRef-DocumentRoot-")) | not)] | length' "$file" 2>/dev/null || echo "0"
  else
    echo "0"
  fi
}

count_cdx_packages() {
  local file="$1"
  if [[ -f "$file" ]] && command -v jq >/dev/null 2>&1; then
    jq -r '[.components[]? | select(((.purl // "") | length) > 0)] | length' "$file" 2>/dev/null || echo "0"
  else
    echo "0"
  fi
}

mkdir -p "$BUNDLE_DIR" "$BUNDLE_DIR/sbom-reports" "$BUNDLE_DIR/build-logs"

"$ROOT_DIR/scripts/generate_vc_sample_report.sh" "$REPORT_DIR" >/dev/null

cp "$REPORT_DIR/VC_SBOM_SAMPLE_REPORT.md" "$BUNDLE_DIR/VC_SBOM_SAMPLE_REPORT.md"
cp "$REPORT_DIR/build-logs/ios-build.log" "$BUNDLE_DIR/build-logs/ios-build.log"
cp "$REPORT_DIR/build-logs/android-build.log" "$BUNDLE_DIR/build-logs/android-build.log"

for f in \
  ios-sample-app.spdx.json \
  ios-sample-app.cyclonedx.json \
  android-sample-app.spdx.json \
  android-sample-app.cyclonedx.json \
  spring-boot-api.spdx.json \
  spring-boot-api.cyclonedx.json; do
  if [[ -f "$SBOM_DIR/$f" ]]; then
    cp "$SBOM_DIR/$f" "$BUNDLE_DIR/sbom-reports/$f"
  fi
done

ios_spdx_count="$(count_spdx_packages "$SBOM_DIR/ios-sample-app.spdx.json")"
ios_cdx_count="$(count_cdx_packages "$SBOM_DIR/ios-sample-app.cyclonedx.json")"
android_spdx_count="$(count_spdx_packages "$SBOM_DIR/android-sample-app.spdx.json")"
android_cdx_count="$(count_cdx_packages "$SBOM_DIR/android-sample-app.cyclonedx.json")"
spring_spdx_count="$(count_spdx_packages "$SBOM_DIR/spring-boot-api.spdx.json")"
spring_cdx_count="$(count_cdx_packages "$SBOM_DIR/spring-boot-api.cyclonedx.json")"

summary_typ="$BUNDLE_DIR/VC_SBOM_EXEC_SUMMARY.typ"
summary_pdf="$BUNDLE_DIR/VC_SBOM_EXEC_SUMMARY.pdf"
generated_at="$(date -u +"%Y-%m-%d %H:%M:%S UTC")"

cat >"$summary_typ" <<TYP
#set page(margin: 1in)
#set text(font: "New Computer Modern", size: 10pt)

= VC SBOM Executive Summary

Generated: $generated_at

This bundle contains software bill of materials (SBOM) artifacts for three sample deliverables.

== Dependency Counts

#table(
  columns: 3,
  align: (left, right, right),
  stroke: .5pt,
  inset: 6pt,
  [Component], [SPDX packages], [CycloneDX packages],
  [iOS sample app], [$ios_spdx_count], [$ios_cdx_count],
  [Android sample app], [$android_spdx_count], [$android_cdx_count],
  [Spring Boot API], [$spring_spdx_count], [$spring_cdx_count],
)

== Files Included

- #link("VC_SBOM_SAMPLE_REPORT.md")[VC_SBOM_SAMPLE_REPORT.md]
- #link("build-logs/ios-build.log")[build-logs/ios-build.log]
- #link("build-logs/android-build.log")[build-logs/android-build.log]
- #link("sbom-reports/ios-sample-app.spdx.json")[sbom-reports/ios-sample-app.spdx.json]
- #link("sbom-reports/ios-sample-app.cyclonedx.json")[sbom-reports/ios-sample-app.cyclonedx.json]
- #link("sbom-reports/android-sample-app.spdx.json")[sbom-reports/android-sample-app.spdx.json]
- #link("sbom-reports/android-sample-app.cyclonedx.json")[sbom-reports/android-sample-app.cyclonedx.json]
- #link("sbom-reports/spring-boot-api.spdx.json")[sbom-reports/spring-boot-api.spdx.json]
- #link("sbom-reports/spring-boot-api.cyclonedx.json")[sbom-reports/spring-boot-api.cyclonedx.json]

== Notes for Reviewers

- SPDX and CycloneDX describe the same inventory in different interoperable formats.
- SPDX is commonly consumed by legal/open-source governance workflows.
- CycloneDX is commonly consumed by security and vulnerability tooling.
TYP

if command -v typst >/dev/null 2>&1; then
  typst compile "$summary_typ" "$summary_pdf" >/dev/null
  pdf_status="generated"
else
  pdf_status="skipped (typst not installed)"
fi

archive_path="$REPORT_DIR/VC_SBOM_DELIVERY.zip"
if command -v zip >/dev/null 2>&1; then
  rm -f "$archive_path"
  (
    cd "$REPORT_DIR"
    zip -qr "$(basename "$archive_path")" "$(basename "$BUNDLE_DIR")"
  )
  archive_msg="$archive_path"
else
  archive_path="$REPORT_DIR/VC_SBOM_DELIVERY.tar.gz"
  rm -f "$archive_path"
  tar -C "$REPORT_DIR" -czf "$archive_path" "$(basename "$BUNDLE_DIR")"
  archive_msg="$archive_path"
fi

echo "VC bundle directory: $BUNDLE_DIR"
echo "Typst PDF: $pdf_status"
echo "Delivery archive: $archive_msg"
