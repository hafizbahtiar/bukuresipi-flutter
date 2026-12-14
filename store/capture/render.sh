#!/usr/bin/env bash
# Generate the Play listing from local data without connecting to the production API.
set -euo pipefail
cd "$(dirname "$0")/../.."
browser=${BROWSER:-/Applications/Brave Browser.app/Contents/MacOS/Brave Browser}
if [[ ! -x "$browser" ]]; then echo "Set BROWSER to a Chromium executable" >&2; exit 1; fi
capture() {
  local size=$1 path=$2 page=$3
  "$browser" --headless=new --disable-gpu --hide-scrollbars --allow-file-access-from-files \
    --force-device-scale-factor=1 --window-size="$size" --virtual-time-budget=2000 \
    --screenshot="$PWD/store/screens/$path.png" "file://$PWD/store/capture/$page" 2>/dev/null
  echo "store/screens/$path.png"
}
capture 1170,2532 assets/streets-phone 'map.html?device=phone'
capture 1788,1200 assets/streets-tablet 'map.html?device=tablet'
flutter test store/capture/capture_test.dart --reporter expanded
for device in phone tablet; do
  if [[ "$device" == phone ]]; then size=1080,1920; else size=1920,1080; fi
  for lang in ms en; do
    dest="concepts/$device/$lang"
    mkdir -p "store/screens/$dest" "store/screens/$lang"
    for n in 1 2 3 4 5 6 7 8; do
      number=$(printf '%02d' "$n")
      capture "$size" "$dest/$number" "banner.html?device=$device&lang=$lang&n=$n"
      if [[ "$device" == phone ]]; then
        cp "store/screens/$dest/$number.png" "store/screens/$lang/$n.png"
      fi
    done
  done
done
mkdir -p store/screens/concepts/feature
for lang in ms en; do
  capture 1024,500 "concepts/feature/$lang" "feature.html?lang=$lang"
  cp "store/screens/concepts/feature/$lang.png" "store/feature-$lang.png"
done
