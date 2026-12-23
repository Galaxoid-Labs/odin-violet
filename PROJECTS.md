# Create a VioletOS project

Run setup once in the SDK checkout. Open Violet Agent Preview and use a new
directory and a unique app ID. For example, from the SDK root run

```sh
./violet.sh new ../starfield --backend raylib
cd ../starfield
./run.sh watch
```

Edit main.odin and save. With the raylib starter try changing WORLD! to ODIN!
Press Ctrl-C in the terminal to stop watching. The last app stays installed.

| Backend | Starter |
| --- | --- |
| core (default) | Switch with on-demand drawing on the Violet canvas |
| native | Water counter using Faceplate Studio controls |
| raylib | Animated planet drawn into a raylib image |
| sdl3 | Tiles game with SDL3 presentation |

Use `--id starfield` when the directory name isn't a suitable app ID.
Use 1–12 lowercase ASCII letters, digits, underscores or hyphens starting
with a letter or digit. Preview installs over the same ID. Avoid the SDK's
example and probe IDs and keep one watcher per ID. Existing directories
are refused. Projects contain editable Odin sources, violet.json, run.sh
and a short README.

## SDK updates

By default, `new` initializes a Git repository on main and downloads the published SDK from GitHub into `vendor/odin-violet`. Git stages .gitmodules and the exact SDK revision. Include both with your app files in your first commit. The generator makes no commits and creates no remote for your app.

Clone apps with `git clone --recurse-submodules`. The launcher initializes a missing submodule on first use. After switching branches or pulling a new pin, run `git submodule update --init --recursive` to restore the recorded revision. If Odin is missing from PATH, run `ODIN_VIOLET_SKIP_SKILLS=1 ./vendor/odin-violet/setup.sh` to set up tools locally.

To upgrade deliberately, start with a clean app and run these commands from its root.

```sh
./run.sh update-sdk
git diff --cached --submodule=log
./run.sh build
./run.sh preview
```

The updater fetches main and stages just the new SDK revision. It refuses local SDK edits, a checkout differing from the index, or divergent history. Commit the pin after checking the app. Normal builds never fetch the latest main. Build outputs live under `vendor/odin-violet/build/`.

For offline creation or work with unpublished SDK edits, pass `--shared-sdk` to `new`. This skips Git initialization and uses relative paths to the generating checkout. Keep the two folders in the same relative location. Existing apps keep their original layout.

## Native templates

Run `./violet.sh new ../glweather --template dashboard` for a sample forecast, then `cd ../glweather && ./run.sh preview`. The [template guide](TEMPLATES.md) covers blank, navigation, database, network, dashboard and settings. Each selects the native backend and creates project.odin with the title and ID.

## Your first native app

Follow the [native starter](README.md#start-a-project). Open the generated folder in your editor. Its README describes the first interaction. AGENTS.md points to the SDK skill and CLAUDE.md imports those instructions. The SDK lives in the app’s submodule by default. No Odin collection flags are needed.

In `main_linux.odin`, follow the counter from input to screen.

1. `main` sets button bounds and starts `app.run` in on-demand mode.
2. `on_event` changes `glasses` when `v.button_event` reports a tap. Keep the button state between events.
3. `draw` derives the readout and progress from that count. Try changing the title, saving and tapping Add a glass twice. Check for 500 ml, then 250 ml after Undo.
4. Stop the watcher before running `./run.sh build` for the normal bundle. Watch restarts reset unsaved state.

| What you want to add | Guide | Example in the SDK |
| --- | --- | --- |
| Lists, forms and pickers | [Widgets](adapters/studio/WIDGETS.md) | [Components](examples/gallery/extras.odin) |
| Pages, sheets and dialogs | [Navigation](adapters/studio/NAVIGATION.md) | [Transitions](examples/gallery/navigation.odin) |
| Editable text | [Keyboard](adapters/studio/KEYBOARD.md) | [Notes](examples/notes) |
| Saved records | [SQLite](violet/sqlite/README.md) | [SQL Notes](examples/sqlnotes) |
| HTTP and WebSockets | [Networking](NETWORKING.md) | [Network Lab](examples/online) |
| Camera, images, preferences and permissions | [Application services](APPLICATIONS.md) | [Postcard](examples/postcard/main_linux.odin) |
| Tilt and shakes | [Sensors](violet/sensors/README.md) | [Motion Lab](examples/sensors/main_linux.odin) |
| Location | [Device access](API.md#location-and-motion) | [Location parser tests](violet/sdk_test.odin) |

## Distribution

Choose a matching repository at creation with `--repo OWNER/violetos-glweather`. Run `./run.sh store --probe --preview` to stage the ARM64 VBDL and try the exact file. See [distribution](DISTRIBUTION.md) for verify-store, source export, release requirements and phone dry runs.

## Commands

- `./run.sh package` builds a release ZIP. `./run.sh inspect` verifies and lists the current bundle. See [packaging](PACKAGING.md) for metadata, title, icon, capabilities and runtime resources.

- `./run.sh build` writes a normal bundle in the SDK's build/ID/ID.vbdl.
- `./run.sh preview` builds and launches once. Close any prior instance
  when switching between a regular build and a watch build.
- `./run.sh watch` builds immediately and again after saves. It checks
  project files about every 300 ms and waits for 250 ms of quiet. Hidden
  files, editor backups ending in ~, build and node_modules are ignored.
  Changes in SDK sources need a project save to trigger a build.
- From the SDK use `./violet.sh build ../starfield`, `./violet.sh preview ../starfield`
  or `./violet.sh watch ../starfield`. To adopt an existing app, add a
  violet.json such as `{"id":"starfield","backend":"raylib"}` and use app.run.

## What happens on save

Compilation finishes before the install. A compiler error leaves the previous
process running. Save again after fixing it. Watch mode reserves /data/ID.ov
for a 17-byte restart token. Each successful installation updates the token.
The previous watch build checks it every 200 ms, exits through app.run cleanup,
and the launcher checks the runtime log for the new build's startup marker.
The marker confirms startup through initialization. Check rendering separately.

In-memory state resets on restart. Save persistent state in other app files.
Watch never uninstalls apps. A frozen or non-watch process can prevent startup.
Close that instance and save again if the marker times out. Check for exactly
one running Preview session and available app slots. Use a fresh normal build
for distribution to omit polling and the development token.

The raylib and SDL3 starters use .Validate. See [the graphics guide](adapters/graphics/README.md) for normal drawing calls, fallback rules and experimental handset submission.

Raylib and SDL3 projects include prism.frag. Edit it and save to trigger a rebuild. See [shader setup and limitations](adapters/graphics/SHADERS.md).
