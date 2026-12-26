#!/bin/bash
# LAB (accessibility-lab, Dec 26, 2026): never merged. Usage: run.sh TAG "DEVICE NAME PATTERN" RUNTIME APP
# Audits one app on one device at the usual text size in dark and light, then in dark at two of iOS's accessibility sizes. AX3 is Apple's "200%" size, and AX5 the largest.
set -uo pipefail
TAG=$1; PATTERN=$2; RUNTIME=$3; APP=$4
OUT="$PWD/out"; mkdir -p "$OUT"
limit() { perl -e 'alarm shift; exec @ARGV' "$@"; }
TYPE=$(xcrun simctl list devicetypes -j | PATTERN="$PATTERN" python3 -c '
import json, os, re, sys
ts = [t for t in json.load(sys.stdin)["devicetypes"] if re.fullmatch(os.environ["PATTERN"], t["name"])]
ts.sort(key=lambda t: [int(n) for n in re.findall(r"\d+", t["name"])], reverse=True)
print(ts[0]["identifier"])')
UDID=$(xcrun simctl create "Audit $TAG" "$TYPE" "$RUNTIME"); xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b > /dev/null
{ echo "device type: $TYPE"; echo "runtime: $RUNTIME"; xcodebuild -version; plutil -p "apps/$APP.app/Info.plist" | grep -E "GitCommit|CFBundleShortVersionString"; } | tee "$OUT/device.txt"
xcrun simctl status_bar "$UDID" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 --operatorName "" --batteryState discharging --batteryLevel 100
[ -f certs/ca.pem ] && limit 60 xcrun simctl keychain "$UDID" add-root-cert certs/ca.pem
ID="com.local.$(echo "$APP" | tr '[:upper:]' '[:lower:]')"
for RUN in "dark large" "light large" "dark accessibility-extra-large" "dark accessibility-extra-extra-extra-large"; do
  set -- $RUN; NAME="-$1-$(echo "$2" | sed 's/accessibility-extra-extra-extra-large/ax5/; s/accessibility-extra-large/ax3/')"
  limit 60 xcrun simctl ui "$UDID" appearance "$1"; limit 60 xcrun simctl ui "$UDID" content_size "$2"
  limit 60 xcrun simctl terminate "$UDID" "$ID" 2>/dev/null; limit 60 xcrun simctl uninstall "$UDID" "$ID" 2>/dev/null; limit 90 xcrun simctl install "$UDID" "apps/$APP.app"
  LOG="$OUT/xcodebuild$NAME.log"
  TEST_RUNNER_LAB_OUT="$OUT" TEST_RUNNER_LAB_APP="$APP" TEST_RUNNER_LAB_SUFFIX="$NAME" TEST_RUNNER_LAB_HOST="$HOST" TEST_RUNNER_LAB_SONG="$SONG" TEST_RUNNER_LAB_ALBUMS="$ALBUMS" limit 420 xcodebuild test-without-building \
    -project lab/AnalyticsLab.xcodeproj -scheme Host -destination "id=$UDID" -derivedDataPath lab/dd -parallel-testing-enabled NO \
    -only-testing:"AnalyticsUITests/AuditTests/testScreens" CODE_SIGNING_ALLOWED=NO > "$LOG" 2>&1 || echo "$APP$NAME: xcodebuild exited $?"
  grep -E "Test Case.*(passed|failed)|error:" "$LOG" | tail -4
done
cat "$OUT/log.txt"; echo; cut -f1-5 "$OUT/audit.tsv" | sort | uniq -c | sort -rn | head -80
