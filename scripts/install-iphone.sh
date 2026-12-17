#!/bin/zsh
# Builds the VeriMac iPhone app and installs it on the iPhone plugged into this Mac.
#
# Before the first run:
#   1. Xcode › Settings… › Accounts: add your Apple ID (a free one works).
#   2. iPhone: plug it in, unlock it, tap Trust. Turn on Settings › Privacy & Security › Developer Mode.
# With a free Apple ID the app stops opening after 7 days: run this again to reinstall it.
# Reinstalling keeps the Macs you've already checked.
set -euo pipefail
cd "${0:A:h}/.."
config=iOS/Config/Signing.local.xcconfig   # your own settings; not in git
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

# 1. Which signing team to use: Signing.local.xcconfig, else the only team in Xcode's accounts.
team=$([[ -f $config ]] && sed -nE 's/^DEVELOPMENT_TEAM *= *([A-Z0-9]{10}) *$/\1/p' $config || true)
if [[ -z $team ]]; then
  defaults export com.apple.dt.Xcode "$scratch/xcode.plist"
  teams=$(/usr/bin/python3 -I - "$scratch/xcode.plist" <<'PY'
import plistlib, sys
found = {}
def walk(x):
    if isinstance(x, dict):
        if isinstance(x.get("teamID"), str):
            free = bool(x.get("isFreeProvisioningTeam"))
            found[x["teamID"]] = str(x.get("teamName", "")) + (" (Personal Team)" if free else "")
        for v in x.values(): walk(v)
    elif isinstance(x, list):
        for v in x: walk(v)
walk(plistlib.load(open(sys.argv[1], "rb")))
for team_id, name in sorted(found.items()):
    print(f"{team_id}\t{name}")
PY
)
  count=$(print -n -- "$teams" | grep -c . || true)
  if (( count == 1 )); then
    team=${teams%%$'\t'*}
    printf '// Your own signing settings. Not in git (see .gitignore).\nDEVELOPMENT_TEAM = %s\n' "$team" > $config
    echo "Signing with your team \"${teams#*$'\t'}\" (saved in $config)."
  elif (( count == 0 )); then
    echo "Xcode has no Apple ID yet. Open Xcode › Settings… › Accounts, click +, add your Apple ID, then run this again." >&2
    echo "(If you already did: open iOS/VeriMacPhone.xcodeproj, click VeriMacPhone › Signing & Capabilities," >&2
    echo " pick your team, then put its 10-character Team ID in $config.)" >&2
    exit 1
  else
    echo "Xcode has more than one team. Put the one to use in $config as DEVELOPMENT_TEAM = <Team ID>:" >&2
    print -- "$teams" >&2
    exit 1
  fi
fi

# 2. Which iPhone: the one connected to this Mac.
xcrun devicectl list devices --json-output "$scratch/devices.json" >/dev/null 2>&1 || true
phones=$(/usr/bin/python3 -I - "$scratch/devices.json" <<'PY'
import json, sys
try:
    devices = json.load(open(sys.argv[1]))["result"]["devices"]
except Exception:
    devices = []
for d in devices:
    hw, conn, props = d.get("hardwareProperties", {}), d.get("connectionProperties", {}), d.get("deviceProperties", {})
    if hw.get("platform") == "iOS" and hw.get("reality") == "physical" and (
            conn.get("tunnelState") == "connected" or conn.get("transportType") == "wired"):
        print(f"{hw.get('udid')}\t{props.get('developerModeStatus', 'unknown')}")
PY
)
if [[ -z $phones ]]; then
  echo "No iPhone found. Plug it in with a data cable, unlock it and tap Trust if it asks." >&2
  exit 1
fi
udid=${${phones%%$'\n'*}%%$'\t'*}
mode=${${phones%%$'\n'*}#*$'\t'}
if [[ $mode != enabled ]]; then
  echo "Turn on Developer Mode on the iPhone: Settings › Privacy & Security › Developer Mode, then restart it when asked." >&2
  exit 1
fi

# 3. Build, install, open.
echo "Building the iPhone app…"
xcodebuild -quiet -project iOS/VeriMacPhone.xcodeproj -scheme VeriMacPhone -configuration Release \
  -destination "id=$udid" -derivedDataPath .build/iphone \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
  DEVELOPMENT_TEAM="$team" build
app=.build/iphone/Build/Products/Release-iphoneos/VeriMac.app
bundle=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$app/Info.plist")

echo "Installing on the iPhone…"
xcrun devicectl device install app --device "$udid" "$app" >/dev/null
if xcrun devicectl device process launch --device "$udid" "$bundle" >/dev/null 2>&1; then
  echo "Done: VeriMac is open on your iPhone."
else
  echo "Installed. The first time, the iPhone has to trust you as the developer:"
  echo "  Settings › General › VPN & Device Management › (your Apple ID) › Trust. Then open VeriMac."
fi
