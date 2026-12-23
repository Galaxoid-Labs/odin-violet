// One writer per key. Reads borrow caller storage. Times are UTC instants.
package cache
import fs "../fs"
import "core:encoding/endian"
import "core:time"

Policy :: struct {
	fresh_for, stale_for: time.Duration,
}
State :: enum {
	Missing,
	Fresh,
	Stale,
	Expired,
}
Entry :: struct {
	state:      State,
	data:       []byte,
	saved:      time.Time,
	age:        time.Duration,
	generation: u64,
}

classify :: proc(saved, now: time.Time, p: Policy) -> (State, time.Duration) {
	a, b := time.time_to_unix_nano(saved), time.time_to_unix_nano(now)
	if b < a ||
	   p.fresh_for < 0 ||
	   p.stale_for < 0 ||
	   u64(b) - u64(a) > u64(max(i64)) {return .Expired, 0}
	age := time.Duration(b - a)
	if age < p.fresh_for {return .Fresh, age}
	if age - p.fresh_for < p.stale_for {return .Stale, age}
	return .Expired, age
}
store :: proc(key: string, data: []byte, now: time.Time, limit := fs.DEFAULT_LIMIT) -> fs.Error {
	if limit < 0 || limit > max(int) - 32 {return .EINVAL}
	if len(data) > limit {return .EFBIG}
	buf, err := make([]byte, len(data) + 12)
	if err != nil {return .ENOMEM}
	defer delete(buf)
	copy(buf, "OVC1")
	endian.unchecked_put_u64le(buf[4:], u64(time.time_to_unix_nano(now)))
	copy(buf[12:], data)
	return fs.save_snapshot(key, buf, limit + 12)
}
load :: proc(
	key: string,
	dst: []byte,
	p: Policy,
	now: time.Time,
	limit := fs.DEFAULT_LIMIT,
) -> (
	entry: Entry,
	err: fs.Error,
) {
	if limit < 0 ||
	   limit > max(int) - 32 ||
	   p.fresh_for < 0 ||
	   p.stale_for < 0 {return {}, .EINVAL}
	buf, ae := make([]byte, min(limit, len(dst)) + 12)
	if ae != nil {return {}, .ENOMEM}
	defer delete(buf)
	data, gen, e := fs.load_snapshot(key, buf, limit + 12)
	if e == .ENOENT {return {}, .NONE}
	if e != .NONE {return {}, e}
	if len(data) < 12 || string(data[:4]) != "OVC1" {return {}, .EIO}
	entry.saved = time.unix(0, i64(endian.unchecked_get_u64le(data[4:])))
	entry.generation = gen
	entry.state, entry.age = classify(entry.saved, now, p)
	if entry.state != .Expired {entry.data = dst[:copy(dst, data[12:])]}
	return entry, .NONE
}
remove :: fs.remove_snapshot

// Call begin before dispatch and finish on every completion, including errors.
Refresh :: struct {
	interval, retry, next: time.Duration,
	busy:                  bool,
}
due :: proc(r: Refresh, elapsed: time.Duration) -> bool {return !r.busy && elapsed >= r.next}
begin :: proc(r: ^Refresh, elapsed: time.Duration, force := false) -> bool {
	if r.busy || (!force && !due(r^, elapsed)) {return false}
	r.busy = true
	return true
}
finish :: proc(r: ^Refresh, elapsed: time.Duration, success: bool) {
	r.busy = false
	delay := success ? r.interval : r.retry
	r.next = max(elapsed, 0) + clamp(delay, 0, max(time.Duration) - max(elapsed, 0))
}
