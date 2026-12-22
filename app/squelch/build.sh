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
codesign --force --sign - "$out"
"$out/Contents/MacOS/PulsarNative" --check --snapshot target/squelch-panel.png
