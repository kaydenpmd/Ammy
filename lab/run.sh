#!/bin/bash
# LAB (apple-page-lab, Dec 26, 2026): never merged. Usage: run.sh TAG "DEVICE NAME PATTERN" RUNTIME APP
set -uo pipefail
TAG=$1; PATTERN=$2; RUNTIME=$3; APP=$4; ID=com.local.applepagehost
OUT="$PWD/out/$TAG"; mkdir -p "$OUT"
TYPE=$(xcrun simctl list devicetypes -j | PATTERN="$PATTERN" python3 -c '
import json, os, re, sys
ts = [t for t in json.load(sys.stdin)["devicetypes"] if re.fullmatch(os.environ["PATTERN"], t["name"])]
ts.sort(key=lambda t: [int(n) for n in re.findall(r"\d+", t["name"])], reverse=True)
print(ts[0]["identifier"])')
UDID=$(xcrun simctl create "Apple page $TAG" "$TYPE" "$RUNTIME")
xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b > /dev/null
echo "$TYPE $RUNTIME" > "$OUT/device.txt"
xcrun simctl ui "$UDID" appearance dark
xcrun simctl status_bar "$UDID" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 --operatorName "" --batteryState discharging --batteryLevel 100
xcrun simctl install "$UDID" "$APP"
xcrun simctl launch "$UDID" $ID -page ours > /dev/null; sleep 6; xcrun simctl terminate "$UDID" $ID
for WORDS in ours apple; do
  for PAGE in ours apple apple-pushed; do
    xcrun simctl launch "$UDID" $ID -page $PAGE -words $WORDS > /dev/null
    sleep 5
    xcrun simctl io "$UDID" screenshot "$OUT/$PAGE-words-$WORDS.png" 2>/dev/null
    D=$(xcrun simctl get_app_container "$UDID" $ID data); cp "$D/Documents/views-$PAGE.txt" "$OUT/views-$PAGE-words-$WORDS.txt"
    xcrun simctl terminate "$UDID" $ID
  done
done
# How the icon arrives on each page.
for PAGE in apple ours; do
  xcrun simctl io "$UDID" recordVideo --codec h264 --force "$OUT/$PAGE.mov" > /dev/null 2>&1 & REC=$!
  sleep 2; xcrun simctl launch "$UDID" $ID -page $PAGE > /dev/null; sleep 4; kill -INT $REC; wait $REC
  xcrun simctl terminate "$UDID" $ID
done
xcrun simctl shutdown "$UDID"; ls "$OUT"
