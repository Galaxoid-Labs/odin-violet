package main
import ui "../../../adapters/studio"
import v "../../../violet"
import "core:time"

refresh_checks :: proc(c: v.Canvas) {
	r: ui.Refresh_Control
	ms :: time.Millisecond
	expect("refresh.idle", ui.refresh_tick(&r, 0) < 0 && ui.refresh_threshold(&r) == 48)
	expect("refresh.progress", ui.refresh_pull(&r, 24, false, 0) == .None && r.progress == 0.5)
	expect(
		"refresh.arm",
		ui.refresh_pull(&r, 50, false, 0) == .Armed && ui.refresh_pull(&r, 90, false, 0) == .None,
	)
	expect("refresh.reverse", ui.refresh_pull(&r, 10, true, ms) == .None && r.phase == .Settling)
	expect("refresh.settle", ui.refresh_tick(&r, 200 * ms) < 0 && r.phase == .Idle)
	expect("refresh.release", ui.refresh_pull(&r, 48, true, 200 * ms) == .Released)
	expect(
		"refresh.busy",
		!ui.refresh_begin(&r, 250 * ms) &&
		ui.refresh_pull(&r, 60, true, 250 * ms) == .None &&
		ui.refresh_tick(&r, 250 * ms) > 0,
	)
	ui.refresh_draw(&r, c, 180, 150, 250 * ms, {background = 0xffabcdef})
	expect("refresh.draw", c.pixels[336 * c.stride + 360] == 0xffabcdef)
	ui.refresh_finish(&r, 300 * ms)
	expect("refresh.success", r.phase == .Success && ui.refresh_tick(&r, 400 * ms) == 500 * ms)
	expect("refresh.complete", ui.refresh_tick(&r, 1200 * ms) < 0 && r.phase == .Idle)
	r.options = {
		threshold      = 32,
		reduced_motion = true,
		hold           = ms,
	}
	expect("refresh.reduced", ui.refresh_begin(&r, 0) && ui.refresh_tick(&r, 0) < 0)
	ui.refresh_finish(&r, ms, false)
	expect(
		"refresh.failure",
		r.phase == .Failure && ui.refresh_tick(&r, 2 * ms) < 0 && r.phase == .Idle,
	)
	r.options.disabled = true
	expect(
		"refresh.disabled",
		ui.refresh_pull(&r, 80, true, 0) == .None && !ui.refresh_begin(&r, 0),
	)
	r.options.disabled = false
	s: ui.Collection
	ui.collection_init(&s, {0, 100, 360, 500}, 20, 64)
	defer ui.collection_destroy(&s)
	ui.refresh_collection(&r, &s, {kind = .Touch_Down, x = 300, y = 400, timestamp_us = 1000}, 0)
	_, armed := ui.refresh_collection(
		&r,
		&s,
		{kind = .Touch_Move, x = 300, y = 740, timestamp_us = 80000},
		80 * ms,
	)
	ev, act := ui.refresh_collection(
		&r,
		&s,
		{kind = .Touch_Up, x = 300, y = 740, timestamp_us = 90000},
		90 * ms,
	)
	expect(
		"refresh.collection",
		armed == .Armed && act == .Released && ev.kind == .Refresh && !s.refreshing,
	)
	ui.refresh_reset(&r)
	ui.collection_jump(&s, 8)
	ui.refresh_collection(
		&r,
		&s,
		{kind = .Touch_Down, x = 300, y = 400, timestamp_us = 200000},
		200 * ms,
	)
	_, mid := ui.refresh_collection(
		&r,
		&s,
		{kind = .Touch_Up, x = 300, y = 740, timestamp_us = 300000},
		300 * ms,
	)
	expect("refresh.midlist", mid == .None && r.phase == .Idle)
}
