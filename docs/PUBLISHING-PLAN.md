# Plan: from working prototype to a public release on GitHub

**Goal:** at a meeting with a seller, a buyer gets VeriMac onto the seller's Mac in about a minute, runs
the check, and takes the result away on their phone securely. Nothing is left behind on the seller's
Mac. Anyone can read the code on GitHub and download the app there.

Written 2026-12-17, revised the same day after these decisions:

- **Name:** VeriMac (fallback: Veriq).
- **Distribution:** GitHub only. No App Store.
- **License:** source available. People can read and check the code, but not reuse it.
- **Repository:** private until the first release.

---

## 1. What is and isn't possible

1. **The check has to run on the Mac itself.** An iPhone can't read another computer's Activation Lock,
   device management or security settings over a cable or Wi-Fi; Apple provides no such access.
2. **The USB-C cable must not be used as a data link.** A data connection needs "Trust This Computer?",
   which would give the seller's Mac access to the buyer's iPhone (photos, backups). The cable is only
   used for the **port test**, which works when you tap **Don't Trust**.
3. **Opening a downloaded app on someone else's Mac needs Apple's notarization.** An app downloaded with
   a browser or AirDropped opens without warnings only if it is signed with a *Developer ID* and
   notarized. That needs the paid **Apple Developer Program** ($99/year). Without it, VeriMac can still
   be fetched with one Terminal command (files downloaded by `curl` aren't flagged), but that's harder
   for most buyers.
4. **iPhone apps can't be installed from GitHub.** Without the App Store, an iPhone gets an app only by:
   - TestFlight (paid account; builds expire after 90 days and need a light Apple review);
   - building it yourself with Xcode (free Apple ID; reinstall every 7 days);
   - or not being an app: a **web page** that reads the QR code (see §3).
5. **The Mac app can't be on the Mac App Store** anyway: it runs system tools that sandboxed apps can't.
6. **The name.** Apple's trademark rules allow "Mac" in a product name when the product works with Macs
   and isn't itself a computer, "Mac" is no more prominent than the rest of the name, nothing suggests
   Apple made or endorses it, and Apple is credited as the trademark owner. VeriMac follows that: the
   name is one word in one style, the logo has no Apple imagery, and README, NOTICE and the Mac app's
   About window carry the notice. This is not legal advice; Veriq is the fallback if Apple objects.

---

## 2. Connecting the phone safely: the QR code is the link

The original idea was a USB-C or same-network connection with a device picker and "trust this device".
On a public network a list of nearby devices is exactly what an attacker can imitate (anyone can call
their laptop "MacBook Pro"), and the cable needs "Trust This Computer?". So VeriMac uses the QR code as
the only link:

| Risk | How the QR code avoids it |
|---|---|
| Connecting to the wrong device | You choose the Mac by pointing your camera at its screen. There's no list to pick from |
| A stranger on the same Wi-Fi connects to the phone or the Mac | Nothing listens on any network. There's nothing to connect to |
| Someone reads the report in transit | Nothing is transmitted. The only "transfer" is light from the screen to the camera |
| A fake "all clear" sent from nearby | The phone only reads what is on the screen in front of it |
| The seller's personal data leaving with the buyer | The QR code holds only the model, macOS version, serial, date, verdict, each check's result and the port count. Names, accounts and Apple IDs are masked everywhere |
| A tampered copy of VeriMac that lies | Can't be fully prevented by software: download a fresh copy at the meeting (checksum on the Releases page); the erase-and-set-up routine catches what software can't |

**An encrypted network link** (for the full report, with details) was designed and is kept here in case
it's needed later: a random 256-bit key and session ID in the QR code; per-direction keys from HKDF;
ChaCha20-Poly1305 sealing (CryptoKit); the phone speaks first; single use, 5-minute expiry, stops after
5 failed attempts; Bonjour plus peer-to-peer Wi-Fi; no remembered devices; "Trust this Mac?" showing
the model and serial ending. It only makes sense with a native phone app, and the QR code already
carries everything the buyer needs, so it is **not planned** for now.

---

## 3. The phone side without the App Store

| Option | Buyer installs | Works on | Cost | Notes |
|---|---|---|---|---|
| **A. Web reader on GitHub Pages** (recommended) | Nothing: scan the QR code with the phone's normal camera | iPhone and Android | Free | The QR code becomes a link whose data sits after `#`, which browsers never send to any server, so the result is read on the phone itself. The page is static, open source and can save the list on the phone |
| B. Native app via TestFlight | TestFlight, then VeriMac | iPhone | $99/year | Builds expire every 90 days; Apple reviews the first build |
| C. Native app built from source | Xcode on a Mac | iPhone | Free | What exists today. Fine for technical users; reinstall every 7 days |

Option A answers "how do people get it easiest": at the meeting the buyer needs nothing but a phone
camera. The native app (C) stays in the repository for people who want it.

---

## 4. Privacy and safety (done)

- **Mac app:** read-only; writes nothing unless you export a PDF; never connects to the internet (the
  optional Full scan lets macOS ask Apple about organization ownership). Account names and Apple IDs are
  masked in the app, the PDF and the QR code. A "For the seller" note explains this. **Remove VeriMac
  from This Mac** moves it to the Trash.
- **Port test:** tells iPhone users to tap **Don't Trust**.
- **iPhone app:** the saved list uses iOS Data Protection (encrypted, unreadable while locked); camera is
  the only permission; no network use.
- **Code and releases:** no third-party code; GitHub Actions builds and tests every change; releases are
  drafted by a workflow in a protected `release` environment, with SHA-256 checksums (and build
  provenance once the repository is public). Signing secrets live only in GitHub's encrypted secrets.
- **Your details:** your Team ID is in `iOS/Config/Signing.local.xcconfig`, which git ignores. Commits
  use your GitHub "noreply" address, not your email.

---

## 5. Steps

**A. Now, free**

| # | Step | Status |
|---|---|---|
| 1 | Name, logo, bundle IDs (`app.verimac.mac`, `app.verimac.iphone`) | Done |
| 2 | Privacy hardening (masking, removal, seller note, Don't Trust, encrypted storage) | Done |
| 3 | LICENSE, NOTICE, SECURITY.md, PRIVACY.md, CONTRIBUTING.md, .gitignore | Done (copyright name to fill in) |
| 4 | CI, release and web page workflows, `scripts/release.sh` | Written; first runs on GitHub |
| 5 | GitHub CLI, private repository, first push | Done |
| 6 | Web reader (option A): QR code as a link, page on GitHub Pages | Built and tested; goes live when the repository is public |

**B. If you join the Apple Developer Program ($99/year)**

1. Developer ID certificate and App Store Connect API key, stored as secrets in the `release`
   environment. Releases are then notarized automatically and open on any Mac without warnings.
2. Optional: TestFlight for the native iPhone app.

**C. First public release**

1. Fill in the copyright name, check the README, make the repository public, then turn on Pages
   (Settings › Pages › Source: GitHub Actions) so the QR code's link works.
2. In the repository settings: protect `main`, require approval for the `release` environment, turn on
   private vulnerability reporting and Dependabot alerts for Actions.
3. Tag `v0.4.0`, check the draft release, publish it.

---

## 6. What only you can do

1. Sign in to GitHub on this Mac (`gh auth login`).
2. Decide the phone side (web reader, TestFlight or build-from-source) and whether to pay for
   notarization.
3. Give the name to show in "Copyright (c) 2026 …" in LICENSE.
4. Make the repository public and publish the first release when you're happy.
