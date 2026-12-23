# Building app screens

Run `./preview.sh gallery` with the native backend. Components has ten Essentials sections and seven under More. [extras.odin](../../examples/gallery/extras.odin) combines the Odin controls with [navigation](NAVIGATION.md). [bands.odin](../../examples/gallery/bands.odin) runs the VioletOS compositor separately.

## Lists and grids

For an animated pull indicator and completion feedback see [Pull to refresh](REFRESH.md). The following example uses the basic event-only API.

Use a persistent [Collection](collection.odin) with one column for a list or several for a grid. Frame coordinates and row heights are logical points. Input remains in physical pixels.

```odin
items: ui.Collection
ui.collection_init(&items, {12, 140, 336, 500}, 10_000, 62, 1, 6)
defer ui.collection_destroy(&items)
items.refresh_distance = 43
```

Keep the state alive for the entire screen. Pass events to `collection_event`. Handle selection there and check `collection_tick` for long presses even when no new events arrive. Schedule the returned nonnegative delay using `app.request_frame`. On `.Context`, anchor a menu at `collection_cell` and cancel the active gesture. On `.Refresh`, set `refreshing` while fetching and clear it on completion. A zero refresh distance disables the gesture.

Use `collection_layout` after changing count or columns. `collection_jump` takes a zero-based item index. `collection_draw` calls your renderer for visible fixed-height cells and clips through reusable canvas storage. Use `collection_range` for custom rendering. Keep data in the app and avoid allocating a control per row.

## Controls and media

- [widgets.odin](widgets.odin) pairs navigation bars, tabs, toolbars and menus with hit tests. Use form sections and rows for grouped settings. Pass input to the topmost overlay first.
- Pair `picker_at` with `date_step`, `clock_step` or `option_step`. Dates account for leap years. The app owns the selected values.
- Use `loading` and `empty_state` while waiting for data. Keep toast strings alive until dismissal. Route `toast_event` before underlying buttons and schedule the delay from `toast_draw`. Clear the toast on departure.
- [viewer.odin](viewer.odin) borrows a source canvas. Enable multitouch for pinch gestures, pass events with elapsed time to `viewer_event`, and use `viewer_zoom` for buttons. Keep the source pixels alive until the viewer is finished.

## Native retained scrolling

Choose the [compositor](compositor.odin) for native scrolling over pixel layers. Use the ordinary app loop and Collection for screens that need the full navigation stack.

1. Start once per process after any previous app loop has released the display. Check the error and defer `compositor_stop(&s)`. The OS input reader stays with this process until exit. A second start returns EBUSY. Components exits on Done in this mode.
2. Paint fixed chrome from a packed display canvas. Add views with physical pixel rectangles. Keep fixed controls outside scrolling areas. Use `view_style` for indicator colour and edge fade.
3. Take a recycled layer or allocate with `layer_create`. Defer `layer_destroy` for error paths. Draw into the borrowed `layer_canvas`. A successful `set_layer` transfers ownership, invalidating that canvas. Never copy a live handle or keep its pixels after transfer.
4. Read only `compositor_next`. Handle closed, timeout, lifecycle and touch events. SCROLL and BAND share raw numbers with other input kinds. Keep slot input off here. On BAND use the view ID in the event code and `view_scroll` to paint a replacement around the visible region. Pass the band's absolute origin and the whole content's maximum scroll offset to `set_layer`, both in pixels. The example uses a 1,600-pixel buffer for 1,000 rows.

## Faceplate details

[Design](design.odin), [tokens](tokens.odin), [detail](detail.odin) and [system](system.odin) expose native helpers through the Rust bridge.

- Read look names and options into caller storage with `look_text`. Use `preview_palette` with temporary settings to sample colours safely. Use ramps, spring presets, notches and edge profiles for matching feedback. Destroy allocated state once.
- Draw marks and icon frames, custom strokes, polygon masks and synchronous distance fields. Keep callback data alive for the call. Use separate input and output buffers for glass strips. Feed the ring normalized levels from your app and advance it with elapsed time. Drawing a ring does not capture audio.
- Use [keyboard editing](KEYBOARD.md) for normal text fields. Inspect key hits in display pixels and control the tray on a focused keyboard. Tracker history begins at the third sample and filters stationary or closely spaced movements. Bound reads by your destination capacity.
- Treat look and preset writes, icon replacement, sound announcements, launching apps and Agent requests as explicit system actions. Confirm user intent before using them. Sending can submit a request immediately. System files and services may be restricted by the app manifest. The Preview suite avoids live writes and submissions. A successful drawing test says nothing about privileges. See [native limits](NATIVE.md#verification-and-limits) for UI tree publication.

For custom controls, `rubber_band` returns a signed displacement for a positive viewport extent. `fine_grid` refines bitmaps up to 16 columns wide into caller storage. Supply at least twice the input row count minus one. `tree_path` formats the system publication path into a caller buffer without writing a file. `on_phone` reports Violet’s device check. Test capabilities such as GPU availability separately.

## Compose screens

[layout.odin](layout.odin) operates on logical Frames and caller-provided slices. Measure labels with intrinsic. Inset the parent, then pass child frames into another stack to nest layouts. Fixed sizes shrink proportionally if necessary. A track's weight divides spare room. Cross size and alignment position a child on the other axis. Adaptive_grid chooses columns from available width and returns the required height. Flow wraps measured items to the next row. Use the reported heights for scrolling. RTL placement mirrors horizontal order.

```odin
actions: [2]ui.Frame
ui.stack({12, 436, 336, 58}, .Horizontal,
         {{weight = 1}, {weight = 1}}, actions[:], 8)
```

[rich.odin](rich.odin) parses headings, simple bullets, emphasis, inline code and links. Supply Span and Run storage, compare the required span count with capacity, then use rich_layout and rich_draw. Set frame height to zero to measure unrestricted height. A truncated result indicates insufficient space or storage. Keep source strings alive through hit testing with rich_link. Resolve links against app-owned actions. This is a Markdown subset without nested formatting, remote resources or HTML execution.

[forms.odin](forms.odin) contains three independent helpers.

- Catalog selects the exact locale, base language and fallback, then returns the key. Supply singular and plural text for the simple one/other rule. Set RTL on the layout calls for mirrored placement. Complex plural rules and bidirectional shaping require language-specific support.
- Validate checks required input, UTF-8, grapheme counts, basic email shape, numeric ranges or a custom predicate. Validate_form fills every field issue and returns the first failing index. Localize the message for that issue and focus the matching editor.
- Rebuild Access each frame with access_begin and stable IDs in reading order. Use access_add with logical bounds, a role and public label. Sensitive values are omitted. Exclude private content from labels too. Map Tab and reverse traversal to focus_step, draw focus_ring and activate the focused ID on Enter. access_tree exposes the recorded elements. save_tree writes an explicit app-private JSON snapshot. Installed apps cannot claim reserved tmp names through a manifest. This does not register a screen reader with the OS.

[presets.odin](presets.odin) adds timing presets for enter, exit, press, release, reorder and pulse. Call animate_frame with elapsed time and honor the user's reduced motion setting. For page transitions try the six styles in Components → Navigation. [Postcard](../../examples/postcard/main_linux.odin) combines stacks, localized rich text, semantic controls, keyboard activation and saved configuration.
