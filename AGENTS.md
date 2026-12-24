# Set up odin-violet

For distribution read [the release guide](DISTRIBUTION.md). Use store --probe to stage a compiled ARM64 asset. Public GitHub changes and USB transfers require explicit user direction.

For task-specific starters, use [the template guide](TEMPLATES.md). Run `./violet.sh new ../glweather --template dashboard` for sample charts. Choose network for asynchronous HTTP with cache fallback.

For a new native app follow [Your first native app](PROJECTS.md#your-first-native-app). Create a separate project with `./violet.sh new ../hydration --backend native` using a fresh name and unused ID. Verify the first interaction in Preview.

When a user asks to set up this repository, work from its root and run `./setup.sh`. Read [the SDK skill](skills/odin-violet/SKILL.md) for app development. The skill works directly from this checkout.

- The supported host is an Apple Silicon Mac with Apple Command Line Tools and Violet Agent. If the tools are missing, explain how to finish the Apple installer. If Violet Agent has not finished Quick Start, check whether the user already has VioletOS elsewhere and set VIOLET_OS for that checkout. Do not replace an existing checkout.
- Keep the user's Odin installation. Setup uses the compiler on PATH first. If absent, it downloads a verified compiler under build/tools. Use `source scripts/environment.sh` at the SDK root before standalone Odin commands in a fresh shell. The project scripts do this themselves.
- Use the bundled Python and the available CMake. Setup reads Odin's vendor bindings and fetches the corresponding pinned raylib, SDL3 and optional SDL3_mixer releases into build/deps. Avoid global package changes. Check the exact version if a new Odin release lacks a pin.
- Verify that tests, ABI checks and all sixteen app builds pass. Report the selected compiler and native dependency versions. Setup leaves Preview and connected phones alone.
- For requests to show an example, open Preview and run `./preview.sh studio` when ready. Verify a tap on the switch changes the scene. Run `./preview.sh gallery` for **Components**, the interactive native widget gallery. The separate `sdkuitest` screen is a static rendering check and ignores taps. For navigation read adapters/studio/NAVIGATION.md and verify the nested sheet and dialog in Components. Read adapters/studio/NATIVE.md for UI choices. For the system-owned event loop run `./preview.sh cards` and check Next, Reset and Done. For native Faceplate controls run `./preview.sh native` and verify the Water counter. The sixteen sample IDs are listed in build.sh. Do not overwrite unrelated apps, reset storage or flash hardware.
- Read [COMPATIBILITY.md](COMPATIBILITY.md) for standard library limits and verified alternatives. Run `./compat.sh` for the full Preview suite when requested. It installs ten test apps, uses public endpoints and uninstalls each probe before the next one. Review runtime.tsv against tests/compat/baseline.tsv before reporting changes.
- For files and persistence read [the filesystem guide](violet/fs/README.md). Run `./preview.sh files` for Tally. Check the saved count after exiting and launching again.
- For networking read [NETWORKING.md](NETWORKING.md). Use `./preview.sh online` for Network Lab. Setup builds it without launching or contacting demonstration endpoints. The network bridge uses the Agent toolchain with pinned Cargo dependencies.
- Setup links the SDK skill for detected Codex and Claude Code installations. Respect ODIN_VIOLET_SKIP_SKILLS=1. Report conflicts and preserve existing files and links.

For concurrency read [violet/async](violet/async/README.md). Keep Odin unchanged. Exercise tests/async and the network.async_udp check when changing loop or pool behavior.

For playback read [the audio guide](violet/audio/README.md). Run `./preview.sh audio` for Sound Lab. The audio, raylib and SDL3 probes in `./compat.sh` play short tones. Confirm nonzero output separately from a listening test.

For keyboard and text input read [the editing guide](adapters/studio/KEYBOARD.md) and use `./preview.sh notes` for Notes. Keep existing notes intact. The native compatibility probe uses a separate sdkcpui.test journal. Use app-local clipboard storage.

For lifecycle, gestures and assets read the guides in violet/app, violet/gesture and violet/assets. Run `./preview.sh orbit` for Orbit (sdkorbit) and use tests/app for compatibility checks. Leave direct device examples and the Mac event loop available.

For tweens, springs, sprite playback and transitions read [the animation guide](violet/animation/README.md). Check Orbit and tests/app/animation.odin in Preview.

For profiling read [the debug guide](violet/debug/README.md). Tap the FPS label in Orbit to inspect the panel.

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

For native app screens read [the widget guide](adapters/studio/WIDGETS.md). Test Components under Essentials and More. Run the retained compositor as a separate event loop. Keep theme and icon changes and Agent submissions out of tests.

For motion controls read [violet/sensors](violet/sensors/README.md) and run `./preview.sh sensors` (Motion Lab, sdksensors). Test Device and Simulate separately. Verify tilt, Center, shake and Reset. Reserve claims about live readings for phone tests.

Read [APPLICATIONS.md](APPLICATIONS.md) for the nine application service packages. Run `./preview.sh postcard` (sdkpost) and test with the built-in sample. Check saved language and rotation after Done and relaunch. Camera, location and Agent use require an intentional user action. See [Studio composition](adapters/studio/WIDGETS.md#compose-screens) for layout, localization, validation and accessibility.

Read [PACKAGING.md](PACKAGING.md) for resource paths and metadata. For a release run ./run.sh package and ./run.sh inspect. Report the ZIP, VBDL and checksum. Distinguish the included PNG from Home artwork.
