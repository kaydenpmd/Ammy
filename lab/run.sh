#!/bin/bash
# LAB (accessibility-parts-lab, Dec 26, 2026): never merged. Usage: run.sh TAG "DEVICE NAME PATTERN" RUNTIME
set -uo pipefail
TAG=$1; PATTERN=$2; RUNTIME=$3; OUT="$PWD/out"; mkdir -p "$OUT"
limit() { perl -e 'alarm shift; exec @ARGV' "$@"; }
# Is VoiceOver itself in the simulator's iOS?
ROOT=$(xcrun simctl list runtimes -j | R="$RUNTIME" python3 -c 'import json, os, sys; print([r.get("runtimeRoot", "") for r in json.load(sys.stdin)["runtimes"] if r["identifier"] == os.environ["R"]][0])')
{ echo "root $ROOT"; ls "$ROOT/System/Library/CoreServices" | grep -iE "voice|access|assist"; ls "$ROOT/usr/libexec" "$ROOT/usr/sbin" 2>/dev/null | grep -iE "voice|vot|access"; } > "$OUT/voiceover.txt" 2>&1
TYPE=$(xcrun simctl list devicetypes -j | PATTERN="$PATTERN" python3 -c '
import json, os, re, sys
ts = [t for t in json.load(sys.stdin)["devicetypes"] if re.fullmatch(os.environ["PATTERN"], t["name"])]
ts.sort(key=lambda t: [int(n) for n in re.findall(r"\d+", t["name"])], reverse=True)
print(ts[0]["identifier"])')
UDID=$(xcrun simctl create "Parts $TAG" "$TYPE" "$RUNTIME"); xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b > /dev/null
echo "$TYPE $RUNTIME" > "$OUT/device.txt"
limit 60 xcrun simctl ui "$UDID" appearance dark
limit 60 xcrun simctl status_bar "$UDID" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 --operatorName "" --batteryState discharging --batteryLevel 100
run() { # SIZE SUFFIX TEST
  limit 60 xcrun simctl ui "$UDID" content_size "$1"
  TEST_RUNNER_LAB_OUT="$OUT" TEST_RUNNER_LAB_SUFFIX="$2" limit 400 xcodebuild test-without-building -project lab/ApplePageLab.xcodeproj -scheme Host -destination "id=$UDID" -derivedDataPath lab/dd -parallel-testing-enabled NO \
    -only-testing:"PartsUITests/PartsTests/$3" CODE_SIGNING_ALLOWED=NO > "$OUT/xcodebuild$2-$3.log" 2>&1 || echo "$1 $3: xcodebuild exited $?"
}
[ "$TAG" = se ] && run large -large testDots
for SIZE in "large -large" "accessibility-medium -ax1" "accessibility-extra-large -ax3" "accessibility-extra-extra-extra-large -ax5"; do set -- $SIZE; run "$1" "$2" testPages; done
cat "$OUT/log.txt" "$OUT/voiceover.txt"
