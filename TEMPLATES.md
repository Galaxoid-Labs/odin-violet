# Native app templates

All starters pin the SDK under `vendor/odin-violet`. Use `./run.sh update-sdk` to stage an upgrade. See [SDK updates](PROJECTS.md#sdk-updates) for cloning, testing and the shared checkout option.

From an initialized SDK checkout, pick an unused ID and a new folder.

```sh
./violet.sh new ../glweather --template dashboard --title Weather
cd ../glweather
./run.sh preview
```

Use `./run.sh watch` for iterative changes. The generator copies the starter into your project, rewrites imports relative to the SDK, and supplies `APP_ID` and `APP_TITLE` in project.odin. Edit main_linux.odin in the new project. Keep those constants aligned with violet.json when renaming. Changing the ID also changes which files your app can access. Use `--id forecast` if your directory name is unsuitable. See [project commands](PROJECTS.md) and [release packaging](PACKAGING.md).

| Template | Try in Preview | First change |
| --- | --- | --- |
| [blank](templates/blank/main_linux.odin) | Expect just the background and home indicator. | Add a control in draw and an event callback to app.run. |
| [navigation](templates/navigation/main_linux.odin) | Open details, choose Options, save the walk, return and select Saved. | Replace the sample pages and sheet. Saved state lasts for this process. |
| [database](templates/database/main_linux.odin) | Enter a name and tap Add. Search, tap a result, edit and save. Page through more than four rows. | Append a migration to the SQLite schema and bind parameters to queries. Search uses SQLite lower(), with limited Unicode folding. |
| [network](templates/network/main_linux.odin) | Tap Fetch, allow network access and check for HTTP 200. Try Cancel during a request. | Replace the JSONPlaceholder URL, Todo schema, validator, cache key and permission explanation together. |
| [dashboard](templates/dashboard/main_linux.odin) | Switch metrics, tap readings, scroll the hourly list and pull down to refresh. | Replace the rotating local sample in reload with validated observations. |
| [settings](templates/settings/main_linux.odin) | Choose Español, toggle compact rows, then reset. | Add a typed preference, translations and a row. Verify vibration on a phone. |

All six use native Studio. Only network requests a capability (`net`). The existing `--backend` starters remain available. Combining a template with a non-native backend is an error.

## Turning the dashboard into a weather app

The dashboard uses [Refresh_Control](adapters/studio/REFRESH.md) on its chart and hourly list. It uses simulated readings and a one-minute refresh while active. No coordinates leave the app. Keep its views, take the asynchronous request lifecycle from network, and replace the sample arrays only after validating timestamps, units and lengths. For a remote city, use the provider's offset for each forecast instant or a matching city rule. The device zone describes the phone. Allow manual city selection before adding [location access](API.md#location-and-motion).

## Charts

Import [charts](violet/charts/charts.odin) using the relative SDK path in your generated project. Convert Studio points to canvas pixels once. Use the same rectangle and kind for drawing and hit testing.

```odin
values := []f64{-3, 1, 4, 2}
plot := ui.rect(24, 240, 312, 150)
style := charts.DEFAULT
style.kind = .Area
bounds, ok := charts.domain(values, true)
if ok {
    charts.draw(c, plot, values, bounds, style, 2)
}
```

- Choose .Line, .Bar or .Area. Copy DEFAULT to customize color, fill, grid, marker, stroke, radius, divisions and bar_fraction. Zero divisions hides the grid. Coordinates and widths are pixels. Rendering uses the CPU canvas.
- Use a shared Domain for comparable series. Include zero for bars and areas. Values outside the domain clamp to the plot. Non-finite samples break lines and are skipped by stats. Empty or entirely invalid series have no automatic domain. Check stats.count before using extrema.
- For a touch inside the plot, call `charts.index_at(plot, len(values), int(e.x), style.kind)`. An out-of-range x gives -1. Use point to place labels. More samples than horizontal pixels can share a pixel. Aggregate dense series before plotting.

## Cache and refresh

[cache](violet/cache/cache.odin) accepts bytes under an app-owned key. Give each format and account its own key. Keep a single writer. The underlying filesystem maintains two CRC-checked generations using .a and .b. This stores plaintext. Keep credentials out of the cache.

```odin
policy := cache.Policy{5 * time.Minute, 24 * time.Hour}
buf: [32768]byte
entry, err := cache.load(APP_ID + ".todo", buf[:], policy, time.now())
if err == .NONE && (entry.state == .Fresh || entry.state == .Stale) {
    decode(entry.data)
}
```

The returned slice borrows buf. Missing is a normal result. Fresh lasts for the first interval, then Stale lasts for the second. Expired and backward clock jumps yield no bytes. Recheck classify before displaying retained data. Call store with validated bytes and the save instant. Keep the same byte limit across reads and writes (default 4 MiB). A small destination returns ENOBUFS. remove clears both slots. Expiration alone leaves files on disk.

Refresh tracks monotonic deadlines. Use begin before starting work and finish on every terminal path, including immediate failure. Forced refresh still respects an in-flight operation. Schedule the next frame with app.request_frame. The network starter refreshes after five minutes, retries failures after one minute and retains eligible offline data. Cancel stops automatic requests for the current session. A valid saved entry enables refresh on subsequent launches. HTTP runs asynchronously while the app is active. Disk reads and writes are synchronous, so keep payloads small. See [networking](NETWORKING.md).

## Dates and times

Import [violet/datetime](violet/datetime/datetime.odin) as dt. Keep instants as core:time.Time. parse consumes an RFC 3339 timestamp with offset and returns UTC plus a success flag. format writes a string into caller storage (allow 64 bytes and consume before reuse), with second precision for .RFC3339. Other styles are .Clock24, .Clock12, .Date, .Weekday and .Short. Weekday names are English.

```odin
zone, configured := dt.device_zone()
if !configured {zone = dt.UTC}
text: [64]byte
label := dt.format(text[:], time.now(), zone, .Short)
```

Use local for numeric components including weekday (Sunday 0), offset minutes east of UTC and daylight status. offset_at resolves a given instant. fixed accepts minute offsets from -1439 to 1439. CITIES matches the 20 VioletOS time.city presets and their recurring rules, with San Francisco as device fallback. Use modern dates within the Odin time range. Historical time-zone changes require separate data. Check network_age before relying on wall time. An unsynchronized clock can reflect the image build time plus uptime. Use monotonic ticks for delays.

## Verification

Run `./test.sh` to generate and ARM64-check each starter. The [native Preview checks](tests/compat/native/utilities.odin) exercise plotting, disk snapshots, expiry, refresh scheduling and local time. See [compatibility](COMPATIBILITY.md) for results.
