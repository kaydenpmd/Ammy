#!/bin/bash
# Sets a simulator's status bar to Apple's 9:41, with full bars and a full battery. Usage: status_bar.sh UDID
#
# Only the time is set. An iPad's status bar also shows the date, which stays the day the pictures are taken. With an ISO date in --time, iOS 27.2 showed Jan 9, 2007, a Tuesday, as "Sun Jan 9" (run 49960701794), and iOS 26.5 kept the real date (run 49961954961). simctl in Xcode 27.2 and 27.3 also refused some ISO forms (runs 49941084614 and 49945569561).
set -u
if xcrun simctl status_bar "$1" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 --operatorName "" --batteryState discharging --batteryLevel 100; then
  echo "status bar time: 9:41"
else
  echo "the status bar wasn't set"
fi
