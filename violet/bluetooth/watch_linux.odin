package bluetooth
import v ".."
import jobs "../async"
watch :: proc(
	c: ^Client,
	loop: ^jobs.Loop,
	callback: jobs.Callback,
	data: rawptr = nil,
) -> (
	jobs.Handle,
	v.Error,
) {
	if !c.opened {return 0, .EBADF}
	return jobs.watch(loop, c.fd, {.Read}, callback, data)
}
unwatch :: jobs.remove
