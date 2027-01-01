#!/bin/bash
# Photographs and records pages in the simulator, from the versions lab/serve.py serves.   run.sh UDID colors|site|column|flicks|back|glass|first
set -u
UDID="$1"; PART="$2"; OUT="$PWD/out"; LOG="$OUT/serve.log"
mkdir -p "$OUT"
python3 lab/serve.py "$LOG" 8871=live 8872=new 8873=live:slow 8874=new:slow 8875=column > "$OUT/serve-errors.txt" 2>&1 &
SERVER=$!
curl -fsS --retry 20 --retry-delay 1 --retry-connrefused -o /dev/null http://127.0.0.1:8875/ || { cat "$OUT/serve-errors.txt"; exit 1; }
for attempt in 1 2 3; do xcrun simctl bootstatus "$UDID" -b > "$OUT/boot.txt" 2>&1 && break; sleep 10; done
xcrun simctl ui "$UDID" appearance dark
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 || true

ui_test() { # NAME PAGES TEST
  TEST_RUNNER_LAB_OUT="$OUT" TEST_RUNNER_LAB_PAGE="$2" TEST_RUNNER_LAB_NAME="$1" xcodebuild test-without-building \
    -project lab/SafariHost.xcodeproj -scheme SafariHost -destination "id=$UDID" -derivedDataPath dd \
    -parallel-testing-enabled NO -only-testing:"SafariUITests/BarTests/$3" CODE_SIGNING_ALLOWED=NO > "$OUT/xcodebuild-$1.log" 2>&1
  echo "$1 $3: xcodebuild exited $?"
  grep -E "Test Case|error:|\[lab\]" "$OUT/xcodebuild-$1.log" | tail -30
}

# A tab that moves by itself, recorded until lab.js says it's done.
record() { # NAME PORT QUERY [SECONDS]
  before=$(grep -c " $2 .*\"what\":\"done\"" "$LOG" || true)
  xcrun simctl io "$UDID" recordVideo --codec=h264 --force "$OUT/$1.mp4" >> "$OUT/record.txt" 2>&1 &
  RECORDER=$!; sleep 1.5
  xcrun simctl openurl "$UDID" "http://127.0.0.1:$2/ammy?$3"
  for _ in $(seq $((${4:-40} * 4))); do [ "$(grep -c " $2 .*\"what\":\"done\"" "$LOG" || true)" -gt "$before" ] && break; sleep 0.25; done
  sleep 0.5; kill -INT "$RECORDER"; wait "$RECORDER"
}

# The page of colors in Safari, which opens and scrolls by itself. The picture is taken once the bar's blur has had time to come in.
colors() { # NAME QUERY
  before=$(grep -c "\"still\",.*\"y\":110" "$LOG" || true)
  xcrun simctl openurl "$UDID" "http://127.0.0.1:8875/?auto&$2"
  for _ in $(seq 200); do [ "$(grep -c "\"still\",.*\"y\":110" "$LOG" || true)" -gt "$before" ] && break; sleep 0.25; done
  sleep 1; xcrun simctl io "$UDID" screenshot "$OUT/colors-$1.png"
}

if [ "$PART" = colors ]; then
  colors script "v=script"; colors timeline "v=timeline"; colors bare "v=script&bare"
  grep " 8875 " "$LOG"
elif [ "$PART" = flicks ]; then
  xcrun simctl io "$UDID" recordVideo --codec=h264 --force "$OUT/flicks.mp4" >> "$OUT/record.txt" 2>&1 &
  RECORDER=$!
  ui_test flicks "now=http://127.0.0.1:8872/ammy?marks" testTrips
  kill -INT "$RECORDER"; wait "$RECORDER"
  record auto-dark 8872 "marks&auto=live" 60; record slides-dark 8872 "go=1&from=420"
  xcrun simctl ui "$UDID" appearance light; sleep 1
  record auto-light 8872 "marks&auto=live" 60; record slides-light 8872 "go=2&from=420"
  grep '"spring"\|"error"\|"leave"' "$LOG"
