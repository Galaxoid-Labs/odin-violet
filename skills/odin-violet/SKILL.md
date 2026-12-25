---
name: odin-violet
description: Create, port, debug, or test Odin apps and games on VioletOS using the odin-violet SDK. Use for its device bindings, app lifecycle, timers, notifications, wake locks, animation, accelerometer, tilt, shake gestures, foreground location, camera capture, images, BLE, Wi-Fi, haptics, preferences, Agent model requests, localization, rich text, gesture input, assets, file storage, audio playback, native keyboard and text editing, Faceplate Studio UI, HTTPS, async WebSockets, TCP and UDP, ARM64 builds, raylib or SDL3 adapters, and Violet Agent Preview. Use the platform’s own guides for OS development or non-Odin apps.
---

# Odin for VioletOS

## Find the checkout

Use the checkout supplied by the user. Otherwise look at the parent of the skill's parent directory after resolving symlinks, then ODIN_VIOLET_ROOT or a nearby odin-violet checkout. Verify that build.sh, violet/raw/abi.odin and README.md exist together. If installed as a standalone copy, ask for the checkout only if it cannot be found. Read the checkout's README.md and API.md for current dependencies and supported calls. Run the following commands from the SDK root.

## Set up the SDK

For a fresh checkout, read AGENTS.md and run `./setup.sh`. Setup also links the skill for detected Codex and Claude Code installations unless ODIN_VIOLET_SKIP_SKILLS=1. Preserve any existing conflicting skill. Reuse the user’s installed Odin. Setup can bootstrap a local copy and uses Violet Agent’s bundled Python. Source `scripts/environment.sh` at the SDK root for direct compiler commands. The build scripts resolve pinned graphics and audio dependencies from the active Odin bindings automatically. Do not substitute a desktop archive for the Violet musl build. Check missing pins against the official upstream releases before adding support.

## Create an app for a user

Read TEMPLATES.md for native projects. Use `./violet.sh new ../glweather --template dashboard` with a fresh path and ID. Choose blank for an empty canvas, navigation for tabs and sheets, database for a searchable SQLite editor, network for asynchronous HTTP and JSON, dashboard for charts and scrolling, or settings for localized preferences. Keep project.odin constants aligned with violet.json. Generate a project before compiling. Exercise the guide's interaction in Preview. Blank only draws a background and home indicator.

For a weather app combine dashboard with network. The forecast is simulated. Replace the URL, schema, units and timestamps, declare net with an accurate reason and request location only when needed. Import violet/datetime as dt. Check network_age and device_zone, store UTC instants and format in the relevant zone. Use charts.DEFAULT with the same pixel rectangle and kind for drawing and hit testing. Use cache.load with an app-owned key and a bounded buffer. Copy borrowed data before reuse. Only store validated responses, respect stale expiry and pair cache.begin with cache.finish. Schedule active refresh using monotonic ticks and app.request_frame. Verify a fresh process can read the cache.

For a new app with native controls, run `./violet.sh new ../hydration --backend native` from the SDK, substituting a fresh name and unused ID. Use PROJECTS.md for the walkthrough. Open the generated folder, read README.md and AGENTS.md, and edit main_linux.odin there. Run ./run.sh preview from the project. Verify a visible result after a tap and report the project path. Use ./run.sh watch for iterative editing. Preserve relative imports. For games choose raylib or sdl3 explicitly.

For GPS or motion read API.md under Location and motion. Declare location in the project manifest only when required. Check both the error and the location state. Keep test fixes distinct and coordinates out of logs. Preview can report accel offline. Accelerometer data cannot supply gyroscope rotation rates.

## Choose an example

- Start with examples/studio for a canvas and touch loop shared with macOS. Keep drawing and event handling in shared files. Use Odin's _linux.odin and _darwin.odin suffixes for platform entry points.
- Use examples/hello for vendor:raylib Draw calls and examples/tiles for vendor:sdl3 renderer calls. Use examples/probe to diagnose devices and storage.
- Start with ./violet.sh new ../myapp --backend core for a fresh project. See PROJECTS.md for templates and watch mode. Keep existing projects in place. Choose a unique lowercase ID of at most 12 characters. Reusing an installed ID updates that app and may resume its existing process.

