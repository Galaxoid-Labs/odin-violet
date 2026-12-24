// Owner-loop reminders only. Keep Pending at a stable address until cancellation or delivery.
package notifications
import v ".."
import jobs "../async"
import "core:time"

Pending :: struct {
	loop:       ^jobs.Loop,
	handle:     jobs.Handle,
	text:       [MAX_BYTES]byte,
	size:       int,
	attempts:   u64,
	last_error: v.Error,
}
@(private)
deliver :: proc(loop: ^jobs.Loop, e: jobs.Event, data: rawptr) {
	p := cast(^Pending)data
	if p.handle != e.handle {return}
	p.handle = 0
	p.loop = nil
	p.attempts += 1
	p.last_error = post(string(p.text[:p.size]))
}
// Schedule once. Copies text. No wake lock is taken automatically.
after :: proc(
	p: ^Pending,
	loop: ^jobs.Loop,
	delay: time.Duration,
	text: string,
	overflow := Overflow.Reject,
) -> v.Error {
	if p == nil || delay < 0 {return .EINVAL}
	if p.handle != 0 {return .EBUSY}
	clean := prepare(p.text[:], text, overflow) or_return
	h := jobs.after(loop, delay, deliver, rawptr(p)) or_return
	p.size = len(clean)
	p.handle = h
	p.loop = loop
	p.last_error = .NONE
	return .NONE
}
at :: proc(
	p: ^Pending,
	loop: ^jobs.Loop,
	deadline: time.Time,
	text: string,
	overflow := Overflow.Reject,
) -> v.Error {
	return after(p, loop, max(0, time.diff(time.now(), deadline)), text, overflow)
}
cancel :: proc(p: ^Pending) -> v.Error {
	if p == nil {return .EINVAL}
	if p.handle == 0 {return .NONE}
	err := jobs.remove(p.loop, p.handle)
	if err == .NONE || err == .ENOENT {p.handle = 0; p.loop = nil}
	return err
}
