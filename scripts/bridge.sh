#!/bin/bash
set -euo pipefail
source scripts/environment.sh
T="$VIOLET_TOOLCHAIN"
dir="$PWD/build/violet-bridge"
mkdir -p "$dir"
cat > "$dir/Cargo.toml" <<TOML
[package]
name = "violet_bridge"
version = "0.1.0"
edition = "2021"

[lib]
crate-type = ["staticlib"]
path = "../../scripts/bridge/lib.rs"

[features]
default = []
studio = []
fixture = ["websocket"]
http = ["violet/net"]
websocket = ["dep:tungstenite", "dep:rustls"]

[dependencies]
violet = { path = "$VIOLET_OS/apps/lib/violet", default-features = false }
rustls = { version = "0.23", default-features = false, features = ["ring","std","tls12"], optional = true }
tungstenite = { version = "0.28", features = ["rustls-tls-webpki-roots"], optional = true }

[profile.release]
panic = "abort"
TOML
export PATH="$T/bin:$PATH" CARGO_HOME="$PWD/build/bridge-cargo"
export CC_aarch64_unknown_linux_musl="$T/bin/clang"
export AR_aarch64_unknown_linux_musl="$T/bin/llvm-ar"
cp scripts/bridge/Cargo.lock "$dir/Cargo.lock"
if [[ "$1" == test ]]; then
    exec cargo test --locked --manifest-path "$dir/Cargo.toml" --features http,websocket
fi
cargo build --locked --manifest-path "$dir/Cargo.toml" --release --target aarch64-unknown-linux-musl --features "$1"
