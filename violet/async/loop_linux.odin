// One owner drives the loop. Only post and stop may be called by other threads.
package async

import "core:sync"
import linux "core:sys/linux"
import p "core:sys/posix"
import "core:time"
import raw "../raw"

MAX_SOURCES :: 64
MAX_POSTS :: 64
Handle :: distinct u64
Interest :: enum {Read, Write}
Interests :: bit_set[Interest]
Event :: struct {
	handle: Handle,
	fd: p.FD, // -1 for scheduled work
	readable, writable, hangup, failed: bool,
}
Callback :: #type proc(loop: ^Loop, event: Event, data: rawptr)

@(private)
Call :: struct {
	callback: Callback,
	data: rawptr,
}
@(private)
Source :: struct {
	id: Handle,
	call: Call,
	fd: p.FD,
	due, period: time.Duration,
}
Loop :: struct {
	ep: linux.Fd,
	wake: [2]p.FD,
	started: time.Tick,
	serial: u64,
	initialized, dispatching: bool,
	sources: [MAX_SOURCES]Source,
	mutex: sync.Mutex,
	signalled, stopping: bool,
	posts: [MAX_POSTS]Call,
	count: int,
}

loop_init :: proc(loop: ^Loop) -> p.Errno {
	if loop == nil {return .EINVAL}
	if loop.initialized {return .EBUSY}
	ep, err := linux.epoll_create1({})
	if err != .NONE {return p.Errno(err)}
	pipe: [2]p.FD
	if p.pipe(&pipe) == .FAIL {
		reason := p.errno()
		p.close(p.FD(ep))
		return reason
	}
	event := linux.EPoll_Event{events = {.IN}}
	err = linux.epoll_ctl(ep, .ADD, linux.Fd(pipe[0]), &event)
	if err != .NONE {
		p.close(pipe[0])
		p.close(pipe[1])
		p.close(p.FD(ep))
		return p.Errno(err)
	}
	loop^ = Loop{ep = ep, wake = pipe, initialized = true, started = time.tick_now(), serial = loop.serial}
	return .NONE
}

// Join all producers first. Borrowed descriptors and callback data remain caller-owned.
loop_destroy :: proc(loop: ^Loop) -> p.Errno {
	if loop == nil || !loop.initialized {return .EINVAL}
	if loop.dispatching {return .EBUSY}
	p.close(p.FD(loop.ep))
	p.close(loop.wake[0])
	p.close(loop.wake[1])
	loop^ = Loop{serial = loop.serial}
	return .NONE
}

@(private)
vacant :: proc(loop: ^Loop) -> ^Source {
	for &s in loop.sources {
		if s.id == 0 {
			loop.serial += 1
			return &s
		}
	}
	return nil
}

@(private)
find :: proc(loop: ^Loop, id: Handle) -> ^Source {
	if id == 0 {return nil}
	for &s in loop.sources {
		if s.id == id {return &s}
	}
	return nil
}

@(private)
interest_event :: proc(id: Handle, interests: Interests) -> linux.EPoll_Event {
	e: linux.EPoll_Event
	e.data.u64 = u64(id)
	if .Read in interests {e.events += {.IN}}
	if .Write in interests {e.events += {.OUT}}
	return e
}

// Level-triggered. Use nonblocking descriptors and remove watches before close.
watch :: proc(loop: ^Loop, descriptor: p.FD, interests: Interests, callback: Callback, data: rawptr = nil) -> (Handle, p.Errno) {
	if loop == nil || !loop.initialized || callback == nil || interests == {} {return 0, .EINVAL}
	if descriptor < 0 {return 0, .EBADF}
	s := vacant(loop)
	if s == nil {return 0, .ENOSPC}
	id := Handle(loop.serial)
	e := interest_event(id, interests)
	err := linux.epoll_ctl(loop.ep, .ADD, linux.Fd(descriptor), &e)
	if err != .NONE {return 0, p.Errno(err)}
	s^ = Source{id = id, call = {callback, data}, fd = descriptor}
	return id, .NONE
}

modify :: proc(loop: ^Loop, id: Handle, interests: Interests) -> p.Errno {
	if loop == nil || !loop.initialized || interests == {} {return .EINVAL}
	s := find(loop, id)
	if s == nil {return .ENOENT}
	if s.fd < 0 {return .EINVAL}
	e := interest_event(id, interests)
	return p.Errno(linux.epoll_ctl(loop.ep, .MOD, linux.Fd(s.fd), &e))
}

// Removes a timer or descriptor watch. Stale events cannot reach a reused slot.
remove :: proc(loop: ^Loop, id: Handle) -> p.Errno {
	if loop == nil || !loop.initialized {return .EINVAL}
	s := find(loop, id)
	if s == nil {return .ENOENT}
	err: p.Errno
	if s.fd >= 0 {
		err = p.Errno(linux.epoll_ctl(loop.ep, .DEL, linux.Fd(s.fd), nil))
		if err != .NONE && err != .ENOENT && err != .EBADF {return err}
	}
	s^ = {}
	return err
}

