# Security policy

VeriMac runs on computers belonging to strangers and tells buyers whether to trust them, so security
problems matter twice: they can hurt the seller whose Mac is inspected, or mislead the buyer.

## Reporting a problem

Please **don't open a public issue** for a security problem. Use GitHub's private reporting instead:
the repository's **Security** tab › **Report a vulnerability**. You'll get an answer within a week.

Especially welcome:

- a way to make VeriMac report "no red flags" on a Mac that is locked, managed or claimed;
- anything that lets VeriMac change the inspected Mac, or reveal the seller's personal data;
- anything that lets a link or QR code run code in the web page, or read someone's saved Macs;
- weaknesses in how releases are built or signed.

## What VeriMac does to stay safe

- **Read-only on the inspected Mac.** It runs Apple's own command-line tools (`system_profiler`,
  `profiles`, `dscl`, `defaults`, `csrutil`, …) to read settings and writes nothing. The only admin
  step, Full scan, is optional and asks through macOS's own password dialog.
- **The seller's personal data stays hidden.** Account names and Apple IDs are masked in the app, the
  PDF and the QR code; the buyer gets the model, serial number and results.
- **No servers, accounts or analytics.** VeriMac itself never connects to the internet. (The optional
  Full scan asks macOS to check with Apple whether a company owns the Mac.)
- **The QR code is the only link between Mac and phone.** Nothing is sent over a network, so there's no
  device to pair with and nothing to intercept. The phone only reads what is on the screen it's
  pointed at.
- **The web page treats every link as untrusted.** Links are size-limited (4 KB, and at most 64 KB
  once unpacked), every field is type-checked, and text from a link is only ever inserted as text, never
  as HTML. A test fails if the page's code uses `innerHTML` or similar. A strict Content-Security-Policy
  lets the page load and run only its own files.
- **A link can be forged** to show a made-up result, like any screenshot. The page says to trust only a
  code you scanned yourself from the Mac's screen.
- **Data on the iPhone is encrypted** by iOS Data Protection and unreadable while the phone is locked.
- **Never "Trust" the seller's Mac.** The USB port test works without it; trusting a computer gives
  it access to your phone's data.
- **No third-party code.** VeriMac uses only Apple's frameworks, so there are no dependencies to
  compromise.
- **Releases** are built from tagged commits with `scripts/release.sh` and published with SHA-256
  checksums. Normally GitHub Actions builds them and adds build provenance (see `.github/workflows/`); when
  GitHub has no macOS machine available, the maintainer builds them, and the release notes say so. v0.4.0
  was built that way.
- **The Mac app isn't notarized by Apple.** The README explains how to install it and what each part of the
  install command does.

## Limits

VeriMac relies on the inspected Mac's own software, which the seller controls. A determined faker with
a modified Mac could make macOS lie. The erase-and-set-up-in-front-of-you routine in the README catches
what software can't, and a report without red flags is never a guarantee.

## Supported versions

Only the latest release gets security fixes.
