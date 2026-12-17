#!/bin/zsh
# Runs every test: Swift, then the web reader's. With only Command Line Tools installed (no Xcode), Swift's
# test framework lives in a folder SwiftPM doesn't search, so point the build at it.
set -euo pipefail
cd "${0:A:h}/.."
CLT=/Library/Developer/CommandLineTools/Library/Developer
extra=()
if [[ ! -d /Applications/Xcode.app && -d "$CLT/Frameworks/Testing.framework" ]]; then
  extra=(-Xswiftc -F -Xswiftc "$CLT/Frameworks"
         -Xlinker -F -Xlinker "$CLT/Frameworks"
         -Xlinker -rpath -Xlinker "$CLT/Frameworks"
         -Xlinker -rpath -Xlinker "$CLT/usr/lib")
fi
swift test "${extra[@]}" "$@"

# The web reader's tests (web/tests), with Node.js's built-in test runner. No packages to install.
if command -v node >/dev/null; then
  (cd web && node --test)
else
  echo "Node.js isn't installed, so the web reader's tests were skipped (cd web && node --test)." >&2
fi
