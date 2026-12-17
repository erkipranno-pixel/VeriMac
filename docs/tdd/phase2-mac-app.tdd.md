# TDD evidence: Phase 2, Mac app

> Written when the project was called **UsedMacCheck**; it was renamed **VeriMac** on 2026-12-17.
> Names in the commands and paths below are the old ones.

**Source plan:** the Phase 2 plan agreed in conversation on 2026-12-16 (no plan file): a Mac app with a
full scan through an admin password, a USB port test using the buyer's phone, a QR code and PDF export.
Thunderbolt and charge-only cable detection were added on the same day, after a live test with
another Mac. The journeys below were written during this TDD run.
**Test command:** `./scripts/test.sh` (wraps `swift test`, adding the Command Line Tools test framework path).

## User journeys

1. As a buyer, I want to run the check by clicking a button, without Terminal.
2. As a buyer, I want the checks that need an administrator password to use macOS's own password dialog,
   and only those checks to run with admin rights.
3. As a buyer, I want to plug my phone into each port and see which ports work.
4. As a buyer, I want to be told when a cable only charges, instead of waiting for nothing.
5. As a buyer, I want to take the result with me, as a PDF and as a QR code for my phone.

## Stages

| Stage | What happened | Command | Result |
|---|---|---|---|
| Refactor | Each check got a `title` (for the app's progress line) | `./scripts/test.sh` | `✔ Test run with 114 tests … passed` (unchanged) |
| RED | Tests written for option parsing, report merging, shared wording, serial number in the report, the port test, the admin scan, the QR summary and the PDF document | `./scripts/test.sh` | Compile-time RED: missing `CLIOptions`, `Report.merging`, `Verdict.headline`, `Report.serialNumber`, `ScanOptions.adminAdvice`, `Status.displayOrder` and the app-core types |
| GREEN | Scanner changes and app logic implemented | `./scripts/test.sh` | `✔ Test run with 156 tests in 28 suites passed` |
| RED | A phone already plugged in when the port test starts was silently ignored | `./scripts/test.sh` | `error: value of type 'PortTest' has no member 'alreadyConnected'` |
| GREEN | The port test names it so the app can ask for a replug; it counts once replugged | `./scripts/test.sh` | `✔ Test run with 158 tests in 28 suites passed` |
| RED | Tests for Thunderbolt devices, another Mac over Thunderbolt, and power without data | `./scripts/test.sh` | `error: cannot find 'PortConnection' in scope`, and the same for `PortSnapshot`, `ExternalPower`, `.powerWithoutData` |
| GREEN | Port test takes USB, Thunderbolt and power snapshots | `./scripts/test.sh` | `✔ Test run with 169 tests in 30 suites passed` |
| Coverage | | `./scripts/test.sh --enable-code-coverage` | Line coverage 96.58% overall; `PortTest.swift` 98.75%, `ReportDocument.swift` 99.05%, `ReportCode.swift` 93.55%, `AdminScan.swift` 90.91% |
| Build | Universal app and tool | `./scripts/build-app.sh` | `Built dist/UsedMacCheck.app 0.2.0 (x86_64 arm64)`; ad hoc signature verified with `codesign --verify --strict` |

## On a real Mac (Intel MacBookPro16,1, macOS 26.6.2)

| What | How | Result |
|---|---|---|
| USB reading | The app's USB code compiled into a small script | All 8 built-in devices (T2 chip, camera, keyboard, Touch Bar…) recognized as built-in, including one with no name |
| Phone on a cable | Same script; macOS's own USB and Thunderbolt listings checked too | Phone not seen by the app, and not seen by macOS either: the cable was only charging |
| Another Mac on a charge cable | Live watcher using the port test code; cable unplugged and plugged back in | Power went 15 W → none → 15 W, then exactly one "power without data" warning; no port wrongly counted |
| App screens | Screenshots of the running app | Welcome, scanning ("Checking Battery…") and results screens correct; the port test window opened |

## What the tests guarantee

| # | Guarantee | Tests |
|---|---|---|
| 1 | `--only` keeps the default order and rejects unknown check ids; bad options give a clear error | `Phase2Tests.swift` › Command-line options |
| 2 | A full scan replaces matching results in place, adds new ones, and marks the report as a full scan | › Merging a full scan into a report |
| 3 | The verdict wording is shared by the Terminal report, the app and the PDF; a clean result says it's "not a guarantee" | › Shared wording |
| 4 | The admin scan only runs the two checks that need it; paths with quotes and spaces are escaped so the AppleScript compiles; Cancel is recognized; non-JSON output is a failure, not a report | `AppCoreTests.swift` › Full scan with an admin password |
| 5 | The QR summary stays under 1000 bytes with all 15 checks and reads back unchanged | › QR summary |
| 6 | The PDF lists problems first, includes advice, serial and port results, says "not tested" when the port test wasn't run, and flows onto more pages when long | › PDF report text |
| 7 | Built-in Apple parts are never mistaken for a phone; an iPhone is not ignored | `PortTestTests.swift` › USB devices |
| 8 | Each port is counted once; a phone behind a hub counts once; plugging into a tested port says so | › Port test |
| 9 | Something already plugged in is named, and counts once replugged | › Port test |
| 10 | Thunderbolt devices and another Mac over Thunderbolt count as working ports; the same socket is the same port | › Port test: Thunderbolt |
| 11 | Power with no data is reported once after a short wait; not when data comes with it, not for a charger already connected, not when unplugged before the wait ends | › Port test: power without data |

## Known gaps

- Thunderbolt detection (docks, displays, another Mac over a Thunderbolt cable) is tested with simulated
  data only; no Thunderbolt device was available.
- The port test window, the QR code window, PDF export through the save dialog and the full scan's
  password dialog were not checked by screenshot: the app's window was on another desktop Space while the
  user worked in a full-screen app. The logic behind each is covered by the tests above.
- A phone on a cable that only charges can't be detected; the waiting screen suggests checking the cable.
- Not yet run on a Mac with an Apple chip.
- The SwiftUI views and the macOS readers (`SystemAccess.swift`, `AppModel.swift`) have no unit tests;
  they were checked by building, running and the live tests above.
- The project isn't under Git, so there are no checkpoint commits; this table is the record.