## Pull to refresh

Read adapters/studio/REFRESH.md and templates/dashboard/main_linux.odin. Use ui.Refresh_Control with refresh_collection in place of collection_event. Start work once per .Refresh and call refresh_finish on every terminal path. Schedule nonnegative delays from both collection_tick and refresh_tick. Draw refresh_draw last. Pass {spinner_only = true} for a subtle 24-point spinner with system colors and no pill or labels. Provide separate error feedback. For custom scrolling use refresh_pull and start on .Released. Handle focus loss, reduction of motion and disabled or busy requests. Test short pulls, reversing before release, success, failure and mid-list scrolling in Preview. Keep horizontal chart selection separate from vertical scrolling.

## Lifecycle, gestures and assets

- Start with examples/orbit for a fixed-step game or examples/native for on-demand UI. Run ./preview.sh orbit to check tap, drag, hold, double-tap and focus transitions. Read violet/app/README.md. Use app.run with a draw callback and let the framework present once. Supply a custom present for SDL3 as in examples/tiles.
- Read violet/debug/README.md for profiling. Tap the Orbit FPS label to toggle the overlay. Record frame intervals in draw, time update and render separately, and identify the allocator when reporting memory. Keep secrets out of logs.
- app.run drives a.loop itself. Register timers and socket watches there. Use app.request_frame for deferred redraws, including keyboard deadlines. Keep long-lived data out of the frame temporary allocator. Save on pause, join workers on shutdown and use app.quit for controlled exits.
- For animation read violet/animation/README.md. Drive anim.advance or anim.spring from app.update using its time.Duration. Retain state across frames and draw the sampled value. For on-demand UI request another frame while active. Use anim.color for packed colors and anim.sprite_frame with assets.tile for frame sequences. Orbit demonstrates crossfades, spring motion and ping-pong loops.
- Read violet/gesture/README.md. Feed raw events including focus loss. Use the same monotonic clock for feed and tick. Consume all events in the returned batch. Pair multitouch = true with .Slots. Keep virtual sticks and action buttons bound to their own captured contacts.
- Read violet/assets/README.md. Use assets.embedded with #load or assets.file with an app-owned path. Use a long-lived Store and keep handles pinned through drawing and playback. Release before unloading. Call assets.trim on low memory and assets.destroy after all consumers stop.
- Use ./preview.sh tests/app sdkapptest core for the 70 lifecycle, profiling, animation, gesture and asset checks. The probe owns /data/sdkapptest.bin. Preview can run out of installed app slots. Reuse existing SDK IDs for their intended demos and preserve unrelated apps.

## Packaging and resources

Read PACKAGING.md and examples/postcard. Use --title on violet.sh new. Set title, version and optional author, description and icon in violet.json. Use either capabilities and why or manifest.txt. Package only public files in resources/. Keep credentials out. Use violet/resources.load for owned bytes, info with an arena, or assets.resource for cached content. The PNG icon ships in the bundle and release archive. Home chooses its own artwork.

Run ./run.sh package for a fresh release, then ./run.sh inspect and check the chunk report. Older generated projects also accept these commands. For release requests report paths to the versioned ZIP, VBDL and JSON checksum catalog. Packaging alone does not publish or install on hardware.

## Distribution and Store

Read DISTRIBUTION.md. The handset Store downloads a compiled ID-aarch64.vbdl from GitHub. The companion source sharing helper only handles Python and Rust in the referenced checkout. Choose a fresh ID up to 12 bytes, check reserved and known names, and use `./violet.sh new ../glweather --template dashboard --repo OWNER/violetos-glweather`. Replace OWNER and the example ID. Keep project.odin and violet.json aligned. The repository name determines the Store ID. Use a unique prefix since owners can collide.

