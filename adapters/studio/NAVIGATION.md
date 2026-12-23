# Navigation and presentations

From the SDK root, run `./preview.sh gallery` and open **Navigation**. Try pushing Details twice and swiping back from the left edge. Drag the sheet down by its handle, or open Review changes and cancel to reveal the underlying sheet again. Save dismisses both layers. The example keeps this state in memory.

[Odin API](navigation.odin) · [Compositor](navigation.rs) · [Components screens](../../examples/gallery/navigation.odin) · [Runtime tests](../../tests/compat/native/navigation.odin)

## A two-page app

This example assumes a folder under `examples/` and the native backend.

```odin
package main

import ui "../../adapters/studio"
import v "../../violet"
import app "../../violet/app"

Page :: enum {Home, Details}
nav: ui.Navigation(Page)
button: v.Button

main :: proc() {
    ui.nav_init(&nav, .Home)
    defer ui.nav_destroy(&nav)
    button.bounds = ui.rect(12, 250, 336, 60)
    app.run({mode = .On_Demand, event = input, draw = draw})
}

input :: proc(a: ^app.App, e: v.Event) {
    if ui.nav_event(&nav, e) {
        button.held = false
        return
    }
    if v.button_event(&button, e) {
        if ui.current(&nav) == .Home {
            ui.push(&nav, .Details)
        } else {
            ui.navigate_back(&nav)
        }
    }
}

draw :: proc(a: ^app.App) {
    ui.nav_draw(&nav, a.display.canvas, screen)
    if delay := ui.nav_delay(&nav); delay >= 0 {
        app.request_frame(a, delay)
    }
}

screen :: proc(c: v.Canvas, d: ui.Destination(Page), data: rawptr) {
    home := d.route == .Home
    ui.ground(c)
    ui.title(c, home ? "Home" : "Details", false)
    ui.action_key(c, 12, 250, 336, 60, home ? "Open" : "Back", "", .Strong, button.held)
}
```

## Stack and events

- Initialize one owned `Navigation(T)` with a long-lived allocator. Route values are copied. Keep referenced data valid. Use an enum or a comparable record carrying an item ID. Never copy initialized navigation state. Destroy once after the loop.
- `push` opens a page. `pop` closes one. `pop_to` finds the nearest matching earlier route. `pop_to_root` preserves the first page. `replace_page` swaps the current page after a transition. The default push slides, the default replacement fades. You can select `.Slide`, `.Rise`, `.Fade`, `.Wipe`, `.Zoom`, `.Drop` or `.Instant`.
- Stack operations return false for invalid destinations, the root back boundary, conflicting movement or capacity exhaustion. There are 32 slots including the root, presented layers and any incoming replacement. Dismiss presentations before pushing another full page.
- `current` returns the route of the frontmost layer. `nav_top` also gives its type and resting bounds. During a pop the departing route stays on top until the transition finishes. `navigate_back` respects modal locks. Explicit `dismiss` and `dismiss_all` let an app confirm a decision.
- Send events to `nav_event` before controls. On true, clear held/drag state and skip normal input. Edge touches initially reach controls until navigation claims the gesture. Disable that gesture with `disable_back_gesture` for a conflicting interaction. Call `nav_cancel` on pause if focus events are handled separately. It rolls back a live drag and finishes committed navigation.
- `nav_draw` advances motion and invokes the renderer back to front. Always draw a complete page into the **supplied** canvas, including the background. Use the callback destination, since multiple routes may draw in one frame. Draw only the contents of panels, relative to `d.bounds` in logical points. Do not mutate the stack from the renderer. Keep hit regions only for the frontmost layer.
- For on-demand loops, request another frame using `nav_delay` after drawing. Negative means idle. Request a frame yourself for changes initiated outside the event loop. Set `reduce_motion` to skip automatic animation. `nav_finish` settles immediately. For custom rendering, `nav_step` advances the clock without drawing.

## Presentations

| Call | Behavior |
| --- | --- |
| `ui.present(&nav, .Options, .Sheet, 310)` | Bottom sheet with a 40-point drag region. Pull down to dismiss. |
| `ui.present(&nav, .Confirm, .Dialog, 200, locked = true)` | Centered confirmation over a dimmed backdrop. Require explicit action. |
| `ui.present(&nav, .Saved, .Overlay, 86, duration = 2*time.Second)` | Top banner without dimming. Its timer starts after entry. |
| `ui.popover(&nav, .Menu, anchor, 240, 136)` | Anchored menu. Supply a logical `ui.Frame`. The menu flips above the anchor when space runs out below. |

Choose your own route names and import `core:time` for timeouts. A zero duration keeps a presentation open. Returning to a timed layer restarts its timer. All presentations capture outside touches. An unlocked one dismisses on a tap outside. A locked one consumes the tap. Use heights of 64–700 points, or 44–700 for menus. Menu widths range from 64–336 points. Content layout, validation, keyboard focus and action results belong to the app.

## Where the behavior comes from

VioletOS exposes shared motion, gesture and drawing primitives. Its system apps compose screens themselves. This package implements the route stack and presentation policies in Odin. It calls Faceplate Glide, Tracker, back-release prediction, edge size, slop, native Shade, push parallax, dismissal thresholds and system ask dimming. The horizontal compositor follows VioletOS Missions. Rise, crossfade, panel layout and scheduling are SDK conveniences.

The compositor operates on packed 720 × 1600 CPU canvases. It lazily allocates one reusable 4,608,000-byte scratch buffer for page transitions and popover fades. The app controls its own display through `app.run`. Violet’s independent `run_ui` loop, application switching, system permission prompts and shell gestures remain outside the stack. Preview checks cover app navigation. Physical-device timing and gesture feel still need handset testing.
