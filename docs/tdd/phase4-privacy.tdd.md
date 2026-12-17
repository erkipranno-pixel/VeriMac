# TDD evidence: Phase 4, privacy hardening for publishing

**Source plan:** [docs/PUBLISHING-PLAN.md](../PUBLISHING-PLAN.md) §4, from the user's request on 2026-12-17
to make the app safe to publish so that "nobody is able to steal someone's info".
**Test command:** `./scripts/test.sh`

## User journeys

1. As a seller, I want my account names and Apple ID kept out of what a stranger's app shows or exports.
2. As a buyer, I still want the serial number, to compare with the case and Apple's coverage page.
3. As a command-line user, I want the Terminal tool to keep working as before (`--redact` is my choice).
4. As a seller, I want the app gone when the buyer leaves.
5. As a buyer, I want my phone kept safe from the seller's Mac during the port test.
6. As a buyer, I want my saved list unreadable if my phone is lost while locked.

## Task report

| # | Behaviour | How it was proved | Result |
|---|---|---|---|
| 1 | `ScanOptions(hidePeople: true)` fully masks account names (regular and hidden) and the Apple ID, and keeps the verdicts | `Tests/VeriMacKitTests/PrivacyTests.swift`: `accountNamesAreMasked`, `hiddenAccountNamesAreMasked`, `theAppleIDIsFullyMasked` | RED, then GREEN |
| 2 | The serial number is kept in the finding and the report | `theSerialNumberIsKept` | RED, then GREEN |
| 3 | Defaults unchanged for the command line; `--redact` still masks people | `theCommandLineToolStillShowsEverythingByDefault`, plus the existing redaction tests | RED, then GREEN |
| 4 | The Mac app scans with `hidePeople: true` | `Sources/VeriMacApp/AppModel.swift` `runScan()`; app builds | Build only (UI target has no tests) |
| 5 | "Remove VeriMac from This Mac…" moves the app to the Trash and quits; if it can't (app run from a read-only location), it says how to remove it by hand | `AppModel.removeFromThisMac()`; app builds | Build only; **not run**, since it would trash the app |
| 6 | Port test tells iPhone users to tap Don't Trust; welcome screen has a "For the seller" note | `Sheets.swift`, `ContentView.swift`; app builds | Build only; screens not looked at |
| 7 | On iOS the saved list is written with `.completeFileProtection` | `CheckedMacList.writeOptions` (`#if os(iOS)`); iPhone app builds for the Simulator | Build only; the attribute can't be checked from macOS tests |

## Evidence

RED (`./scripts/test.sh`, before the change; compile-time RED):

```
error: extra argument 'hidePeople' in call
error: value of type 'ScanOptions' has no member 'hidePeople'
error: value of type 'ScanOptions' has no member 'masksPeople'
```

GREEN (same command, after):

```
✔ Test run with 21 tests in 5 suites passed
✔ Test run with 133 tests in 24 suites passed
✔ Test run with 41 tests in 7 suites passed
```

195 tests in total (190 before).

Builds: `swift build --product VeriMacApp` (complete), `./scripts/build-app.sh` ("Built dist/VeriMac.app 0.4.0
(x86_64 arm64)"), `xcodebuild … -scheme VeriMacPhone -destination 'generic/platform=iOS Simulator'` (exit 0),
`./scripts/release.sh` (writes `dist/VeriMac.zip` and its checksum, unsigned).

## Coverage

`./scripts/test.sh --enable-code-coverage`, then `llvm-cov report` over the three test bundles:

| File | Lines |
|---|---|
| VeriMacKit/Checks/OwnershipChecks.swift | 96.77% |
| VeriMacKit/Core/CheckContext.swift | 96.97% |
| VeriMacKit/Core/Mask.swift | 93.75% |
| VeriMacShared/CheckedMacList.swift | 100.00% |
| **Whole project** | **96.84%** |

## Known gaps

- Rows 4–7 change SwiftUI screens or platform behaviour and are covered only by successful builds.
- The new screens and the About window haven't been looked at on screen yet.
- The GitHub workflows have only been checked as valid YAML; they first run on GitHub.
