---
name: odin-violet
description: Create, port, debug, or test Odin apps and games on VioletOS using the odin-violet SDK. Use for its device bindings, native Faceplate Studio UI, HTTPS, async WebSockets, TCP and UDP, ARM64 builds, raylib or SDL3 adapters, and Violet Agent Preview. Use the platform’s own guides for OS development or non-Odin apps.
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

## Native Violet controls

Use examples/native and the native backend for native Studio UI. Read adapters/studio/README.md and adapters/studio/studio.odin for signatures and defaults. Import ui "../../adapters/studio" alongside v "../../violet". The studio shortcut is the older core day/night example. The native shortcut launches Water.

- Draw with ui.page, ui.name, ui.row, ui.key and other controls on the open display canvas. Present with v.show. Studio uses 360 × 800 logical points and a packed 720 × 1600 display. Keep the bottom 56 points clear. Convert control bounds with ui.rect and touch coordinates with f32(e.x)/ui.SCALE.
- Own state and hit testing in Odin. Use v.button_event with a persistent v.Button, and pass pressed = button.held ? 1 : 0 to ui.key. Search and sliders only paint. Handle editing and dragging in the app.
- For Studio alone the SDK builds its Rust bridge offline from VIOLET_OS using Violet Agent’s toolchain. Keep the bridge and Odin bindings at the same revision. Avoid global Rust installs. Use ./preview.sh tests/studio sdkuitest native to exercise the bridge when requested. Verify the success heading and components in a screenshot.

## Networked apps and background work

Read NETWORKING.md and examples/online/main_linux.odin. Use `./preview.sh online` for Network Lab. Add net to the existing caps line in manifest.txt for network use. The first connection can prompt for consent. Never send user data or credentials to the demo endpoints.

- Import net "../../violet/net" for IPv4 DNS via getaddrinfo, TCP, UDP, async dialing and polling. Odin's default resolver could not read /etc/resolv.conf in Preview. Always close sockets.
- Import jobs "../../violet/async" for inherited-scheduling workers. Keep Job and data addresses stable through join. Check jobs.ready or poll jobs.fd together with event input. Use cooperative cancellation. The tested runtime lacks sched_setscheduler for core:thread and io_uring_setup for core:nbio.
- Import http "../../violet/http" for HTTPS. Keep an http.Task alive, call get_async or request_async, then ready and result. Check transport errors separately from status. Destroy each Response after consuming its borrowed bytes and headers. Discard active tasks at shutdown.
- Import ws "../../violet/websocket" for asynchronous WS and WSS. Prefer WSS for remote hosts. Check state, send_text or send, and drain recv until .Pending. Retry .Queue_Full later. Keep the app ticking while active. Close, wait for finished and destroy the client. The completion descriptor only signals exit.
- The build auto-detects networking from Odin symbols for each graphics backend. Preserve the SDK bridge and Cargo.lock. The first build downloads crates using Violet Agent’s Cargo. Run `bash scripts/bridge.sh test` for host checks. When live testing is appropriate use `./preview.sh tests/network odnetlab core` and check the latest runtime log for NETWORK all checks passed. It uses example.com and echo.websocket.org.

## Implement

Resolve imports relative to the directory containing each Odin source file. The bundled examples use `import v "../../violet"` and `import raw "../../violet/raw"`. For a standalone app, copy the entire violet directory beside main.odin and use `import v "violet"`. Copy any needed adapters under a sibling adapters directory and adjust the app imports, for example `import host "adapters/desktop"`. Follow the README recipe when moving Studio. Keep core: and vendor: imports unchanged. Read the relevant declarations before calling the SDK. Return or handle .NONE and other POSIX results explicitly. Defer cleanup after successful acquisition. Keep borrowed pixels and response slices within their owners' lifetimes. For device commands use v.sys with caller-owned storage. Check the protocol response as well as the I/O error.

Present on changes and on focus gain, stop on quit, and avoid spinning on an empty queue. Use the canvas stride in pixels. Keep controls above the bottom 112 physical pixels and clear of the system band. Declare only needed capabilities in manifest.txt. Respect user consent and device availability. Keep raw Agent responses and private device data out of logs.

## Build and verify

Set APP to the app directory, ID to the package ID and BACKEND to core, native, raylib or sdl3. Use absolute paths for external sources.

```sh
source scripts/environment.sh
odin check "$APP" -target:linux_arm64
./build.sh "$APP" "$ID" "$BACKEND"
./preview.sh "$APP" "$ID" "$BACKEND"
```

Run the last command when installation in Preview is intended. Confirm the target profile and a single running session. The script packages a VBDL, uses the official emulator_push.py bundle installer and launches by ID. It is for Preview only. Never reset storage to resolve an install failure.

Use the CLI in the selected VioletOS checkout to check status, capture a screenshot, tap a known control and compare a second screenshot. Inspect the latest runtime log for a fresh process or a crash. A successful launch response can be a resumed process. Report what actually ran. Use ./test.sh after changing bindings, and check runtime/open/abi.rs against the current checkout when a layout fails.

Distinguish native Mac rendering, CPU drawing under Preview and hardware GPU execution. The SDL3 adapter renders into mapped memory. Opening a render device or linking a binary does not establish hardware acceleration.
