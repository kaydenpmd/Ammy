#!/bin/bash
# LAB (apple-page-lab, Dec 26, 2026): never merged. Usage: run.sh TAG "DEVICE NAME PATTERN" RUNTIME APP
set -uo pipefail
TAG=$1; PATTERN=$2; RUNTIME=$3; APP=$4; ID=com.local.applepagehost
OUT="$PWD/out/$TAG"; mkdir -p "$OUT"
# One command that never comes back held the first run up for 20 minutes.
xc() { perl -e 'alarm shift; exec @ARGV' 90 xcrun simctl "$@"; local R=$?; [ $R = 0 ] || echo "$(date +%T) exit $R: simctl $*" | tee -a "$OUT/problems.txt"; return $R; }
TYPE=$(xcrun simctl list devicetypes -j | PATTERN="$PATTERN" python3 -c '
import json, os, re, sys
ts = [t for t in json.load(sys.stdin)["devicetypes"] if re.fullmatch(os.environ["PATTERN"], t["name"])]
ts.sort(key=lambda t: [int(n) for n in re.findall(r"\d+", t["name"])], reverse=True)
print(ts[0]["identifier"])')
UDID=$(xcrun simctl create "Apple page $TAG" "$TYPE" "$RUNTIME")
xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b > /dev/null
echo "$TYPE $RUNTIME" > "$OUT/device.txt"
xc ui "$UDID" appearance dark
xc status_bar "$UDID" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 --operatorName "" --batteryState discharging --batteryLevel 100
xc install "$UDID" "$APP"
xc launch "$UDID" $ID -page ours > /dev/null; sleep 6; xc terminate "$UDID" $ID
for LOOK in dark light; do
  xc ui "$UDID" appearance $LOOK
  for PAGE in ours apple apple-pushed; do
    xc launch "$UDID" $ID -page $PAGE > /dev/null
    sleep 5
    xc io "$UDID" screenshot "$OUT/$PAGE-$LOOK.png" 2>/dev/null
    D=$(xc get_app_container "$UDID" $ID data); cp "$D/Documents/views-$PAGE.txt" "$OUT/views-$PAGE-$LOOK.txt"
    xc terminate "$UDID" $ID
  done
done
# How the icon arrives on each page, twice, because the first time is slower.
xc ui "$UDID" appearance dark
if [ "$TAG" != ipad ]; then
  for TIME in 1 2; do for PAGE in apple-drawn ours-pushed; do
    xcrun simctl io "$UDID" recordVideo --codec h264 --force "$OUT/$PAGE-$TIME.mov" > /dev/null 2>&1 & REC=$!
    sleep 2; xc launch "$UDID" $ID -page $PAGE > /dev/null; sleep 8; kill -INT $REC
    for i in $(seq 1 20); do kill -0 $REC 2>/dev/null || break; sleep 1; done; kill -9 $REC 2>/dev/null
    xc terminate "$UDID" $ID
  done; done
fi
xc shutdown "$UDID"; ls "$OUT"
