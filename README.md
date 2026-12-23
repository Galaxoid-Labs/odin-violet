# odin-violet

Build native VioletOS apps and games in Odin on a Mac. The core package talks to the Open Runtime through Odin's POSIX bindings and a small foreign declaration for ioctl. No Rust compiler, custom C bridge or graphics dependency is required for the core.

[API reference](API.md) · [Core example](examples/studio/main.odin) · [Agent skill](skills/odin-violet/SKILL.md)

## First run

Install Odin, Python 3 and Violet Agent for Mac. Finish Violet Agent setup and check that the VioletOS checkout contains tools/vbundle.py and tools/emulator_push.py. The tested combination was Apple Silicon, Odin dev-2026-11 (9a6991685) and VioletOS 0b23070. Run from this folder.

```sh
./test.sh
./build.sh studio
./preview.sh studio
```

Open Violet Agent Preview before the last command. Tap the switch to swap night and day. The installer targets the local emulator only. Using the same ID again updates the bundle. Preview can resume an older process, so check the runtime log for a fresh start when testing a change. Installing apps can cause the emulator to close background apps to free slots.

| Example | Command | What to try |
| --- | --- | --- |
| Studio | `./preview.sh studio` | Toggle a day/night scene. Core only. |
| Probe | `./preview.sh probe` | Tap to move the target. Check the runtime log for display, VSync, polling, system status and storage results. Writes /data/sdkprobe.check. |
| Hello | `./preview.sh hello` | Tap a raylib planet to make it wink. |
| Tiles | `./preview.sh tiles` | Tap the mint tile to move it and increase the SDL3 score. |

For a local development window install SDL3 with Homebrew and run `./mac.sh`. The Studio example shares its drawing and input code across the two platforms. `./mac.sh -define:SMOKE=true` presents one frame and exits. The desktop adapter simulates the screen and mouse input. Test actual device behavior in Preview or on a compatible phone.

## Configuration

Environment variables accept absolute paths. Defaults are relative to the current user's home where indicated.

| Variable | Default | Purpose |
| --- | --- | --- |
| VIOLET_OS | ~/Developer/VioletOS | SDK reference, packaging and emulator tools |
| VIOLET_TOOLCHAIN | /Applications/Violet Agent.app/Contents/Resources/toolchain | Bundled ARM64 musl sysroot, clang and linker |
| VIOLET_AGENT_SUPPORT_DIR | ~/Library/Application Support/Violet Agent | Active Preview profile |
| RAYLIB_SRC | ~/Development/raylib/src | Optional raylib 5.5 source directory containing rtextures.c |
| SDL_SRC | ~/Development/SDL3 | Optional SDL 3.4.2 source root containing CMakeLists.txt |

SDL3 cross-compilation also needs CMake. Set SDL_SRC before the first build. Subsequent builds reuse build/sdl/libSDL3.a. Run `bash scripts/sdl.sh` to rebuild it from the same source directory. A Mac Homebrew dynamic library cannot be linked into the phone binary. The SDK neither fetches nor redistributes these dependencies.

## Start an app outside the SDK

From the SDK root, choose a fresh directory and ID. The following creates a working project from Studio.

```sh
app="$(mktemp -d)"
cp examples/studio/*.odin "$app/"
cp -R violet adapters "$app/"
sed -i '' 's|^\(import .*"\)[.][.]/[.][.]/|\1|' "$app"/*.odin
odin check "$app" -target:linux_arm64
./build.sh "$app" mylights core
./preview.sh "$app" mylights core
```

The examples import `../../violet` and `../../adapters/...` relative to their own directories. The macOS commands above copy the packages beside your app and shorten those paths to `import v "violet"` and `import host "adapters/desktop"`. A core-only app needs just the `violet/` directory, including `raw/`. Keep any adapters under `adapters/` beside `violet/` so their own imports resolve.

The final argument chooses core, raylib or sdl3. App IDs are 1–12 lowercase letters, digits, underscores or hyphens and start with a letter or digit. Use a unique ID to avoid replacing an existing app. Example shortcuts are reserved when passed as the first argument. Use absolute paths for your own app.

Builds produce build/ID/ID-aarch64.elf and build/ID/ID.vbdl. The bundle includes the executable and optional manifest.txt from the app directory. Embed any assets in Odin using #load. The scripts use the official emulator_push.py transfer window and expect one live session in the selected profile. They do not flash hardware.

## Permissions

A drawing demo needs no manifest. For extra devices put a manifest.txt beside main.odin and declare only the capabilities your app uses. For a networked audio player the line would be

```text
caps: net audio-out
```

Other supported declarations include mic, camera, bluetooth and llm. Use v.consent when consent is required, keep the UI responsive while pending and handle denial. Hardware, system-only capabilities and runtime configuration can still restrict a device. Do not log user data or model responses.

## Agent skill

The included skill can be used with Codex or Claude Code. From the SDK root choose the appropriate command. Symlinks keep the guide alongside the source.

```sh
mkdir -p "$HOME/.codex/skills"
ln -s "$PWD/skills/odin-violet" "$HOME/.codex/skills/odin-violet"
```

```sh
mkdir -p "$HOME/.claude/skills"
ln -s "$PWD/skills/odin-violet" "$HOME/.claude/skills/odin-violet"
```

For a copied skill set ODIN_VIOLET_ROOT to the checkout or tell the agent where to find it. Try asking “Use $odin-violet to make a pocket stopwatch and verify start and stop in Preview.”

## Verification

`./test.sh` runs host tests, checks ABI constants and layouts against the local VioletOS sources, vets the core package and checks the examples for ARM64. It does not install apps. The four examples were built and tapped in Violet Agent Preview. VSync, system queries, touch, storage and the software graphics adapters were exercised. The Mac window passed a single-frame smoke test.

No physical handset was tested. Camera, microphone, audio output, Bluetooth, haptics, live TCP and paired Agent requests still need device or service tests. Preview reported no GPU device. See [API.md](API.md) for the boundaries of each adapter.