@(private)
schedule :: proc(loop: ^Loop, delay, period: time.Duration, callback: Callback, data: rawptr) -> (Handle, p.Errno) {
	if loop == nil || !loop.initialized || callback == nil || delay < 0 {return 0, .EINVAL}
	now := time.tick_since(loop.started)
	if delay > max(time.Duration)-now {return 0, .EOVERFLOW}
	s := vacant(loop)
	if s == nil {return 0, .ENOSPC}
	s^ = Source{id = Handle(loop.serial), call = {callback, data}, fd = -1, due = now+delay, period = period}
	return s.id, .NONE
}

after :: proc(loop: ^Loop, delay: time.Duration, callback: Callback, data: rawptr = nil) -> (Handle, p.Errno) {
	return schedule(loop, delay, 0, callback, data)
}

every :: proc(loop: ^Loop, period: time.Duration, callback: Callback, data: rawptr = nil) -> (Handle, p.Errno) {
	if period <= 0 {return 0, .EINVAL}
	return schedule(loop, period, period, callback, data)
}

defer_call :: proc(loop: ^Loop, callback: Callback, data: rawptr = nil) -> (Handle, p.Errno) {
	return after(loop, 0, callback, data)
}

// At most one wake byte exists, even if many producers post at once.
@(private)
signal_loop :: proc(loop: ^Loop) -> p.Errno {
	if loop.signalled {return .NONE}
	byte := [1]u8{1}
	raw.write_all(loop.wake[1], byte[:]) or_return
	loop.signalled = true
	return .NONE
}

post :: proc(loop: ^Loop, callback: Callback, data: rawptr = nil) -> p.Errno {
	if loop == nil || !loop.initialized || callback == nil {return .EINVAL}
	sync.lock(&loop.mutex)
	defer sync.unlock(&loop.mutex)
	if loop.count == MAX_POSTS {return .EAGAIN}
	signal_loop(loop) or_return
	loop.posts[loop.count] = {callback, data}
	loop.count += 1
	return .NONE
}

// Finish the current batch and stop run. A later run can resume the loop.
stop :: proc(loop: ^Loop) -> p.Errno {
	if loop == nil || !loop.initialized {return .EINVAL}
	sync.lock(&loop.mutex)
	defer sync.unlock(&loop.mutex)
	signal_loop(loop) or_return
	loop.stopping = true
	return .NONE
}

@(private)
wait_ms :: proc(loop: ^Loop, limit: i32) -> i32 {
	ms := limit
	now := time.tick_since(loop.started)
	for s in loop.sources {
		if s.id == 0 || s.fd >= 0 {continue}
		if s.due <= now {return 0}
		rounded := 1 + (s.due-now-1)/time.Millisecond
		if ms < 0 || rounded < time.Duration(ms) {ms = i32(min(rounded, time.Duration(max(i32))))}
	}
	return ms
}

// One bounded batch. New timers and callbacks scheduled from callbacks wait one turn.
run_once :: proc(loop: ^Loop, timeout_ms: i32 = -1) -> (int, p.Errno) {
	if loop == nil || !loop.initialized || timeout_ms < -1 {return 0, .EINVAL}
	if loop.dispatching {return 0, .EBUSY}
	loop.dispatching = true
	defer loop.dispatching = false
	events: [MAX_SOURCES+1]linux.EPoll_Event
	n, err := linux.epoll_wait(loop.ep, raw_data(events[:]), len(events), wait_ms(loop, timeout_ms))
	if err != .NONE {return 0, p.Errno(err)}

	batch: [MAX_POSTS]Call
	sync.lock(&loop.mutex)
	if loop.signalled {
		wake: [1]u8
		if e := raw.read_exact(loop.wake[0], wake[:]); e != .NONE {
			sync.unlock(&loop.mutex)
			return 0, e
		}
		loop.signalled = false
	}
	count := loop.count
	copy(batch[:count], loop.posts[:count])
	loop.count = 0
	sync.unlock(&loop.mutex)

	now := time.tick_since(loop.started)
	cutoff := loop.serial
	for call in batch[:count] {call.callback(loop, {fd = -1}, call.data)}
	for e in events[:n] {
		s := find(loop, Handle(e.data.u64))
		if s == nil {continue}
		ev := Event{handle = s.id, fd = s.fd, readable = .IN in e.events, writable = .OUT in e.events,
		            hangup = .HUP in e.events, failed = .ERR in e.events}
		s.call.callback(loop, ev, s.call.data)
		count += 1
	}
	// Dispatch in deadline order, preserving insertion order for equal deadlines.
	for {
		first: ^Source
		for &s in loop.sources {
			if s.id == 0 || u64(s.id) > cutoff || s.fd >= 0 || s.due > now {continue}
			if first == nil || s.due < first.due || s.due == first.due && s.id < first.id {first = &s}
		}
		if first == nil {break}
		call, id := first.call, first.id
		if first.period == 0 {
			first^ = {}
		} else {
			// Stay on the original cadence and skip missed ticks.
			next := first.period - (now-first.due)%first.period
			if next > max(time.Duration)-now {first^ = {}} else {first.due = now+next}
		}
		call.callback(loop, {handle = id, fd = -1}, call.data)
		count += 1
	}
	return count, .NONE
}

run :: proc(loop: ^Loop) -> p.Errno {
	if loop == nil || !loop.initialized {return .EINVAL}
	for {
		_, err := run_once(loop)
		if err != .NONE && err != .EINTR {return err}
		sync.lock(&loop.mutex)
		done := loop.stopping
		loop.stopping = false
		sync.unlock(&loop.mutex)
		if done {return .NONE}
	}
}
