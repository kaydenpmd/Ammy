#!/bin/bash
# LAB (privacy-page-lab, Dec 26, 2026): never merged. Usage: run.sh TAG "DEVICE NAME" RUNTIME
set -uo pipefail
TAG=$1; NAME=$2; RUNTIME=$3
OUT="$PWD/out/$TAG"; mkdir -p "$OUT"
TYPE=$(xcrun simctl list devicetypes -j | NAME="$NAME" python3 -c '
import json, os, sys
ts = [t for t in json.load(sys.stdin)["devicetypes"] if t["name"] == os.environ["NAME"]]
print(ts[-1]["identifier"])')
UDID=$(xcrun simctl create "Privacy $TAG" "$TYPE" "$RUNTIME")
xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b > /dev/null
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4
{ echo "device type: $TYPE"; echo "runtime: $RUNTIME"; xcodebuild -version; } | tee "$OUT/device.txt"
run_test() {
  TEST_RUNNER_LAB_OUT="$OUT" TEST_RUNNER_LAB_SUFFIX="$2" xcodebuild test-without-building \
    -project lab/PrivacyLab.xcodeproj -scheme Host -destination "id=$UDID" -derivedDataPath lab/dd \
    -parallel-testing-enabled NO -only-testing:"PrivacyUITests/PrivacyTests/$1" CODE_SIGNING_ALLOWED=NO > "$OUT/xcodebuild-$1$2.log" 2>&1 || echo "$1$2: xcodebuild exited $?"
  grep -E "Test Case.*(passed|failed)|error:" "$OUT/xcodebuild-$1$2.log" | tail -5
}
xcrun simctl ui "$UDID" appearance dark
run_test testWelcome -dark
run_test testSettings -dark
[ "$TAG" = se ] && { xcrun simctl ui "$UDID" appearance light; run_test testSettings -light; }
xcrun simctl shutdown "$UDID"
cat "$OUT/log.txt"; ls "$OUT" | wc -l
