# Odin compatibility on VioletOS

Tested December 23, 2026 with Odin dev-2026-11:9a6991685, SDK target linux_arm64, VioletOS source checkout 0b23070 and Violet Agent Preview on Apple Silicon. These are observations for that configuration. The checkout revision identifies the reference source, not a verified firmware hash.

**623 of 639 runtime checks passed.** The [runtime baseline](tests/compat/baseline.tsv) lists every check. A pass covers the operation and inputs shown in its probe. Several failures share the same underlying dependency.

All 15 [refresh checks](tests/compat/native/refresh.odin) passed in Preview, including the native collection gesture and indicator rendering. The dashboard starter also showed release and completion feedback.

All 30 [utility checks](tests/compat/native/utilities.odin) passed in Preview. The native rerun passed 274 of 275, with the existing faceplate.publish failure. Other probe results carry forward from the baseline. The cache checks clear sdkcpui.demo.a and sdkcpui.demo.b.

All [six starters](TEMPLATES.md) launched from generated projects. Preview showed navigation and saving, Spanish compact settings, SQLite edits and filtering, HTTP 200, and dashboard selection, scrolling and pull-to-refresh. A temporary network variant exited after saving and displayed the cached record on a fresh launch. Blank intentionally has no controls. The forecast is simulated. Physical haptics and live forecast services were outside these tests.

## Which APIs to use

| Task | Verified choice | Limits and workarounds |
| --- | --- | --- |
| Heap and scratch memory | Dynamic arrays, aligned allocation, fixed mem.Arena, TLSF, tracking allocator, temporary allocator reset, static and growing virtual arenas | The static test reserves 4 MiB. Size arenas for the app and release temp data after its last use. |
| Time and scheduling | Wall clock, monotonic ticks, sleep, poll, pipes, socket pairs, eventfd creation, epoll wakeup on a pipe | timerfd_create returned ENOSYS. Use a poll timeout and monotonic time. |
| Concurrency | Mutex, atomics, shared/exclusive locks, semaphore post/wait, two SDK workers with separate temp contexts | Use violet/async. core:thread creation failed. Explicit scheduling returned ENOSYS, inherited scheduling succeeded. Stock core:nbio initialization returned Unsupported. |
| Data and math | Maps, queues, sorting, parsing, formatting, case folding, UTF-8 validation and rune counts, relative paths, basic math, vector dot product and bounded random values | These are smoke checks on representative inputs. |
| Encodings | JSON including a rejection case, CBOR, XML, CSV, hex, Base32, Base64, UUID and unsigned LEB128 | Test untrusted data limits in your own app. |
| Hashes and entropy | SHA-256 and CRC-32 known answers, getrandom byte count and crypto.rand_bytes output | Functional checks only. No assessment of entropy quality. |
| Compression | Raw DEFLATE, gzip and zlib fixture decoding and round trips, LZ4 frames and Shoco strings | Use core:compress/deflate for all three DEFLATE formats. |
| Images | PNG, JPEG, BMP, QOI, PPM and TGA loaded from embedded 8 × 8 fixtures | Import each decoder for registration. The checks verify dimensions and pixel buffer length. They do not exercise file loaders. |
| Storage | POSIX open, reads and writes, seek, pread/pwrite, fsync, fstat, truncate, rename, unlink and opendir | See the filesystem findings below. |
| Networking | System DNS, background TCP connect, UDP loopback, HTTPS, streamed body, WS on loopback and WSS over the internet | Use violet/net.resolve. The default core:net resolver failed reading configuration via core:os. Direct POSIX reads confirmed /etc/resolv.conf and /etc/hosts exist. See [Networking](NETWORKING.md). |
| Graphics | Display mapping, event device open, VSync and system status, raylib ImageDraw and Draw calls, SDL3 software pixels, experimental GPU command encoding, native Studio text measurement and key drawing | The rendering probes check mapped pixels and presentation. GPU open returned ENOENT in Preview. Hardware acceleration is unverified. |

## Packaged resources

All seven [resource checks](tests/compat/native/resources.odin) passed in Preview. They cover path checks, missing files, metadata, bounded reads, streaming, loading and asset cache separation. Postcard also loaded both bundled captions. The latest native probe passed 274 of 275 checks.

## Application services and native UI

