# violet/gesture

Use a zeroed Recognizer for single-touch events. For multiple fingers set
`multitouch = true` in app.Config and initialize the recognizer with
`mode = .Slots`. Each mode ignores the other event stream. This prevents a
primary touch from firing twice. The slots correspond to the 16 contacts in
violet.Touches. [Orbit](../../examples/orbit/main_linux.odin) shows the full
event and update loop.

```odin
import "core:time"
import g "../../violet/gesture"

touch := g.Recognizer{mode = .Slots}
started: time.Tick // Set to time.tick_now() in init.

// For each raw event, including lifecycle events
batch := g.feed(&touch, e, time.tick_since(started))
for i in 0 ..< batch.count {
    event := batch.events[i]
    // Act on event.kind.
}

// Also consume this result each frame or on the long-press deadline
held := g.tick(&touch, time.tick_since(started))
```

Use a consistent monotonic clock for feed and tick. In an on-demand app
schedule a frame after the hold delay on press. Feed returns a fixed-size
batch by value. Consume events in order. No heap allocations are required.

| Kind | Meaning |
| --- | --- |
| Tap, Double_Tap | First release emits Tap immediately. A nearby second tap emits Double_Tap instead of another Tap. |
| Long_Press | Fires once while held within slop. A later release does not tap. |
| Drag_Start, Drag, Drag_End | Start and movement can share a batch. Apply delta on Drag and Drag_End. Position and origin are in device pixels. |
| Swipe | Follows Drag_End if distance and average speed exceed thresholds. Direction is the dominant axis. Velocity is pixels per second. |
| Transform_Start, Transform, Transform_End | Two fingers. Position is the midpoint. Scale is the ratio to the initial span. Rotation is the signed angle in radians relative to the start. Save the original zoom and angle at the start. |
| Cancel | Interrupted gesture, focus loss or extra fingers. Discard transient state. |

After a transform the remaining finger cannot trigger a stray tap. A third
finger cancels the pair. Call reset to clear contacts and tap history without
changing settings. Copy g.DEFAULT before customizing settings. Defaults are
16 px drag slop, 60 px double-tap radius, 90 px and 480 px/s swipe thresholds,
500 ms hold and 320 ms each for a short tap and the double-tap window.

## Game controls

Set a Stick's center and radius in pixels, and dead_zone as a fraction of the
radius. Call stick_event with the same mode on every event. Its axis is
radially clamped to unit length and recenters on release. Use a Button with
pixel bounds and pass events to button_event for press and release edges.
Both capture a slot so separate fingers can hold a stick and button. Forward
focus changes even when no motion is active. Game code decides whether a
captured pointer also participates in general gestures.

[Preview checks](../../tests/app/resources.odin) replay precise slot events,
including rotation, pinch, extra contacts and cancellation. Test real
multi-finger feel on the handset.
