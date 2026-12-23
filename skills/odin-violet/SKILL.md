---
name: odin-violet
description: Create, port, debug, or test Odin apps and games on VioletOS using the odin-violet SDK. Use for its device bindings, ARM64 builds, raylib or SDL3 adapters, and Violet Agent Preview. Use the platform’s own guides for OS development or non-Odin apps.
---

# Odin for VioletOS

## Find the checkout

Use the checkout supplied by the user. Otherwise look at the parent of the skill's parent directory after resolving symlinks, then ODIN_VIOLET_ROOT or a nearby odin-violet checkout. Verify that build.sh, violet/raw/abi.odin and README.md exist together. If installed as a standalone copy, ask for the checkout only if it cannot be found. Read the checkout's README.md and API.md for current dependencies and supported calls. Run the following commands from the SDK root.

## Set up the SDK

For a fresh checkout, read AGENTS.md and run `./setup.sh`. Setup also links the skill for detected Codex and Claude Code installations unless ODIN_VIOLET_SKIP_SKILLS=1. Preserve any existing conflicting skill. Reuse the user’s installed Odin. Setup can bootstrap a local copy and uses Violet Agent’s bundled Python. Source `scripts/environment.sh` at the SDK root for direct compiler commands. The build scripts resolve pinned graphics dependencies from the active Odin bindings automatically. Do not substitute a desktop archive for the Violet musl build. Check missing pins against the official upstream releases before adding support.

## Choose an example

- Start with examples/studio for a canvas and touch loop shared with macOS. Keep drawing and event handling in shared files. Use Odin's _linux.odin and _darwin.odin suffixes for platform entry points.
- Use examples/hello for raylib ImageDraw operations and examples/tiles for SDL3 software rendering. Use examples/probe to diagnose devices and storage.
- Put a new app in its own directory. Keep existing projects in place. Choose a unique lowercase ID of at most 12 characters. Reusing an installed ID updates that app and may resume its existing process.

## Implement

Resolve imports relative to the directory containing each Odin source file. The bundled examples use `import v "../../violet"` and `import raw "../../violet/raw"`. For a standalone app, copy the entire violet directory beside main.odin and use `import v "violet"`. Copy any needed adapters under a sibling adapters directory and adjust the app imports, for example `import host "adapters/desktop"`. Follow the README recipe when moving Studio. Keep core: and vendor: imports unchanged. Read the relevant declarations before calling the SDK. Return or handle .NONE and other POSIX results explicitly. Defer cleanup after successful acquisition. Keep borrowed pixels and response slices within their owners' lifetimes. For device commands use v.sys with caller-owned storage. Check the protocol response as well as the I/O error.

Present on changes and on focus gain, stop on quit, and avoid spinning on an empty queue. Use the canvas stride in pixels. Keep controls above the bottom 112 physical pixels and clear of the system band. Declare only needed capabilities in manifest.txt. Respect user consent and device availability. Keep raw Agent responses and private device data out of logs.

## Build and verify

Set APP to the app directory, ID to the package ID and BACKEND to core, raylib or sdl3. Use absolute paths for external sources.

```sh
source scripts/environment.sh
odin check "$APP" -target:linux_arm64
./build.sh "$APP" "$ID" "$BACKEND"
./preview.sh "$APP" "$ID" "$BACKEND"
```

Run the last command when installation in Preview is intended. Confirm the target profile and a single running session. The script packages a VBDL, uses the official emulator_push.py bundle installer and launches by ID. It is for Preview only. Never reset storage to resolve an install failure.

Use the CLI in the selected VioletOS checkout to check status, capture a screenshot, tap a known control and compare a second screenshot. Inspect the latest runtime log for a fresh process or a crash. A successful launch response can be a resumed process. Report what actually ran. Use ./test.sh after changing bindings, and check runtime/open/abi.rs against the current checkout when a layout fails.

Distinguish native Mac rendering, CPU drawing under Preview and hardware GPU execution. The SDL3 adapter renders into mapped memory. Opening a render device or linking a binary does not establish hardware acceleration.