The [application checks](tests/compat/native/application.odin) added 56 passes in Preview. The overall baseline combines the rerun with previously verified probes. Wi-Fi state was read in Preview. Camera frames, Bluetooth events, location fixes, haptic timing and paired Agent messages used fixtures. The test reserves sdkcpui.options.a, sdkcpui.options.b, sdkcpui.photo and sdkcpui.access and removes them on completion. See [application services](APPLICATIONS.md) for hardware limits.

All 24 [sensor checks](tests/compat/native/sensors.odin) passed in a fresh native probe. Preview reported the accelerometer offline. Parsing, tilt, smoothing, calibration, timing and shake detection used deterministic samples. Live readings and axis signs require a phone. The baseline includes these 24 additions to the prior full run.

All 25 [navigation checks](tests/compat/native/navigation.odin) passed. They exercise stack boundaries, gesture tracking and cancellation, transition pixels, reduced motion, nested sheets and dialogs, overlay expiry, menu placement, input blocking and cleanup. The native probe includes 275 checks, covering [widgets](tests/compat/native/widgets.odin), [drawing and input details](tests/compat/native/detail.odin) and the earlier UI checks. All 12 [compositor checks](tests/compat/compositor/main.odin) passed in a separate process, including layer transfer, recycling, multiple views and band replacement. The single outstanding failure is system UI tree publication.

The [native probe](tests/compat/native/faceplate.odin) adds 36 checks. The 35 passing checks cover control geometry, colours, UTF-8 wrapping, list hit regions, notices, motion, swipes, effects, Paper output, UI tree JSON and a private snapshot round trip. The probe removes its `sdkcpui.tree-check` scratch file. The other 15 existing failures are unchanged.

`faceplate.publish` failed with errno 2 (`ENOENT`) in Preview. Violet's semantic publisher targets `/tmp/.ui-tree-sdkcpui.json`. Use `tree_json` with app-owned storage for debugging. This does not publish a system tree.

Manual Preview checks covered Practice's native callbacks and custom canvas, Water's goal, switch, add and undo, and the SQL Notes list renderer with long synthetic text. The probes call haptic APIs. Physical feedback and device frame rates remain unverified. See [native UI](adapters/studio/NATIVE.md).

## Lifecycle, input and resources

All 70 [app and resource checks](tests/app) passed in sdkapptest. Nine cover lifecycle, frame timing, failure cleanup and reopening. Fifteen replay gestures and virtual controls. Eleven cover profiling, tracked memory, logging and clipped overlay drawing. Seventeen cover animation timing, easing, interpolation, springs and sprite indexing. Eighteen exercise cache lifetime, file reads, six image formats, sprite regions, blending and sound decoding. This probe writes and removes /data/sdkapptest.bin.

[Orbit](examples/orbit/main_linux.odin) also handled tap, drag, hold and double-tap in Preview. Switching apps produced a pause and resume. The displayed frame counter reached the requested 30 FPS in this session. Two-finger transforms were verified with synthetic slot events. Handset latency and frame rate remain unmeasured.

The animation host tests also sample all 31 core:math/ease curves and check duration overflow and alternating endpoints. See the [animation guide](violet/animation/README.md).

## Keyboard and Notes findings

All 40 [editing and notebook checks](tests/compat/native/editor.odin) passed in sdkcpui. Coverage includes grapheme movement and deletion, capacity and validation, numeric fields, masked rendering, selection, undo and redo, native touch typing, shift and symbol pages, repeat, focus changes, animation, synthetic hardware events and notebook round trips. The native probe reserves /data/sdkcpui.test.a and /data/sdkcpui.test.b for snapshots and removes them after the checks.

A separate Notes test instance restored a multiline note after process restart and confirmed deletion. No physical keyboard was tested. Copy and paste use app-owned memory. Read the [editing guide](adapters/studio/KEYBOARD.md) for limitations.

## Audio findings

All 27 playback checks passed. The [Odin probe](tests/audio/main_linux.odin) checks mixing, voice limits, fades, invalid inputs, seeking, looping and device writes with WAV, MP3, FLAC and Vorbis. The [raylib probe](tests/compat/raylib/main.odin) checks sound, Vorbis music and PCM streams. The [SDL probe](tests/compat/sdl3/main.odin) checks stream conversion and SDL3_mixer raw playback. These probes play short synthetic tones.