Use `./violet.sh store APP --repo OWNER/violetos-ID --probe --preview` for a local Store build with simulated GitHub and installer replies and an exact Preview install. Verify visible behavior. Check ownership before --replace. Report paths under build/ID/store/VERSION/ and SHA-256. Recheck without rebuilding via verify-store APP. For public releases use the violetos topic, stable vVERSION tag and raw architecture-qualified VBDL. The normal ZIP is for transfer. Use verify-store APP --live only for a published repository. A passing fixture cannot prove Store discovery, live installation or signing. Use source APP for optional separate source export and review contents before sharing. Use phone APP --location HEX for a dry run. Never publish, change GitHub settings or use --send without explicit authorization. Mark phone behavior unverified until tested.

## Application services

Read APPLICATIONS.md and examples/postcard/main_linux.odin. Run ./preview.sh postcard (sdkpost). Use the built-in picture for tests. Rotate, mirror, switch languages, tap Done and reopen to check preferences. Restore the sample and save a PNG. Avoid permission prompts for unrelated features.

- Use violet/permissions.validate on manifest text, then request_declared on an intentional action. Handle Pending with a delayed frame and provide a denied state. Do not claim privileged capabilities or shared tmp names.
- Use violet/preferences for small typed settings. Reserve the app-owned .a and .b journal slots. Keep secrets out of ordinary preferences. Use violet/camera with a reusable buffer and violet/images for cached handles, crop, quarter turns and PNG or QOI encoding. Close on pause and keep capture work off the UI loop for streaming.
- Use violet/bluetooth.watch on the app loop, drain next until EAGAIN and unwatch before close. Use violet/wifi for state and network lists. Use violet/location for foreground distance and bearings. Keep simulated fixes separate. Schedule violet/haptics patterns without sleeping.
- Use violet/agent for a paired model only on explicit user intent. Keep blocking reads on a worker. Destroy each decoded message. Test with local fixtures without sending prompts or images.

For Studio read adapters/studio/WIDGETS.md under Compose screens. Use stack, flow, adaptive_grid and intrinsic label measurement. Keep Markdown spans, layout runs and source strings alive through link input. Use Catalog with a fallback language, validate_form for field errors and Access for keyboard focus and public semantic labels. Save private snapshots only when requested. The system UI tree path remains unavailable. Components → Navigation also supports Wipe, Zoom and Drop. Honor reduced motion on both pages and animated frames.

## Motion and sensors

Read violet/sensors/README.md. Use examples/sensors/main_linux.odin and run ./preview.sh sensors (Motion Lab, sdksensors). Import the relative violet/sensors package. Poll s.read in the foreground. Handle errno and status independently. Pass .Ready readings to s.update with a persistent Motion and monotonic time.Duration. Check stale even on duplicates. Reset on resume and use touch fallback. Use steering for a calibrated unit stick, tilt for axis angles, events.shake for impulses. Customize a copy of s.DEFAULT.

Preview returned Offline. Test Device mode, then drag in Simulate, center the stick, simulate a shake and reset. Feed recorded vectors in g with distinct sequences. Keep synthetic data clearly labeled. Verify actual axes, frequency and sensitivity on a phone. No gyroscope API was found.

## Audio playback

- Read violet/audio/README.md. Run ./preview.sh audio for Sound Lab (sdkaudio). Tap a pad, toggle the beat and adjust volume. Add audio-out to the manifest caps line.
- Import audio "../../violet/audio" from examples. Keep Mixer and Music addresses stable. Call init once. Borrow encoded bytes through unload_music, keep effect samples alive through playback and shut down before unloading. Use audio.DEFAULT or audio.MUSIC as a starting point for options. Handle .EAGAIN at 32 voices. Use pause_all on focus changes and stats to check device writes.
- The raylib backend supports vendor:raylib audio. Check IsAudioDeviceReady and call UpdateMusicStream every frame. The sdl3 backend supports vendor:sdl3 and vendor:sdl3/mixer with pinned ARM64 builds. Resume SDL audio streams after queueing bytes. See tests/compat/raylib and tests/compat/sdl3 for working code.
- All 27 audio checks passed in Preview, including nonzero PCM writes. These play tones. Report listening tests separately. Keep microphone capture on the low-level mic API.

## Keyboard and text editing

