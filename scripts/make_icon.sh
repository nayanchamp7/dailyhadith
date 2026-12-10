#!/bin/bash
# Renders the app icon artwork (AppIcon.swift) and builds Resources/AppIcon.icns.
set -euo pipefail
cd "$(dirname "$0")/.."
swift build
TMP="$(mktemp -d)"
DAILYHADITH_ICON="$TMP/icon_1024.png" "$(swift build --show-bin-path)/DailyHadith"
SET="$TMP/AppIcon.iconset"
mkdir -p "$SET"
for s in 16 32 128 256 512; do
  sips -z $s $s "$TMP/icon_1024.png" --out "$SET/icon_${s}x${s}.png" >/dev/null
  d=$((s * 2))
  sips -z $d $d "$TMP/icon_1024.png" --out "$SET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$SET" -o Resources/AppIcon.icns
rm -rf "$TMP"
echo "Wrote Resources/AppIcon.icns"
