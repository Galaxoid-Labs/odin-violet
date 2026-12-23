// A background WebSocket connection. Use one owner and a stable Client address.
package violet_websocket

import jobs "../async"

MAX_MESSAGE :: 65536
QUEUE_CAPACITY :: 16

State :: enum i32 {Connecting, Open, Closing, Closed, Failed}
Kind :: enum i32 {None, Text, Binary, Ping, Pong}
Error :: enum i32 {
	None, Invalid, Closed, Queue_Full, Too_Large, Pending,
	Connection, Handshake, IO, Overflow, Worker, Busy,
}
Client :: struct {
	job: jobs.Job,
	handle: rawptr,
}
Header :: struct {name, value: string}
@(private)
Buffer :: struct {ptr: [^]byte, len: int}
#assert(size_of(Header) == 2*size_of(Buffer))

foreign import bridge "system:violet_bridge"
@(default_calling_convention="c")
foreign bridge {
	@(private) ovw_new :: proc(url: Buffer, headers: [^]Header, n: int) -> rawptr ---
	@(private) ovw_run :: proc(handle: rawptr) ---
	@(private) ovw_state :: proc(handle: rawptr, err: ^Error) -> State ---
	@(private) ovw_send :: proc(handle: rawptr, kind: Kind, data: Buffer) -> Error ---
	@(private) ovw_recv :: proc(handle: rawptr, data: [^]byte, len: int, n: ^int, kind: ^Kind) -> Error ---
	@(private) ovw_close :: proc(handle: rawptr) ---
	@(private) ovw_drop :: proc(handle: rawptr) ---
}

@(private)
run :: proc(job: ^jobs.Job, data: rawptr) {
	ovw_run(data)
}

connect :: proc(c: ^Client, url: string, headers: []Header = nil) -> Error {
	if c == nil {return .Invalid}
	if c.handle != nil {return .Busy}
	c.handle = ovw_new({raw_data(url), len(url)}, raw_data(headers), len(headers))
	if c.handle == nil {return .Invalid}
	if jobs.start(&c.job, run, c.handle) != .NONE {
		ovw_drop(c.handle)
		c^ = {}
		return .Worker
	}
	return .None
}

state :: proc(c: ^Client) -> (State, Error) {
	if c == nil || c.handle == nil {return .Closed, .None}
	err: Error
	s := ovw_state(c.handle, &err)
	return s, err
}

// A successful send queues a copy, including while connecting.
send :: proc(c: ^Client, data: []byte, kind: Kind = .Binary) -> Error {
	if c == nil || c.handle == nil {return .Closed}
	return ovw_send(c.handle, kind, {raw_data(data), len(data)})
}

send_text :: proc(c: ^Client, text: string) -> Error {
	return send(c, transmute([]byte)text, .Text)
}

ping :: proc(c: ^Client, data: []byte = nil) -> Error {
	return send(c, data, .Ping)
}

// Pending leaves the buffer untouched. Too_Large reports required bytes without consuming.
recv :: proc(c: ^Client, buf: []byte) -> (n: int, kind: Kind, err: Error) {
	if c == nil || c.handle == nil {return 0, .None, .Closed}
	err = ovw_recv(c.handle, raw_data(buf), len(buf), &n, &kind)
	return
}

// Request a graceful close without waiting. Use finished before destroy on a UI thread.
close :: proc(c: ^Client) {
	if c != nil && c.handle != nil {ovw_close(c.handle)}
}

finished :: proc(c: ^Client) -> bool {
	return c == nil || c.handle == nil || jobs.ready(&c.job)
}

destroy :: proc(c: ^Client) -> Error {
	if c == nil || c.handle == nil {return .None}
	close(c)
	if jobs.join(&c.job) != .NONE {return .Worker}
	ovw_drop(c.handle)
	c^ = {}
	return .None
}