The device checks require successful writes containing nonzero samples. Preview logged unsupported syscall 121 during SDL audio thread startup. Both SDL output paths continued successfully. Speaker output, underruns and physical latency require separate testing. See the [audio guide](violet/audio/README.md).

## Async findings

All 34 [async checks](tests/async/main_linux.odin) passed in sdkasync. The separate [network probe](tests/network/main_linux.odin) also passed network.async_udp, which waits for a UDP datagram through the loop and verifies its bytes. The [async guide](violet/async/README.md) covers ownership, limits and shutdown.

| Failed operation | Tested alternative |
| --- | --- |
| pthread.explicit and thread.create | Inherited scheduling with Job and Pool, queued and running cancellation, completion draining and task reuse |
| linux.timerfd_create | Monotonic after and every timers, cancellation and skipped periods |
| nbio.init | Level-triggered epoll watches, interest changes, removal, deferred work and cross-thread wakeups |
| net.default_dns | System resolver through violet/net |

These operations cover common app needs. Code written against core:nbio requires adaptation. The filesystem findings below cover the remaining ten failures. No Odin patch is required.

## Filesystem findings

The same sdkfsprobe app runs [43 database checks](tests/fs/sqlite.odin) against sdkfsprobe.sql and private in-memory databases. All 36 SQLite checks and seven SQL Notes checks passed. Coverage includes typed values, streamed blobs, statement reuse, rollback, nested savepoints, migrations, JSON, FTS5, index maintenance, pagination, backup, restore, read-only reopening and integrity checks.

In a separate [two-process drill](tests/sql-recovery/main_linux.odin), an app exited with an open journal and 24 uncommitted updates. The next process recovered all 24 original rows and integrity_check returned ok. This covers process exit in Preview. Hardware power loss remains untested. Violet's runtime grants advisory locks unconditionally. Use a single owner thread and one connection per file across processes. The [SQLite guide](violet/sqlite/README.md) covers limitations and instructions.

All 43 [violet/fs checks](tests/fs/main_linux.odin) passed. Use [violet/fs](violet/fs/README.md) for app files and journals. The separate sdkfsprobe test app uses its own sdkfsprobe.test directory and checks directory traversal, bounded reads, large copies, temporary-file collisions, JSON and recovery after intentionally damaged test snapshots. Tally also restored saved counts in two fresh app processes.

The 4,096-byte cap in v.save belongs to the SDK helper. The [platform probe](tests/compat/platform.odin) wrote and read 4,096, 16,384, 65,536 and 70,000 bytes through POSIX descriptors and verified all 70,000 bytes through a second descriptor. This tests a live mount. It does not establish crash durability, a file size ceiling or a guaranteed quota.

In this Odin version, core/os/file_linux.odin opens a descriptor and calls _get_full_path. core/os/path_linux.odin looks up /proc/self/fd/<fd>. The probe could not read that link. core:os open reported Not_Exist even after the file had been created. **An error from a write helper can still leave a file behind.** Avoid using those helpers to replace important data.

The statx probe failed and os.stat reported Unsupported. Directory listing via os.read_all_directory_by_path also failed. os.exists, rename, remove, directory creation and removal worked. The high-level positional I/O checks inside the os.open success branch were unreachable, so only the POSIX versions have results. For app storage use v.save/v.load within their contract or violet/fs for streaming and snapshots. For direct descriptor access use core:sys/posix with violet/raw and an app-owned path. Check I/O errors and close descriptors.

## Reproduce the run

Start one Violet Agent Preview session, then run from the repository root.

```sh
./compat.sh
```

The suite builds and replaces Preview apps with the IDs sdkcompat, sdkfsprobe, sdkapptest, sdkaudiotest, sdkasync, sdkcpray, sdkcpsdl, sdkcpui, sdkcpcomp and odnetlab. The runner tries to uninstall each probe immediately after its run, including on failure or keyboard interrupt. Only one free app slot is needed. Logs and reports remain under `build/compatibility`. After a hard stop, run `scripts/python.sh scripts/run_compat.py --cleanup` with Preview running. Cleanup skips built-ins and unexpected titles. Reserve those IDs for tests. It leaves other apps installed. Allow internet access in Preview for sdkcompat and odnetlab when prompted. The suite uses example.com and echo.websocket.org, UDP loopback port 37913 and TCP loopback port 37914. The filesystem tests reserve /data/sdkcompat.{tmp,new,dir,io,mv} for scratch files. Probes print to runtime.log and exit on their own.

