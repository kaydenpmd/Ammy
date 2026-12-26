#!/bin/bash
# LAB (accessibility-voiceover-lab, Dec 26, 2026): never merged. Usage: run.sh RUNTIME
# Walks through Ammy, Albums and Nuzzle with VoiceOver on one simulated iPhone SE.
set -uo pipefail
RUNTIME=$1
OUT="$PWD/out"; mkdir -p "$OUT"
limit() { perl -e 'alarm shift; exec @ARGV' "$@"; }
UDID=$(xcrun simctl create "VoiceOver" "com.apple.CoreSimulator.SimDeviceType.iPhone-SE-3rd-generation" "$RUNTIME")
xcrun simctl boot "$UDID"; limit 300 xcrun simctl bootstatus "$UDID" -b > /dev/null
limit 60 xcrun simctl status_bar "$UDID" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 --operatorName "" --batteryState discharging --batteryLevel 100
limit 60 xcrun simctl ui "$UDID" appearance dark
# The setting's name is from VoiceOver's own log.
limit 60 xcrun simctl spawn "$UDID" defaults write com.apple.VoiceOverTouch VoiceOverCaptionPanelEnabled -bool true
{ echo "runtime: $RUNTIME"; xcodebuild -version; for APP in Ammy AmmyReleased Albums Nuzzle; do plutil -p "apps/$APP.app/Info.plist" | grep -E "GitCommit|CFBundleShortVersionString"; done; } | tee "$OUT/device.txt"
[ -f certs/ca.pem ] && limit 60 xcrun simctl keychain "$UDID" add-root-cert certs/ca.pem
xcrun simctl spawn "$UDID" log stream --level debug --predicate 'process CONTAINS "VoiceOver"' > "$OUT/voiceover-stream.txt" 2>&1 &
STREAM=$!
for TAG in Nuzzle Ammy AmmyReleased Albums; do
  APP=${TAG%Released}
  limit 60 xcrun simctl uninstall "$UDID" "com.local.$(echo "$APP" | tr '[:upper:]' '[:lower:]')" 2>/dev/null
  limit 90 xcrun simctl install "$UDID" "apps/$TAG.app"
  [ "$APP" = Ammy ] && limit 60 xcrun simctl privacy "$UDID" grant media-library com.local.ammy
  TEST_RUNNER_LAB_OUT="$OUT" TEST_RUNNER_LAB_APP="$APP" TEST_RUNNER_LAB_TAG="$TAG" TEST_RUNNER_LAB_HOST="$HOST" TEST_RUNNER_LAB_SONG="$SONG" TEST_RUNNER_LAB_ALBUMS="$ALBUMS" limit 900 xcodebuild test-without-building \
    -project lab/AnalyticsLab.xcodeproj -scheme Host -destination "id=$UDID" -derivedDataPath lab/dd -parallel-testing-enabled NO \
    -only-testing:AnalyticsUITests/VoiceOverTests/testWalk CODE_SIGNING_ALLOWED=NO > "$OUT/xcodebuild-$TAG.log" 2>&1 || echo "$TAG: xcodebuild exited $?"
  grep -E "Test Case.*(passed|failed)|error:" "$OUT/xcodebuild-$TAG.log" | tail -4
done
kill $STREAM
cat "$OUT"/voiceover-{Nuzzle,Ammy,AmmyReleased,Albums}.txt
