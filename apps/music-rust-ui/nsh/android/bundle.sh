#!/usr/bin/env bash
# Build the nsh shell for Android and wrap it in an .apk signed with a debug key.
#
#   android/bundle.sh            → target/android/ScoreSpike.apk (arm64, debug-signed)
#
# Stock Cargo, a JDK and the Android SDK's command-line tools only: no Gradle, and
# the nsh command-line tool is not involved (its `nsh package --target android
# --rust` does the same from a prebuilt runtime). nsh's Java runtime is compiled
# from the sources its Android crate ships.
#
#   ANDROID_HOME        the Android SDK (default: ~/Library/Android/sdk), with an
#                       NDK, a platform and build-tools installed
#   ANDROID_APP_ID      the application id (default: com.example.cymbrascorespike)
#   ANDROID_ORIENTATION how the screen is held (default: unspecified, the device's
#                       own; a measurement on a tablet asks for landscape)
#   ANDROID_DEBUGGABLE  set, the package is marked debuggable (a debugger may
#                       attach, `run-as` works) — and Android then runs its
#                       Java side unoptimised and checks every call into the
#                       library, so never for a measurement
#   ANDROID_KEYSTORE    the keystore to sign with (default: ~/.android/debug.keystore,
#                       the SDK's own debug key, password "android")
#
# Then, on a running emulator or a plugged device:
#   adb install -r target/android/ScoreSpike.apk
#   adb shell am start -n com.example.cymbrascorespike/com.longbridge.nsh.AppActivity \
#       --es nsh.env.CYMBRA_DEMO 1      # the score plays itself: there is no MIDI here
set -euo pipefail

app_id="${ANDROID_APP_ID:-com.example.cymbrascorespike}"
orientation="${ANDROID_ORIENTATION:-unspecified}"
debuggable=false; [[ -n "${ANDROID_DEBUGGABLE:-}" ]] && debuggable=true
sdk="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
keystore="${ANDROID_KEYSTORE:-$HOME/.android/debug.keystore}"
min_sdk=26
here="$(cd "$(dirname "$0")/.." && pwd)"
cd "$here"

# The newest of whatever is installed.
newest() { find "$1" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1; }
ndk="$(newest "$sdk/ndk")"
tools="$(newest "$sdk/build-tools")"
# A numbered platform: previews and sandboxes sit beside them under other names.
platform="$(find "$sdk/platforms" -mindepth 1 -maxdepth 1 -type d -name 'android-[0-9][0-9]' | sort -V | tail -1)"
for needed in "$ndk" "$tools" "$platform/android.jar" "$keystore"; do
  [[ -e "$needed" ]] || { echo "missing: $needed (see the top of this script)" >&2; exit 2; }
done
bin="$(find "$ndk/toolchains/llvm/prebuilt" -mindepth 1 -maxdepth 1 -type d | head -1)/bin"
target_sdk="${platform##*-}"

# 1. The Rust side: the app and nsh's Android backend in one shared library.
export CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$bin/aarch64-linux-android$min_sdk-clang"
export CC_aarch64_linux_android="$bin/aarch64-linux-android$min_sdk-clang"
export AR_aarch64_linux_android="$bin/llvm-ar"
# nsh's sign-in module (nsh-oauth2) asks for nsh's Android backend with everything
# on, JavaScript engine included, and that engine's bindings are generated while
# it builds: the generator has to be told where Android's C headers are.
export BINDGEN_EXTRA_CLANG_ARGS_aarch64_linux_android="--sysroot=$(dirname "$bin")/sysroot"
cargo build --locked -p music-ui-nsh-android --target aarch64-linux-android --release

out="target/android"
stage="$out/stage"
mkdir -p "$out"
[[ ! -d "$stage" ]] || find "$stage" -mindepth 1 -delete
mkdir -p "$stage/classes" "$stage/apk/lib/arm64-v8a"

# Android loads it by the name nsh's Java runtime asks for.
"$bin/llvm-strip" -o "$stage/apk/lib/arm64-v8a/libnsh.so" \
  target/aarch64-linux-android/release/libcymbra_music.so

# 2. The Java side: nsh's runtime, from the very version of the crate Cargo built.
runtime="$(cargo metadata --locked --format-version 1 --filter-platform aarch64-linux-android |
  python3 -c 'import json, os, sys
for package in json.load(sys.stdin)["packages"]:
    if package["name"] == "nsh-platform-android":
        print(os.path.join(os.path.dirname(package["manifest_path"]), "java"))')"
[[ -d "$runtime" ]] || { echo "nsh's Java runtime was not found" >&2; exit 2; }
find "$runtime" -name '*.java' > "$stage/sources.txt"
javac --release 17 -nowarn -Xlint:-options -proc:none -classpath "$platform/android.jar" \
  -d "$stage/classes" @"$stage/sources.txt"
find "$stage/classes" -name '*.class' > "$stage/classes.txt"
"$tools/d8" --release --min-api "$min_sdk" --lib "$platform/android.jar" \
  --output "$stage/apk" @"$stage/classes.txt"

# 3. The package: manifest, code, library; aligned, then signed.
sed -e "s/__APP_ID__/$app_id/g" -e "s/__MIN_SDK__/$min_sdk/" -e "s/__TARGET_SDK__/$target_sdk/" \
  -e "s/__ORIENTATION__/$orientation/" \
  -e "s/__DEBUGGABLE__/$debuggable/" \
  android/AndroidManifest.xml > "$stage/AndroidManifest.xml"
"$tools/aapt2" link -o "$stage/unaligned.apk" -I "$platform/android.jar" \
  --manifest "$stage/AndroidManifest.xml"
(cd "$stage/apk" && zip -q -r ../unaligned.apk classes.dex lib)
"$tools/zipalign" -f -p 4 "$stage/unaligned.apk" "$stage/aligned.apk"
"$tools/apksigner" sign --ks "$keystore" --ks-pass pass:android \
  --out "$out/ScoreSpike.apk" "$stage/aligned.apk"

echo "$here/$out/ScoreSpike.apk"
