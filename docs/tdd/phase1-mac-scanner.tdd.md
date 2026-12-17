# TDD evidence: Phase 1, Mac scanner

> Written when the project was called **UsedMacCheck**; it was renamed **VeriMac** on 2026-12-17.
> Names in the commands and paths below are the old ones.

**Source plan:** the Phase 1 plan agreed in conversation on 2026-12-16 (no plan file). The journeys
below were written during this TDD run.
**Test command:** `./scripts/test.sh` (wraps `swift test`, adding the Command Line Tools test framework path).

## User journeys

1. As a buyer, I want to know whether this is a real Mac, so I don't buy a PC disguised as one.
2. As a buyer, I want to know whether the Mac is locked to someone's Apple ID or an organization, so it
   can't be taken away from me later.
3. As a buyer, I want to know whether someone else can control or watch the Mac remotely.
4. As a buyer, I want to know whether the Mac's protections were turned off or tampered with.
5. As a buyer, I want the battery's wear, so I can factor it into the price.
6. As a buyer, I want a clear summary sorted by severity that never overclaims, and a way to hide
   personal data.

## Stages

| Stage | What happened | Command | Result |
|---|---|---|---|
| RED | 99 tests written against placeholder checks that always return "Couldn't verify" | `./scripts/test.sh` | `✘ Test run with 99 tests in 16 suites failed … with 116 issues`. The failures were wrong status or summary values, not setup errors. |
| GREEN | All 15 checks, masking, scanner and Terminal renderer implemented | `./scripts/test.sh` | `✔ Test run with 99 tests in 16 suites passed` |
| RED (bug found in review) | Intel Mac reported "Good" when the driver list couldn't be read (silent failure) | `./scripts/test.sh` | `✘ … 101 tests … failed … with 2 issues` |
| GREEN | Unreadable driver list now gives "Couldn't verify" on Intel Macs | `./scripts/test.sh` | `✔ Test run with 101 tests in 16 suites passed` |
| Coverage gap | Integration tests added for the real-process layer (written after the code, so no RED step) | `./scripts/test.sh --enable-code-coverage` | `✔ Test run with 114 tests in 19 suites passed`; line coverage 96.18% |
| Real Mac | Release binary run on an Intel MacBookPro16,1 with macOS 26.6.2 | `usedmaccheck --redact --no-color` | 15 findings in about 2.4 s; results matched the machine's real state |
| Real Mac, full scan | Universal binary run with an admin password in the user's own Terminal | `sudo ./dist/usedmaccheck` | Organization claim and firmware password both came back Good (Apple's answers were recognized); with `sudo`, the user's own home folder was still found for the Apple ID and background-service checks |

## What the tests guarantee

| # | Guarantee | Tests |
|---|---|---|
| 1 | Apple chip, or Intel with T2 and no Hackintosh traces, is Good; older Intel is Couldn't verify | `HardwareChecksTests.swift` › Real Apple hardware |
| 2 | AMD CPU, Hackintosh drivers, OpenCore, Hackintosh startup arguments and virtual machines are Problems | same suite |
| 3 | Missing or placeholder serial is a Problem; a valid one asks for a manual check at checkcoverage.apple.com | › Model and serial number |
| 4 | Activation Lock on with no Find My account here is a Problem; on with this account's Find My is Needs attention | `OwnershipChecksTests.swift` › Activation Lock |
| 5 | DEP or MDM enrollment is a Problem; the organization's name is shown when Apple reports one | › Company management, › Claimed by an organization |
| 6 | Hidden accounts are a Problem; extra accounts are Needs attention; the Guest account is ignored | › User accounts |
| 7 | Running remote-control or MDM agents are Problems; sharing services and installed tools are Needs attention; Apple's `parsecd` isn't mistaken for Parsec | `ControlChecksTests.swift` |
| 8 | SIP off or custom, and an unsealed system, are Problems; Gatekeeper off is Needs attention | `SecurityChecksTests.swift` |
| 9 | Battery thresholds: over 1000 cycles, under 80% capacity or "service" are Problems; over 800 cycles or under 85% are Needs attention | `HardwareChecksTests.swift` › Battery |
| 10 | Unreadable or unfamiliar output always gives Couldn't verify, never Good | failure-case tests in every suite |
| 11 | Emails are always partly masked; `--redact` hides serial, emails and account names | `ReportTests.swift` › Masking, plus redaction tests per check |
| 12 | The report lists Problems first and Good last, and a clean report says it's "not a guarantee" | `ReportTests.swift` › Text report |
| 13 | Commands have a timeout, large output doesn't deadlock, missing tools don't crash, output is in the C locale | `IntegrationTests.swift` |

## Known gaps

- Fixtures for Apple-chip battery capacity, installed configuration profiles, and the "claimed" and
  "password set" answers are based on documentation, not captured from a real Mac. Unrecognized output
  falls back to Couldn't verify.
- Not yet run on a Mac with an Apple chip.
- The project isn't under Git, so there are no checkpoint commits; this table is the record.
