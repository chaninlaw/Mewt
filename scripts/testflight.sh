#!/bin/sh
# Tests this checkout, then sends it to TestFlight. The Internal group gets
# every build by itself, a few minutes after Apple finishes processing it.
cd "$(dirname "$0")/.." || exit 1
work=$(mktemp -d) && trap 'rm -rf "$work"' EXIT
[ -z "$(git status --porcelain)" ] || echo "Note: this build includes changes that are not committed."

echo "Testing and archiving…"
xcodebuild -project Mewt.xcodeproj -scheme Mewt -destination platform=macOS \
  -derivedDataPath build/testflight-tests test >"$work/test.log" 2>&1 &
tests=$!
xcodebuild -project Mewt.xcodeproj -scheme Mewt -configuration Release -destination generic/platform=macOS \
  -derivedDataPath build/testflight -archivePath "$work/Mewt.xcarchive" -allowProvisioningUpdates \
  archive >"$work/archive.log" 2>&1
archived=$?
wait "$tests" || { grep -E "error:|✘|failed" "$work/test.log" | tail -20; echo "Tests failed. Nothing was uploaded."; exit 1; }
[ "$archived" = 0 ] || { grep "error:" "$work/archive.log" | sort -u; echo "Build failed. Nothing was uploaded."; exit 1; }

# App Store Connect refuses a build number twice, so Xcode picks the next free one.
cat >"$work/export.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>upload</string>
<key>teamID</key><string>XF37F9J9C6</string>
<key>signingStyle</key><string>automatic</string>
<key>manageAppVersionAndBuildNumber</key><true/>
</dict></plist>
PLIST
echo "Uploading…"
if ! xcodebuild -exportArchive -archivePath "$work/Mewt.xcarchive" -exportOptionsPlist "$work/export.plist" \
  -exportPath "$work/export" -allowProvisioningUpdates >"$work/upload.log" 2>&1; then
  grep "error:" "$work/upload.log" | sort -u | grep . || tail -20 "$work/upload.log"
  echo "Upload failed."
  exit 1
fi
echo "Uploaded. TestFlight shows it once Apple finishes processing."
