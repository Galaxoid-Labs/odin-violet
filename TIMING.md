# Timers, notifications and background work

Run `./preview.sh clock` to install [Clock](examples/clock/main_linux.odin) as `sdkclock`. The Timer tab has four presets, ten-second adjustments, pause, resume and reset. The stopwatch records splits and shows the last four. World uses the device city (UTC fallback) and five cities with [date and time](TEMPLATES.md) rules. Only the countdown persists. Use a new ID and matching storage prefix in your own app.

## Choose the smallest tool

| Need | Use |
| --- | --- |
| Update the screen | `app.request_frame` while visible |
| Run code after a delay | `jobs.after` on the existing app loop |
| Display a system notice immediately | `notes.post` |
| Post later from a running app | `notes.after` or `notes.at` |
| Track elapsed time across skipped frames | `timers.Stopwatch` or `timers.Timer` |
| Recover a countdown on launch | `timers.save` and `timers.load` |
| Keep the CPU awake for bounded user-initiated work | `bg.Guard` or `bg.Lease` |

**Delivery is best effort.** None of these APIs starts a stopped app or wakes a frozen process. The OS has no public persistent alarm scheduler in the checked source. Avoid promising a wake-up time, especially for overnight alarms or medical reminders.

## An in-process reminder

These imports match a generated project. Keep the loop and callback state at stable addresses on the owner thread. Cancel pending work before destroying the loop. This example runs after a minute if the app stays runnable.

```odin
import "core:time"
import v "vendor/odin-violet/violet"
import app "vendor/odin-violet/violet/app"
import bg "vendor/odin-violet/violet/background"
import notes "vendor/odin-violet/violet/notifications"

notice: notes.Pending

schedule :: proc(a: ^app.App) -> v.Error {
    return notes.after(&notice, &a.loop, time.Minute, "Take a break")
}
shutdown :: proc(a: ^app.App) {
    notes.cancel(&notice)
}
```

For a task that must continue behind Home, acquire a guard when the user starts it. Arrange cleanup on completion, cancellation, scheduling failure and shutdown. [Clock](examples/clock/main_linux.odin) uses a single callback to post immediately and release its guard at the deadline. It also checks the deadline on resume. Do not call a second loop runner inside app.run.

## Notifications

[notifications](violet/notifications) provides `post(text, overflow)` and `prepare(buf, text, overflow)`. The latter returns a string borrowed from the supplied buffer and a Violet error. Use a [MAX_BYTES]byte buffer. Invalid UTF-8 and blank input return .EINVAL. Controls become spaces. The default .Reject returns .EMSGSIZE over 80 Unicode code points. .Truncate keeps whole code points and can split a grapheme cluster. A small buffer returns .ENOBUFS.

`after` copies the text. `at` converts a wall deadline to a delay once and queues past deadlines for the next turn. Later clock corrections do not retarget it. Neither takes a lock. Reusing a pending slot returns .EBUSY. Use `cancel` before replacing it. After delivery, handle is zero, attempts increments and last_error contains the post result. Cancellation does not recall a posted notice. Use one Pending per outstanding reminder.

VioletOS supplies the app title, keeps eight notices across apps, and displays a count on the lock screen. Home owns the list. A successful post means acceptance by the OS. Visibility, sound and user acknowledgement are separate. Avoid sensitive text.

## Background execution

[background](violet/background) needs no extra capability. Use **one** shared lock per process. The OS associates it with the PID. Independent guards would release one another's lock.

- For scheduled renewal, call `bg.begin(&guard, &a.loop)` and check for .NONE. Inspect guard.result for the OS outcome. The guard renews every nine minutes while the loop can run. Call `bg.end(&guard)` when done. Keep the Guard in stable storage. Never copy an active guard.
- For manual ownership, use `acquire`, `maintain` periodically before expiry, `renew` explicitly and `release`. Check each Result. Handle .Busy, .Screen_Off, .Refused, .Transport and .Inactive. Use `remaining` only as an upper bound on the last successful lease. `report(buf)` returns borrowed system diagnostics.
- [Lifecycle](https://github.com/Immortal-Protocols/VioletOS/blob/0b23070/runtime/open/lifecycle.rs) normally gives five seconds of grace and ten more cached seconds. Memory pressure can freeze or terminate a lock holder. Saving only on shutdown loses state in that case.
- [Power policy](https://github.com/Immortal-Protocols/VioletOS/blob/0b23070/services/power/policy.rs) caps a lease at ten minutes. A new lock requires the screen on. Renewals while off have a thirty-minute ceiling. A CPU lock does not turn on the screen. On refusal, show the limitation and recheck deadlines when the user returns.

## Countdown and stopwatch

[timers](violet/timers) takes explicit nonnegative time.Duration samples. Use `now := time.tick_since(a.origin)` consistently. Sample once per operation. Avoid counting frames or accumulating callback delays.

```odin
import timers "vendor/odin-violet/violet/timers"

// Create once and retain between turns.
timer: timers.Timer
// In a start handler
// ok := timers.start(&timer, 25*time.Minute, now, true)
// In a callback
// periods := timers.poll(&timer, now)
```

`start` validates the interval and deadline before replacing state. `pause`, `resume`, `restart` and `cancel` control the countdown. Poll before pausing or saving. `remaining` and `progress` only observe. `poll` consumes each expiry once. Repeats keep their original phase and report missed periods together. Prefer one summary to flooding the eight-slot notification list. For a Stopwatch use `run`, `elapsed`, `lap` (split and total), `stop`, and `reset`. `format` writes hours, minutes and seconds with optional hundredths into caller storage.

`save(name, timer, now, time.now())` stores a versioned little-endian record. Use the app ID as prefix and at most 16 bytes total. `load(name, &timer, now, time.now())` returns missed periods and an error. Handle missing files on first launch. Save again after consuming missed periods. Paused time stays fixed. Running time uses the wall-clock difference across launches, so clock synchronization can affect recovery. Backward changes count as zero elapsed. For custom storage use `snapshot` and `restore`. A record cannot deliver an alert on its own.

## Verification

Run `./test.sh` for deterministic cases and ARM64 checks. For an unused `ovtiming` ID run `./preview.sh tests/timing ovtiming core`. It posts two test notices, writes ovtiming.test, returns Home and logs OVTIMING PASS after about 17 seconds. Remove the probe afterward. See [Preview results](COMPATIBILITY.md#clock-and-background-work).
