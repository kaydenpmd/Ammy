#!/bin/bash
# Moves this Mac's clock to the date and time Apple stages in its own pictures, 9:41 AM on Wednesday, April 1, 2026, and back again. An iPad's status bar and a Mac's menu bar take the date from this clock. Apple's App Store guide for iPad and its WWDC26 session 205 show "Wed Apr 1" and "9:41 AM" (design library, apple/app-store-ipados/NOTES.md and apple/app-store-ios/measure/wwdc-videos.md).
#
# Usage: demo_clock.sh set STATE, then demo_clock.sh restore STATE
#
# set notes the real time and the monotonic clock in STATE, which restore uses to put the clock back, because GitHub's runners can't reach NTP. The jump lasts only as long as a picture takes: the runner talks to GitHub over TLS, whose certificates aren't valid in April 2026.
set -euo pipefail
case "$1" in
  set)
    python3 -c 'import time; print(time.time(), time.monotonic())' > "$2"
    sudo systemsetup -setusingnetworktime off > /dev/null 2>&1 || true
    # mmddHHMMccyy.ss, in the Mac's own time zone, which the simulator shares.
    sudo date 040109412026.00 > /dev/null
    echo "demo clock: $(date)"
    ;;
  restore)
    read -r WALL MONO < "$2"
    sudo date -u "$(python3 -c "import time; print(time.strftime('%m%d%H%M%Y.%S', time.gmtime($WALL + time.monotonic() - $MONO)))")" > /dev/null
    sudo systemsetup -setusingnetworktime on > /dev/null 2>&1 || true
    echo "clock back: $(date)"
    ;;
  *)
    echo "usage: demo_clock.sh set|restore STATE" >&2
    exit 2
    ;;
esac
