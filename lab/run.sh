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
printf %s "https://music.apple.com/us/album/1871258329" | limit 60 xcrun simctl pbcopy "$UDID"
limit 90 xcrun simctl install "$UDID" apps/Nuzzle.app
shot() { # NAME ARGUMENTS
  local NAME=$1; shift
  for TRY in 1 2 3; do limit 60 xcrun simctl launch --terminate-running-process "$UDID" com.local.nuzzle "$@" && break; sleep 5; done
  sleep 9; limit 60 xcrun simctl io "$UDID" screenshot "$OUT/$NAME.png" > /dev/null 2>&1
}
for CONTRAST in disabled enabled; do
  limit 60 xcrun simctl ui "$UDID" increase_contrast "$CONTRAST"; sleep 10
  for LOOK in dark light; do
    limit 60 xcrun simctl ui "$UDID" appearance "$LOOK"; sleep 3
    run "-$LOOK-$CONTRAST" testPaste
    [ "$LOOK" = dark ] && { shot "nuzzle-analytics-$LOOK-$CONTRAST"; shot "nuzzle-main-$LOOK-$CONTRAST" -demo -ShareLog NO; }
  done
done
cat "$OUT/log.txt"