Give single-line ui.field controls their full vertical bounds with horizontal padding only. draw_field centers the placeholder, text, caret and selection automatically. Remove manual top offsets. Multiline editors remain top-aligned. See [field alignment](../../adapters/studio/KEYBOARD.md#centering-input-text).

- Use the native backend. Read adapters/studio/KEYBOARD.md and examples/notes/main_linux.odin. Run ./preview.sh notes for Notes (sdknotes). Preserve user notes. The sdkcpui probe tests a separate notebook.
- Provide ui.Editor with a stable buffer and optional equal-size history buffer. Use set_text, insert, erase, move_cursor, select_range, undo and redo. Positions and capacity are UTF-8 byte offsets. Movement uses grapheme clusters. Password masks the field and disables clipboard export and history. It does not secure the buffer.
- Use ui.focus with a single owned ui.Keyboard and defer ui.blur. Route events through keyboard_event before field_event. Inspect changed, rejected and submitted. Pass keyboard_timeout to v.wait_readable and run keyboard_tick for repeat and animation. Size content to keyboard_top, draw_field and then draw_keyboard last.
- The native keyboard has text, address and number layouts. Use .Integer or .Decimal to filter numeric edits, validate the final value on submit, and use .Multiline for newlines. Copy into a separate app-local slice with copy_selection and paste using insert. Keep the notes storage prefix aligned with the app ID when copying this example.

## Native Violet controls

### Optical alignment

Use Studio's [optical text helpers](../../adapters/studio/README.md#optical-text-alignment) for single-line controls. The y input to one_line_mid is a line top. Cache ui.ink_bounds("08", .Readout_MD) for clocks or "Hg" for Latin row text per role at startup and when ui.refresh_look() returns true. Pass ui.optical_top(bounds, center_y) to one_line or one_line_end. Use optical_origin for independent axes and optical_label for a short fixed label that fits. Avoid per-frame measurement, preserve paragraph line heights, and check digits, punctuation, mixed roles and both themes in Preview.

### Native controls and examples

Run `./preview.sh gallery` for **Components**, the interactive native widget gallery. The separate `sdkuitest` screen is a static rendering check and ignores taps. See examples/gallery. Essentials and More contain 17 sections. Read adapters/studio/WIDGETS.md and examples/gallery/extras.odin for Collection, contextual actions, refresh, toolbars, grouped forms, pickers, loading, toasts and zoom. Schedule collection_tick even while holding still. Clear refreshing when work finishes. Keep viewer source pixels and toast strings alive.

Use examples/gallery/bands.odin for retained scrolling. Start the native compositor once per process, with exclusive input and display ownership. Use physical pixels for views and layer offsets. After set_layer succeeds discard borrowed pixels. Repaint on BAND. Done exits. Test separately with ./preview.sh tests/compat/compositor sdkcpcomp native.

Use preview_palette for temporary colours. Check design.odin, tokens.odin, detail.odin and system.odin for masks, art, glass, motion, tray and ring APIs. Only change system settings, launch other apps or submit Agent requests with explicit user intent. Verify the slider, keyboard and swipe list. System cards takes over the event loop and Done exits the app.

For multi-page apps read adapters/studio/NAVIGATION.md and examples/gallery/navigation.odin. Use ui.Navigation(Page) with nav_init and deferred nav_destroy around app.run. Route nav_event before widget input, clear held state on capture, and call nav_cancel on pause. Draw through nav_draw into the supplied canvas, using the callback destination. Request the next frame when nav_delay is nonnegative. Avoid mutating routes during rendering.

- Use push, replace_page, navigate_back, pop_to and pop_to_root. Use present for .Sheet, .Dialog and .Overlay or popover for anchored menus. Handle explicit dismiss or dismiss_all for locked confirmations. The SDK owns the stack and uses native Faceplate motion and shading. System cards owns a separate event loop.
- Check Components → Navigation in Preview. Exercise edge cancellation and commit, sheet drag, nested confirmation, timed dismissal, menu placement and reduced motion. Run ./compat.sh to include tests/compat/native/navigation.odin.

Read adapters/studio/NATIVE.md first. Use the native backend for Faceplate, Studio, Paper and Violet's immediate-mode UI. All share the adapters/studio import.

- For a system-managed card screen use examples/cards and ./preview.sh cards. Call ui.run_ui once. Keep the state alive. Use card_stat, canvas, status, button_row and primary_button inside the view. Never store callback frames or borrowed canvases. This loop owns input and presentation. Avoid nesting app.run or calling v.show in it.
- For themed custom UI follow examples/native. Start with ui.ground and ui.palette. Use ui.list and its measured edges for row hits, ui.segmented with ui.segment_at, ui.level and ui.action_key. Use ui.one_line for bounded labels as in examples/sqlnotes. Controls, lists, motion, effects, immediate, paper and semantics each have an Odin file under adapters/studio.
- Pair each opaque handle create with exactly one deferred destroy. Use original event microseconds and logical points for scroll, raw pixels for swipes, Paper and Canvas. Keep state across draws and schedule frames while moving. Allow physical validation for tactile feedback and performance.
- Test ./preview.sh tests/compat/native sdkcpui native and inspect fresh ODCOMPAT output. Preview supports tree_json and private storage. publish_tree currently returns ENOENT on the system /tmp path. Omit sensitive labels and values.

For fixed Studio designs use the same backend. Read adapters/studio/README.md and adapters/studio/studio.odin for signatures and defaults. Import ui "../../adapters/studio" alongside v "../../violet". The studio shortcut is the older core day/night example. The native shortcut launches Water.

- Draw with ui.page, ui.name, ui.row, ui.key and other controls on the open display canvas. Present with v.show. Studio uses 360 × 800 logical points and a packed 720 × 1600 display. Keep the bottom 56 points clear. Convert control bounds with ui.rect and touch coordinates with f32(e.x)/ui.SCALE.
- Own state and hit testing in Odin. Use v.button_event with a persistent v.Button, and pass pressed = button.held ? 1 : 0 to ui.key. Search and sliders only paint. Handle editing and dragging in the app.
- For Studio alone the SDK builds its Rust bridge offline from VIOLET_OS using Violet Agent’s toolchain. Keep the bridge and Odin bindings at the same revision. Avoid global Rust installs. Use ./preview.sh tests/studio sdkuitest native to exercise the bridge when requested. Verify the success heading and components in a screenshot.

## Networked apps and background work

Read NETWORKING.md and examples/online/main_linux.odin. Use `./preview.sh online` for Network Lab. Add net to the existing caps line in manifest.txt for network use. The first connection can prompt for consent. Never send user data or credentials to the demo endpoints.

- Import net "../../violet/net" for IPv4 DNS via getaddrinfo, TCP, UDP, async dialing and polling. Both resolver files exist in Preview. Odin’s default resolver fails through core:os, while POSIX reads succeed. Always close sockets.
- Import jobs "../../violet/async" for inherited-scheduling workers. Keep Job and data addresses stable through join. Check jobs.ready or poll jobs.fd together with event input. Use cooperative cancellation. The tested runtime lacks sched_setscheduler for core:thread and io_uring_setup for core:nbio.
- Read violet/async/README.md and tests/async/main_linux.odin for the 34 passing async checks. For custom loops drive jobs.run_once(&loop, 0) each frame. app.run handles this automatically. Use after, every and defer_call on the owner. Only post and stop are cross-thread loop calls. Handle .EAGAIN on a full post queue. Remove watches before closing descriptors. See tests/network/main_linux.odin for the passing network.async_udp probe.
- For repeated work use pool_init, submit and drain on one owner. Keep Pool, Task and data stable through completion. Watch pool_fd for .Read or drain each frame. Check task_cancelled inside workers. Keep UI changes in completions. Remove the watch before pool_destroy, then destroy the loop after joining producers.
- Import http "../../violet/http" for HTTPS. Keep an http.Task alive, call get_async or request_async, then ready and result. Check transport errors separately from status. Destroy each Response after consuming its borrowed bytes and headers. Discard active tasks at shutdown.
- Import ws "../../violet/websocket" for asynchronous WS and WSS. Prefer WSS for remote hosts. Check state, send_text or send, and drain recv until .Pending. Retry .Queue_Full later. Keep the app ticking while active. Close, wait for finished and destroy the client. The completion descriptor only signals exit.
- The build auto-detects networking from Odin symbols for each graphics backend. Preserve the SDK bridge and Cargo.lock. The first build downloads crates using Violet Agent’s Cargo. Run `bash scripts/bridge.sh test` for host checks. When live testing is appropriate use `./preview.sh tests/network odnetlab core` and check the latest runtime log for NETWORK all checks passed. It uses example.com and echo.websocket.org.

## Implement

Resolve imports relative to the directory containing each Odin source file. The bundled examples use `import v "../../violet"` and `import raw "../../violet/raw"`. For a standalone app, copy the entire violet directory beside main.odin and use `import v "violet"`. Copy any needed adapters under a sibling adapters directory and adjust the app imports, for example `import host "adapters/desktop"`. Follow the README recipe when moving Studio. Keep core: and vendor: imports unchanged. Read the relevant declarations before calling the SDK. Return or handle .NONE and other POSIX results explicitly. Defer cleanup after successful acquisition. Keep borrowed pixels and response slices within their owners' lifetimes. For device commands use v.sys with caller-owned storage. Check the protocol response as well as the I/O error.

Present on changes and on focus gain, stop on quit, and avoid spinning on an empty queue. Use the canvas stride in pixels. Keep controls above the bottom 112 physical pixels and clear of the system band. Declare only needed capabilities in manifest.txt. Respect user consent and device availability. Keep raw Agent responses and private device data out of logs.

## Files and persistence

Read violet/fs/README.md. Use `import fs "../../violet/fs"` for new examples. Pass relative names such as myapp/settings.json with the installed ID. Create parent folders with fs.mkdir_all. No storage capability is needed. Use fs.read_file and delete returned bytes with the same allocator. fs.write_file and fs.copy_file reserve a .tmp sibling, so handle collisions without deleting unrelated files. Close files and directories exactly once. Clone borrowed directory entries before advancing.

Use fs.save_json and fs.load_json for settings. Use fs.save_snapshot and fs.load_snapshot for a two-slot save journal. Keep a single writer and reserve .a and .b. Treat .ENOENT as missing, .EIO as a recovery problem. Never silently overwrite corrupt saves. The journal detects accidental damage and provides no additional secrecy. fs.usage counts logical bytes, not remaining quota. Test storage with `./preview.sh tests/fs sdkfsprobe core` or run Tally with `./preview.sh files` and check a fresh process after Save and exit.

## Odin compatibility

Read COMPATIBILITY.md and tests/compat/baseline.tsv when choosing standard library APIs. The December 23 Preview baseline recorded 623 passes and 16 known failures across 639 checks. Recheck after changing Odin or VioletOS.

- Use v.save and v.load for small app files. For larger files prefer violet/fs with app-owned names. Preview verified 70,000 bytes through a second descriptor. core:os open can create a file and then report Not_Exist because /proc/self/fd links are unavailable. statx and core:os directory enumeration also failed.
- Use ordinary heap, fixed, TLSF, tracking and appropriately sized virtual arenas. Reset temporary allocations only after all users finish. Embed assets with #load and import registered image decoders. PNG, JPEG, BMP, QOI, PPM, TGA, gzip, zlib, raw DEFLATE, LZ4 and Shoco passed the tested cases.
- Use violet/async for inherited scheduling, violet/net for DNS, and poll or epoll with monotonic deadlines. Explicit pthread scheduling, core:thread creation, core:nbio and timerfd_create failed in this configuration.
- Run ./test.sh for routine local checks. When full Preview testing is requested run ./compat.sh with one session. It replaces sdkcompat, sdkfsprobe, sdkapptest, sdkaudiotest, sdkasync, sdkcpray, sdkcpsdl, sdkcpui, sdkcpcomp and odnetlab and uses public test endpoints. The runner uninstalls each probe before the next one. For leftover probes use scripts/python.sh scripts/run_compat.py --cleanup with Preview running. Check fresh logs under build/compatibility. A zero exit means the runtime baseline matched including expected failures. Report failed operations, distinguish compile-only results and review differences before updating baselines. Keep hardware claims separate.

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

## New projects and automatic rebuilds

For reminders, background work and clocks read TIMING.md and examples/clock/main_linux.odin. Run ./preview.sh clock. Use violet/timers with time.tick_since(a.origin), poll before saving and persist with an app-ID-prefixed name. Use violet/notifications for immediate notices or cancellable Pending reminders. Use one violet/background Guard per process only during active work. Keep callback storage stable, cancel and release on every exit, and check renewal failures. Draw callbacks pause behind Home. Use a.loop for deadlines and recheck on resume. Preview verified background posting and restart recovery. Never promise OS-scheduled wake-ups or delivery after termination.

New projects pin vendor/odin-violet as a Git submodule. Use the app's run.sh
and pinned SDK guide. Restore a changed pin with git submodule update --init --recursive.
Only upgrade on request with ./run.sh update-sdk, review git diff --cached --submodule=log
and test before committing. Use new --shared-sdk for offline or unpublished SDK work.

Read PROJECTS.md at the SDK root. Use ./violet.sh new ../myapp --backend core
with an unused directory and unique ID. Choose core, native (Studio), raylib
or sdl3. Keep relative imports. Use ./run.sh watch from the project with one
running Preview. It reserves /data/ID.ov and restarts app.run after a successful
build. Verify visible edits as well as the startup marker. Stop your watcher
after testing. Use ./run.sh build for a normal bundle. Preserve existing apps
and data if a non-watch process blocks restart.

## SQLite and SQL Notes

Read violet/sqlite/README.md. Use ./preview.sh sqlnotes for sdksqlnotes
and leave sdknotes.book and existing sdksqlnotes.db data intact. SQL Notes
has its own database. For a new app change the database prefix to its ID.
The SDK detects sqlite3 symbols and compiles the pinned SQLite 3.54.1 C
source on demand. Use one owner thread for SQLite, a single connection per
file across processes and the default rollback journal. Keep WAL disabled.
Bind values, check every step and finalize statements before closing a
connection. Copy borrowed text and blobs before stepping. Use migrations
for schema changes. Run ./preview.sh tests/fs sdkfsprobe core for 43 file
and 43 database checks. The two-launch recovery drill is separate. Use
only its dedicated scratch ID and files. Never delete an app to free a
Preview slot without considering its data.

## 2D graphics and Adreno

Read adapters/graphics/README.md. Keep vendor:raylib or vendor:sdl3 imports.
Use vr.init, vr.present and vr.shutdown around raylib BeginDrawing/EndDrawing.
Use vs.create, vs.present and vs.destroy for SDL3. Let app.run own presentation.
Use standard RGBA raylib colors. Reserve vr.ink for borrowed BGRA images.
Run ./preview.sh hello and ./preview.sh tiles and tap both demos. They
use .Validate, which encodes eligible geometry and renders pixels in software.
Check path and vertices after presenting. .Software is the default. Only
request experimental .Adreno on a compatible handset for hardware tests.
Use an opaque clear, full viewport and untextured geometry. Textures, text
and clips fall back to software. Run ./test.sh for mock submission tests
and ./compat.sh for Preview checks. Never report hardware execution from
Preview or mock results. Review pinned SDL queue internals and gputest
source before updating their version or hash.

## Shaders, images and fonts

Read adapters/graphics/SHADERS.md. Put GLSL 330 .frag files at the app
root. Raylib and SDL3 starters include prism.frag. Edited effects need
glslangValidator and spirv-dis on PATH. Use rl.LoadShader(nil, filename)
or exact source with LoadShaderFromMemory. Use vs.load_shader, vs.uniform
and vs.draw_shader for SDL3. Draw the scene to a texture and switch back
before sampling. Check the Hello tap and odd Tiles scores. These effects
run on CPU. Mark the experimental A610 geometry path pending phone tests.
Hardware shader execution, 3D and SDL_GPU still require implementation.
Use vendor:sdl3/image and vendor:sdl3/ttf with the sdl3 backend. See
tests/compat/sdl3/addons.odin for memory streams and font lifetime.