| Command | Coverage |
| --- | --- |
| `./test.sh` | SDK host tests, ABI checks, skills, ARM64 example and probe checks. No app launch. |
| `bash scripts/bridge.sh test` | Rust host tests for request validation, ownership and WebSocket queues. |
| `scripts/python.sh scripts/check_core.py` | Installed compiler inventory. Source scripts/environment.sh first if Odin is local to the SDK. |
| `scripts/python.sh scripts/run_compat.py` | Nine [Preview probes](tests/compat), including the [network suite](tests/network/main_linux.odin). Requires a running Preview. |

Run results live under build/compatibility. The runner finds each new process after installation, waits for exit, checks completion markers and writes runtime.tsv plus per-app build and probe logs. A successful run means the observed runtime statuses matched the baseline, including known failures. A missing result, improvement, regression, failed build or timeout needs investigation. Review differences before updating the checked-in baseline. Do not treat permission denial or an offline endpoint as an SDK regression without retesting.

## Compiler and vendor inventory

[Core inventory](tests/compat/core.tsv) records 259 zero exit codes from 276 independent `odin check` commands on directories containing Odin files. Build tags can exclude platform-specific files. A zero exit code does not establish that code linked or ran. The 17 rejected directories include ten instruction-generator tool directories, two examples, three deprecated or redirected packages, and the Darwin and FreeBSD syscall packages. The compiler inventory reports drift separately from the runtime comparison.

The tested vendor adapters were raylib 6.2.0, SDL 3.4.18 and SDL3_mixer 3.2.4. A separate link check using vendor:curl failed with an unresolved curl_version. The installed Odin tree has no vendor:sqlite package and the ARM64 sysroot has no SQLite library. Neither was runnable in Preview.

## Boundaries

This suite samples common app and game operations. It does not execute every Odin procedure or the complete upstream test tree. Real phone performance, GPU rendering, physical audio, camera, Bluetooth, sensors, consent workflows, persistence across reboot and paired Agent behavior need separate testing. The network group contains several assertions per reported result. The graphics checks exercise rendering without simulating user interaction.

## Rendering backend checks

The [2D adapter checks](adapters/graphics/README.md) include raylib and SDL3 cases. Preview rendered shapes, camera transforms, clips, text,
textures, updated pixels, alpha blending and SDL geometry. Both adapters
validated generated A610 commands for eligible geometry and fell back to
software on an explicit .Adreno request. The host mock checks submission
and failures. No physical GPU was used. Texture sampling remains on CPU.

### Fragment programs and addons

The raylib probe has 17 checks and the SDL3 probe has 18, including
15 additional checks across both. Preview covers GLSL fragment output,
uniform updates, offscreen textures, conditional discard, PNG decoding,
custom TrueType font metrics and pixels, and raylib collision checks.
The tiny v.ttf fixture contains an original V outline and space.
The software fragment path is verified in Preview. Mark A610 execution
and performance **pending phone testing**. Hardware custom shaders and
SDL_GPU are unimplemented. See [shader details](adapters/graphics/SHADERS.md).

## Clock and background work

December 24, 2026, Violet Agent Preview. These additional [timing checks](TIMING.md) are separate from the 639-check baseline. A normal Odin process froze after about 15 seconds behind Home. A wake-locked probe ran for 23 seconds. The ovtiming probe passed shared logic tests, manual renewal, diagnostics, cancellation, past-due scheduling, repeat recovery from storage and a 17-second background notice. Clock passed preset and duration changes, pause and resume, stopwatch laps, world times, paused and running process restarts, background completion and lock release. The final one-shot build posted successfully and froze after releasing the lock. The probe was uninstalled. A successful system reply establishes acceptance only. Long renewal intervals, real handset suspend, memory pressure and overnight delivery were not tested.

## Optical text alignment

The [Studio runtime checks](tests/studio/optical_linux.odin) passed in Preview with Theme and Night selected. Checks cover blank and multiline fallbacks, undersized frames, axis alignment, and visible pixels for numbers, a colon, accents, descenders and AM/PM. The check screen uses a fixed white background. Clock, Dispatch and Daymark were separately inspected with both system palettes. Physical phone rendering remains unverified.
