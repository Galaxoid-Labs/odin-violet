package main

import v "../../violet"
import dbg "../../violet/debug"
import "core:mem"
import "core:time"

debug_tests :: proc() {
	f: dbg.Frames
	ms :: time.Millisecond
	dbg.record(&f, -ms)
	dbg.record(&f, 0)
	check("debug.empty", dbg.stats(&f).count == 0)
	dbg.record(&f, 10 * ms)
	dbg.record(&f, 30 * ms)
	s := dbg.stats(&f, 10 * ms)
	check("debug.fps", s.fps == 50 && s.mean == 20 * ms)
	check("debug.budget", s.over_budget == 1)
	for i in 1 ..= dbg.WINDOW + 1 {dbg.record(&f, time.Duration(i) * ms)}
	s = dbg.stats(&f)
	check("debug.window", s.count == 120 && s.minimum == 2 * ms && s.maximum == 121 * ms)
	check("debug.p95", s.p95 == 115 * ms)
	l := dbg.Log {
		minimum = .Warn,
	}
	dbg.log(&l, .Info, "skip")
	check("debug.filter", l.count == 0)
	for _ in 0 ..< 33 {dbg.log(&l, .Warn, "old")}
	dbg.log(&l, .Error, "new")
	msg, level, ok := dbg.recent(&l)
	_, _, bad := dbg.recent(&l, 32)
	check("debug.wrap", ok && msg == "new" && level == .Error && !bad && l.count == 32)
	buf: [191]byte
	for &b in buf {b = 'a'}
	dbg.log(
		&l,
		.Warn,
		"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaé",
	)
	short, _, _ := dbg.recent(&l)
	check("debug.utf8", short == string(buf[:]))
	t: mem.Tracking_Allocator
	mem.tracking_allocator_init(&t, context.allocator)
	defer mem.tracking_allocator_destroy(&t)
	a := mem.tracking_allocator(&t)
	data := make([]byte, 4096, a)
	live := dbg.memory(&t)
	delete(data, a)
	after := dbg.memory(&t)
	check(
		"debug.memory",
		live.current == 4096 && after.current == 0 && after.peak == 4096 && after.allocations == 1,
	)
	scope: dbg.Scope
	dbg.finish(&scope, time.tick_now())
	check("debug.scope", scope.calls == 1 && scope.total == scope.last && scope.peak == scope.last)
	pixels: [64]u32
	dbg.overlay(
		v.Canvas{pixels = pixels[:], width = 8, height = 8, stride = 8},
		&f,
		ms,
		0,
		0,
		&scope,
		&live,
		&l,
	)
	check("debug.overlay", pixels[0] == 0xff121525)
}
