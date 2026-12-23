# violet/animation

Caller-owned animation state for Violet apps and games. Time is an Odin
`time.Duration`. No background task, hidden clock or heap allocation is
required. [Orbit](../../examples/orbit/main_linux.odin) shows a planet
crossfade, a spring-driven indicator and repeating star highlights.

## A transition in an on-demand app

```odin
package main

import "core:time"
import anim "../../violet/animation"
import app "../../violet/app"
import v "../../violet"

fade := anim.Player{clip = {duration = 420*time.Millisecond, curve = .Cubic_Out}}
fresh := true

main :: proc() {
    app.run({
        mode = .On_Demand,
        event = proc(a: ^app.App, e: v.Event) {
            if e.kind == .Touch_Down {anim.restart(&fade); fresh = true}
        },
        draw = proc(a: ^app.App) {
            s := anim.advance(&fade, fresh ? 0 : a.clock.delta)
            fresh = false
            c := a.display.canvas
            v.clear_screen(c, anim.color(0xff101026, 0xff302855, s.value))
            pos := anim.mix([2]f32{90, 800}, [2]f32{630, 800}, s.value)
            v.circle(c, int(pos.x), int(pos.y), 54, 0xff91eadb)
            if !s.done {app.request_frame(a, 16*time.Millisecond)}
        },
    })
}
```

For ongoing animation use the dt passed to app.update. Advance once per
update, keep the sampled value and draw it in app.draw. The app loop resets
delta on resume. For on-demand UI, the delta can include idle time before
the input that starts a transition. Sample at zero on the first draw after
restarting a player if that initial pose matters.

## Playback

- Clip.duration is the time for one leg. delay runs once. repeat counts
  additional legs. Use FOREVER for indefinite playback. A zero or negative
  duration completes immediately after the delay.
- reverse starts at the far endpoint. ping_pong changes direction each leg.
  Use repeat = 1 with ping_pong = true for one round trip.
- sample(clip, at) is stateless. advance(&player, dt) accumulates positive
  time. Set player.paused to freeze it. seek changes elapsed time even while
  paused. restart rewinds and unpauses. length includes the delay and
  returns the largest representable duration for an infinite clip.
- Sample.started becomes true after the delay. Sample.done stays true once
  the last leg ends. leg is zero-based. At a nonfinal boundary the next leg
  starts immediately. Large time steps skip directly to the correct leg.
- progress is directed linear progress from 0 to 1 or 1 to 0. value is the
  corresponding eased result. Curve names come from Odin's core:math/ease,
  including .Linear, .Sine_In_Out, .Back_Out, .Elastic_Out and .Bounce_Out.
  Overshooting curves can produce values outside the unit interval.
- mix interpolates f32 or fixed-size f32 vectors without clamping. color
  clamps the factor and blends each channel of a 0xAARRGGBB color separately.
  sprite_frame(sample, count) maps linear progress to a zero-based frame
  index, including the final frame. It returns -1 for nonpositive counts.
  Pass valid indices to assets.tile for spritesheet playback.

## Sequences and parallel tracks

```odin
timeline: anim.Timeline
slide := anim.sequence(&timeline, {duration = 300*time.Millisecond, curve = .Cubic_Out})
fade := anim.parallel(&timeline, {duration = 180*time.Millisecond})
fresh := true
pulse := anim.sequence(&timeline, {duration = 90*time.Millisecond, repeat = 1, ping_pong = true})
```

Keep the returned tracks. Evaluate each with the same elapsed duration,
for example `anim.evaluate(slide, elapsed).value`. Parallel tracks begin at
the most recent sequence start. The next sequence waits for the longest
track in the group. In this example the pulse starts at 300 ms and the
timeline ends at 480 ms. Put indefinite loops in separate timelines.

## Springs

```odin
indicator: anim.Spring
x := anim.spring(&indicator, target_x, dt, frequency = 3, ratio = 0.75)
```

The spring retains value and velocity as the target changes. Frequency is
in cycles per second. Damping ratios below one allow overshoot, one is
critically damped and larger ratios settle more slowly. The closed-form
solution assumes a constant target over each step. Nonpositive dt or
frequency and negative damping leave the spring unchanged.

Run `./test.sh` for the host curve and boundary tests. Use
`./preview.sh tests/app sdkapptest core` for the [Preview checks](../../tests/app/animation.odin).
