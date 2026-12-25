# Odin Violet API

With the SDK’s `violet/` directory beside your app’s main.odin, use `import v "violet"` for application code and `import raw "violet/raw"` for the device ABI. The [bundled examples](examples/) live two directories below the SDK root and use `import v "../../violet"` instead. The platform reference is [VioletOS Open Runtime](https://github.com/Immortal-Protocols/VioletOS/tree/0b23070dde723306ecc7a61859d184f710fab2d7/runtime/open). The SDK targets little-endian ARM64. File descriptors are core:sys/posix.FD. Error is posix.Errno with .NONE for success. A second return value of bool instead indicates success when true. Check errors before using a result.

## Single-line text alignment

See [Studio optical alignment](adapters/studio/README.md#optical-text-alignment) for ink_bounds, optical_top, optical_origin and optical_label.

## Timers and background work

See [Clock and the timing guide](TIMING.md) for ownership, lifecycle, permissions and recovery.

- [violet/timers](violet/timers) tracks countdowns, repeating deadlines, missed periods, snapshots, stopwatch splits and formatting.
- [violet/background](violet/background) provides manual CPU leases, automatic renewal on an async loop and diagnostics.
- [violet/notifications](violet/notifications) validates and posts system notices and schedules cancellable reminders on a running loop. No OS wake-up or relaunch is implied.

## Studio pull to refresh

See [Refresh_Control](adapters/studio/REFRESH.md) for collection and custom-surface gestures, haptic cues, animated feedback, localized labels and async request completion.

## Charts, cache and date utilities

See the [starter guide](TEMPLATES.md#charts) for sample code and ownership rules.

| Package | Entry points |
| --- | --- |
| [charts](violet/charts/charts.odin) | stats, domain, draw, point, index_at for CPU canvas plots |
| [cache](violet/cache/cache.odin) | load, store, classify, remove for byte snapshots and due, begin, finish for monotonic refresh scheduling |
| [datetime](violet/datetime/datetime.odin) | Import as dt for device_zone, fixed, offset_at, local, parse, format, days_in_month and network_age |

## Packaged resources

Use [violet/resources](violet/resources/resources.odin) for read-only bundle metadata and files. Call info with a temporary allocator or arena. Load small files with load, stream larger ones with open and read_at, and pass assets.resource to the asset cache. See [packaging](PACKAGING.md).

## Application services

See [the application guide](APPLICATIONS.md) for permission prompts, ownership, fallback behavior and [Postcard](examples/postcard/main_linux.odin).

| Package | Entry points |
| --- | --- |
| [permissions](violet/permissions/permissions.odin) | validate, request_declared, request |
| [preferences](violet/preferences/preferences.odin) | load, save, reset |
| [images](violet/images/images.odin) | acquire, crop, resize, transform, encode, save |
| [camera](violet/camera/camera.odin) | open, capture, convert, preview, close |
| [bluetooth](violet/bluetooth/bluetooth.odin) | scan, connect, discover, read, write, subscribe, next, watch |
| [wifi](violet/wifi/wifi.odin) | read, scan, list, bars |
| [location](violet/location/location.odin) | read, poll, update, distance, bearing |
| [haptics](violet/haptics/haptics.odin) | pattern, start, tick, advance, cancel |
| [agent](violet/agent/agent.odin) | encode, begin, next, ask, structured, destroy |

## Application framework

- [violet/app](violet/app/README.md) owns display, events, epoll and frame pacing. Use .On_Demand for static UI. Supply update and fixed_step for deterministic simulation steps. Use request_frame for delayed redraws and quit for controlled shutdown.
- [violet/animation](violet/animation/README.md) provides time-based clips, timelines and springs. Advance a Player from update, then use mix, color or sprite_frame to draw the sampled state.
- [violet/sqlite](violet/sqlite/README.md) provides transactional databases, reusable statements, typed parameters, incremental blobs, migrations, backup and FTS5. Use a single owner thread and one connection per file. See [SQL Notes](examples/sqlnotes/library/library.odin).
- [violet/debug](violet/debug/README.md) records frame intervals, times scopes, samples tracked memory and draws an optional overlay. Tap the FPS label in Orbit.
- [violet/gesture](violet/gesture/README.md) produces batches of gestures with monotonic timestamps. Use .Slots with multitouch enabled. Pass lifecycle events to clear captures.
- [violet/assets](violet/assets/README.md) loads embedded or app-owned resources. Every acquired handle pins its payload until release. Call trim on low memory and destroy after all consumers have stopped.

See [Orbit](examples/orbit/main_linux.odin) for all four packages together. The direct API below remains available.

## Display and events

```odin
package main

import v "violet"

main :: proc() {
    display, err := v.open_display()
    if err != .NONE { return }
    defer v.close_display(&display)

    events, event_err := v.open_events()
    if event_err != .NONE { return }
    defer v.close(events)

    color := v.rgb(120, 238, 202)
    for {
        v.clear_screen(display.canvas, 0xff17162d)
        v.center_text(display.canvas, "HELLO VIOLET", 760, 8, color)
        if v.show(&display) != .NONE { return }
        e, read_err := v.next_event(events)
        if read_err != .NONE || v.lifecycle(e) == .Quit { return }
        if e.kind == .Touch_Down { color = v.rgb(255, 179, 110) }
    }
}
```

- [Display](violet/display.odin) owns the screen descriptor and first mapped surface. Close it once. Canvas copies borrow its memory. Pixels are 0xAARRGGBB words. Canvas.stride counts pixels, Surface_Info.stride_bytes counts bytes. Use present for a clipped Rect or show for a full frame. vsync queries the latest timestamp and period, or waits with wait=true.
- next_event blocks by default. For animation use wait_readable with a timeout in milliseconds or open_events(nonblocking=true) and handle .EAGAIN. Repaint on focus gain, pause on focus loss, free caches on low memory and exit on quit. Reserve the top system band and bottom 112 pixels for system gestures.
- [Input](violet/input.odin) supports primary touch, keys, pointer, text and lifecycle messages. After multitouch(true), feed slot events to update on a Touches value. pinch returns the first two active contacts' center and distance. Button tracks press, release and cancellation on focus loss.
- [Drawing](violet/drawing.odin) includes clip, contains, pressed, fill_rect, circle, clear_screen and rgb. [Text](violet/text.odin) draws a small 5×7 uppercase font, digits and common punctuation. Unsupported glyphs display a question mark.

## Services and data

| Source | Calls and behavior |
| --- | --- |
| [System](violet/system.odin) | sys(line, buf) submits one command and returns borrowed text. Check for protocol errors even when I/O succeeded. field reads key=value pairs. command discards a reply and maps error responses to .EIO. Other calls include home, status, get_status, wifi, clock, wakelock, set_volume, consent and haptic. |
| [Location](violet/location.odin) | get_location returns a state and coordinates. Distinguish Fix, Test_Fix, Acquiring, Denied and Unavailable. |
| [Storage](violet/storage.odin) | save and load use the package ID or ID.suffix under /data. Limit the entire filename to 16 bytes and data to 4096 bytes. save truncates the destination. load borrows the supplied slice. |
| [Media](violet/media.odin) | open_audio(1 or 2) configures 48 kHz signed 16-bit PCM. play accepts interleaved samples. Close audio.fd. open_microphone and record return 16 kHz mono samples. open_camera and read_frame use a caller-owned buffer of 32 bytes plus the raw frame. sample returns the top eight bits of a Bayer value. Reuse the buffer only after finishing with the frame. |
| [Bluetooth](violet/devices.odin) | open_bluetooth is nonblocking. scan enables or disables discovery. send_line and read_line exchange BLE commands and replies. Handle .EAGAIN. Use commands like discover LINK or read LINK HANDLE after connecting. |
| [Network](violet/connection.odin) | connect_tcp accepts four IPv4 octets and a host-order port. Use raw.read and raw.write_all for blocking stream I/O. This is plain TCP. DNS, HTTP and TLS are outside this helper. |
| [Agent](violet/connection.odin) | With llm consent, open_agent, send_prompt, then receive_frame until a JSON message has t equal to done or error. Status messages may arrive first. Pass up to 1 MiB of response storage. Close after a framing error. send_frame also accepts custom headers or image data. Perform blocking calls off the UI loop. |
| [GPU](violet/raw/gpu.odin) | open_gpu tries the DRM render node and Violet alias. gpu_id queries the chip. Raw structs cover buffers, queues, submissions, fences and presentation. A compatible GPU service is required. See the [shared experimental A610 path](adapters/graphics/README.md) for fixed shaders and submission limits. |

Use defer v.close(fd) after successful descriptor opens. Buffers returned by sys, load, read_line, read_frame and receive_frame refer to caller storage and are invalidated by reuse.

## Audio playback

[Audio API and examples](violet/audio/README.md) cover 32 voices, streamed music, volume buses, pitch, pan, seek, looping, fades and offline rendering. Import `audio "../../violet/audio"` from examples. For direct vendor APIs select raylib or sdl3. The sdl3 backend links vendor:sdl3/mixer automatically when used. All device playback requires `caps: audio-out`.

## Direct bindings

[raw/abi.odin](violet/raw/abi.odin) mirrors the seven records in runtime/open/abi.rs and declares paths for the extra runtime devices. Use raw.open(.System, {.RDWR}), raw.ioctl, raw.read, raw.read_exact and raw.write_all for new interfaces. raw.open also identifies system-only devices such as HCI and biometrics. The runtime enforces access. A path declaration grants no permission.

The [2D rendering guide](adapters/graphics/README.md) covers raylib BeginDrawing, shapes, camera transforms, textures and text, SDL3 rendering and the .Software, .Validate and .Adreno modes. For CPU ImageDraw operations the raylib adapter also provides a borrowed image and color conversion. Do not unload or resize the mapped image. The SDL3 adapter owns its renderer and surface wrapper, borrows the canvas and flushes drawing before presentation. Destroy it before the display. The desktop adapter supplies a separate Mac window and maps mouse events into touch events. None of these adapters replaces the OS permission model or the full Rust Faceplate library.

### Shader and texture passes

[Fragment shaders](adapters/graphics/SHADERS.md) use CPU rasterization.
Raylib supports LoadShader, LoadShaderFromMemory, GetShaderLocation,
SetShaderValue, BeginShaderMode, EndShaderMode and 2D render textures.
The SDL3 adapter exposes load_shader, load_shader_source, uniform,
draw_shader and unload_shader alongside SDL texture targets. See
[fonts and images](adapters/graphics/README.md) for TrueType and SDL3_image.

## Filesystem

[File operations and persistence](violet/fs/README.md) cover descriptor I/O, copy, replacement, JSON, alternating snapshots, folders and usage reporting. Import fs "violet/fs" for a standalone app. The v.save limit applies only to the original helper.

## Standard library compatibility

See [Compatibility](COMPATIBILITY.md) and the [per-operation results](tests/compat/baseline.tsv). The 4,096-byte save limit belongs to the SDK helper. The Preview suite verified larger transfers using core:sys/posix and violet/raw. On the tested target core:os open can fail after creating a file, and statx is unavailable. Use violet/net for hostname resolution and violet/async for workers.

## Networking

See [Networking on VioletOS](NETWORKING.md) for all four packages and their cleanup rules. Use [net](violet/net/net.odin) for sockets, [async](violet/async/README.md) for jobs, worker pools, epoll watches, timers and cross-thread callbacks, [http](violet/http/http.odin) for native HTTPS and [websocket](violet/websocket/websocket.odin) for background WS and WSS. Declare `caps: net` for network access. The low-level v.connect_tcp helper remains available.

## Native VioletOS UI

See [app screens](adapters/studio/WIDGETS.md) for virtual lists, grids, forms, pickers, media, Faceplate details and the native compositor.

Open **Components → Navigation** with `./preview.sh gallery`. The [navigation guide](adapters/studio/NAVIGATION.md) covers typed page history, interactive back gestures, slide, rise and fade transitions, bottom sheets, confirmation dialogs, timed overlays and anchored menus.

See the [native API map](adapters/studio/NATIVE.md) for Faceplate components, lists, motion, gestures, semantic trees, Paper masks, sprites and direct Canvas primitives. [Practice](examples/cards/main_linux.odin) demonstrates the separate `ui.run_ui` event loop. All use the same `adapters/studio` import.

[Studio API and examples](adapters/studio/README.md) cover the native backend, UI controls, typography, layout and scroll effects. The package lives in adapters/studio. The Water example runs with `./preview.sh native`. The existing studio shortcut is a core-only drawing demo.


## Keyboard and text editing

Use [Studio editing](adapters/studio/KEYBOARD.md) with the native backend. The caller owns the UTF-8 buffer and optional undo buffer in ui.Editor. Pair ui.field with ui.field_event and ui.draw_field. Route events through ui.keyboard_event first and use ui.keyboard_timeout with ui.keyboard_tick for repeats and animation. Release the focused keyboard with ui.blur. See [Notes](examples/notes/main_linux.odin) for the full loop and [the notebook format](examples/notes/notebook/storage.odin) for journal persistence.

## Location and motion

For a foreground location app, add `manifest.txt` next to `violet.json`. The build includes it automatically. Explain your actual use, for example

```text
caps: location
why: Show your current position on the map.
```

Call `point, err := v.get_location()` while your app is focused. Check `err != .NONE` for transport failure first, then inspect `point.state`. Only `.Fix` provides a live latitude and longitude. Label `.Test_Fix` as simulated. Retry `.Acquiring` with a foreground timer. Stop on `.Denied` and show a fallback for `.Unavailable`. Avoid logging coordinates. Preview returned `.Denied` without the capability, even with `err == .NONE`. The emulator supports test fixtures. Actual satellite reception needs phone testing.

Use [violet/sensors](violet/sensors/README.md) for typed accelerometer readings, tilt, orientation, shake events and calibrated game controls. Check both the error from `s.read()` and `sample.status`. Only process .Ready samples. Use `s.update` with elapsed time and check `s.stale` before using the last result. Preview returned Offline. Run `./preview.sh sensors` to try simulated motion. The current interface does not expose gyroscope rotation rates.
