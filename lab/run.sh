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
write() { limit 60 xcrun simctl spawn "$UDID" defaults write "$@"; }
restart() { limit 90 xcrun simctl shutdown "$UDID"; xcrun simctl boot "$UDID"; limit 300 xcrun simctl bootstatus "$UDID" -b > /dev/null; }
# The settings' names are from the log of the first run.
write com.apple.VoiceOverTouch VoiceOverCaptionPanelEnabled -bool true
write com.apple.Accessibility VoiceOverTouchEnabled -bool true
restart; sleep 10
limit 60 xcrun simctl io "$UDID" screenshot "$OUT/vo-home.png"
run "" testVoiceOver
write com.apple.Accessibility VoiceOverTouchEnabled -bool false
# Voice Control's overlay. The words its setting takes stand near the setting's name in iOS's own files.
ROOT=$(xcrun simctl list runtimes -j | R="$RUNTIME" python3 -c 'import json, os, sys; print([r.get("runtimeRoot", "") for r in json.load(sys.stdin)["runtimes"] if r["identifier"] == os.environ["R"]][0])')
python3 - "$ROOT" > "$OUT/overlay.txt" 2>&1 <<'PY'
import glob, mmap, re, sys
for name in sorted(glob.glob(sys.argv[1] + '/System/Library/Caches/com.apple.dyld/*arm64*') + glob.glob(sys.argv[1] + '/System/Library/PrivateFrameworks/SpeechRecognitionCommandAndControl.framework/*')):
    try:
        with open(name, 'rb') as f, mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ) as m:
            at = m.find(b'CACAlwaysShowOverlay')
            while at >= 0:
                print('==', name, at)
                print(' | '.join(t.decode() for t in re.findall(rb'[ -~]{3,}', m[max(0, at - 5000):at + 5000])))
                at = m.find(b'CACAlwaysShowOverlay', at + 1)
    except (OSError, ValueError) as error: print(name, error)
PY
cut -c1-3000 "$OUT/overlay.txt"
write com.apple.Accessibility CommandAndControlEnabled -bool true
restart
VALUES=$(tr '|' '\n' < "$OUT/overlay.txt" | sed 's/^ *//; s/ *$//' | grep -xE '[A-Za-z.]*(Number|Name|Grid|number|name|grid)[A-Za-z.]*' | grep -viE 'notification|controller|view|:|^set|identifier|filename|username' | sort -u | head -14)
echo "values: $(echo $VALUES)"
N=0
for VALUE in $VALUES ItemNames ItemNumbers Names Numbers; do
  N=$((N + 1)); write com.apple.speech.SpeechRecognitionCommandAndControl CACAlwaysShowOverlay -string "$VALUE"
  pkill -x CommandAndControl; sleep 3
  limit 60 xcrun simctl launch --terminate-running-process "$UDID" com.local.applepagehost -page ours > /dev/null; sleep 6
  limit 60 xcrun simctl io "$UDID" screenshot "$OUT/vc-$(printf %02d $N)-$VALUE.png" > /dev/null 2>&1
done
cat "$OUT/log.txt"
