# iOS Sample App

This is a minimal SwiftUI sample app scaffold with multiple dependency manifests.
Some dependencies are intentionally unused in code to support dependency scanning tests.

## Included dependency manifests

- `Podfile`
- `Podfile.lock`
- `Cartfile`
- `Package.swift`

`Podfile.lock` is committed intentionally so Syft can produce non-empty dependency SBOMs from source scans.
