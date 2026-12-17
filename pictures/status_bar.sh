#!/bin/bash
# Sets a simulator's status bar to Apple's 9:41 AM on Tuesday, Jan 9, 2007, with full bars and a full battery. Usage: status_bar.sh UDID
#
# simctl in Xcode 27.2 refused 2007-01-09T09:41:00Z as "Invalid, non-ISO date/time string" in run 49941084614, and in Xcode 27.3 refused fastlane's form with +00:00 too, in run 49945569561. So other forms are tried, Jan 9, 2024, a Tuesday too, among them. A date sets the iPad's date too, and the plain 9:41 that the look audit uses sets only the time. The runner keeps UTC.
set -u
for TIME in "2007-01-09T09:41:00+00:00" "2007-01-09T09:41:00.000Z" "2024-01-09T09:41:00Z" "2024-01-09T09:41:00.000Z" "9:41"; do
  if xcrun simctl status_bar "$1" override --time "$TIME" --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 --operatorName "" --batteryState discharging --batteryLevel 100; then
    echo "status bar time: $TIME"
    exit 0
  fi
done
echo "the status bar wasn't set"
