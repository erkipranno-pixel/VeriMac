<p align="center"><img src="assets/verimac-icon.png" width="128" height="128" alt="VeriMac logo"></p>

<h1 align="center">VeriMac</h1>

<p align="center"><b>Check a used Mac before you pay for it.</b></p>

VeriMac looks for signs that a second-hand Mac is **fake, locked to someone else's Apple ID, managed by a
company, or remotely controlled**, and sorts every result into **Problem**, **Needs attention**,
**Couldn't verify (check by hand)** or **Good**. It runs on the Mac you're looking at for about a minute,
changes nothing, and sends nothing anywhere. A QR code then takes the result to your phone.

> A clean report means *no red flags were found*. It is not a guarantee: VeriMac relies on the Mac's own
> software, which the seller controls. Always do [the buying routine](#the-buying-routine) too.

- **Mac app:** runs the checks, tests the USB-C ports, shows the QR code, exports a PDF.
- **Web page for your phone:** scan the QR code with your phone's camera and the result opens there, with
  the checks only a person can do (keyboard, screen, serial on the case…). Nothing to install; works on
  iPhone and Android.
- **iPhone app (optional):** the same, as an app you build yourself with Xcode.
- **Command-line tool:** the same checks in Terminal.

## At the seller's: how it works

1. **Get VeriMac onto the seller's Mac**, with the seller's OK, as described in
   [Install with Terminal](#install-with-terminal-about-a-minute). It's one app, about 5 MB.
2. **Run check.** About 30 seconds. **Full scan…** additionally asks Apple whether a company owns the Mac;
   the seller types their administrator password in macOS's own dialog.
3. **QR code.** Point your phone's camera at it and tap the link. VeriMac's web page opens with the result
   and keeps it on your phone. Nothing went over Wi-Fi or Bluetooth between the two devices, so there's
   nothing to pair and nobody nearby can connect to either: you choose the Mac by pointing your camera at
   its screen.
4. **Test USB ports.** Plug your phone into each port in turn. If your iPhone asks
   **"Trust This Computer?", tap Don't Trust**: the port still counts, and the seller's Mac can't reach
   your phone.
5. **VeriMac › Remove VeriMac from This Mac.** It moves itself to the Trash.

The seller sees a short note explaining that VeriMac only reads, and that their account names and Apple
ID are hidden from the report.

### Install with Terminal (about a minute)

VeriMac isn't notarized by Apple (a paid yearly service), so macOS blocks it when it's downloaded with a
browser. Downloading it with this Terminal command avoids that, and needs no password.

1. On the Mac you're checking, open Safari and go to **github.com/erkipranno-pixel/VeriMac**. Scroll down
   to this command and click the copy button in its corner:

   ```bash
   cd "$(mktemp -d)" && curl -fsSLO https://github.com/erkipranno-pixel/VeriMac/releases/latest/download/VeriMac.zip -O https://github.com/erkipranno-pixel/VeriMac/releases/latest/download/VeriMac.zip.sha256 && shasum -a 256 -c VeriMac.zip.sha256 && ditto -xk VeriMac.zip . && open VeriMac.app
   ```

2. Press **⌘ Space**, type **Terminal** and press **Return**.
3. Press **⌘V** to paste, then **Return**.

   If macOS says **"Possible malware, Paste blocked"**: it warns like this about commands copied from
   websites on Macs where Terminal is rarely used, because scammers use that trick. Make sure you copied the
   command from this page and that it only downloads from `https://github.com/erkipranno-pixel/VeriMac/`,
   then click **Paste Anyway**.
4. After a few seconds Terminal shows `VeriMac.zip: OK` and VeriMac opens.
5. When you're done, choose **VeriMac › Remove VeriMac from This Mac** and close Terminal.

**What the command does, in order:** makes a new temporary folder, downloads VeriMac and its checksum from this
project's [Releases](../../releases/latest), checks that the download arrived intact (if not, it stops there),
unzips it and opens it. It doesn't change any settings.

**Without Terminal:** download `VeriMac.zip` from [Releases](../../releases/latest), double-click it, and try to
open VeriMac. macOS blocks it. Then go to System Settings › Privacy & Security, scroll down, click
**Open Anyway** and enter the Mac's login password
([Apple's instructions](https://support.apple.com/guide/mac-help/mh40616/mac)).

## On your phone

The QR code is a link to [VeriMac's web page](https://erkipranno-pixel.github.io/VeriMac/) with the result
packed in after `#`. Browsers never send that part of a link to any server, so the page reads the result
on your phone. It shows the verdict, model, serial number and every check with what it means and what to
do about it, worst first, plus a list of the checks software can't do and a notes field. Your checked Macs
are kept in the browser on your phone. It may clear them if you don't open the page for a while (Safari: about
a week), so to keep a result, export the PDF on the Mac or take a screenshot.
It also works offline after the first visit.

### The iPhone app (optional)

The same as an app, with the list stored encrypted by iOS. VeriMac isn't on the App Store, so you build
it yourself with Xcode (free):

1. Xcode › Settings… › Accounts: add your Apple ID.
2. Plug the iPhone in, unlock it and tap **Trust** (your own Mac, so that's fine). On the iPhone, turn on
   Settings › Privacy & Security › **Developer Mode**.
3. Run `./scripts/install-iphone.sh`. It finds your signing team, builds the app and installs it.
4. First time only: on the iPhone, Settings › General › VPN & Device Management › your Apple ID › **Trust**.

With a free Apple ID the app stops opening after 7 days; run the script again (your list is kept). If
you build it yourself, set your own `BUNDLE_ID_PREFIX` in `iOS/Config/Signing.local.xcconfig`.

## The buying routine

1. **Erase and set up in front of you.** Ask the seller to use *System Settings › General › Transfer or
   Reset › Erase All Content and Settings*, then go through setup together.
   - If setup asks for the previous owner's Apple ID, the Mac is **Activation Locked**. Walk away.
   - If a **Remote Management** screen appears, an organization controls it. Walk away.
2. Create your own account, open VeriMac and click **Run check**, then **Full scan…**.
3. Compare the serial number in the report with the sticker on the bottom of the case and the box, then
   enter it at [checkcoverage.apple.com](https://checkcoverage.apple.com). The model must match.
4. Test the ports, then the rest by hand: every key, the trackpad, the speakers, the camera, charging.

## What it checks

| Check | A **problem** means | Needs admin |
|---|---|---|
| Real Apple hardware | AMD CPU, Hackintosh drivers (Lilu, VirtualSMC…), OpenCore bootloader, Hackintosh startup arguments, virtual machine | |
| Model and serial number | Missing or placeholder serial (otherwise: compare it by hand) | |
| Activation Lock | Locked to an Apple ID that isn't signed in here | |
| Company management (MDM) | Enrolled in an organization's management | |
| Claimed by an organization | Apple says an organization owns the Mac (catches claimed but not yet enrolled Macs) | ✔ |
| Apple ID on this user account | Company-managed Apple ID signed in | |
| User accounts | Hidden user accounts | |
| Configuration profiles | An MDM profile is installed | |
| Remote access | Remote-control or management agents running (TeamViewer, AnyDesk, Jamf, Intune…) | |
| Background services | Remote-control or management software set to start automatically | |
| System Integrity Protection | Turned off or weakened | |
| Sealed system files | macOS system volume not sealed (system files may have been modified) | |
| Gatekeeper | Never a problem; "attention" when turned off | |
| Firmware password (Intel only) | A firmware password is set (blocks erase and reinstall) | ✔ |
| Battery | Over 1000 cycles, under 80% capacity, or "Service Recommended" | |

Tools are called by absolute path with `LC_ALL=C`, so the wording is the same in every language and a
fake tool earlier in `PATH` can't answer instead. When VeriMac meets output it doesn't recognize, the
result is "Couldn't verify", never "Good".

## Port test

Plug something into each USB-C port, one at a time. A port counts as working when a **USB device** (a
phone, a USB stick), a **Thunderbolt device** (dock, display, drive) or **another Mac** over a
Thunderbolt cable appears on it. If **power arrives but no data follows** within about 5 seconds, the
cable only charges or the other end is a charger.

- A phone on a charge-only cable can't be detected at all (the Mac powers the phone, so nothing comes in).
- On Intel Macs, use the same phone and cable for every port.
- Thunderbolt detection is tested in code but hasn't yet been tried with a real Thunderbolt device.

## Command line

```bash
./scripts/build-universal.sh         # dist/verimac, for Apple-chip and Intel Macs
dist/verimac                         # standard scan
sudo dist/verimac                    # full scan
```

Options: `--json`, `--redact` (hide serial, account names and emails), `--only ID[,ID…]`, `--no-color`,
`--help`, `--version`. Exit status: `0` no red flags, `1` red flags found, `2` usage error.

## Privacy and security

- Read-only: nothing on the inspected Mac is changed, and nothing is saved unless you export a PDF.
- No servers, accounts, analytics or third-party code.
- The seller's account names and Apple ID are hidden in the app, the PDF and the QR code.

Details: [PRIVACY.md](PRIVACY.md) and [SECURITY.md](SECURITY.md). Report security problems privately
as described there.

## Known limits

- **Trust:** a determined faker with a modified Intel Mac could make macOS lie. Macs with Apple chips
  are much harder to fake, and the erase-and-set-up routine catches what software can't.
- **Not detectable by software:** non-original screens, keyboards and batteries, and whether the Mac was
  reported stolen. Apple has no public stolen-device database; Activation Lock is the best signal.
- **Not yet seen on real hardware:** battery capacity and chip name on Apple-chip Macs; the profile list
  when profiles are installed; the "claimed by an organization" and "firmware password set" answers.
- Mac app: macOS 13 Ventura or later. iPhone app: iOS 17 or later; so far tried on one iPhone (iOS 27).

## Building from source

Needs a Mac with Xcode 16 or later. See [CONTRIBUTING.md](CONTRIBUTING.md).

```bash
./scripts/test.sh                 # 208 Swift tests, then 30 web page tests (Node.js)
./scripts/build-app.sh            # dist/VeriMac.app and dist/verimac
./scripts/release.sh              # dist/VeriMac.zip (signed and notarized when DEVELOPER_ID is set)
./scripts/install-iphone.sh       # the iPhone app, on a plugged-in iPhone
./scripts/make-icons.sh           # redraws the logo at every size
```

```
Sources/VeriMacKit        the checks, scanner, masking and Terminal output
Sources/verimac           command-line entry point
Sources/VeriMacAppCore    app logic without UI: port test, admin scan, QR summary, PDF
Sources/VeriMacApp        the Mac app (SwiftUI), plus USB, Thunderbolt and power reading
Sources/VeriMacShared     shared with the iPhone app: QR summary, check explanations, checklist, saved list
iOS/VeriMacPhone          the iPhone app's screens and camera scanner
web/                      the web page for phones (plain HTML, CSS and JavaScript; data generated from Swift)
Tests/                    Swift Testing suites, run with recorded command output
docs/                     publishing plan and test evidence reports
```

## License

Source available, not open source: you may read the code, build it for your own use and use official
releases. Copying, redistributing or publishing apps based on it needs permission. See [LICENSE](LICENSE).

VeriMac is an independent project, not affiliated with or endorsed by Apple Inc. Mac is a trademark of
Apple Inc., registered in the U.S. and other countries and regions. See [NOTICE](NOTICE).
