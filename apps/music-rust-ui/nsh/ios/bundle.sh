#!/usr/bin/env bash
# Build the nsh shell for iOS and wrap the binary in an .app.
#
#   ios/bundle.sh simulator            → target/ios/simulator/ScoreSpike.app (ad hoc signed)
#   ios/bundle.sh device               → target/ios/device/ScoreSpike.app    (signed, see below)
#
# Stock Cargo and Xcode's command-line tools only: the nsh command-line tool is not
# involved (its `nsh package --target ios` does the same from a prebuilt runtime).
#
# A device build must be signed. Give it:
#   IOS_SIGN_IDENTITY   a code-signing identity, e.g. "Apple Development: Jane Doe (ABCDE12345)"
#                       (list yours with: security find-identity -v -p codesigning)
#   IOS_PROFILE         a development provisioning profile (.mobileprovision) that
#                       covers IOS_BUNDLE_ID and includes the device
#   IOS_BUNDLE_ID       the bundle identifier (default: com.example.cymbrascorespike)
#
# Then install it:  xcrun devicectl device install app --device <name> <the .app>
set -euo pipefail

kind="${1:-simulator}"
bundle_id="${IOS_BUNDLE_ID:-com.example.cymbrascorespike}"
here="$(cd "$(dirname "$0")/.." && pwd)"
cd "$here"

case "$kind" in
  simulator) triple="aarch64-apple-ios-sim"; platform="iPhoneSimulator"; profile_dir="debug"; cargo_profile="dev" ;;
  device)    triple="aarch64-apple-ios";     platform="iPhoneOS";        profile_dir="release"; cargo_profile="release" ;;
  *) echo "usage: ios/bundle.sh simulator|device" >&2; exit 2 ;;
esac

if [[ "$kind" == device && ( -z "${IOS_SIGN_IDENTITY:-}" || -z "${IOS_PROFILE:-}" ) ]]; then
  echo "a device build needs IOS_SIGN_IDENTITY and IOS_PROFILE (see the top of this script)" >&2
  exit 2
fi

# Build for the iOS version Info.plist names. Left to itself, rustc links for
# iOS 10 while the C parts are compiled for the SDK's own version: the JavaScript
# engine nsh-oauth2 brings in then asks for a symbol iOS 10 does not have
# (`___chkstk_darwin`), and the device build does not link.
IPHONEOS_DEPLOYMENT_TARGET="$(plutil -extract MinimumOSVersion raw -o - ios/Info.plist)"
export IPHONEOS_DEPLOYMENT_TARGET

if [[ "$kind" == simulator ]]; then
  # The right to be pushed to (src/apns.rs). On a device it comes with the
  # signature, from a provisioning profile. A simulator build is signed by no
  # one, and the Mac will not start one whose signature claims it; the simulator
  # reads it from the binary itself instead, where Xcode's linker would put it.
  ents="$here/target/ios/simulator/entitlements"
  mkdir -p "$(dirname "$ents")"
  cp ios/simulator.entitlements "$ents"
  derq query -f xml -i "$ents" -o "$ents.der" --raw
  cargo rustc --locked --bin music-ui-nsh --target "$triple" --profile "$cargo_profile" -- \
    -C "link-arg=-Wl,-sectcreate,__TEXT,__entitlements,$ents" \
    -C "link-arg=-Wl,-sectcreate,__TEXT,__ents_der,$ents.der"
else
  cargo build --locked --bin music-ui-nsh --target "$triple" --profile "$cargo_profile"
fi

app="target/ios/$kind/ScoreSpike.app"
mkdir -p "$app"
cp "target/$triple/$profile_dir/music-ui-nsh" "$app/music-ui-nsh"
sed -e "s/__BUNDLE_ID__/$bundle_id/" -e "s/__PLATFORM__/$platform/" ios/Info.plist > "$app/Info.plist"
printf 'APPL????' > "$app/PkgInfo"

# The piano's sound: the app's own SoundFont (CC0), beside the binary where
# src/sound.rs looks for it, with its licence.
fonts="$here/../../music/assets/soundfonts"
cp "$fonts/UprightPianoKW-20220221.sf2" "$fonts/UprightPianoKW-LICENSE-CC0.txt" "$fonts/UprightPianoKW-README.txt" "$app/"

if [[ "$kind" == simulator ]]; then
  # What is for sale in Apple's local test store (src/storekit.rs). A simulator
  # build only: with this file a purchase asks for no account and charges
  # nothing; a device build must never have it.
  cp ios/Cymbra.storekit "$app/Cymbra.storekit"
  # That store is Apple's test framework, which is linked against XCTest, and
  # XCTest is in Xcode, not in the simulator: the binary is told where.
  install_name_tool -add_rpath \
    "$(xcrun --sdk iphonesimulator --show-sdk-platform-path)/Developer/Library/Frameworks" \
    "$app/music-ui-nsh"
  codesign --force --sign - "$app"
else
  cp "$IOS_PROFILE" "$app/embedded.mobileprovision"
  entitlements="target/ios/$kind/entitlements.plist"
  security cms -D -i "$IOS_PROFILE" | plutil -extract Entitlements xml1 -o "$entitlements" -
  codesign --force --sign "$IOS_SIGN_IDENTITY" --entitlements "$entitlements" "$app"
fi

echo "$here/$app"
