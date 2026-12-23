# Pull to refresh

[Refresh_Control](refresh.odin) is an Odin control built on VioletOS Studio drawing and scrolling. Keep one control per independent request. It owns no resources. The caller owns the data, collection, request, cancellation and redraw loop. See [the dashboard](../../templates/dashboard/main_linux.odin) for a working example.

## Collection integration

Keep these variables alongside the screen's existing initialized Collection. Use elapsed monotonic time from the same origin throughout.

```odin
pull: ui.Refresh_Control
rows: ui.Collection

// In the event handler
now := time.tick_since(a.origin)
event, action := ui.refresh_collection(&pull, &rows, e, now)
if action == .Armed {v.haptic(.Tick)}
if event.kind == .Refresh {
    start_request(a)
}

// Once the request finishes, including immediate startup errors
ui.refresh_finish(&pull, time.tick_since(a.origin), success)
```

Use refresh_collection in place of collection_event. The returned event preserves selection. The control samples native overscroll and supplies both .Refresh and .Released for the same request. Start work once. The wrapper leaves the collection's legacy refresh_distance and refreshing state alone. Keep calling collection_tick for scrolling and long presses. Draw the indicator last so the list cannot paint over it.

```odin
now := time.tick_since(a.origin)
_, delay := ui.collection_tick(&rows)
if delay >= 0 {app.request_frame(a, delay)}
if wait := ui.refresh_tick(&pull, now); wait >= 0 {
    app.request_frame(a, wait)
}
ui.collection_draw(&rows, c, draw_row)
ui.refresh_draw(&pull, c, 180, rows.viewport.y, now)
```

The clock is shared across input, rendering and asynchronous completion on the UI thread. Schedule any required network polling separately. Draw coordinates are center x and top y in logical points. A negative tick delay means the control needs no timed frame.

## Behavior and configuration

- The default threshold is 48 displayed points after scroll resistance. Set pull.options.threshold for smaller views. The indicator fills from zero to one. Crossing the threshold emits .Armed once per crossing. Drag back before release to disarm.
- For custom surfaces call refresh_pull with positive displayed overscroll, a release flag and elapsed time. Send zero when the gesture returns to the start. Start work on .Released. A stationary screen can divide physical pixel travel by four to approximate the two-times display scale and resistance.
- refresh_begin supports manual retries. Its boolean result guards against duplicate starts. Set options.disabled during unrelated work. refresh_cancel settles an incomplete pull. Pair it with collection_cancel on pause. In-flight work remains active until refresh_finish or an explicit reset.
- Finish with success or failure to display confirmation for 600 ms and settle for 180 ms. Override options.hold and options.settle with positive durations. Set options.reduced_motion for a static loading indicator and immediate dismissal after the hold. Call refresh_reset when replacing a screen. It preserves options. Cancel or disregard stale requests separately.
- Pass Refresh_Style to refresh_draw for localized pull, release, busy, success and failure strings, width in points and background, ink, accent and fault colors. Zero colors follow the Studio palette. Allow space for translations. Haptics are opt-in via .Armed.

The [native Preview tests](../../tests/compat/native/refresh.odin) cover state transitions, frame deadlines, rendering, disabled controls, reduced motion, duplicate suppression, native scroll events and mid-list gestures.

## Spinner only

Pass `{spinner_only = true}` as the last argument to refresh_draw for a 24-point indicator with no plate, text or completion glyph. Center it horizontally at cx and reserve 24 points starting at top. The default labeled style is unchanged.

```odin
ui.refresh_draw(&pull, canvas, 180, 158, now, {spinner_only = true})
```

Dots fill on pull and rotate during loading unless reduced motion is enabled. Ink and track follow the active Studio palette. Leave accent zero for system colors, or set it explicitly. Keep calling refresh_tick through completion. Success and failure still advance the lifecycle silently, so report errors in the screen's status area. Reserve space while refreshing to keep the spinner clear of scrolling content.
