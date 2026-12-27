#!/bin/bash
# Draws the icon and packs it into Resources/StatPeek.icns. Run it only when the
# icon design changes.
set -euo pipefail
cd "$(dirname "$0")/.."

swift Scripts/make-icon.swift
SRC=".build/icon/StatPeek-1024.png"
SET=".build/icon/StatPeek.iconset"
rm -rf "$SET"
mkdir -p "$SET" docs/images
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "$SRC" --out "$SET/icon_${size}x${size}.png" >/dev/null
    sips -z "$((size * 2))" "$((size * 2))" "$SRC" --out "$SET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$SET" -o Resources/StatPeek.icns
sips -z 256 256 "$SRC" --out docs/images/icon.png >/dev/null
echo "Wrote Resources/StatPeek.icns and docs/images/icon.png"
