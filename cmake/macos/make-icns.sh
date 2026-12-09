#!/bin/sh
# Build a macOS .icns bundle icon from a single square PNG.
# usage: make-icns.sh <source.png> <output.icns>
set -eu
src="$1"
out="$2"
tmp="${out%.icns}.iconset"
rm -rf "$tmp"
mkdir -p "$tmp"
for s in 16 32 128 256 512; do
  sips -z "$s" "$s" "$src" --out "$tmp/icon_${s}x${s}.png" >/dev/null
  sips -z "$((s * 2))" "$((s * 2))" "$src" --out "$tmp/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$tmp" -o "$out"
rm -rf "$tmp"
