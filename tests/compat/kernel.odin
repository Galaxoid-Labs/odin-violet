package main

import "core:fmt"
import "core:mem"
import "core:math/rand"
import "core:sync"
import linux "core:sys/linux"
import p "core:sys/posix"
import v "../../violet"

kernel :: proc() {
	buf, err := mem.alloc_bytes(4096, 64)
	check("mem.alignment", err == nil && uintptr(raw_data(buf))%64 == 0)
	if err == nil {delete(buf)}
	a := rand.int_max(100)
	check("rand.range", a >= 0 && a < 100)
	rw: sync.RW_Mutex
	locked := sync.rw_mutex_try_lock(&rw)
	if locked {sync.rw_mutex_unlock(&rw)}
	shared := sync.rw_mutex_try_shared_lock(&rw)
	if shared {sync.rw_mutex_shared_unlock(&rw)}
	check("sync.rwmutex", locked && shared)
	entropy: [32]u8
	n, ge := linux.getrandom(entropy[:], {})
	check("linux.getrandom", ge == .NONE && n == len(entropy))
	_, clock_err := linux.clock_gettime(.MONOTONIC)
	check("linux.clock", clock_err == .NONE)
	timer, te := linux.timerfd_create(.MONOTONIC, {})
	check("linux.timerfd_create", te == .NONE)
	if te != .NONE {fmt.println("ODCOMPAT INFO timerfd", te)}
	if te == .NONE {p.close(p.FD(timer))}
	event, ee := linux.eventfd(1, {})
	check("linux.eventfd", ee == .NONE)
	if ee == .NONE {p.close(p.FD(event))}
	ep, ep_err := linux.epoll_create1({})
	check("linux.epoll_create", ep_err == .NONE)
	if ep_err == .NONE {
		defer p.close(p.FD(ep))
		fds: [2]p.FD
		if p.pipe(&fds) == .OK {
			defer p.close(fds[0])
			defer p.close(fds[1])
			watch := linux.EPoll_Event{events = {.IN}}
			reg := linux.epoll_ctl(ep, .ADD, linux.Fd(fds[0]), &watch)
			b: u8 = 65
			wrote := p.write(fds[1], &b, 1)
			got: linux.EPoll_Event
			count, wait_err := linux.epoll_wait(ep, &got, 1, 100)
			check("linux.epoll_pipe", reg == .NONE && wrote == 1 && wait_err == .NONE && count == 1 && .IN in got.events)
		}
	}
	pair: [2]p.FD
	if p.socketpair(.UNIX, .STREAM, {}, &pair) == .OK {
		defer p.close(pair[0])
		defer p.close(pair[1])
		b: u8 = 72
		wrote := p.write(pair[0], &b, 1)
		ready, pe := v.wait_readable(pair[1], 100)
		got: u8
		check("posix.socketpair", wrote == 1 && pe == .NONE && ready && p.read(pair[1], &got, 1) == 1 && got == b)
	} else {check("posix.socketpair", false)}
	// Compare explicit and inherited scheduling with all other attributes identical.
	attr: p.pthread_attr_t
	if p.pthread_attr_init(&attr) == .NONE {
		defer p.pthread_attr_destroy(&attr)
		entry :: proc "c" (data: rawptr) -> rawptr {return nil}
		for explicit in ([2]bool{true,false}) {
			mode := p.pthread_attr_setinheritsched(&attr, explicit ? .EXPLICIT_SCHED : .INHERIT_SCHED)
			t: p.pthread_t
			e := p.pthread_create(&t, &attr, entry, nil)
			check(explicit ? "pthread.explicit" : "pthread.inherit", mode == .NONE && e == .NONE && p.pthread_join(t) == .NONE)
			if e != .NONE {fmt.println("ODCOMPAT INFO pthread", explicit, e)}
		}
	}
}
