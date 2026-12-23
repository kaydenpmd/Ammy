#!/bin/bash
# Builds the log sharing tests with the files Ammy, Albums and Nuzzle share,
# Ammy/LogMessage.swift and Ammy/LogSharing.swift, and runs them against
# receiver.py. It needs Swift and Python 3, and runs on Linux, where
# log-sharing-tests.yml runs it.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
work="$(mktemp -d)"
port=8099
sources=("$here/main.swift" "$here/Stubs.swift" "$root/Ammy/LogMessage.swift" "$root/Ammy/LogSharing.swift")

swift --version
# The apps build in Swift 5's language mode.
swiftc -swift-version 5 -o "$work/tests" "${sources[@]}"
# Swift 6's checks too, for the day the apps move to it. What they find is
# printed and doesn't fail the run.
swiftc -swift-version 6 -typecheck "${sources[@]}" || echo "Swift 6's language mode found the problems above"

python3 "$here/receiver.py" "$port" "$work/received" "503" > "$work/receiver.log" 2>&1 &
receiver=$!
trap 'kill "$receiver" 2>/dev/null || true; echo "--- receiver.py"; cat "$work/receiver.log"' EXIT
for _ in $(seq 50); do
    curl -s -o /dev/null "http://127.0.0.1:$port/" && break
    sleep 0.1
done

mkdir -p "$work/app"
LOG_TEST_DIR="$work/app" LOG_TEST_PORT="$port" LOG_TEST_RECEIVED="$work/received" "$work/tests"
