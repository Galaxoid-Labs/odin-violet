package main

import "core:fmt"
import "core:mem"
import tlsf "core:mem/tlsf"
import vm "core:mem/virtual"
import "core:sync"
import "core:thread"
import "core:nbio"
import "core:time"
import jobs "../../violet/async"

passed, failed: int

check :: proc(name: string, ok: bool) {
	if ok {passed += 1} else {failed += 1}
	fmt.println("ODCOMPAT", ok ? "PASS" : "FAIL", name)
}

temps :: proc() -> bool {
	for i in 0 ..< 100 {
		s := fmt.tprintf("frame %d", i)
		if i == 99 && s != "frame 99" {return false}
		free_all(context.temp_allocator)
	}
	return true
}

virtual_arena :: proc(growing: bool) -> bool {
	a: vm.Arena
	err := growing ? vm.arena_init_growing(&a) : vm.arena_init_static(&a, 4*mem.Megabyte)
	if err != nil {return false}
	defer vm.arena_destroy(&a)
	for _ in 0 ..< 2 {
		b, e := make([]u8, 1200*1024, vm.arena_allocator(&a))
		if e != nil {return false}
		b[len(b)-1] = 42
		if b[len(b)-1] != 42 {return false}
		vm.arena_free_all(&a)
	}
	return true
}

memory :: proc() {
	a := make([dynamic]int)
	defer delete(a)
	for i in 0 ..< 4096 {append(&a, i)}
	check("heap.growth", len(a) == 4096 && a[4095] == 4095)
	check("temp.reset", temps())
	storage: [16384]byte
	ar: mem.Arena
	mem.arena_init(&ar, storage[:])
	ok := true
	for _ in 0 ..< 100 {
		buf, err := make([]int, 1024, mem.arena_allocator(&ar))
		if err != nil {ok = false; break}
		buf[1023] = 42
		mem.arena_free_all(&ar)
	}
	check("arena.fixed", ok)
	tls: tlsf.Allocator
	if tlsf.init_from_allocator(&tls, context.allocator, 65536) == nil {
		defer tlsf.destroy(&tls)
		ta := tlsf.allocator(&tls)
		bytes := make([]byte, 1200, ta)
		check("mem.tlsf", len(bytes) == 1200)
		delete(bytes, ta)
	} else {check("mem.tlsf", false)}
	check("arena.static", virtual_arena(false))
	check("arena.growing", virtual_arena(true))
	t: mem.Tracking_Allocator
	mem.tracking_allocator_init(&t, context.allocator)
	defer mem.tracking_allocator_destroy(&t)
	alloc := mem.tracking_allocator(&t)
	buf := make([]byte, 128, alloc)
	tracked := t.total_memory_allocated == 128
	delete(buf, alloc)
	check("mem.tracking", tracked && t.total_memory_freed == 128)
}

Shared :: struct {
	mutex: sync.Mutex,
	count, atomic: int,
}
worker :: proc(job: ^jobs.Job, data: rawptr) {
	s := cast(^Shared)data
	if !temps() {return}
	for _ in 0 ..< 1000 {
		sync.lock(&s.mutex)
		s.count += 1
		sync.unlock(&s.mutex)
		sync.atomic_add(&s.atomic, 1)
	}
}

concurrency :: proc() {
	start := time.tick_now()
	time.sleep(5*time.Millisecond)
	check("time.monotonic", time.tick_since(start) >= time.Millisecond)
	year, _, _ := time.date(time.now())
	check("time.wall", year >= 2025 && year < 2100)
	sem: sync.Sema
	sync.post(&sem)
	sync.wait(&sem)
	check("sync.semaphore", true)
	s: Shared
	pool: [2]jobs.Job
	ok := true
	for &j in pool {
		if jobs.start(&j, worker, &s) != .NONE {ok = false}
	}
	for &j in pool {
		if jobs.active(&j) && jobs.join(&j) != .NONE {ok = false}
	}
	check("async.workers", ok)
	check("sync.mutex", ok && s.count == 2000)
	check("sync.atomic", ok && sync.atomic_load(&s.atomic) == 2000)
	t := thread.create_and_start(proc() {})
	if t != nil {thread.join(t); thread.destroy(t)}
	check("thread.create", t != nil)
	err := nbio.acquire_thread_event_loop()
	if err == nil {nbio.release_thread_event_loop()}
	check("nbio.init", err == nil)
	if err != nil {fmt.println("ODCOMPAT INFO nbio", err)}
}

main :: proc() {
	fmt.println("ODCOMPAT BEGIN")
	memory()
	concurrency()
	kernel()
	values()
	codecs()
	images()
	files()
	posix_files()
	network()
	fmt.println("ODCOMPAT END", passed, failed)
}
