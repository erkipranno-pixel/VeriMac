# TDD evidence: Phase 3, iPhone app

> Written when the project was called **UsedMacCheck**; it was renamed **VeriMac** on 2026-12-17.
> Names in the commands and paths below are the old ones.

**Source plan:** agreed in conversation on 2026-12-17 (no plan file). The user uses an iPhone and chose a
native iPhone app, built with Xcode, that can be published later. The app scans the Mac app's QR code,
keeps a list of checked Macs and walks through the manual checks. The journeys below were written during
this TDD run.
**Test command:** `./scripts/test.sh` (wraps `swift test`; with Xcode installed it adds nothing).

## User journeys

1. As a buyer, I want to scan the Mac's QR code with my iPhone and see the same verdict and results.
2. As a buyer, I want each result explained in plain words, with what to do about it, worst first.
3. As a buyer, I want a checklist of the things software can't check, with the serial number to compare.
4. As a buyer comparing several Macs, I want each one kept on my iPhone with my ticks and notes.
5. As a buyer with an older iPhone app, I want a QR code from a newer Mac app to say "update", not fail
   silently or show wrong results.

## Design

All logic is in a Swift package target, `UsedMacCheckShared` (Foundation only, so it builds for iOS and
macOS). It is tested on the Mac with the rest of the project. The Xcode project
(`iOS/UsedMacCheckCompanion.xcodeproj`) holds only SwiftUI screens and the camera scanner, which depend
on that package. The Mac app's QR code text now comes from the same `ReportSummary` type, so both apps
read and write one format.

## Stages

| Stage | What happened | Command | Result |
|---|---|---|---|
| RED | Tests for reading a scanned code, the check catalog, shared wording, the manual checklist and the saved list | `./scripts/test.sh` | Compile-time RED: missing `ReportSummary` (in the shared module), `CheckedMacList`, `ManualChecklist`, `CheckCatalog`, `SummaryStatus`, `SummaryVerdict` |
| GREEN | Shared module implemented; the Mac app's QR code uses it | `./scripts/test.sh` | `✔ Test run with 186 tests in 35 suites passed` |
| Coverage | | `./scripts/test.sh --enable-code-coverage` | `ReportSummary.swift` only 61.6% of lines: headings, icon names, verdict colours and same-result ordering had no test |
| Tests added | Tests for those parts. The code already existed, so they passed on the first run (no RED). One checks every icon name is a real SF Symbol | `./scripts/test.sh` | `✔ Test run with 21 tests in 5 suites passed` (shared tests), 190 in all |
| Refactor | The Mac app's results screen now takes its section headings and icons from the shared module, so the two apps can't drift apart | `./scripts/test.sh` and `swift build --product UsedMacCheckApp` | 190 tests pass; `Build complete!` |
| Coverage | | `./scripts/test.sh --enable-code-coverage` | Lines: `ReportSummary.swift` 98.63%, `CheckCatalog.swift`, `CheckedMacList.swift` and `ManualChecklist.swift` 100%; whole project 96.84% |
| Build | iPhone app for the Simulator | `xcodebuild -scheme UsedMacCheckCompanion -destination 'generic/platform=iOS Simulator' build` | `** BUILD SUCCEEDED **` (Xcode 27.3, iOS SDK 27.3) |
| Build | iPhone app for a device | the same with `generic/platform=iOS -allowProvisioningUpdates` | Stopped at signing: "requires a development team". No Apple ID was in Xcode yet |
| Script | `scripts/install-iphone.sh` with no Apple ID in Xcode | `./scripts/install-iphone.sh` | Exits with steps to add the Apple ID; the iPhone detection part, run on its own, found the connected iPhone with Developer Mode on |

## On real hardware (Apple-chip Mac14,10, macOS 27.2; iPhone 15 Pro Max)

| What | How | Result |
|---|---|---|
| Mac app on an Apple-chip Mac | Installed in /Applications; Run check; screenshots | Results correct: 1 needs attention (background services), 2 couldn't verify, 11 good |
| Port test with an iPhone | The app's port test, iPhone replugged | "Port 1: iPhone, USB 2 (480 Mb/s)" in the results. On Apple chips each USB-C port is its own bus, and the port was told apart correctly |
| iPhone seen by Xcode | `xcrun devicectl list devices` | Paired, connected over the cable, Developer Mode on |
| Install script | `./scripts/install-iphone.sh` after the Apple ID was added in Xcode | Found the free Personal Team and saved it, built, signed and installed the app. Opening it was refused until the developer was trusted on the iPhone, as expected; the script printed those steps |
| App starts | `xcrun devicectl device process launch`, after the user trusted the developer | Launched and still running 3 s later |
| Scanning | The user scanned the Mac app's QR code with the iPhone app | The user reported "Scanned fine" |

## What the tests guarantee

| # | Guarantee | Tests |
|---|---|---|
| 1 | The Mac app's QR text reads back as a report, with leading and trailing whitespace ignored | `SharedTests.swift` › Reading a scanned QR code |
| 2 | A code from a newer format says "newer"; a web link, an empty or a partial code is "not a report" | › Reading a scanned QR code |
| 3 | The iPhone's check list has the same ids, order and titles as the Mac's checks; each has an explanation and an action | › Check catalog |
| 4 | Results are sorted worst first, then in the Mac's order, then unknown checks by name; an unknown result code is never shown as Good; a check unknown to the iPhone still shows | › Check catalog |
| 5 | Verdict headlines are identical to the Mac app's; section headings, order and icons are fixed, and every icon exists | › Shared wording |
| 6 | The checklist shows the serial to compare (or where to find it) and what the Mac's port test found, or that it wasn't run | › Manual checklist |
| 7 | Scanning the same Mac twice doesn't add it twice; newest first; ticks and notes are kept per Mac; delete works; the list saves and loads, and a missing file is an empty list | › Checked Macs on the iPhone |
| 8 | The Mac app's QR summary uses the shared format and stays under 1000 bytes | `AppCoreTests.swift` › QR summary |

## Known gaps

- **Checked by the user, not by screenshot.** The scan was tried and reported working by the user. I didn't
  look at the iPhone app's screens: the screen-mirroring window was on another desktop, so it might have
  shown an old picture. No iOS Simulator is installed. The **Paste** button (Universal Clipboard) hasn't
  been tried.
- The SwiftUI screens and the camera scanner (`iOS/Companion/*.swift`) have no unit tests. They hold no
  logic of their own: what they show comes from the tested shared module.
- `Library.swift` (saves after every change; keeps an unreadable file aside rather than deleting it) is
  covered only through `CheckedMacList`'s tests.
- The Mac app's new **Copy** button in the QR code window is built and installed but hasn't been clicked
  in a test.
- `scripts/install-iphone.sh` has run end to end once, with one team and one iPhone. The "several teams"
  and "Developer Mode off" branches have only been read, not run.
- The project isn't under Git, so there are no checkpoint commits; this table is the record.
