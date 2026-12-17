#!/bin/zsh
# Packages a VeriMac release as dist/VeriMac.zip, with a .sha256 checksum next to it. The name has no version
# so that …/releases/latest/download/VeriMac.zip always gets the newest release.
#
# With a Developer ID (paid Apple Developer Program) it signs with the hardened runtime, has Apple
# notarize the app and staples the ticket, so it opens on any Mac without warnings, even offline:
#   DEVELOPER_ID      signing identity in your keychain, e.g. "Developer ID Application: Name (TEAMID)"
#   and either
#   NOTARY_PROFILE    a profile saved with: xcrun notarytool store-credentials
#   or (as in GitHub Actions) an App Store Connect API key:
#   NOTARY_KEY_PATH, NOTARY_KEY_ID, NOTARY_ISSUER_ID
# Without DEVELOPER_ID the app is only signed ad hoc: macOS blocks it when it's downloaded with a browser or
# AirDropped, but it runs when fetched with curl (see the README).
set -euo pipefail
cd "${0:A:h}/.."
./scripts/build-app.sh
VERSION=$(sed -nE 's/.*static let version = "(.*)".*/\1/p' Sources/VeriMacKit/Report/Scanner.swift)
APP=dist/VeriMac.app
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

if [[ -n ${DEVELOPER_ID:-} ]]; then
  echo "Signing with the Developer ID…"
  codesign --force --options runtime --timestamp --sign "$DEVELOPER_ID" "$APP/Contents/MacOS/verimac"
  codesign --force --options runtime --timestamp --sign "$DEVELOPER_ID" "$APP"
  codesign --verify --strict --deep "$APP"

  echo "Sending to Apple for notarization (usually a few minutes)…"
  ditto -c -k --keepParent "$APP" "$work/VeriMac.zip"
  if [[ -n ${NOTARY_PROFILE:-} ]]; then
    auth=(--keychain-profile "$NOTARY_PROFILE")
  else
    auth=(--key "$NOTARY_KEY_PATH" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER_ID")
  fi
  result=$(xcrun notarytool submit "$work/VeriMac.zip" "${auth[@]}" --wait 2>&1) || true
  print -- "$result"
  if ! print -- "$result" | grep -q "status: Accepted"; then
    echo "Notarization failed. See the log with: xcrun notarytool log <submission id> ${auth[*]}" >&2
    exit 1
  fi
  xcrun stapler staple "$APP"
  spctl --assess --type execute "$APP"
else
  echo "No DEVELOPER_ID set: the app is signed ad hoc, not notarized." >&2
fi
ZIP=dist/VeriMac.zip

rm -f "$ZIP" "$ZIP.sha256"
ditto -c -k --keepParent "$APP" "$ZIP"
(cd dist && shasum -a 256 "${ZIP:t}" > "${ZIP:t}.sha256")
echo "Release $VERSION: $ZIP"
cat "$ZIP.sha256"
