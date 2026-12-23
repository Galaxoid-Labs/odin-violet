# odin-violet

Build native VioletOS apps and games in Odin on a Mac. The core package talks to the Open Runtime through Odin's POSIX bindings and a small foreign declaration for ioctl. No Rust compiler, custom C bridge or graphics dependency is required for the core.

[Compatibility](COMPATIBILITY.md) · [API reference](API.md) · [Core example](examples/studio/main.odin) · [Agent skill](skills/odin-violet/SKILL.md)

## First run

On an Apple Silicon Mac, install Apple Command Line Tools or Xcode and finish Quick Start in Violet Agent. Then give your coding agent the following request.

> Set up https://github.com/Galaxoid-Labs/odin-violet using its AGENTS.md, then show me Studio in Violet Agent Preview.

You can also run the setup directly in Terminal.

```sh
git clone https://github.com/Galaxoid-Labs/odin-violet.git
cd odin-violet
./setup.sh
```

Setup runs the tests, checks the VioletOS ABI, builds all ten examples and links the [agent skill](#agent-skill) for detected Codex and Claude Code installations. The first run needs internet access. Downloads stay in the ignored build directory. No administrator access, shell profile changes or separate Python installation are needed.

- **Odin** — Setup uses the compiler on PATH. If none is available, it downloads the official Apple Silicon dev-2026-11a archive, verifies its SHA-256 and installs it under build/tools/odin. The scripts find that copy automatically.
- **Python and CMake** — The SDK uses Violet Agent’s Python for packaging, testing and Preview control. It uses the bundled CMake when none is on PATH. For the optional Mac window, SDL needs CMake 3.24 or newer. If necessary, the Mac script downloads and verifies a local copy of CMake 3.31.6. Python is only used on the Mac.
- **Graphics and audio** — The examples import Odin’s vendor bindings. The build reads their versions and fetches matching native sources for Violet’s ARM64 musl runtime. Tested with **raylib 6.2.0**, **SDL 3.4.18** and **SDL3_mixer 3.2.4**. The Odin audio package uses codecs from the pinned raylib source even on the core backend. SDL3_mixer builds on first use. See [the pinned releases](scripts/dependency.py) for supported versions. A new binding version without a matching pin stops the affected build.

To try the switch example, open Violet Agent Preview and run the following command.

```sh
./preview.sh studio
```

Tap the switch to swap night and day. The installer targets the local emulator only. Using the same ID again updates the bundle. Preview can resume an older process, so check the runtime log for a fresh start when testing a change. Installing apps can cause the emulator to close background apps to free slots.

| Example | Command | What to try |
| --- | --- | --- |
| Orbit | `./preview.sh orbit` | Switch planets, drag, hold to pause, double-tap to reset or pinch and rotate with two fingers. |
| Notes | `./preview.sh notes` | Write a title, tap Next, type a body and tap Done. Reopen a note and drag to select. |
| Sound Lab | `./preview.sh audio` | Play six pads over a looping beat and change the volume. |
| Network Lab | `./preview.sh online` | Fetch example.com, then exchange messages over a secure WebSocket. |
| Tally | `./preview.sh files` | Add a few counts, save and exit, then relaunch to verify persistence. |
| Water | `./preview.sh native` | Native Faceplate Studio controls. Change the goal, add a glass and undo. |
| Studio | `./preview.sh studio` | Toggle a day/night scene. Core only. |
| Probe | `./preview.sh probe` | Tap to move the target. Check the runtime log for display, VSync, polling, system status and storage results. Writes /data/sdkprobe.check. |
| Hello | `./preview.sh hello` | Tap a raylib planet to make it wink. |
| Tiles | `./preview.sh tiles` | Tap the mint tile to move it and increase the SDL3 score. |

For a local development window run `./mac.sh`. The Studio example shares its drawing and input code across the two platforms. `./mac.sh -define:SMOKE=true` presents one frame and exits. The desktop adapter simulates the screen and mouse input. Test actual device behavior in Preview or on a compatible phone.

## App and game loops

[Orbit](examples/orbit/main_linux.odin) combines a fixed-step simulation with a 30 FPS target, touch gestures and an embedded sprite sheet. For static UI start with [Water](examples/native/main_linux.odin). It sleeps until input arrives.

| Package | Use |
| --- | --- |
| [violet/app](violet/app/README.md) | Lifecycle callbacks, animation timing, on-demand drawing, temporary memory and async dispatch |
| [violet/gesture](violet/gesture/README.md) | Tap, hold, swipe, drag, pinch, rotation, virtual sticks and buttons |
| [violet/assets](violet/assets/README.md) | Cached bytes, text, images and sounds, sprite sheets and clipped alpha drawing |

The Violet entry points for Studio, Water, Notes, Sound Lab, Hello and Tiles use app.run. Probe demonstrates direct device calls, Tally keeps its small save-and-exit loop, and Network Lab shows explicit polling. The Mac window continues to own its desktop loop.

## Native Studio UI

For native Violet controls, start with [Water](examples/native/main_linux.odin) and run `./preview.sh native`. The older `studio` shortcut still opens the hand-drawn day/night switch.

```odin
import ui "../../adapters/studio"

// In your draw procedure, with c = display.canvas
ui.page(c)
ui.name(c, "Settings")
ui.row(c, 108, "Language", "English")
ui.key(c, 12, 608, 336, "Save")
```

Use the [Studio package guide](adapters/studio/README.md) for touch handling, typography, colours, controls and scroll effects. Draw in points, then call `v.show` from Odin. Studio alone builds a static Rust bridge offline with Violet Agent’s bundled toolchain. No separate Rust installation is needed. Setup builds this example alongside the others. Apps without Studio, HTTP or WebSocket calls skip the Rust bridge.

### Keyboard and text editing

[Notes](examples/notes/main_linux.odin) uses Violet’s native keyboard, editable single-line and multiline fields, local copy and paste, undo and redo, and automatic saves through violet/fs. Use the native backend and see [the editing guide](adapters/studio/KEYBOARD.md) for a complete example, focus handling, numeric input and password masking.

## Audio

Run `./preview.sh audio` to try [Sound Lab](examples/audio/main_linux.odin). Add `caps: audio-out` to your manifest. The [audio guide](violet/audio/README.md) covers the Odin mixer, raylib sounds and music, SDL3 playback streams and SDL3_mixer. Use the same backend as your graphics. The Odin mixer supports all four backends.

## Files and persistence

Use [violet/fs](violet/fs/README.md) for app-private files, streaming, JSON settings, directory traversal, usage reporting and recoverable saves. Paths are relative to /data and must start with the installed app ID. No extra capability is needed. [Tally](examples/files/main_linux.odin) demonstrates an alternating two-file journal. Run `./preview.sh files` to try it.

## Networking and background work

Start with [Network Lab](examples/online/main_linux.odin). Add `caps: net` to manifest.txt and run `./preview.sh online`. The example only contacts the public endpoints after you tap a button.

| Package | Use it for |
| --- | --- |
| [violet/net](violet/net) | IPv4 DNS, TCP, UDP, async dialing and polling |
| [violet/async](violet/async) | [Jobs, worker pools, timers, epoll watches and cross-thread callbacks](violet/async/README.md) |
| [violet/http](violet/http) | HTTPS requests, headers, streaming and async responses |
| [violet/websocket](violet/websocket) | Async WS and WSS, text, binary, ping and pong |

Read the [networking guide](NETWORKING.md) for examples, ownership rules, protocol limits and live tests. The build automatically links the networking features your Odin code uses. HTTPS and WebSockets use Violet Agent’s Rust toolchain and a locked Cargo dependency set. The first build downloads crates under build/bridge-cargo. No separate Rust or curl installation is required.

## Configuration

Environment variables accept absolute paths. Defaults are relative to the current user's home where indicated.

| Variable | Default | Purpose |
| --- | --- | --- |
| VIOLET_OS | ~/Developer/VioletOS | SDK reference, packaging and emulator tools |
| VIOLET_TOOLCHAIN | /Applications/Violet Agent.app/Contents/Resources/toolchain | Bundled ARM64 musl sysroot, clang and linker |
| VIOLET_AGENT_SUPPORT_DIR | ~/Library/Application Support/Violet Agent | Active Preview profile |

For direct Odin commands in a fresh shell, run `source scripts/environment.sh` from the SDK root. The build scripts call this automatically. The Mac window links its own matching SDL build. VioletOS uses raylib’s CPU image operations and SDL’s software renderer. No raylib or SDL source paths need to be configured.

## Start an app outside the SDK

From the SDK root, choose a fresh directory and ID. The following creates a working project from Studio.

```sh
source scripts/environment.sh
app="$(mktemp -d)"
cp examples/studio/*.odin "$app/"
cp -R violet adapters "$app/"
sed -i '' 's|^\(import .*"\)[.][.]/[.][.]/|\1|' "$app"/*.odin
odin check "$app" -target:linux_arm64
./build.sh "$app" mylights core
./preview.sh "$app" mylights core
```

The examples import `../../violet` and `../../adapters/...` relative to their own directories. The macOS commands above copy the packages beside your app and shorten those paths to `import v "violet"` and `import host "adapters/desktop"`. A core-only app needs just the `violet/` directory, including `raw/`. Keep any adapters under `adapters/` beside `violet/` so their own imports resolve.

The final argument chooses core, native, raylib or sdl3. App IDs are 1–12 lowercase letters, digits, underscores or hyphens and start with a letter or digit. Use a unique ID to avoid replacing an existing app. Example shortcuts are reserved when passed as the first argument. Use absolute paths for your own app.

Builds produce build/ID/ID-aarch64.elf and build/ID/ID.vbdl. The bundle includes the executable and optional manifest.txt from the app directory. Embed any assets in Odin using #load. The scripts use the official emulator_push.py transfer window and expect one live session in the selected profile. They do not flash hardware.

## Permissions

A drawing demo needs no manifest. For extra devices put a manifest.txt beside main.odin and declare only the capabilities your app uses. For a networked audio player the line would be

```text
caps: net audio-out
```

Other supported declarations include mic, camera, bluetooth and llm. Use v.consent when consent is required, keep the UI responsive while pending and handle denial. Hardware, system-only capabilities and runtime configuration can still restrict a device. Do not log user data or model responses.

## Agent skill

After a successful build, setup looks for the `codex` and `claude` commands on PATH or their respective configuration directories. It creates a symlink to [skills/odin-violet](skills/odin-violet/SKILL.md) for each detected agent.

| Agent | Default link | Custom configuration root |
| --- | --- | --- |
| Codex | ~/.codex/skills/odin-violet | CODEX_HOME |
| Claude Code | ~/.claude/skills/odin-violet | CLAUDE_CONFIG_DIR |

Links follow updates to this checkout. Running setup again preserves existing files, directories and links, including broken links. If you move the checkout, inspect the old link and remove it only if it was yours. Then run `scripts/python.sh scripts/install_skills.py` from the new checkout. The same command works after installing another agent.

To skip linking, run `ODIN_VIOLET_SKIP_SKILLS=1 ./setup.sh`. To use the skill, start a new session and ask “Use $odin-violet to make a pocket stopwatch and verify start and stop in Preview.”

## Compatibility in Preview

Run `./compat.sh` with one Violet Agent Preview session to build and launch the nine test apps. The [compatibility guide](COMPATIBILITY.md) lists their IDs, scratch files, network endpoints and workarounds. The December 23 baseline records **280 passing checks and 15 known failures**. The runner compares current results with that baseline and flags changes in either direction. Normal setup does not launch Preview.

Use the SDK for DNS and jobs. Use violet/fs for larger files. The tests verified 70,000 bytes through a second descriptor, while core:os file helpers failed even for small files. A successful compiler check alone cannot establish runtime support.

## Verification

`./test.sh` runs host tests, checks ABI constants and layouts against the local VioletOS sources, vets the core package and checks the examples for ARM64. It does not install apps. The ten examples were built and tapped in Violet Agent Preview. VSync, system queries, touch, storage and the software graphics adapters were exercised. The Mac window passed a single-frame smoke test.

No physical handset was tested. Preview accepted non-silent PCM from all three playback paths. Camera, microphone, speaker output, Bluetooth, haptics and paired Agent requests still need device or service tests. Preview reported no GPU device. See [API.md](API.md) for the boundaries of each adapter.
