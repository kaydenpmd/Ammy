#!/bin/bash
# LAB (accessibility-parts-lab, Dec 26, 2026): never merged. Usage: run.sh TAG "DEVICE NAME PATTERN" RUNTIME
set -uo pipefail
TAG=$1; PATTERN=$2; RUNTIME=$3; OUT="$PWD/out"; mkdir -p "$OUT"
limit() { perl -e 'alarm shift; exec @ARGV' "$@"; }
TYPE=$(xcrun simctl list devicetypes -j | PATTERN="$PATTERN" python3 -c '
import json, os, re, sys
ts = [t for t in json.load(sys.stdin)["devicetypes"] if re.fullmatch(os.environ["PATTERN"], t["name"])]
ts.sort(key=lambda t: [int(n) for n in re.findall(r"\d+", t["name"])], reverse=True)
print(ts[0]["identifier"])')
UDID=$(xcrun simctl create "Parts $TAG" "$TYPE" "$RUNTIME"); xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b > /dev/null
echo "$TYPE $RUNTIME" > "$OUT/device.txt"
limit 60 xcrun simctl status_bar "$UDID" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 --operatorName "" --batteryState discharging --batteryLevel 100
run() { # SUFFIX TEST
  TEST_RUNNER_LAB_OUT="$OUT" TEST_RUNNER_LAB_SUFFIX="$1" limit 400 xcodebuild test-without-building -project lab/ApplePageLab.xcodeproj -scheme Host -destination "id=$UDID" -derivedDataPath lab/dd -parallel-testing-enabled NO \
    -only-testing:"PartsUITests/PartsTests/$2" CODE_SIGNING_ALLOWED=NO > "$OUT/xcodebuild$1-$2.log" 2>&1 || echo "$1 $2: xcodebuild exited $?"
}
for CONTRAST in disabled enabled; do
  limit 60 xcrun simctl ui "$UDID" increase_contrast "$CONTRAST"
  for LOOK in dark light; do limit 60 xcrun simctl ui "$UDID" appearance "$LOOK"; run "-$LOOK-$CONTRAST" testStyles; done
done
limit 60 xcrun simctl ui "$UDID" increase_contrast disabled; limit 60 xcrun simctl ui "$UDID" appearance dark
xcrun simctl spawn "$UDID" log stream --level debug --style compact --predicate 'process CONTAINS "VoiceOver" OR process CONTAINS "AccessibilityUIServer" OR process CONTAINS "CommandAndControl"' > "$OUT/stream.txt" 2>&1 & STREAM=$!
run "" testVoiceOver
run "" testVoiceControl
kill "$STREAM"; head -c 8000000 "$OUT/stream.txt" > "$OUT/assist-stream.txt"; rm "$OUT/stream.txt"
cat "$OUT/log.txt"
