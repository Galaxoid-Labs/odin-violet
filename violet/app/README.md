# violet/app

An optional owner-thread event loop for Violet apps and games. For a complete
game loop see [Orbit](../../examples/orbit/main_linux.odin). For an idle UI
see [Water](../../examples/native/main_linux.odin). Low-level display and
event APIs remain available for custom loops and diagnostics.

## Minimal on-demand app

```odin
package main

import "core:fmt"
import app "../../violet/app"
import v "../../violet"

State :: struct {x, y: int}

main :: proc() {
    state := State{360, 800}
    err := app.run({
        mode = .On_Demand,
        event = proc(a: ^app.App, e: v.Event) {
            if e.kind == .Touch_Down {
                s := cast(^State)a.data
                s.x, s.y = int(e.x), int(e.y)
            }
        },
        draw = proc(a: ^app.App) {
            s := cast(^State)a.data
            v.clear_screen(a.display.canvas, 0xff16142d)
            v.circle(a.display.canvas, s.x, s.y, 48, 0xff80edc2)
        },
    }, rawptr(&state))
    if err != .NONE {fmt.println("App stopped", err)}
}
```

## Lifecycle

- run opens the display and event descriptor, prepares a violet/async Loop,
  registers input, optionally enables multitouch and calls init. Only draw is
  required. Return .NONE from init on success. On an init error, unwind any
  partial app initialization there. The framework closes its own resources.
- Store persistent state in caller-owned data, globals or a long-lived
  allocator. The App pointer, loop and display are borrowed until run returns.
  Keep callbacks short. The default Odin temporary allocator rewinds to a
  checkpoint after each loop turn, including turns without a draw. A custom
  temporary allocator needs its own lifetime policy.
- event receives raw events including lifecycle events. pause and resume run
  once per focus transition before event. Reset held inputs and pause audio
  on focus loss. Simulation and presentation stop until focus returns.
  Resume resets the delta and fixed-step remainder. Timers may still dispatch
  if VioletOS allows the process to run. Save on pause as a frozen process
  cannot rely on receiving a later quit.
- low_memory is a good place to trim unpinned assets. Call quit(a) or
  quit(a, err) to end the loop. A system Quit also ends it. Following a
  successful init, shutdown runs once while the display and loop are valid,
  including after presentation failures. Stop producers, join jobs and remove
  borrowed watches before releasing their descriptors.
- A custom present callback replaces v.show and returns a v.Error. The
  [SDL example](../../examples/tiles/main.odin) flushes its renderer there.
  Avoid presenting a second time inside draw.

## Timing

| Config field | Behavior |
| --- | --- |
| mode | Continuous by default. On_Demand draws on startup, input, focus gain or a frame request. |
| fps | Continuous target, default 60. Accepts 1–1000. Deadlines use monotonic time and skip missed presentation slots. |
| vsync | Ask v.show to wait for presentation. The driver determines the actual timing. |
| fixed_step | Zero calls update once per frame with a variable time.Duration. A positive step runs zero or more simulation updates before each draw. |
| max_delta | Clamp long gaps. Defaults to 250 ms. The first update after startup or resume has zero delta in variable mode. |
| max_steps | Maximum fixed updates per draw, default 5. Excess whole steps count as dropped. |
| multitouch | Request Violet slot events. Use .Slots in the gesture package. |

a.clock tracks successful presentations, update count, clamped delta and
elapsed time, dropped steps, interpolation alpha and sampled FPS. Use wall
or monotonic time for deadlines that must include idle time.

Use `app.request_frame(a, delay)` to schedule an on-demand repaint. The
earliest request wins. Delay defaults to zero. [Notes](../../examples/notes/main_linux.odin)
uses this for keyboard repeats and delayed saves. Attach timers, completions
and socket watches to `&a.loop`. The framework owns dispatch and reserves one
source for input. From worker threads post a callback with jobs.post, then
request a frame or quit inside that callback. Never drive the same loop
recursively. Callbacks operate on the app thread.
