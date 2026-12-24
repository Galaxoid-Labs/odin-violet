package timers
import v ".."
import "core:fmt"
import "core:mem"
import "core:time"

D :: time.Duration
State :: enum {
	Idle,
	Running,
	Paused,
	Finished,
}
Timer :: struct {
	state:                    State,
	duration, deadline, left: D,
	repeat:                   bool,
}
// Supply nonnegative monotonic samples from one epoch, e.g. time.tick_since(origin).
start :: proc(t: ^Timer, duration, now: D, repeat := false) -> bool {
	if duration <= 0 || now < 0 || duration > max(D) - now {return false}
	t^ = {.Running, duration, now + duration, 0, repeat}
	return true
}
remaining :: proc(t: Timer, now: D) -> D {
	if t.state == .Running {return max(t.deadline - max(now, 0), 0)}
	if t.state == .Paused {return t.left}
	return 0
}
progress :: proc(t: Timer, now: D) -> f64 {
	if t.duration <= 0 || t.state == .Idle {return 0}
	return clamp(1 - f64(remaining(t, now)) / f64(t.duration), 0, 1)
}
cancel :: proc(t: ^Timer) {t^ = {}}
restart :: proc(t: ^Timer, now: D) -> bool {return start(t, t.duration, now, t.repeat)}
pause :: proc(t: ^Timer, now: D) -> bool {
	if t.state != .Running ||
	   now < 0 ||
	   now >= t.deadline ||
	   t.deadline - now > t.duration {return false}
	t.left = t.deadline - now
	t.state = .Paused
	return true
}
resume :: proc(t: ^Timer, now: D) -> bool {
	if t.state != .Paused || now < 0 || t.left > max(D) - now {return false}
	t.deadline = now + t.left
	t.left = 0
	t.state = .Running
	return true
}
// Consume elapsed periods once, retaining phase without a burst of callbacks.
poll :: proc(t: ^Timer, now: D) -> i64 {
	if t.state != .Running || now < t.deadline {return 0}
	t.state = .Finished
	if !t.repeat {return 1}
	late := now - t.deadline
	wait := t.duration - late % t.duration
	if wait <= max(D) - now {t.deadline = now + wait; t.state = .Running}
	return 1 + i64(late / t.duration)
}

Stopwatch :: struct {
	running:                          bool,
	started, accumulated, last_split: D,
	laps:                             int,
}
run :: proc(w: ^Stopwatch, now: D) {
	if !w.running && now >= 0 {w.started = now; w.running = true}
}
elapsed :: proc(w: Stopwatch, now: D) -> D {
	if !w.running || now <= w.started {return w.accumulated}
	return w.accumulated + min(now - w.started, max(D) - w.accumulated)
}
stop :: proc(w: ^Stopwatch, now: D) -> D {
	w.accumulated = elapsed(w^, now)
	w.running = false
	return w.accumulated
}
lap :: proc(w: ^Stopwatch, now: D) -> (split, total: D) {
	total = elapsed(w^, now)
	if !w.running || total < w.last_split {return 0, total}
	split = total - w.last_split
	w.last_split = total
	w.laps += 1
	return
}
reset :: proc(w: ^Stopwatch) {w^ = {}}
format :: proc(buf: []byte, d: D, hundredths := false) -> string {
	n := i64(max(d, 0) / time.Millisecond)
	if hundredths {return fmt.bprintf(buf, "%02d:%02d:%02d.%02d", n / 3600000, n / 60000 % 60, n / 1000 % 60, n / 10 % 100)}
	return fmt.bprintf(buf, "%02d:%02d:%02d", n / 3600000, n / 60000 % 60, n / 1000 % 60)
}

// Stable record of state, interval, remaining time and wall-clock sample.
// Poll before saving. On restore, return the missed periods separately.
Record :: [6]i64le
MAGIC :: 0x4f565401
snapshot :: proc(t: Timer, now: D, wall: time.Time) -> Record {
	return {
		MAGIC,
		i64le(t.state),
		i64le(t.duration),
		i64le(remaining(t, now)),
		i64le(time.to_unix_nanoseconds(wall)),
		i64le(t.repeat),
	}
}
restore :: proc(t: ^Timer, r: Record, now: D, wall: time.Time) -> (missed: i64, ok: bool) {
	d, left, stamp := D(r[2]), D(r[3]), i64(r[4])
	if r[0] != MAGIC ||
	   r[1] < 0 ||
	   r[1] > 3 ||
	   r[5] < 0 ||
	   r[5] > 1 ||
	   now < 0 ||
	   stamp < 0 ||
	   d < 0 ||
	   left < 0 ||
	   left > d {return}
	tmp := Timer {
		state    = State(r[1]),
		duration = d,
		repeat   = r[5] == 1,
	}
	if (tmp.state == .Idle) != (d == 0) {return}
	switch tmp.state {
	case .Running:
		gap := D(max(time.to_unix_nanoseconds(wall), stamp) - stamp)
		if gap >= left {
			missed = 1
			if tmp.repeat {
				missed += i64((gap - left) / d)
				left = d - (gap - left) % d
			} else {tmp.state = .Finished; left = 0}
		} else {left -= gap}
		if left > max(D) - now {return 0, false}
		tmp.deadline = now + left
	case .Paused:
		if left == 0 {return}
		tmp.left = left
	case .Idle, .Finished:
		if left != 0 {return}
	}
	t^ = tmp
	return missed, true
}
save :: proc(name: string, t: Timer, now: D, wall: time.Time) -> v.Error {
	r := snapshot(t, now, wall)
	return v.save(name, mem.ptr_to_bytes(&r))
}
load :: proc(name: string, t: ^Timer, now: D, wall: time.Time) -> (i64, v.Error) {
	r: Record
	data, err := v.load(name, mem.ptr_to_bytes(&r))
	if err != .NONE {return 0, err}
	if len(data) != size_of(r) {return 0, .EINVAL}
	count, ok := restore(t, r, now, wall)
	return count, ok ? v.Error.NONE : v.Error.EINVAL
}
