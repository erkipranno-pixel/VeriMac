#!/bin/zsh
# Redraws every VeriMac icon from scripts/make-icons.swift:
#   assets/AppIcon.icns                     Mac app (rounded square with shadow)
#   assets/verimac-icon.png                 256-pixel copy for the README and website
#   iOS/VeriMacPhone/Assets.xcassets/...    iPhone app (full square; iOS rounds the corners)
#   web/icons/                              web reader: Home Screen icons (full square) and favicon
set -euo pipefail
cd "${0:A:h}/.."
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
swiftc -O scripts/make-icons.swift -o "$work/make-icons"
mkdir -p assets "$work/AppIcon.iconset"
for size in 16 32 128 256 512; do
  "$work/make-icons" "$work/AppIcon.iconset/icon_${size}x${size}.png" mac $size
  "$work/make-icons" "$work/AppIcon.iconset/icon_${size}x${size}@2x.png" mac $((size * 2))
done
iconutil -c icns "$work/AppIcon.iconset" -o assets/AppIcon.icns
"$work/make-icons" assets/verimac-icon.png mac 256
"$work/make-icons" iOS/VeriMacPhone/Assets.xcassets/AppIcon.appiconset/AppIcon.png ios 1024
mkdir -p web/icons
for size in 180 192 512; do "$work/make-icons" web/icons/icon-$size.png ios $size; done
"$work/make-icons" web/icons/favicon-64.png mac 64
echo "Icons written."
