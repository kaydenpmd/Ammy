#!/bin/bash
# LAB (app-analytics-lab, Dec 26, 2026): never merged. Usage: run.sh TAG "DEVICE NAME PATTERN" RUNTIME PART
# A test that fails still leaves its pictures, so nothing here stops the run.
set -uo pipefail
TAG=$1; PATTERN=$2; RUNTIME=$3; PART=$4
OUT="$PWD/out/$TAG"; mkdir -p "$OUT"
if [ ! -f udid.txt ]; then
  TYPE=$(xcrun simctl list devicetypes -j | PATTERN="$PATTERN" python3 -c '
import json, os, re, sys
ts = [t for t in json.load(sys.stdin)["devicetypes"] if re.fullmatch(os.environ["PATTERN"], t["name"])]
ts.sort(key=lambda t: [int(n) for n in re.findall(r"\d+", t["name"])], reverse=True)
print(ts[0]["identifier"])')
  xcrun simctl create "Analytics $TAG" "$TYPE" "$RUNTIME" > udid.txt
  xcrun simctl boot "$(cat udid.txt)"; xcrun simctl bootstatus "$(cat udid.txt)" -b > /dev/null
  { echo "device type: $TYPE"; echo "runtime: $RUNTIME"; xcodebuild -version; for A in Ammy Albums Nuzzle; do plutil -p "apps/$A.app/Info.plist" | grep -E "GitCommit|CFBundleShortVersionString"; done; } | tee "$OUT/device.txt"
  xcrun simctl ui "$(cat udid.txt)" appearance dark
fi
UDID=$(cat udid.txt)
xcrun simctl status_bar "$UDID" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 --operatorName "" --batteryState discharging --batteryLevel 100

id_of() { echo "com.local.$(echo "$1" | tr '[:upper:]' '[:lower:]')"; }
fresh() {
  xcrun simctl terminate "$UDID" "$(id_of "$1")" 2>/dev/null
  xcrun simctl uninstall "$UDID" "$(id_of "$1")" 2>/dev/null
  xcrun simctl privacy "$UDID" reset all "$(id_of "$1")" 2>/dev/null
  xcrun simctl install "$UDID" "apps/$1.app"
}
# run_test APP TEST SUFFIX [SCROLL]
run_test() {
  fresh "$1"
  local LOG="$OUT/xcodebuild-$1-$2$3.log"
  TEST_RUNNER_LAB_OUT="$OUT" TEST_RUNNER_LAB_APP="$1" TEST_RUNNER_LAB_SUFFIX="$3" TEST_RUNNER_LAB_SCROLL="${4:-0}" xcodebuild test-without-building \
    -project lab/AnalyticsLab.xcodeproj -scheme Host -destination "id=$UDID" -derivedDataPath lab/dd \
    -parallel-testing-enabled NO -only-testing:"AnalyticsUITests/AnalyticsTests/$2" CODE_SIGNING_ALLOWED=NO > "$LOG" 2>&1 || echo "$1 $2$3: xcodebuild exited $?"
  grep -E "Test Case.*(passed|failed)|error:" "$LOG" | tail -5
}
# What the app kept: its log, its outbox and its settings.
save() {
  local TO="$OUT/kept-$1-$2"; mkdir -p "$TO"
  local DATA; DATA=$(xcrun simctl get_app_container "$UDID" "$(id_of "$1")" data 2>/dev/null)
  find "$DATA/Documents" "$DATA/Library/Application Support" -maxdepth 2 \( -name '*.log' -o -name 'log-*.txt' \) -exec cp {} "$TO/" \; 2>/dev/null
  plutil -p "$DATA/Library/Preferences/$(id_of "$1").plist" > "$TO/defaults.txt" 2>&1
  echo "--- $1 $2"; cat "$TO"/*.log | grep -E "\[logs\]|App Analytics|media access|Bluetooth|\[app\]" | tail -30; ls "$TO"
}

if [ "$PART" = main ]; then
  for A in $APPS; do run_test "$A" testShare -dark; save "$A" share; done
else
  if [ "$TAG" = se ]; then
    fresh Ammy
    xcrun simctl io "$UDID" recordVideo --codec h264 --force "$OUT/arrival.mov" > "$OUT/record.txt" 2>&1 & REC=$!
    sleep 2
    run_test Ammy testArrival -dark
    kill -INT $REC; wait $REC
    run_test Nuzzle testDontShare -dark; save Nuzzle dont-share
    xcrun simctl ui "$UDID" content_size extra-extra-extra-large
    run_test Nuzzle testPage -xxxl 1
    xcrun simctl ui "$UDID" content_size accessibility-large
    run_test Nuzzle testPage -ax2 1
    xcrun simctl ui "$UDID" content_size large
  fi
  xcrun simctl ui "$UDID" appearance light
  for A in $APPS; do run_test "$A" testPage -light; done
  xcrun simctl shutdown "$UDID"
fi
ls "$OUT" | wc -l
