# Application services in Odin

Start with [project creation](PROJECTS.md). Run `./preview.sh postcard` for a complete [native example](examples/postcard/main_linux.odin). Tap Rotate or Mirror, change language, then Done. Reopen it to see the saved settings. Restore sample resets the image and transform. Save PNG writes the current preview to the app's private `sdkpost.png` and replaces the previous export. Nothing is uploaded. The Camera action requests access and reads a single frame.

Use the generated project's relative imports. For example, from a sibling of the SDK, import `prefs "../odin-violet/violet/preferences"`. These packages work with the core backend. Only Studio screens need the native backend.

See [Clock and background work](TIMING.md) for CPU locks, app-local reminders and countdown persistence.

## Permissions and manifests

Place manifest.txt next to violet.json or use [generated capabilities](PACKAGING.md#project-settings) in violet.json. See the [camera example](examples/postcard/manifest.txt). Declare only capabilities you use, and explain them in a `why:` line. The build includes the file automatically.

| Manifest name | Odin capability | Typical action |
| --- | --- | --- |
| camera | .Camera | Open viewfinder |
| mic | .Mic | Start recording |
| audio-out | .Audio_Out | Play sound |
| location | .Location | Locate me |
| bluetooth | .Bluetooth | Scan for accessories |
| llm | .LLM | Ask the paired Agent |
| net | .Net | Make a network request |
| jit, install-apps | .Jit, .Install_Apps | Specialized runtime requests subject to OS policy |

Use [permissions.validate](violet/permissions/permissions.odin) on manifest text with the capabilities your feature requires. The report includes missing flags, an issue, line and borrowed reason. Validation checks capability lists, duplicates and privileged declarations. It cannot grant access. Call `request_declared(report, .Camera)` or `request(.Camera)` after a deliberate user action. Treat errors separately. On Pending, schedule another check with app.request_frame. On Denied, offer a fallback. On Allowed, open the device and still handle open errors. A consent request may display trusted UI. Avoid asking at startup.

## Preferences

[preferences](violet/preferences/preferences.odin) serializes a settings value to JSON in two alternating journal slots. Use small, application-owned records and a single writer. An absent record returns defaults with generation zero. Corruption or an I/O error is reported separately. Reset writes defaults as a fresh generation. It does not erase the older slot. This is ordinary storage, unsuitable for secrets. The payload limit is 64 KiB.

```odin
Settings :: struct {
    dark: bool,
    scale: int,
}

toggle_theme :: proc() -> v.Error {
    value, _, err := prefs.load("myapp.settings", Settings{scale = 100})
    if err != .NONE {return err}
    value.dark = !value.dark
    return prefs.save("myapp.settings", value)
}
```

Use your own app ID in filenames. Pass an owned arena to load for settings with strings or arrays, and keep it alive while using the results. Use [SQLite](violet/sqlite/README.md) for searchable records.

## Camera and images

1. Allocate a reusable byte slice of camera.BUFFER_SIZE. Keep it alive through [camera.open](violet/camera/camera.odin), capture and close. Close on pause. Open only after consent.
2. `capture(&cam)` returns a borrowed frame valid until the next read. Retry EAGAIN later for torn or duplicate frames. Capture can block waiting for the device. For a continuous viewfinder use one worker owning the camera and pass completed pixel buffers to the drawing loop.
3. Use `convert(dst, frame)` for a previously captured frame or `preview(&cam, dst)` for read plus conversion. RAW8 and packed RAW10 use the upper eight bits per Bayer sample. The converter takes red, mean green and blue per 2×2 cell and scales to the target. It supports all four orders, grayscale and mirroring. This simple preview does not perform lens or white balance calibration.
4. [images](violet/images/images.odin) uses straight-alpha ARGB canvases. Use create or resize for owned canvases and free with the same allocator. Crop borrows a strided region. Transform takes separate source and destination storage, nearest-neighbor scaling, quarter turns and optional mirroring. Use encode for caller-owned PNG or QOI bytes, then delete the dynamic array. Save writes a file directly.
5. For repeated loads, init a Cache, acquire an embedded or file source and call image with its handle. Keep the handle pinned while using the canvas, then release. Trim on memory pressure and destroy at shutdown. See [asset ownership](violet/assets/README.md). Avoid decoding unbounded external data.

## Bluetooth LE

[bluetooth](violet/bluetooth/bluetooth.odin) owns a nonblocking client. Open once, call scan, then consume next with a reusable buffer of at least 2 KiB. On EAGAIN, wait for readability. Text fields in Event borrow that buffer. Copy addresses or UUIDs needed after the next read. Addresses include a public or random suffix such as `c4:11:22:33:44:55/r`.

Stop the scan before connecting. On Connected, discover the link. Collect Service, Characteristic and Descriptor events until Discovered. Read or write discovered handles and select Notify, Indicate or Off with subscribe. Use decode on the event's hex payload. Write accepts up to 512 bytes, subject to the negotiated link limits. A successful command write only queues the request. Check subsequent events, including Error and Disconnected. The system owns pairing and HID access.

For asynchronous input, call [watch](violet/bluetooth/watch_linux.odin) with your client, app loop and jobs.Callback. Drain next until EAGAIN in the callback, bounding work per frame. Handle failure and hangup. Use unwatch with the returned handle before closing the client. Cancel a pending connection or disconnect an established link on teardown. See [the event loop](violet/async/README.md).

## Foreground location, Wi-Fi and haptics

- [location](violet/location/location.odin) uses latitude and longitude in degrees. Poll a Tracker with monotonic elapsed time while focused. Check valid, state and simulated independently from the changed result. Pause on focus loss. Reset before retrying a denial after user action. Distance uses a spherical Earth in metres. Bearing returns initial degrees clockwise from north and a validity flag. min_movement filters small changes from the last accepted point. Test and real tracks stay separate. See [location access](API.md#location-and-motion).
- [wifi](violet/wifi/wifi.odin) reads connection metadata without changing the network. Pass a scratch buffer to read. Keep it alive for link, activity and last. Scan requests discovery. Call list later with scratch bytes and caller-owned Network slots. SSIDs are raw bytes, so sanitize them before display. Name borrows the record. Join, forget and leave belong to the system Wi-Fi app.
- [haptics](violet/haptics/haptics.odin) exposes immediate play plus Select, Confirm, Reject, Impact and Countdown patterns. Start a Player with a borrowed sequence and a monotonic timestamp. Each step's delay precedes its pulse. Call tick on the foreground loop, scheduling the returned nonnegative delay. Cancel on pause. Advance returns the next pulse without touching hardware. Treat built-in patterns as read-only.

## Paired Agent

[agent](violet/agent/agent.odin) wraps the framed model connection. It requires llm consent and a paired service. Never submit private data or photos without an explicit user action.

- Request takes a prompt, optional system instructions, JSON object schema, token limit and PNG, JPEG or packed RGB attachments. Zero omits the token limit. Use encode for an owned header and delete the returned bytes. Body frames are sent separately.
- On a worker, call ask with a response buffer up to 1 MiB and an optional progress callback. Alternatively, use begin and next to handle individual messages. Close the Session on early exit. I/O can block.
- Check the transport error, then the message kind. Done carries text, model and optional structured JSON. Error carries code and message. Keep borrowed fields only until destroy. Destroy each message on the owning allocator. Never treat returned text as authorization to perform actions.

## Verification

[Preview checks](tests/compat/native/application.odin) exercise parsers, device-independent behavior, Wi-Fi status, actual preference and image files, and local Agent framing. The example starts with generated camera data. Live camera capture, BLE peripherals, physical haptic feedback, real location fixes and paired Agent responses require separate device or service tests.
