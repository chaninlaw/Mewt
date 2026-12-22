#!/bin/sh
# Builds this checkout's Mewt, then swaps the open copy for the new one. If the
# build fails, the open copy keeps running.
cd "$(dirname "$0")/.." || exit 1
log=$(mktemp) && trap 'rm -f "$log"' EXIT
echo "Building…"
if ! xcodebuild -project Mewt.xcodeproj -scheme Mewt -configuration Release -destination platform=macOS \
  -derivedDataPath build -skipPackageUpdates -quiet build >"$log" 2>&1; then
  # Only the errors when there are any: the full log repeats every compiler flag.
  grep -E "^(/.*: )?error:" "$log" | sort -u | grep . || cat "$log"
  echo "Build failed. Mewt was not restarted."
  exit 1
fi
grep -E "\.swift.*warning:" "$log" | sort -u

# Every checkout's Mewt controls the same mics and shares one set of settings, so
# only one may be open. Debug copies are left alone: those are test runs.
open_copy='/(Release|Applications)/Mewt Mic\.app/Contents/MacOS/Mewt Mic$'
# Quit properly instead of using pkill: Mewt unmutes the mic on its way out, and
# a killed copy would leave it muted.
for pid in $(pgrep -f "$open_copy"); do
  osascript -l JavaScript -e 'function run(argv) {
    ObjC.import("AppKit")
    $.NSRunningApplication.runningApplicationWithProcessIdentifier(Number(argv[0])).terminate
  }' "$pid" >/dev/null
done
tries=0
while pgrep -f "$open_copy" >/dev/null; do
  tries=$((tries + 1))
  [ "$tries" -gt 50 ] && echo "The old Mewt did not close, so the new one was not opened." && exit 1
  sleep 0.1
done
open "build/Build/Products/Release/Mewt Mic.app" && echo "Mewt is open from $(pwd)"
