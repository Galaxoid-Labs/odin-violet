package background
import v ".."
import jobs "../async"

// A managed lease for one active task. Keep the object stable until end.
Guard :: struct {
	lease:  Lease,
	loop:   ^jobs.Loop,
	handle: jobs.Handle,
	result: Result,
}
@(private)
refresh :: proc(loop: ^jobs.Loop, e: jobs.Event, data: rawptr) {
	g := cast(^Guard)data
	if g.handle != e.handle {return}
	g.result = renew(&g.lease)
	if g.result != .OK {end(g)}
}
begin :: proc(g: ^Guard, loop: ^jobs.Loop) -> v.Error {
	if g == nil || loop == nil {return .EINVAL}
	if g.handle != 0 || g.lease.held {return .EBUSY}
	g.result = acquire(&g.lease)
	if g.result != .OK {return .EIO}
	h, err := jobs.every(loop, RENEW_AFTER, refresh, rawptr(g))
	if err != .NONE {release(&g.lease); return err}
	g.loop = loop
	g.handle = h
	return .NONE
}
end :: proc(g: ^Guard) -> Result {
	if g.handle != 0 {jobs.remove(g.loop, g.handle); g.handle = 0; g.loop = nil}
	return release(&g.lease)
}
