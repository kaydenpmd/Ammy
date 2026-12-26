#!/bin/bash
# LAB (accessibility-lab-2, Dec 26, 2026): never merged. Usage: run.sh TAG "DEVICE NAME PATTERN" RUNTIME APP
# The third run, for the contrast of the text. It photographs the App Analytics page at two of iOS's accessibility text sizes, AX3, Apple's "200%", and AX5, the largest. Then it audits every screen at the usual size, first with Increase Contrast alone and then with Reduce Transparency, Bold Text, Reduce Motion and Differentiate Without Color on too.
set -uo pipefail
TAG=$1; PATTERN=$2; RUNTIME=$3; APP=$4
OUT="$PWD/out"; mkdir -p "$OUT"
limit() { perl -e 'alarm shift; exec @ARGV' "$@"; }
TYPE=$(xcrun simctl list devicetypes -j | PATTERN="$PATTERN" python3 -c '
import json, os, re, sys
ts = [t for t in json.load(sys.stdin)["devicetypes"] if re.fullmatch(os.environ["PATTERN"], t["name"])]
ts.sort(key=lambda t: [int(n) for n in re.findall(r"\d+", t["name"])], reverse=True)
print(ts[0]["identifier"])')
UDID=$(xcrun simctl create "Audit $TAG" "$TYPE" "$RUNTIME")
start() {
  xcrun simctl boot "$UDID"; limit 300 xcrun simctl bootstatus "$UDID" -b > /dev/null
  limit 60 xcrun simctl status_bar "$UDID" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 --operatorName "" --batteryState discharging --batteryLevel 100
}
start
{ echo "device type: $TYPE"; echo "runtime: $RUNTIME"; xcodebuild -version; plutil -p "apps/$APP.app/Info.plist" | grep -E "GitCommit|CFBundleShortVersionString"; } | tee "$OUT/device.txt"
[ -f certs/ca.pem ] && limit 60 xcrun simctl keychain "$UDID" add-root-cert certs/ca.pem
ID="com.local.$(echo "$APP" | tr '[:upper:]' '[:lower:]')"
one() { # TEST SUFFIX
  TEST_RUNNER_LAB_OUT="$OUT" TEST_RUNNER_LAB_APP="$APP" TEST_RUNNER_LAB_SUFFIX="$2" TEST_RUNNER_LAB_SCREENS="$SCREENS" TEST_RUNNER_LAB_HOST="$HOST" TEST_RUNNER_LAB_SONG="$SONG" TEST_RUNNER_LAB_ALBUMS="$ALBUMS" limit 420 xcodebuild test-without-building \
    -project lab/AnalyticsLab.xcodeproj -scheme Host -destination "id=$UDID" -derivedDataPath lab/dd -parallel-testing-enabled NO \
    -only-testing:"AnalyticsUITests/$1" CODE_SIGNING_ALLOWED=NO > "$OUT/xcodebuild-${1%%/*}$2.log" 2>&1 || echo "$APP$2 $1: xcodebuild exited $?"
  grep -E "Test Case.*(passed|failed)|error:" "$OUT/xcodebuild-${1%%/*}$2.log" | tail -4
}
AX3=accessibility-extra-large; AX5=accessibility-extra-extra-extra-large
RUNS=("dark $AX5 ax5" "dark $AX3 ax3" "dark large ic" "light large ic" "dark large help" "light large help")
HELPED=
for RUN in "${RUNS[@]}"; do
  set -- $RUN; NAME="-$1-$3"
  case "$3" in ax*) SCREENS=analytics ;; *) SCREENS=all; limit 60 xcrun simctl ui "$UDID" increase_contrast enabled ;; esac
  if [ "$3" = help ] && [ -z "$HELPED" ]; then
    HELPED=1
    for KEY in ReduceMotionEnabled EnhancedBackgroundContrastEnabled EnhancedTextLegibilityEnabled DifferentiateWithoutColor; do
      limit 60 xcrun simctl spawn "$UDID" defaults write com.apple.Accessibility "$KEY" -bool true
    done
    limit 90 xcrun simctl shutdown "$UDID"; start
  fi
  limit 60 xcrun simctl ui "$UDID" appearance "$1"; limit 60 xcrun simctl ui "$UDID" content_size "$2"
  limit 60 xcrun simctl terminate "$UDID" "$ID" 2>/dev/null; limit 60 xcrun simctl uninstall "$UDID" "$ID" 2>/dev/null; limit 90 xcrun simctl install "$UDID" "apps/$APP.app"
  # Albums' Paste button is dim while there's nothing to paste.
  printf %s "https://music.apple.com/us/album/1871258329" | limit 60 xcrun simctl pbcopy "$UDID"
  one AuditTests/testScreens "$NAME"
  [ "$APP" = Albums ] && one ShareTests/testShare "$NAME"
done
cat "$OUT/log.txt"; echo; cut -f1-5 "$OUT/audit.tsv" | sort | uniq -c | sort -rn | head -80
