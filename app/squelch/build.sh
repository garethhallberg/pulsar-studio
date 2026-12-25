#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
export MACOSX_DEPLOYMENT_TARGET=14.0
cargo build --release -p squelch-bridge
out="target/Pulsar Native.app"
mkdir -p "$out/Contents/MacOS"
cp app/squelch/Info.plist "$out/Contents/"
swiftc -swift-version 6 -O -parse-as-library -target "$(uname -m)-apple-macosx14.0" \
    -module-cache-path target/squelch-swift-cache -import-objc-header app/squelch/Squelch.h \
    app/squelch/*.swift target/release/libsquelch_bridge.a \
    -framework AudioToolbox -framework CoreAudio -liconv -o "$out/Contents/MacOS/PulsarNative"
mkdir -p "$out/Contents/Resources"
swiftc -swift-version 6 -parse-as-library -module-cache-path target/squelch-swift-cache app/squelch/artwork/Icon.swift -o target/native-icons
target/native-icons target/Native.iconset
iconutil -c icns target/Native.iconset -o "$out/Contents/Resources/Native.icns"
guides="$out/Contents/Resources/Guides"
mkdir -p "$guides/native" "$guides/audio"
cp docs/audio/*.m4a "$guides/audio/"
mkdir -p "$out/Contents/Resources/songs"
cp songs/{"One More Turn","Ghost Circuit","Glass Harbour","Night Crossing"}.pulsar.json "$out/Contents/Resources/songs/"
cp docs/native/whole-tracks.html docs/native/guide.html docs/native/*.png "$guides/native/"
cp docs/audio/{passing-car,drone-pitch,pulse-tune,dark-bright}.wav "$guides/audio/"
codesign --force --sign - "$out"
"$out/Contents/MacOS/PulsarNative" --check --songs songs --snapshot target/squelch-panel.png

# Finder shows the bundle directory date even when only its contents change.
touch "$out"
