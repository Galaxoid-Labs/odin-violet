# Native VioletOS UI from Odin

Run `./preview.sh gallery` for **Components**, the interactive native widget gallery. The separate `sdkuitest` screen is a static rendering check and ignores taps. See [the gallery source](../../examples/gallery/main_linux.odin) and [additional screens](../../examples/gallery/pages.odin). Use the back arrow or swipe from the left edge to return to the previous page. Open **Navigation** to try [transitions and modal presentations](NAVIGATION.md). System cards takes over the event loop and Done exits the app.

Use the `native` backend and `import ui "../../adapters/studio"` from an SDK example. The bridge builds against the VioletOS source checkout. The installed app includes the linked Rust code, so rebuild after updating VioletOS.

## Choose an event loop

- [Retained list](../../examples/gallery/bands.odin) uses the native compositor. It owns the display and process input reader. See [retained scrolling](WIDGETS.md#native-retained-scrolling) before choosing this loop.
- [Water](../../examples/native/main_linux.odin) uses Odin's `app.run`. This is the path for custom layout, touch tracking, scrolling, editing and animation. Faceplate and Studio draw into the same packed 720 × 1600 canvas. Return from the draw callback to present.
- [Practice](../../examples/cards/main_linux.odin) uses Violet's `ui.run_ui`. The Rust app owns the display, event reader, header, Home handling, taps and redraw. Run `./preview.sh cards`. This loop works independently of `app.run` and its watch support.

```odin
main :: proc() {
    count := 0
    ui.run_ui("Counter", view, &count)
}

view :: proc(frame: ui.UI, state: rawptr) {
    n := cast(^int)state
    buf: [32]byte
    ui.card_stat(frame, "Total", fmt.bprintf(buf[:], "%d", n^))
    if ui.primary_button(frame, "Add") {n^ += 1}
}
```

Import `"core:fmt"` for the example. A tap can invoke the view twice. Mutate state inside button branches. A positive `tick_ms` enables timed redraws. `button_row` returns a zero-based index or −1. `canvas` passes the full canvas and a pixel rectangle to a synchronous callback. Draw inside that rectangle. Never retain a frame, canvas or pointer into it, or reenter the UI from a canvas callback. Keep the state alive throughout the loop.

## Faceplate in an Odin draw callback

```odin
ui.ground(c)
ui.title(c, "Settings", false)
rows := [2]ui.Row{
    {label = "Sound", trail = .Switch, progress = enabled ? 1 : 0},
    {label = "Advanced", caption = "Output options", trail = .Chevron},
}
edges: [3]f32
height := ui.list(c, 12, 140, 336, rows[:], edges = edges[:])
ui.note(c, "Changes apply immediately.", 12, 148 + height, 336)
```

Faceplate uses logical points. Convert event coordinates with `f32(e.y) / ui.SCALE`. Store edges between frames for hit testing. Check the horizontal bounds first, then use `ui.list_row_at(edges[:], y)`. A miss returns −1. The last edge is the bottom of the list. Supply at least one more edge than rows or omit the slice. Skip disabled rows in your input code. A switch uses progress 0…1, a check becomes selected at 0.5. Row icons and level glyphs resolve through the [static name table](lists.rs). Unknown names omit the glyph. Ordinary `ui.icon` accepts borrowed names directly.

| Source | Use |
| --- | --- |
| [Studio](studio.odin) | Fixed Studio colours, dimensions, labels, keys, places and edge fades |
| [Controls](controls.odin) | Current ground and box palettes, title and search headers, plates, windows, keys, switches, offers, animated marks and indicators |
| [Lists](lists.odin) | Row height, segments, level bars, notices, word wrapping and single-line fitting |
| [Motion](motion.odin) | Native scrollers, held and delayed presses, swipe rows, springs, back gestures, glides, notices, offer clocks, voice, edge, tape, orb and frosted glass |
| [Effects](effects.odin) | Press fades, key colours, dot figures, sound-reactive pictures, film timing, bounce curves and haptics |
| [Paper and Canvas](paper.odin) | Mask composition, embossed sprites, drawing primitives, contrast, press feedback |
| [Immediate UI](immediate.odin) | App loop, cards, status, spacers, custom drawing, buttons and button rows |
| [Semantics](semantics.odin) | UI tree snapshots and dot matrices |
| [Editing](KEYBOARD.md) | Keyboard, focus, editing and selection |

Use `palette(false)` for ground and `palette(true)` for boxes. Re-read after `refresh_look()` on focus. Studio's fixed tokens remain available. `fit_text` returns a string borrowing your buffer and the required byte count. A short buffer stays unchanged. Set `wrap = true` for newline-separated lines. Empty optional glyphs, actions, captions and values mean absent. `notice_frames` measures both logical rectangles. Convert them with `frame_rect` for touch handling. An absent action has zero width.

## State and time

Create state once per component. Handle names use the same prefix as their operations, such as `motion_create`, `motion_to`, `motion_step`, `motion_value` and `motion_destroy`. Every opaque handle has one owner. Copying a handle aliases that object. Keep calls on the UI thread, destroy it once and discard aliases. For example, use `s := ui.scroll_create(view_h, max(content_h-view_h, 0), false)` and `defer ui.scroll_destroy(s)` around your loop.

1. Pass logical y and the original event timestamp in microseconds to `scroll_down`, `scroll_moved` and `scroll_up`. Cancel on lost focus. Feed intermediate samples with `scroll_sample` when coalescing input.
2. Step the scroller on animation frames while moving. Subtract `scroll_shown(s)` from the layout origin. Handle clipping and schedule redraws in the app.
3. Pair with `held_down` and `held_step`. Cancel when scrolling takes over. A negative ID means no target. A flashing `held_lift` delays activation until `held_due` returns the ID. A swipe takes a pixel rectangle and raw event coordinates. Apply a committed row action when `swipe_advance` returns its index.
4. Use seconds for spring response, frame deltas and ring time. Use milliseconds for film time, offer time and deadlines ending in `_ms`. A negative wait means no pending deadline. Pass a positive response and precision to motion steps. Draw glass after its source content. A zero tint selects the default.

Paper, primitive drawing, raw `mark` and `mark_strokes` calls and `v.Rect` use device pixels. Higher-level `picture` and `application_picture` take logical points. Build masks within the display dimensions, add or cut shapes, then emboss once and reuse the sprite. Destroy mask and sprite independently. Dot matrices use logical placement and up to 32 columns, bit zero on the left.

## Feedback and animation

Use `key_down(tone, square)` on a new press for Violet’s standard key feedback. Call `haptic` for explicit tick, press, commit, success, warning or error signals. The OS can suppress repeated requests. Pass normalized audio levels to `voice_push`, `orb_push` or `live_push`. A live picture uses a `Live` handle and `picture` with a frame from `film_frame`. Stop updates on silence and when the app loses focus.

## Verification and limits

[Preview probes](../../tests/compat/native/faceplate.odin) exercise the native drawing and state APIs. The separate Practice example covers callbacks and tap-driven redraws. These checks sample geometry, state and pixels. They do not establish frame rate, tactile feedback or visual correctness across every theme on a phone.

`tree_json` writes into caller storage. Only include public UI metadata. `publish_tree` calls Violet’s own publisher and returns zero on success or an errno. Preview returned 2 (`ENOENT`) for `/tmp/.ui-tree-sdkcpui.json`. For diagnostics, save the serialized bytes under your own app ID with `violet/fs`. That private copy is separate from system publication.

See [app screens](WIDGETS.md) for the native compositor, appearance settings, Paper callbacks, artwork and effects. App-facing bindings do not grant shell privileges. Preview tests avoid changes to saved themes, icons and Agent requests.
