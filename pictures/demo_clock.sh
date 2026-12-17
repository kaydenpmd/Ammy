#!/bin/bash
# Moves this Mac's clock to the date and time Apple stages in its own pictures, 9:41 AM on Wednesday, April 1, 2026, while a test takes a picture, and back again. An iPad's status bar and a Mac's menu bar take the date from this clock. Apple's App Store guide for iPad and its WWDC26 session 205 show "Wed Apr 1" and "9:41 AM" (design library, apple/app-store-ipados/NOTES.md and apple/app-store-ios/measure/wwdc-videos.md).
#
# Usage: demo_clock.sh DIR &, and kill when the tests are done.
#
# A test can't move the clock itself. Each time the test makes DIR/clock-ready, this moves the clock and makes DIR/clock-set. It puts the clock back when the test makes DIR/clock-done, after 60 s, or when it's stopped with kill, as after a test that stopped during its picture. GitHub's runners can't reach a time server, so the clock goes back to the time it was moved from plus the time the monotonic clock counted since, which the move doesn't change.
#
# The clock stays moved only while a picture is taken, because the runner talks to GitHub over TLS, whose certificates weren't valid in April 2026. The receiver for Ammy's pictures has a certificate that was (receiver_certs.sh).
set -euo pipefail
DIR=$1
MOVED=""

move() {
  read -r WALL MONO < <(python3 -c 'import time; print(time.time(), time.monotonic())')
  sudo systemsetup -setusingnetworktime off > /dev/null 2>&1 || true
  # mmddHHMMccyy.ss, in the Mac's own time zone, which the simulator shares.
  sudo date 040109412026.00 > /dev/null
  MOVED=1
  echo "$(date): the demo clock"
}

restore() {
  sudo date -u "$(python3 -c "import time; print(time.strftime('%m%d%H%M%Y.%S', time.gmtime($WALL + time.monotonic() - $MONO)))")" > /dev/null
  sudo systemsetup -setusingnetworktime on > /dev/null 2>&1 || true
  MOVED=""
  echo "$(date): the clock is back"
}

trap '[ -z "$MOVED" ] || restore; exit 0' TERM

# sleep counts on the monotonic clock, so the waits below last as long while the clock is moved.
while :; do
  if [ -e "$DIR/clock-ready" ]; then
    rm -f "$DIR/clock-ready"
    move
    touch "$DIR/clock-set"
    for _ in $(seq 300); do
      [ -e "$DIR/clock-done" ] && break
      sleep 0.2
    done
    rm -f "$DIR/clock-set" "$DIR/clock-done"
    restore
  fi
  sleep 0.2
done
