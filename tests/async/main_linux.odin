package main

import "core:fmt"
import "core:sync"
import p "core:sys/posix"
import "core:time"
import a "../../violet/async"

checks, failures: int
check :: proc(name: string, ok: bool) {
	checks += 1
	if !ok {failures += 1}
	fmt.println("ODCOMPAT", ok ? "PASS" : "FAIL", name)
}

increment :: proc(loop: ^a.Loop, e: a.Event, data: rawptr) {
	n := cast(^int)data
	n^ += 1
}

nested :: proc(loop: ^a.Loop, e: a.Event, data: rawptr) {
	_, err := a.run_once(loop, 0)
	check("async.no_reentry", err == .EBUSY && a.loop_destroy(loop) == .EBUSY)
	a.defer_call(loop, increment, data)
}

repeat :: proc(loop: ^a.Loop, e: a.Event, data: rawptr) {
	n := cast(^int)data
	n^ += 1
	if n^ == 3 {a.remove(loop, e.handle)}
}

timers :: proc(l: ^a.Loop) {
	value := 0
	n, err := a.run_once(l, 2)
	check("async.timeout", n == 0 && err == .NONE)
	_, bad := a.every(l, 0, increment, rawptr(&value))
	check("async.invalid_period", bad == .EINVAL)
	id, _ := a.defer_call(l, increment, rawptr(&value))
	check("async.cancel_timer", a.remove(l,id) == .NONE && a.remove(l,id) == .ENOENT)
	a.defer_call(l, nested, rawptr(&value))
	n, err = a.run_once(l, 0)
	check("async.defer_first", n == 1 && value == 0 && err == .NONE)
	n, err = a.run_once(l, 0)
	check("async.defer_next", n == 1 && value == 1 && err == .NONE)
	start := time.tick_now()
	once, _ := a.after(l, 8*time.Millisecond, increment, rawptr(&value))
	for value == 1 && time.tick_since(start) < time.Second {a.run_once(l, 100)}
	check("async.after", value == 2 && time.tick_since(start) >= 8*time.Millisecond && a.remove(l,once) == .ENOENT)
	value = 0
	ticker, _ := a.every(l, 3*time.Millisecond, repeat, rawptr(&value))
	time.sleep(18*time.Millisecond)
	n, err = a.run_once(l, 0)
	check("async.skip_missed", n == 1 && value == 1 && err == .NONE)
	for _ in 0 ..< 8 {
		if value >= 3 {break}
		a.run_once(l, 20)
	}
	check("async.repeat_cancel", value == 3 && a.remove(l,ticker) == .ENOENT)
	ids: [a.MAX_SOURCES]a.Handle
	for &h in ids {h, _ = a.after(l, time.Hour, increment, rawptr(&value))}
	_, full := a.defer_call(l, increment, rawptr(&value))
	check("async.sources_full", full == .ENOSPC)
	for h in ids {a.remove(l,h)}
}

socket_event :: proc(l: ^a.Loop, e: a.Event, data: rawptr) {
	n := cast(^int)data
	if e.writable {
		if a.modify(l, e.handle, {.Read}) == .NONE {n^ += 1}
	} else if e.readable {
		b: byte
		if p.read(e.fd, &b, 1) == 1 && b == 77 {n^ += 2}
		a.remove(l,e.handle)
	}
}

sockets :: proc(l: ^a.Loop) {
	pair: [2]p.FD
	if p.socketpair(.UNIX, .STREAM, {}, &pair) != .OK {check("async.socketpair",false);return}
	defer p.close(pair[0])
	defer p.close(pair[1])
	value := 0
	id, err := a.watch(l, pair[0], {.Write}, socket_event, rawptr(&value))
	check("async.watch", id != 0 && err == .NONE)
	_, duplicate := a.watch(l, pair[0], {.Read}, socket_event, rawptr(&value))
	check("async.duplicate", duplicate == .EEXIST)
	a.run_once(l, 100)
	check("async.writable_modify", value == 1)
	b: byte = 77
	p.write(pair[1], &b, 1)
	a.run_once(l, 100)
	check("async.readable_remove", value == 3 && a.remove(l,id) == .ENOENT)
	replacement, _ := a.watch(l,pair[0],{.Read},socket_event,rawptr(&value))
	check("async.stale_handle", replacement != id && a.modify(l,id,{.Read}) == .ENOENT)
	a.remove(l,replacement)
}

Wake :: struct {
	loop: ^a.Loop,
	owner, hit: int,
}
wake_owner :: proc(l: ^a.Loop, e: a.Event, data: rawptr) {
	state := cast(^Wake)data
	if state.owner == sync.current_thread_id() {state.hit += 1}
	a.stop(l)
}
notify :: proc(j: ^a.Job, data: rawptr) {
	state := cast(^Wake)data
	time.sleep(10*time.Millisecond)
	a.post(state.loop,wake_owner,state)
}
timeout :: proc(l: ^a.Loop, e: a.Event, data: rawptr) {
	a.stop(l)
}

