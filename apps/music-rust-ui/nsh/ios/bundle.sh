#!/usr/bin/env bash
# Build the nsh shell for iOS and wrap the binary in an .app.
#
#   ios/bundle.sh simulator            → target/ios/simulator/ScoreSpike.app (ad hoc signed)
#   ios/bundle.sh device               → target/ios/device/ScoreSpike.app    (signed, see below)
#
# A simulator build can carry Google's Firebase libraries (PUSH.md), which takes
# CocoaPods and Xcode's own build on top of Cargo:
#   IOS_FIREBASE=1          build them (ios/firebase/build.sh) and link them
#   IOS_FIREBASE_CONFIG     the GoogleService-Info.plist of the project to speak to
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
# Either kind follows the way the device is held. For a measurement beside the
# Flutter app, which is held in landscape on a phone and on a tablet:
#   IOS_ORIENTATION=landscape   the app takes the whole screen, in landscape only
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
  # With it, the app's name for the keychain: Firebase keeps what it knows of
  # this device there, and the keychain serves no app that has no name.
  mkdir -p "$here/target/ios/simulator"
  # Cargo does not know the linker reads this file: its name carries what it
  # says, so that another right is another command, and the binary is linked anew.
  said="$(sed -e "s/__BUNDLE_ID__/$bundle_id/" ios/simulator.entitlements)"
  ents="$here/target/ios/simulator/entitlements-$(printf '%s' "$said" | shasum | cut -c1-12)"
  printf '%s\n' "$said" > "$ents"
  derq query -f xml -i "$ents" -o "$ents.der" --raw
  link=(
    -C "link-arg=-Wl,-sectcreate,__TEXT,__entitlements,$ents"
    -C "link-arg=-Wl,-sectcreate,__TEXT,__ents_der,$ents.der"
  )
  if [[ -n "${IOS_FIREBASE:-}" ]]; then
    # Firebase's own libraries (src/fcm.rs), built apart and linked whole: the
    # Rust code names none of their symbols, it looks their classes up by name
    # when the app runs, so the linker has to be told to keep them (-ObjC).
    libs="$(ios/firebase/build.sh simulator)"
    link+=(-C link-arg=-ObjC)
    for lib in FirebaseCore FirebaseCoreInternal FirebaseInstallations FirebaseMessaging \
               GoogleDataTransport GoogleUtilities PromisesObjC nanopb; do
      link+=(-C "link-arg=-L$libs/$lib" -C "link-arg=-l$lib")
    done
    # What those libraries are themselves linked against: two of the system's
    # libraries, three of its frameworks, and — one of them is Swift — Swift's.
    link+=(-C link-arg=-lsqlite3 -C link-arg=-lz)
    for framework in CoreTelephony Security SystemConfiguration; do
      link+=(-C link-arg=-framework -C "link-arg=$framework")
    done
    link+=(
      -C "link-arg=-L$(xcode-select -p)/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/iphonesimulator"
      -C "link-arg=-L$(xcrun --sdk iphonesimulator --show-sdk-path)/usr/lib/swift"
    )
  fi
  cargo rustc --locked --bin music-ui-nsh --target "$triple" --profile "$cargo_profile" -- "${link[@]}"
else
  cargo build --locked --bin music-ui-nsh --target "$triple" --profile "$cargo_profile"
fi

app="target/ios/$kind/ScoreSpike.app"
mkdir -p "$app"
cp "target/$triple/$profile_dir/music-ui-nsh" "$app/music-ui-nsh"
sed -e "s/__BUNDLE_ID__/$bundle_id/" -e "s/__PLATFORM__/$platform/" ios/Info.plist > "$app/Info.plist"
printf 'APPL????' > "$app/PkgInfo"
if [[ "${IOS_ORIENTATION:-}" == landscape ]]; then
  sides='["UIInterfaceOrientationLandscapeLeft","UIInterfaceOrientationLandscapeRight"]'
  plutil -replace UISupportedInterfaceOrientations -json "$sides" "$app/Info.plist"
  plutil -replace 'UISupportedInterfaceOrientations~ipad' -json "$sides" "$app/Info.plist"
  # Without this an iPad lets the app be turned and resized whatever it lists.
  plutil -replace UIRequiresFullScreen -bool true "$app/Info.plist"
fi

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
  # The Firebase project the app speaks to, where a build is given one
  # (IOS_FIREBASE_CONFIG=<a GoogleService-Info.plist>); one from an earlier
  # build does not stay.
  if [[ -n "${IOS_FIREBASE_CONFIG:-}" ]]; then
    cp "$IOS_FIREBASE_CONFIG" "$app/GoogleService-Info.plist"
  else
    rm -f "$here/target/ios/simulator/ScoreSpike.app/GoogleService-Info.plist"
  fi
  codesign --force --sign - "$app"
else
  cp "$IOS_PROFILE" "$app/embedded.mobileprovision"
  entitlements="target/ios/$kind/entitlements.plist"
  security cms -D -i "$IOS_PROFILE" | plutil -extract Entitlements xml1 -o "$entitlements" -
  codesign --force --sign "$IOS_SIGN_IDENTITY" --entitlements "$entitlements" "$app"
fi

echo "$here/$app"
