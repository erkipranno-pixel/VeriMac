#!/bin/zsh
# Runs the test suite. With only Command Line Tools installed (no Xcode), Swift's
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
exec swift test "${extra[@]}" "$@"
