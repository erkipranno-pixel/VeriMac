# Contributing

Thanks for helping make used Macs safer to buy.

- **Found a bug, or a Mac where a check gave the wrong answer?** Open an issue. Include the macOS
  version and Mac model, and the output of `verimac --redact` (it hides your serial number, names and
  Apple ID).
- **Security problem?** Don't open an issue; see [SECURITY.md](SECURITY.md).
- **Pull requests** are welcome for fixes. For anything larger, open an issue first. By submitting one
  you agree to the contribution terms in [LICENSE](LICENSE).

## Building and testing

Needs a Mac with Xcode 16 or later.

```bash
./scripts/test.sh                 # all tests: Swift, then the web page (needs Node.js; no packages)
./scripts/build-app.sh            # dist/VeriMac.app and dist/verimac, for Apple-chip and Intel Macs
./scripts/install-iphone.sh       # build the iPhone app and install it on a plugged-in iPhone
```

## House rules

- **Tests first.** New behaviour starts with a failing test (Swift Testing). Checks are tested with
  recorded command output through `FakeRunner`, never by changing the Mac running the tests.
- **When unsure, say so.** A check that can't read or understand what it needs reports "Couldn't
  verify", never "Good".
- **Read-only.** Nothing may change the inspected Mac.
- **No third-party dependencies.** Apple's frameworks only; the web page is plain HTML, CSS and
  JavaScript.
- **One source of wording.** The web page's check texts and test cases are generated from the Swift
  code. After changing them in Swift, run `VERIMAC_UPDATE_WEB=1 ./scripts/test.sh --filter WebReaderData`.
- **Never insert text as HTML** in the web page: build elements and use text nodes.
- **Plain words.** Results are read by buyers in a hurry, not by engineers.
