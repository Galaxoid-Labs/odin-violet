// One CPU lock per process. Share the lease on the owner thread.
package background
import v ".."
import "core:strings"
import "core:time"
LEASE :: 10 * time.Minute
SCREEN_OFF_LIMIT :: 30 * time.Minute
RENEW_AFTER :: 9 * time.Minute
Lease :: struct {
	held:     bool,
	acquired: time.Tick,
}
Result :: enum {
	OK,
	Busy,
	Screen_Off,
	Refused,
	Transport,
	Inactive,
}
classify :: proc(reply: string) -> Result {
	switch strings.trim_space(reply) {
	case "ok":
		return .OK
	case "error busy":
		return .Busy
	case "error screen-off":
		return .Screen_Off
	}
	return .Refused
}
// The OS may shorten a renewal. This is an upper bound, never a guarantee.
remaining :: proc(l: Lease) -> time.Duration {
	if !l.held {return 0}
	return max(LEASE - time.tick_since(l.acquired), 0)
}
@(private)
request :: proc(l: ^Lease, on: bool) -> Result {
	buf: [128]byte
	started := time.tick_now()
	reply, err := v.sys(on ? "wakelock 1" : "wakelock 0", buf[:])
	if err != .NONE {return .Transport}
	result := classify(reply)
	if result == .OK && on {l^ = {true, started}} else if result == .OK || on {l^ = {}}
	return result
}
acquire :: proc(l: ^Lease) -> Result {return request(l, true)}
release :: proc(l: ^Lease) -> Result {
	if !l.held {return .OK}
	return request(l, false)
}
renew :: proc(l: ^Lease) -> Result {
	if !l.held {return .Inactive}
	return request(l, true)
}
maintain :: proc(l: ^Lease) -> Result {
	if !l.held {return .Inactive}
	if time.tick_since(l.acquired) < RENEW_AFTER {return .OK}
	return renew(l)
}
// Raw system diagnostics, borrowed from buf.
report :: proc(buf: []byte) -> (string, v.Error) {return v.sys("wakelocks", buf)}
