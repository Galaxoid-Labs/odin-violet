// Async DNS + TCP connect. A Dial must stay at the same address until finish or discard.
package violet_net

import n "core:net"
import p "core:sys/posix"
import jobs "../async"

Dial :: struct {
	job: jobs.Job,
	host: [256]byte,
	size, port: int,
	options: n.TCP_Options,
	socket: TCP_Socket,
	err: Error,
}

@(private)
connect_worker :: proc(job: ^jobs.Job, data: rawptr) {
	d := cast(^Dial)data
	d.socket, d.err = dial_tcp(string(d.host[:d.size]), d.port, d.options)
}

dial_async :: proc(d: ^Dial, host: string, port: int, options := n.DEFAULT_TCP_OPTIONS) -> p.Errno {
	if d == nil || len(host) == 0 || len(host) > len(d.host) || port <= 0 || port > 65535 {
		return .EINVAL
	}
	if jobs.active(&d.job) {return .EBUSY}
	d.size = copy(d.host[:], transmute([]byte)host)
	d.port = port
	d.options = options
	return jobs.start(&d.job, connect_worker, d)
}

// Call after jobs.ready(&d.job), or block until the worker completes.
finish :: proc(d: ^Dial) -> (TCP_Socket, Error) {
	if d == nil || jobs.join(&d.job) != .NONE {return {}, n.Resolve_Error.Unable_To_Resolve}
	defer d^ = {}
	return d.socket, d.err
}

discard :: proc(d: ^Dial) {
	if d == nil || !jobs.active(&d.job) {return}
	socket, err := finish(d)
	if err == nil {close(socket)}
}