posts :: proc(l: ^a.Loop) {
	value := 0
	for _ in 0 ..< a.MAX_POSTS {a.post(l,increment,rawptr(&value))}
	check("async.posts_full", a.post(l,increment,rawptr(&value)) == .EAGAIN)
	n, err := a.run_once(l, 0)
	check("async.posts_drain", err == .NONE && n == a.MAX_POSTS && value == n)
	w := Wake{loop = l, owner = sync.current_thread_id()}
	j: a.Job
	guard, _ := a.after(l, 2*time.Second, timeout)
	if a.start(&j,notify,&w) != .NONE {return}
	err = a.run(l)
	a.join(&j)
	check("async.post_wake", err == .NONE && w.hit == 1 && a.remove(l,guard) == .NONE)
	a.defer_call(l, wake_owner, rawptr(&w))
	check("async.resume", a.run(l) == .NONE && w.hit == 2)
}

Result :: struct {
	run, done, cancelled: int,
	owner: int,
}
compute :: proc(t: ^a.Task, data: rawptr) {
	r := cast(^Result)data
	if sync.current_thread_id() != r.owner && fmt.tprintf("work %d", 42) == "work 42" {r.run += 1}
}
completed :: proc(data: rawptr, stopped: bool) {
	r := cast(^Result)data
	if sync.current_thread_id() == r.owner {r.done += 1}
	if stopped {r.cancelled += 1}
}
pool_ready :: proc(l: ^a.Loop, e: a.Event, data: rawptr) {
	pool := cast(^a.Pool)data
	a.drain(pool, 5)
}
until_cancel :: proc(t: ^a.Task, data: rawptr) {
	r := cast(^Result)data
	sync.atomic_store(&r.run,1)
	for !a.task_cancelled(t) {time.sleep(time.Millisecond)}
}

pools :: proc(l: ^a.Loop) {
	pool: a.Pool
	check("async.pool_limits", a.pool_init(&pool,0) == .EINVAL)
	err := a.pool_init(&pool, 2)
	check("async.pool_init", err == .NONE)
	if err != .NONE {return}
	owner := sync.current_thread_id()
	tasks: [a.MAX_TASKS+1]a.Task
	results: [a.MAX_TASKS+1]Result
	id, watch_err := a.watch(l,a.pool_fd(&pool),{.Read},pool_ready,rawptr(&pool))
	check("async.pool_watch", watch_err == .NONE)
	for i in 0 ..< a.MAX_TASKS {
		results[i].owner = owner
		if a.submit(&pool,&tasks[i],compute,&results[i],completed) != .NONE {break}
	}
	check("async.pool_busy", a.submit(&pool,&tasks[0],compute) == .EBUSY)
	check("async.pool_full", a.submit(&pool,&tasks[a.MAX_TASKS],compute) == .EAGAIN)
	start := time.tick_now()
	for a.pending(&pool) > 0 && time.tick_since(start) < 3*time.Second {a.run_once(l, 100)}
	check("async.pool_drain", a.pending(&pool) == 0)
	a.remove(l,id)
	if a.pending(&pool) == 0 {
		ok := true
		for r in results[:a.MAX_TASKS] {
			if r.done != 1 || r.run != 1 || r.cancelled != 0 {ok = false}
		}
		check("async.pool_results", ok)
		check("async.pool_reuse", a.submit(&pool,&tasks[0],compute,&results[0],completed) == .NONE)
	}
	check("async.pool_shutdown", a.pool_destroy(&pool) == .NONE && results[0].done == 2)
	if a.pool_init(&pool, 1) != .NONE {return}
	running, queued := Result{owner = owner}, Result{owner = owner}
	a.submit(&pool,&tasks[0],until_cancel,&running,completed)
	a.submit(&pool,&tasks[1],compute,&queued,completed)
	start = time.tick_now()
	for sync.atomic_load(&running.run) == 0 && time.tick_since(start) < time.Second {time.sleep(time.Millisecond)}
	a.task_cancel(&tasks[1])
	a.pool_stop(&pool,true)
	check("async.pool_closing", a.submit(&pool,&tasks[2],compute) == .EPIPE)
	check("async.pool_join", a.pool_destroy(&pool) == .NONE)
	check("async.cancel_running", running.run == 1 && running.cancelled == 1 && running.done == 1)
	check("async.cancel_queued", queued.run == 0 && queued.cancelled == 1 && queued.done == 1)
}

main :: proc() {
	fmt.println("ODCOMPAT BEGIN")
	loop: a.Loop
	if a.loop_init(&loop) != .NONE {return}
	check("async.init_busy", a.loop_init(&loop) == .EBUSY)
	timers(&loop)
	sockets(&loop)
	posts(&loop)
	pools(&loop)
	check("async.destroy", a.loop_destroy(&loop) == .NONE)
	fmt.println("ODCOMPAT END",checks-failures,failures)
}
