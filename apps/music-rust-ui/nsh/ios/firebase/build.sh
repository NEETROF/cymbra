#!/usr/bin/env bash
# Build Google's Firebase libraries for iOS into static libraries the Rust
# binary can link (PUSH.md), and print the directory they are in.
#
#   ios/firebase/build.sh simulator
#
# CocoaPods lays the sources out from ios/firebase/Podfile — from its own cache
# when the Flutter app was ever built on this machine, from Google's
# repositories otherwise — and Xcode's command-line build compiles them. Both
# work in target/ios/firebase; nothing of it is kept in the repository.
set -euo pipefail

kind="${1:-simulator}"
if [[ "$kind" != simulator ]]; then
  echo "ios/firebase/build.sh: only a simulator build was tried" >&2
  exit 2
fi
here="$(cd "$(dirname "$0")/../.." && pwd)"
work="$here/target/ios/firebase"
mkdir -p "$work"

# CocoaPods refuses to run in any other encoding.
export LANG=en_US.UTF-8
if ! cmp -s "$here/ios/firebase/Podfile" "$work/Podfile" || [[ ! -f "$work/Pods/Manifest.lock" ]]; then
  cp "$here/ios/firebase/Podfile" "$work/Podfile"
  (cd "$work" && pod install --no-repo-update >&2)
fi

# The libraries name older versions of iOS than this Xcode builds for: they are
# built for the version the app itself names.
ios="$(plutil -extract MinimumOSVersion raw -o - "$here/ios/Info.plist")"
if ! (cd "$work" && xcodebuild -project Pods/Pods.xcodeproj -target Pods-ScoreSpike \
    -configuration Release -sdk iphonesimulator ARCHS=arm64 ONLY_ACTIVE_ARCH=NO \
    CODE_SIGNING_ALLOWED=NO IPHONEOS_DEPLOYMENT_TARGET="$ios" SYMROOT="$work/build" \
    build > "$work/build.log" 2>&1); then
  tail -30 "$work/build.log" >&2
  exit 1
fi
echo "$work/build/Release-iphonesimulator"
