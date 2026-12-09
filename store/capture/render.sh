#!/usr/bin/env bash
# Rerender the sample widget screens and HTML concept banners. Requires Flutter and Chromium/Brave.
set -euo pipefail
cd "$(dirname "$0")/../.."
browser=${BROWSER:-/Applications/Brave Browser.app/Contents/MacOS/Brave Browser}
if [[ ! -x "$browser" ]]; then echo "Browser not found: set BROWSER to a Chromium executable" >&2; exit 1; fi
flutter test store/capture/capture_test.dart --reporter expanded
for device in phone tablet; do
  if [[ "$device" == phone ]]; then raw_size=1170,2532; banner_size=1080,1920; else raw_size=1920,1200; banner_size=1920,1080; fi
  for lang in ms en; do
    mkdir -p "store/screens/raw-generated/$device/$lang" "store/screens/concepts/$device/$lang"
    "$browser" --headless=new --disable-gpu --hide-scrollbars --allow-file-access-from-files --force-device-scale-factor=1 \
      --window-size="$raw_size" --virtual-time-budget=2000 \
      --screenshot="$PWD/store/screens/raw-generated/$device/$lang/08-map.png" \
      "file://$PWD/store/capture/map.html?device=$device&lang=$lang" 2>/dev/null
    for n in 1 2 3 4 5 6 7 8; do
      number=$(printf '%02d' "$n")
      "$browser" --headless=new --disable-gpu --hide-scrollbars --allow-file-access-from-files --force-device-scale-factor=1 \
        --window-size="$banner_size" --virtual-time-budget=2000 \
        --screenshot="$PWD/store/screens/concepts/$device/$lang/$number.png" \
        "file://$PWD/store/capture/banner.html?device=$device&lang=$lang&n=$n" 2>/dev/null
      printf '%s\n' "store/screens/concepts/$device/$lang/$number.png"
    done
  done
done
mkdir -p store/screens/concepts/feature
for lang in ms en; do
  "$browser" --headless=new --disable-gpu --hide-scrollbars --allow-file-access-from-files --force-device-scale-factor=1 \
    --window-size=1024,500 --virtual-time-budget=2000 \
    --screenshot="$PWD/store/screens/concepts/feature/$lang.png" "file://$PWD/store/capture/feature.html?lang=$lang" 2>/dev/null
  printf '%s\n' "store/screens/concepts/feature/$lang.png"
done
