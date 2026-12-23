# violet/debug

Run `./preview.sh orbit` and tap the FPS or PAUSED label to toggle the
panel. [Orbit](../../examples/orbit/main_linux.odin) times drawing before
the panel and tracks allocations made through the asset store.

## Frame timing

Import `dbg "../../violet/debug"` from an SDK example and import
`"core:time"`. Keep the counters with your app state.

```odin
frames: dbg.Frames
draw_cost: dbg.Scope
messages: dbg.Log
```

Inside the draw callback, measure one frame per presentation.

```odin
dbg.record(&frames, a.clock.delta)
start := time.tick_now()
// Draw your scene here.
dbg.finish(&draw_cost, start)
dbg.overlay(a.display.canvas, &frames, 35*time.Millisecond, 50, 250,
            &draw_cost, nil, &messages)
```

The 620 × 210 pixel panel uses the SDK canvas and bitmap font. Green bars
meet the budget. Orange bars exceed it. Orbit uses 35 ms to allow a little
jitter at 30 FPS. The newest bar is on the right. Draw before presenting.
For other renderers use `dbg.stats(&frames, budget)` and draw your own labels.

- Frames keeps 120 positive intervals. FPS equals sample count divided by
  elapsed seconds. P95 uses nearest rank. A zero budget disables counting.
  The app clock can clamp stalls and include idle time in on-demand apps.
  Use consecutive monotonic ticks for raw intervals. Skip time in background.
- Scope measures elapsed time, including waits. It records calls, last,
  total and peak. Use `defer dbg.finish(&scope, time.tick_now())` at the
  start of a procedure. The overlay reports the most recent duration.
- Reset a counter with `frames = {}` or `draw_cost = {}`. Keep independent
  state per thread or synchronize access.

## Memory and logging

Initialize a core:mem Tracking_Allocator with mem.tracking_allocator_init,
pass mem.tracking_allocator(&tracker) to the subsystem under test and read
`usage := dbg.memory(&tracker)` between operations. Pass &usage as the
overlay's heap argument. Current and peak are bytes, allocations is cumulative.
Only allocations routed through that allocator count. Destroy the subsystem
before calling mem.tracking_allocator_destroy. Tracking has runtime overhead.

`dbg.log(&messages, .Info, "Level loaded")` copies up to 192 bytes, preserving
UTF-8 boundaries for valid input. Set messages.minimum to .Trace, .Info,
.Warn or .Error. Enable messages.echo to print accepted entries to stdout.
Keep secrets out of logs. `text, level, ok := dbg.recent(&messages, 0)`
borrows the newest entry until its slot is reused. Ages 0 through 31 are
available once full. The panel shows a short preview in the bitmap font.
