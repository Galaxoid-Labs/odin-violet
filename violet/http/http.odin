// HTTPS via Violet's native client. One owner per Response, Stream or Task.
package violet_http

import jobs "../async"
import "core:strings"

DEFAULT_LIMIT :: 4*1024*1024
Error :: enum i32 {
	None, Invalid_Request, Timeout, Connection, Too_Large, IO,
	Busy, Pending, Cancelled, Worker,
}
Header :: struct {name, value: string}
Options :: struct {
	headers: []Header,
	// Zero selects DEFAULT_LIMIT.
	max_body: int,
}
Response :: struct {
	status: int,
	body: []byte,
	header_count: int,
	handle: rawptr,
}
Stream :: struct {
	status: int,
	length: i64, // -1 when unknown
	handle: rawptr,
}
Task :: struct {
	job: jobs.Job,
	handle: rawptr,
	view: View,
	err: Error,
}

@(private)
Buffer :: struct {ptr: [^]byte, len: int}
@(private)
View :: struct {status: i32, count: int, body: Buffer, length: i64}
#assert(size_of(Header) == 2*size_of(Buffer))

foreign import bridge "system:violet_bridge"
@(default_calling_convention="c")
foreign bridge {
	@(private) ovh_new :: proc(method, url: Buffer, headers: [^]Header, count: int, body: Buffer, limit: int) -> rawptr ---
	@(private) ovh_run :: proc(handle: rawptr, view: ^View, redirects: i32) -> Error ---
	@(private) ovh_header :: proc(handle: rawptr, i: int, h: ^Header) -> bool ---
	@(private) ovh_read :: proc(handle: rawptr, buf: [^]u8, len: int, n: ^int) -> Error ---
	@(private) ovh_drop :: proc(handle: rawptr) ---
}

@(private)
prepare :: proc(method, url: string, body: []byte, options: Options) -> rawptr {
	if options.max_body < 0 {return nil}
	limit := options.max_body == 0 ? DEFAULT_LIMIT : options.max_body
	return ovh_new({raw_data(method), len(method)}, {raw_data(url), len(url)},
	               raw_data(options.headers), len(options.headers), {raw_data(body), len(body)}, limit)
}

@(private)
finish :: proc(handle: rawptr, view: View, err: Error) -> (Response, Error) {
	if err != .None {
		ovh_drop(handle)
		return {}, err
	}
	return {int(view.status), view.body.ptr[:view.body.len], view.count, handle}, .None
}

request :: proc(method, url: string, body: []byte = nil, options := Options{}) -> (Response, Error) {
	handle := prepare(method, url, body, options)
	if handle == nil {return {}, .Invalid_Request}
	view: View
	err := ovh_run(handle, &view, -1)
	return finish(handle, view, err)
}

get :: proc(url: string, options := Options{}) -> (Response, Error) {
	return request("GET", url, nil, options)
}

post :: proc(url: string, body: []byte, options := Options{}) -> (Response, Error) {
	return request("POST", url, body, options)
}

header_at :: proc(r: Response, index: int) -> (h: Header, ok: bool) {
	if r.handle == nil || index < 0 || index >= r.header_count {return}
	ok = ovh_header(r.handle, index, &h)
	return
}

header :: proc(r: Response, name: string) -> (string, bool) {
	for i in 0 ..< r.header_count {
		h, ok := header_at(r, i)
		if ok && strings.equal_fold(h.name, name) {return h.value, true}
	}
	return "", false
}

destroy :: proc(r: ^Response) {
	if r != nil && r.handle != nil {
		ovh_drop(r.handle)
		r^ = {}
	}
}

open_stream :: proc(url: string, headers: []Header = nil, redirects: i32 = 0) -> (Stream, Error) {
	if redirects < 0 || redirects > 16 {return {}, .Invalid_Request}
	handle := prepare("GET", url, nil, {headers = headers})
	if handle == nil {return {}, .Invalid_Request}
	view: View
	err := ovh_run(handle, &view, redirects)
	if err != .None {
		ovh_drop(handle)
		return {}, err
	}
	return {int(view.status), view.length, handle}, .None
}

// A successful zero-byte read on a nonempty buffer means EOF.
read :: proc(s: ^Stream, buf: []byte) -> (int, Error) {
	if s == nil || s.handle == nil || len(buf) == 0 {return 0, .Invalid_Request}
	n: int
	err := ovh_read(s.handle, raw_data(buf), len(buf), &n)
	return n, err
}

close :: proc(s: ^Stream) {
	if s != nil && s.handle != nil {
		ovh_drop(s.handle)
		s^ = {}
	}
}

@(private)
perform :: proc(job: ^jobs.Job, data: rawptr) {
	t := cast(^Task)data
	if !jobs.cancelled(job) {t.err = ovh_run(t.handle, &t.view, -1)}
}

// Copies inputs before returning. Do not move an active task.
request_async :: proc(t: ^Task, method, url: string, body: []byte = nil, options := Options{}) -> Error {
	if t == nil {return .Invalid_Request}
	if t.handle != nil {return .Busy}
	t.handle = prepare(method, url, body, options)
	if t.handle == nil {return .Invalid_Request}
	if jobs.start(&t.job, perform, t) != .NONE {
		ovh_drop(t.handle)
		t^ = {}
		return .Worker
	}
	return .None
}

get_async :: proc(t: ^Task, url: string, options := Options{}) -> Error {
	return request_async(t, "GET", url, nil, options)
}

post_async :: proc(t: ^Task, url: string, body: []byte, options := Options{}) -> Error {
	return request_async(t, "POST", url, body, options)
}

ready :: proc(t: ^Task) -> bool {
	return t != nil && jobs.ready(&t.job)
}

cancel :: proc(t: ^Task) {
	if t != nil {jobs.cancel(&t.job)}
}

// Consumes the task once complete. Cancellation discards a late result.
result :: proc(t: ^Task) -> (Response, Error) {
	if t == nil || t.handle == nil {return {}, .Invalid_Request}
	done, err := jobs.wait(&t.job, 0)
	if err != .NONE {return {}, .Worker}
	if !done {return {}, .Pending}
	stopped := jobs.cancelled(&t.job)
	if jobs.join(&t.job) != .NONE {return {}, .Worker}
	defer t^ = {}
	return finish(t.handle, t.view, stopped ? .Cancelled : t.err)
}

// Blocking cleanup for an abandoned task. A running network call may take time.
discard :: proc(t: ^Task) -> Error {
	if t == nil || t.handle == nil {return .None}
	cancel(t)
	if jobs.join(&t.job) != .NONE {return .Worker}
	ovh_drop(t.handle)
	t^ = {}
	return .None
}
