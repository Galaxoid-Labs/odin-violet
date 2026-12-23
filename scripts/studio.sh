#!/bin/bash
set -euo pipefail
source scripts/environment.sh
T="$VIOLET_TOOLCHAIN"
dir="$PWD/build/studio-bridge"
mkdir -p "$dir"
cat > "$dir/Cargo.toml" <<TOML
[package]
name = "studio_bridge"
version = "0.1.0"
edition = "2021"
[lib]
crate-type = ["staticlib"]
path = "../../adapters/studio/bridge.rs"
[dependencies]
violet = { path = "$VIOLET_OS/apps/lib/violet", default-features = false }
[profile.release]
panic = "abort"
TOML
export PATH="$T/bin:$PATH" CARGO_HOME="$T/cargo-home"
export CC_aarch64_unknown_linux_musl="$T/bin/clang"
export AR_aarch64_unknown_linux_musl="$T/bin/llvm-ar"
cargo build --manifest-path "$dir/Cargo.toml" --offline --release --target aarch64-unknown-linux-musl
