# Accelerometer and motion controls

Run `./preview.sh sensors` from the SDK root. [Motion Lab](../../examples/sensors/main_linux.odin) reads VioletOS in Device mode. When no sample is available at launch it selects Simulate. Drag on the dial, tap Center, then move again. Try Simulate shake and Reset. The simulator feeds the same filter and gesture detector as live input.

## Add tilt controls

From an example two levels below the SDK root, keep one Motion per input stream. In a generated project, follow its existing relative path to violet.

```odin
import s "../../violet/sensors"
import "core:time"

motion: s.Motion
origin: time.Tick
stick: [2]f64
shakes: int

start_motion :: proc() {
    origin = time.tick_now()
    s.reset(&motion)
}

poll_motion :: proc() {
    sample, err := s.read()
    now := time.tick_since(origin)
    if err != .NONE || sample.status != .Ready {
        s.reset(&motion, keep_neutral = true)
        stick = {}
        return
    }
    events := s.update(&motion, sample, now)
    if s.stale(&motion, now) {
        stick = {}
        return
    }
    if events.shake {shakes += 1}
    stick = s.steering(&motion)
}
```

Call start_motion once, then poll_motion on a foreground timer. Motion Lab targets 40 ms between live reads and backs off to 500 ms when offline. These are polling choices, not a hardware rate guarantee. Stop on pause. Reset on resume or when changing sources. Offer touch controls if data is absent or stale. Apply the stick to movement with the game's frame delta.

## Reading the device

[read](accel.odin) sends `power accel` through Violet's system device. The package uses fixed storage and requires no native graphics bridge. A transport error returns a nonzero errno. A successful transaction can still return a non-ready status.

| Status | Meaning |
| --- | --- |
| Ready | A board sample is available. Check sequence for freshness. |
| Offline, Unavailable | No sensor service response or no sample initialized |
| Denied, Malformed | Runtime error reply or invalid wire format |
| Unprobed, Fault, No_Firmware, Absent, Read_Error | Native board state |
| Unknown_State | Unrecognized board state preserved in sample.state |

`parse` accepts a recorded reply, including the trailing newline. Sample carries the chip family, chip ID, state code, sequence and three signed axes. Unknown chips are preserved as .Unknown. Raw units are µm/s² in the phone frame. Use `acceleration(sample)` for m/s² or `in_g(sample)` for multiples of standard gravity (9.80665 m/s²). Only use axes for .Ready.

## Processing samples

[Motion](motion.odin) takes a monotonic elapsed time in time.Duration. Use the same origin throughout a stream. update ignores identical sequence numbers, accepts counter wrap and resets on non-ready samples. A repeated sample does not advance the timestamp. Check stale even when updated is false. Use `feed(&motion, {0, 0, 1}, sequence, now)` for replay or simulated data in g. Change sequence for every sample. Negative or regressing times and nonfinite or implausible vectors over 400 g are rejected.

- `gravity` is a time-smoothed estimate in g. `linear` is the residual. Sustained acceleration can bias both. `length` gives vector magnitude.
- `tilt(motion.gravity)` returns X and Y elevation in degrees and a validity flag. A zero vector has no tilt. The assumed convention is +X toward the right edge, +Y toward the top and +Z out of the screen. At rest, positive Z indicates face up. Confirm the signs on hardware.
- `orientation` classifies portrait, inverted, either side down and either face up or down. Ambiguous poses can be Unknown. The previous orientation provides hysteresis. Watch events.orientation_changed for transitions.
- `calibrate(&motion)` sets the present pose as neutral for steering only. Call it while still with a fresh sample. `steering` returns a radial dead zone and a unit-disk result, positive right and down. Reset clears calibration unless keep_neutral is true.
- `events.shake` fires once for opposing linear impulses within a window. The cooldown suppresses repeats. A single impact is insufficient. Sample continuously during a gesture.

Copy `cfg := s.DEFAULT` and pass cfg as the final argument to update or feed and steering. The smoothing time constant is 120 ms. Zero disables filtering and leaves no residual for shake detection. A gap over one second starts a new filter. Orientation uses a 0.75 threshold and 0.10 hysteresis on normalized axes. The steering dead zone is 0.04 g. Shake defaults are 1.2 g, 350 ms between impulses and 600 ms cooldown. Set shake_g to zero to disable. Use nonnegative durations.

## Scope and testing

Preview returned Offline. The [24 Preview checks](../../tests/compat/native/sensors.odin) use that query plus deterministic input. [Host tests](sensors_test.odin) cover board states, numeric limits, malformed replies, filter cadence and custom settings. Run `./test.sh` for local checks.

On a phone, verify sequence progression, stationary magnitude near 1 g, all six poses, recentering, shake sensitivity and pause/resume. The current OS interface provides acceleration. It exposes no angular velocity, yaw or compass heading here. For foreground location see [get_location](../../API.md#location-and-motion).
