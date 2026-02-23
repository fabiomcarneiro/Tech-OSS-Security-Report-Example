# Syft SBOM Guide

This guide shows how to generate investor-ready SBOM artifacts with Syft.

## SBOM vs SPDX vs CycloneDX

- SBOM = the inventory concept (software components + versions + metadata).
- SPDX and CycloneDX = two standard SBOM formats.
- We generate both because different tools/audiences prefer different standards:
  - CycloneDX is commonly used by AppSec and vulnerability tooling.
  - SPDX is commonly used for legal/compliance and open-source governance workflows.

## What do investors expect?

Zipped SBOMs with:

1. A one-page summary (`SBOM_SUMMARY.md`) listing:
   - products covered (iOS app, Android app, backend),
   - generation date/time,
   - Syft version used,
   - commit SHA/tag scanned,
   - top-level dependency counts and notable licenses.
2. Raw machine-readable SBOMs:
   - `*.cyclonedx.json`
   - `*.spdx.json`
3. Reproducible command used (from this guide/script).

Investors usually do not read raw JSON manually. Their technical reviewers ingest SBOMs into security/compliance tools and review your summary document.

Recommended delivery package:

1. Executive summary (`.pdf` preferred for external sharing, `.md` acceptable internally).
2. Raw SBOM files (`.spdx.json` and `.cyclonedx.json`) for each product.
3. Build logs and exact generation command/script for reproducibility.

## 1) One-time local setup (inside repo)

```bash
cd <repo-root>
mkdir -p .tools/syft-bin
cd .tools/syft-bin
curl -sS -L https://api.github.com/repos/anchore/syft/releases/latest -o latest.json
arch=$(uname -m); [ "$arch" = "arm64" ] && platform=darwin_arm64 || platform=darwin_amd64
version=$(rg -o '"tag_name"\\s*:\\s*"v[^"]+"' latest.json | head -n1 | sed -E 's/.*"(v[^"]+)"/\1/')
asset="syft_${version#v}_${platform}.tar.gz"
curl -fL "https://github.com/anchore/syft/releases/download/${version}/${asset}" -o "$asset"
tar -xzf "$asset"
./syft version
```

## 2) Resolve dependencies first (important for complete SBOMs)

Run the package manager resolution step before scanning.

### iOS repos

- CocoaPods:
```bash
pod install
```
- SwiftPM:
```bash
xcodebuild -resolvePackageDependencies -project <YourProject>.xcodeproj
```

### Android repos

```bash
./gradlew dependencies
```

If your project uses Gradle dependency locks:
```bash
./gradlew dependencies --write-locks
```

### Spring Boot / Maven repos

```bash
./mvnw -q dependency:resolve
```

## 3) Validate real builds (recommended before investor report)

Use the bundled scripts:

```bash
cd <repo-root>
./scripts/build_ios_sample.sh
./scripts/build_android_sample.sh
```

Notes:
- Android script bootstraps local tooling under `.tools/android/` (Gradle + Android SDK), then runs `assembleDebug`.
- iOS script generates `SampleIOSApp.xcodeproj` (via local XcodeGen) and runs `xcodebuild` with code signing disabled.

## 4) Generate SBOMs

```bash
cd <repo-root>
./scripts/generate_sbom.sh
```

Optional version overrides for release builds:

```bash
IOS_VERSION=1.0.3 ANDROID_VERSION=1.0.3 SPRING_VERSION=1.0.3 ./scripts/generate_sbom.sh
```

Outputs:
- `sbom-reports/*.spdx.json`
- `sbom-reports/*.cyclonedx.json`

## 5) Example reports in this repo

- SPDX: `sbom-reports/spring-boot-api.spdx.json`
- CycloneDX: `sbom-reports/spring-boot-api.cyclonedx.json`

Current sample reports catalog lockfile-backed dependencies for iOS/Android and Maven dependencies for Spring Boot.

## 6) Generate a VC-facing summary report

```bash
cd <repo-root>
./scripts/generate_vc_sample_report.sh
```

Output:
- `reports/VC_SBOM_SAMPLE_REPORT.md`
- `reports/build-logs/*`

This summary includes:
- SBOM generation provenance,
- iOS/Android build attempt status,
- package counts per component and format.

## 7) Build a VC delivery bundle (Markdown + SBOM + optional PDF)

```bash
cd <repo-root>
./scripts/generate_vc_bundle.sh
```

Outputs:
- `reports/vc-package/` (bundle directory with report, logs, SBOM files, Typst source)
- `reports/VC_SBOM_DELIVERY.zip` (or `.tar.gz` if `zip` is unavailable)
- `reports/vc-package/VC_SBOM_EXEC_SUMMARY.pdf` only if `typst` is installed

## Typst or Markdown?

- Use Markdown for internal speed and easy diff/review in git.
- Use PDF for the investor-facing summary packet.
- Typst is a good lightweight option for generating the PDF reproducibly from source.
- Best practice: send both:
  - `VC_SBOM_EXEC_SUMMARY.pdf` (human-readable summary)
  - raw `sbom-reports/*.json` files (machine-ingestible evidence)

## Mobile and backend scope guidance

- In-app mobile OSS notices should include libraries shipped inside each mobile app binary.
- Backend dependencies should be disclosed in backend compliance artifacts and backend SBOMs.
- Do not mix backend-only dependencies into mobile in-app notices unless backend code is embedded in the app.

## Publish checklist (copy/paste)

```bash
# 1) Confirm sensitive/generated files are ignored
cat .gitignore

# 2) Clean generated outputs before publishing (optional but recommended)
rm -rf .cache .tools sbom-reports reports ios-sample-app/.build android-sample-app/.gradle spring-boot-api/target

# 3) Recreate only docs/scripts needed for contributors
mkdir -p reports sbom-reports

# 4) Commit and push
git add .
git commit -m "Add sample apps + SBOM generation guide/scripts"
git push
```
