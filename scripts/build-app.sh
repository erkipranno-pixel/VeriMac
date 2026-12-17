#!/bin/zsh
# Builds dist/VeriMac.app (and dist/verimac) for both Apple-chip and Intel Macs.
# Signed ad hoc: fine on your own Mac. Releases are signed and notarized by .github/workflows/release.yml.
set -euo pipefail
cd "${0:A:h}/.."
VERSION=$(sed -nE 's/.*static let version = "(.*)".*/\1/p' Sources/VeriMacKit/Report/Scanner.swift)

for arch in arm64 x86_64; do
  swift build -c release --arch "$arch" --scratch-path ".build/$arch" --product VeriMacApp
  swift build -c release --arch "$arch" --scratch-path ".build/$arch" --product verimac
done

APP=dist/VeriMac.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
for exe in VeriMacApp verimac; do
  lipo -create -output "$APP/Contents/MacOS/$exe" ".build/arm64/release/$exe" ".build/x86_64/release/$exe"
done
cp "$APP/Contents/MacOS/verimac" dist/verimac
cp assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>VeriMac</string>
  <key>CFBundleDisplayName</key><string>VeriMac</string>
  <key>CFBundleIdentifier</key><string>app.verimac.mac</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleExecutable</key><string>VeriMacApp</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>NSHumanReadableCopyright</key><string>Not affiliated with Apple Inc. Mac is a trademark of Apple Inc., registered in the U.S. and other countries and regions.</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP/Contents/MacOS/verimac"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
echo "Built $APP $VERSION ($(lipo -archs "$APP/Contents/MacOS/VeriMacApp"))"
