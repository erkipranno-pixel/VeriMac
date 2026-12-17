#!/bin/zsh
# Builds one verimac binary that runs natively on both Apple-chip and Intel Macs.
set -euo pipefail
cd "${0:A:h}/.."
for arch in arm64 x86_64; do
  swift build -c release --arch "$arch" --scratch-path ".build/$arch"
done
mkdir -p dist
lipo -create -output dist/verimac \
  .build/arm64/release/verimac .build/x86_64/release/verimac
lipo -info dist/verimac