elif [ "$PART" = glass ]; then
  # Three pictures of each pull, while the test holds it.
  shooter() {
    local NAME I; while sleep 0.1; do
      [ -s "$OUT/shoot" ] || continue
      read -r NAME < "$OUT/shoot"; rm -f "$OUT/shoot"; sleep 3
      for I in 1 2 3; do xcrun simctl io "$UDID" screenshot "$OUT/$NAME-$I.png" > /dev/null 2>&1; sleep 0.5; done
    done
  }
  shooter & SHOOTER=$!
  xcrun simctl io "$UDID" recordVideo --codec=h264 --force "$OUT/glass.mp4" >> "$OUT/record.txt" 2>&1 &
  RECORDER=$!
  ui_test ios native testGlass
  xcrun simctl openurl "$UDID" http://127.0.0.1:8872/ammy; sleep 10
  ui_test old "http://127.0.0.1:8871/ammy?gallery=stay" testGlass
  ui_test new "http://127.0.0.1:8872/ammy?gallery=stay" testGlass
  kill -INT "$RECORDER"; wait "$RECORDER"; kill "$SHOOTER"
  grep '"error"' "$LOG"
elif [ "$PART" = first ]; then
  # The X's first glass, which a resting button keeps. Each load is a new page, so the library's canvas starts at 1 by 1 pixel again.
  xcrun simctl openurl "$UDID" http://127.0.0.1:8872/ammy; sleep 12; xcrun simctl io "$UDID" screenshot "$OUT/first.png"
  for I in 1 2 3 4 5; do for V in old:8871 new:8872; do
    N="${V%:*}-$I"; P="${V#*:}"
    before=$(grep -c " $P .*\"what\":\"open\"" "$LOG" || true)
    xcrun simctl io "$UDID" recordVideo --codec=h264 --force "$OUT/$N.mp4" >> "$OUT/record.txt" 2>&1 &
    RECORDER=$!; sleep 1; xcrun simctl openurl "$UDID" "http://127.0.0.1:$P/ammy?gallery=stay&n=$I"
    for _ in $(seq 80); do [ "$(grep -c " $P .*\"what\":\"open\"" "$LOG" || true)" -gt "$before" ] && break; sleep 0.25; done
    sleep 1; xcrun simctl io "$UDID" screenshot "$OUT/$N-1s.png"; sleep 3; xcrun simctl io "$UDID" screenshot "$OUT/$N-4s.png"
    kill -INT "$RECORDER"; wait "$RECORDER"
  done; done
  grep '"error"\|"open"' "$LOG"
elif [ "$PART" = tap ]; then
  # The X as a finger's tap on a picture brings it.
  xcrun simctl openurl "$UDID" http://127.0.0.1:8872/ammy; sleep 12; xcrun simctl io "$UDID" screenshot "$OUT/first.png"
  for V in old-1:8871 new-1:8872 old-2:8871 new-2:8872; do ui_test "${V%:*}" "http://127.0.0.1:${V#*:}/ammy?n=${V%:*}" testTap; done
  grep '"error"' "$LOG"
elif [ "$PART" = back ]; then
  # The first page of a fresh simulator takes its time, and Safari may show its own sheets over it.
  xcrun simctl openurl "$UDID" http://127.0.0.1:8872/ammy; sleep 12; xcrun simctl io "$UDID" screenshot "$OUT/first.png"
  record back-dark-old 8871 "go=1&from=420"; record back-dark-new 8872 "go=1&from=420"; record back-dark-new-2 8872 "go=2&from=420"
  xcrun simctl ui "$UDID" appearance light; sleep 1
  record back-light-old 8871 "go=2&from=420"; record back-light-new 8872 "go=3&from=420"; record back-light-new-2 8872 "go=4&from=420"
  record back-light-old-2 8871 "go=3&from=420"; record back-light-new-3 8872 "go=5&from=420"
  grep '"error"' "$LOG"
elif [ "$PART" = column ]; then
  ui_test column "timeline=http://127.0.0.1:8875/?v=timeline script=http://127.0.0.1:8875/?v=script bare=http://127.0.0.1:8875/?v=script&bare" testColumn
  grep " 8875 " "$LOG"
else
  xcrun simctl openurl "$UDID" http://127.0.0.1:8872/ammy; sleep 12; xcrun simctl io "$UDID" screenshot "$OUT/first.png"
  record gallery-dark-new 8872 "gallery=1"; record gallery-dark-new-slow 8874 "gallery=2"
  record slides-dark-new-100 8872 "go=1&from=100"; record slides-dark-new-slow-100 8874 "go=2&from=100"
  xcrun simctl ui "$UDID" appearance light; sleep 1
  record gallery-light-new-slow 8874 "gallery=3"; record slides-light-new-slow-100 8874 "go=3&from=100"; record slides-light-new-420 8872 "go=4&from=420"
fi
kill "$SERVER"
ls -la "$OUT"
