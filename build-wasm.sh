#!/usr/bin/env bash
# Build the engine to web/studio/engine.wasm.
#
# On a normal machine, install the target once:
#   rustup target add wasm32-unknown-unknown
# If the prebuilt target can't be downloaded, set BUILD_STD=1 to build `core`
# from source instead (needs the Rust source in the sysroot; uses RUSTC_BOOTSTRAP).
set -euo pipefail
cd "$(dirname "$0")"
extra=()
if [[ "${BUILD_STD:-0}" == "1" ]]; then
  export RUSTC_BOOTSTRAP=1
  extra=(-Zbuild-std=core)
fi
cargo rustc -p pulsar-wasm --release --target wasm32-unknown-unknown --crate-type cdylib ${extra[@]+"${extra[@]}"} -- -C target-feature=+simd128
cp target/wasm32-unknown-unknown/release/pulsar_wasm.wasm web/studio/engine.wasm
ls -l web/studio/engine.wasm
