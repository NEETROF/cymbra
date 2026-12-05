#!/usr/bin/env bash
# The prototype's optimised binary as a macOS app bundle, so that it is opened
# the way the Flutter app is (PERF.md): perf/nsh-bundle.sh <where to put it>
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
app="${1:?where to put the bundle}/ScoreSpike.app"
(cd "$here/nsh" && cargo build --locked --release --bin music-ui-nsh)
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$here/nsh/target/release/music-ui-nsh" "$app/Contents/MacOS/"
# The piano, beside the executable, where the app looks for it.
cp "$here/../music/assets/soundfonts/UprightPianoKW-20220221.sf2" "$app/Contents/MacOS/"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleExecutable</key><string>music-ui-nsh</string>
	<key>CFBundleIdentifier</key><string>com.example.cymbrascorespike.perf</string>
	<key>CFBundleName</key><string>Score Spike</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>0.0.0</string>
	<key>CFBundleVersion</key><string>1</string>
	<key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
echo "$app"
