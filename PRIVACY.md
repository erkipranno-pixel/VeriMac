# Privacy

**Short version:** VeriMac collects nothing. There are no accounts, servers, analytics or ads. What it
reads stays on the devices involved.

## The Mac app (runs on the Mac being inspected)

- **Reads:** the Mac's model, serial number, macOS version and security settings, whether it is
  locked to an Apple ID or managed by a company, its user accounts, installed configuration profiles,
  remote-access and background services, and battery health.
- **Hides:** account names and Apple IDs are masked everywhere VeriMac shows or exports them.
- **Stores:** nothing. A PDF is written only if you click Export PDF, to the place you choose.
- **Sends:** nothing over the internet. If you run the optional Full scan, macOS contacts Apple to
  check whether a company has claimed the Mac, as it does during setup.
- **Removal:** VeriMac › Remove VeriMac from This Mac moves it to the Trash.

## The QR code

A link to VeriMac's web page. After the `#` it contains the Mac's model, macOS version, serial number,
the date, the verdict, each check's result (good, needs attention, couldn't verify, problem) and how
many USB ports worked, compressed. Nothing else: no names, accounts or Apple IDs. It is read by pointing
a phone's camera at the Mac's screen; nothing is sent between the Mac and the phone.

## The web page (erkipranno-pixel.github.io/VeriMac)

- **The result never leaves your phone.** Browsers don't send the part of a link after `#` to any
  server, and the page reads it with code that runs on the phone.
- **Hosting:** GitHub Pages serves the page's files. Like any website host, GitHub can see that a phone
  loaded the page (its IP address and browser), but not the result. The page sets no cookies and has no
  analytics, ads or third-party code; its security policy only lets it load its own files.
- **Stores** the Macs you scanned, your ticks and notes in your browser's storage on your phone.
  "Delete this Mac", "Delete all", or clearing the browser's website data removes them.
- After the first visit the page keeps a copy of its own files so it works offline. No results are
  stored in that copy.

## The iPhone app

- **Uses the camera** only while you're scanning a code, and keeps no images.
- **Stores** the Macs you scanned, your ticks and notes in the app's own storage on your iPhone,
  encrypted by iOS Data Protection (unreadable while the phone is locked). It is included in your own
  iPhone backups. Deleting a Mac in the app, or deleting the app, removes it.
- **Sends** nothing anywhere. The only link it opens is Apple's coverage page, if you tap it.

## Contact

Questions about privacy: open an issue on the project's GitHub page.
