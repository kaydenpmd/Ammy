#!/bin/bash
# LAB (accessibility-voiceover-lab, Dec 26, 2026): never merged. Usage: run.sh RUNTIME "APP APP ..." "DEVICE NAME PATTERN"
# Walks through the apps with VoiceOver on one simulated device.
set -uo pipefail
RUNTIME=$1; APPS=$2; PATTERN=$3
OUT="$PWD/out"; mkdir -p "$OUT"
limit() { perl -e 'alarm shift; exec @ARGV' "$@"; }
TYPE=$(xcrun simctl list devicetypes -j | PATTERN="$PATTERN" python3 -c '
import json, os, re, sys
ts = [t for t in json.load(sys.stdin)["devicetypes"] if re.fullmatch(os.environ["PATTERN"], t["name"])]
ts.sort(key=lambda t: [int(n) for n in re.findall(r"\d+", t["name"])], reverse=True)
print(ts[0]["identifier"])')
UDID=$(xcrun simctl create "VoiceOver" "$TYPE" "$RUNTIME")
xcrun simctl boot "$UDID"; limit 300 xcrun simctl bootstatus "$UDID" -b > /dev/null
limit 60 xcrun simctl status_bar "$UDID" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 --operatorName "" --batteryState discharging --batteryLevel 100
limit 60 xcrun simctl ui "$UDID" appearance dark
# The setting's name is from VoiceOver's own log.
limit 60 xcrun simctl spawn "$UDID" defaults write com.apple.VoiceOverTouch VoiceOverCaptionPanelEnabled -bool true
{ echo "device type: $TYPE"; echo "runtime: $RUNTIME"; xcodebuild -version; for APP in ${APPS#Host }; do plutil -p "apps/$APP.app/Info.plist" | grep -E "GitCommit|CFBundleShortVersionString"; done; } | tee "$OUT/device.txt"
[ -f certs/ca.pem ] && limit 60 xcrun simctl keychain "$UDID" add-root-cert certs/ca.pem
# In its first minutes a new simulator takes up to 35 seconds to quit an app, and VoiceOver doesn't move.
sleep 200
for TAG in $APPS; do
  if [ "$TAG" = Host ]; then BUNDLE=com.local.ammylookhost; APP=Host; else APP=${TAG%Released}; BUNDLE="com.local.$(echo "$APP" | tr '[:upper:]' '[:lower:]')"
  limit 60 xcrun simctl uninstall "$UDID" "$BUNDLE" 2>/dev/null
  limit 90 xcrun simctl install "$UDID" "apps/$TAG.app"; fi
  [ "$APP" = Ammy ] && limit 60 xcrun simctl privacy "$UDID" grant media-library com.local.ammy
  for TRY in 1 2; do
  TEST_RUNNER_LAB_OUT="$OUT" TEST_RUNNER_LAB_APP="$APP" TEST_RUNNER_LAB_TAG="$TAG" TEST_RUNNER_LAB_HOST="$HOST" TEST_RUNNER_LAB_SONG="$SONG" TEST_RUNNER_LAB_ALBUMS="$ALBUMS" limit 1200 xcodebuild test-without-building \
    -project lab/AnalyticsLab.xcodeproj -scheme Host -destination "id=$UDID" -derivedDataPath lab/dd -parallel-testing-enabled NO \
    -only-testing:AnalyticsUITests/VoiceOverTests/testWalk CODE_SIGNING_ALLOWED=NO > "$OUT/xcodebuild-$TAG.log" 2>&1 || echo "$TAG: xcodebuild exited $?"
  grep -E "Test Case.*(passed|failed)|error:" "$OUT/xcodebuild-$TAG.log" | tail -4
  grep -q " done$" "$OUT/voiceover-$TAG.txt" && break
  echo "$TAG: try $TRY ended early"; cp "$OUT/voiceover-$TAG.txt" "$OUT/voiceover-$TAG-try$TRY.txt"; cp "$OUT/xcodebuild-$TAG.log" "$OUT/xcodebuild-$TAG-try$TRY.log"
  done
  limit 60 xcrun simctl spawn "$UDID" launchctl list | grep -iE "voice|accessib" > "$OUT/processes-$TAG.txt"
  # The app's own log says what each press did.
  { limit 60 xcrun simctl get_app_container "$UDID" "$BUNDLE" data; limit 60 xcrun simctl get_app_container "$UDID" "$BUNDLE" groups | cut -f2; } 2>/dev/null | while read -r FOLDER; do
    [ -d "$FOLDER" ] && find "$FOLDER" -name "*.log" -size +0 -exec cat {} + ; done > "$OUT/app-$TAG.log"
  cat "$OUT/voiceover-$TAG.txt"; echo
done
