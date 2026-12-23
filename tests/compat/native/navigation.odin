package main
import ui "../../../adapters/studio"
import v "../../../violet"
import "core:time"

Route :: enum {
	Home,
	Detail,
	Settings,
	Menu,
	Confirm,
}
nav_paint :: proc(c: v.Canvas, d: ui.Destination(Route), data: rawptr) {
	if d.kind == .Page {v.fill_rect(c, {0, 0, 720, 1600}, d.route == .Home ? ui.GROUND : ui.INK)}
}
navigation_checks :: proc(c: v.Canvas) {
	n: ui.Navigation(Route)
	ui.nav_init(&n, .Home)
	defer ui.nav_destroy(&n)
	expect(
		"navigation.root",
		!ui.pop(&n) && !ui.dismiss(&n) && ui.current(&n) == .Home && ui.nav_delay(&n) < 0,
	)
	expect(
		"navigation.push",
		ui.push(&n, .Detail) && ui.nav_moving(&n) && !ui.push(&n, .Home) && ui.nav_delay(&n) > 0,
	)
	expect("navigation.block", ui.nav_event(&n, {kind = .Touch_Down, x = 500, y = 320}))
	ui.nav_finish(&n)
	ui.nav_event(&n, {kind = .Touch_Down, x = 10, y = 500, timestamp_us = 1000})
	ui.nav_event(&n, {kind = .Touch_Move, x = 370, y = 500, timestamp_us = 51000})
	ui.nav_draw(&n, c, nav_paint)
	expect(
		"navigation.parallax",
		n.dragging &&
		n.progress == 0.5 &&
		c.pixels[0] != ui.GROUND &&
		c.pixels[0] != ui.INK &&
		c.pixels[359] != c.pixels[0] &&
		c.pixels[500] == ui.INK,
	)
	ui.nav_cancel(&n)
	expect("navigation.cancel", !ui.nav_moving(&n) && n.depth == 2 && n.progress == 1)
	ui.nav_event(&n, {kind = .Touch_Down, x = 10, y = 500, timestamp_us = 100000})
	ui.nav_event(&n, {kind = .Touch_Move, x = 540, y = 500, timestamp_us = 180000})
	ui.nav_event(&n, {kind = .Touch_Up, x = 690, y = 500, timestamp_us = 210000})
	ui.nav_finish(&n)
	expect("navigation.swipe_back", ui.current(&n) == .Home)
	ui.push(&n, .Detail, .Rise)
	ui.nav_finish(&n)
	ui.nav_event(&n, {kind = .Touch_Down, x = 10, y = 500, timestamp_us = 300000})
	ui.nav_event(&n, {kind = .Touch_Move, x = 370, y = 500, timestamp_us = 350000})
	ui.nav_draw(&n, c, nav_paint)
	expect("navigation.rise", c.pixels[0] == ui.GROUND && c.pixels[720 * 1200] == ui.INK)
	ui.nav_cancel(&n)
	ui.pop(&n, false)
	ui.push(&n, .Detail, .Fade)
	ui.nav_finish(&n)
	ui.nav_event(&n, {kind = .Touch_Down, x = 10, y = 500, timestamp_us = 400000})
	ui.nav_event(&n, {kind = .Touch_Move, x = 370, y = 500, timestamp_us = 450000})
	ui.nav_draw(&n, c, nav_paint)
	expect("navigation.fade", c.pixels[0] == 0xff808080)
	ui.nav_cancel(&n)
	n.disable_back_gesture = true
	ui.nav_event(&n, {kind = .Touch_Down, x = 10, y = 500})
	expect(
		"navigation.no_swipe",
		!ui.nav_event(&n, {kind = .Touch_Move, x = 500, y = 500}) && !n.dragging,
	)
	n.disable_back_gesture = false
	expect(
		"navigation.replace",
		ui.replace_page(&n, .Settings, .Instant) && n.depth == 2 && ui.current(&n) == .Settings,
	)
	n.reduce_motion = true
	expect("navigation.reduced", ui.push(&n, .Detail) && !ui.nav_moving(&n) && n.progress == 1)
	expect("navigation.pop_to", ui.pop_to(&n, .Settings) && n.depth == 2 && !ui.pop_to(&n, .Menu))
	expect("navigation.pop_root", ui.pop_to_root(&n) && n.depth == 1)
	expect(
		"navigation.invalid",
		!ui.present(&n, .Detail, .Page) &&
		!ui.present(&n, .Detail, height = 900) &&
		!ui.popover(&n, .Menu, {}, 500, 100),
	)
	expect(
		"navigation.sheet",
		ui.present(&n, .Menu, .Sheet, 300) && !ui.pop(&n) && !ui.push(&n, .Settings),
	)
	ui.nav_draw(&n, c, nav_paint)
	expect("navigation.scrim", c.pixels[0] != ui.GROUND && ui.nav_top(&n).bounds.y == 480)
	ui.present(&n, .Confirm, .Dialog, 180, locked = true)
	ui.nav_event(&n, {kind = .Touch_Down, x = 16, y = 100})
	ui.nav_event(&n, {kind = .Touch_Up, x = 16, y = 100})
	expect(
		"navigation.lock",
		n.depth == 3 && !ui.navigate_back(&n) && ui.dismiss(&n) && ui.current(&n) == .Menu,
	)
	ui.present(&n, .Confirm, .Dialog, 180)
	expect("navigation.dismiss_all", ui.dismiss_all(&n) && n.depth == 1)
	ui.present(&n, .Menu, .Sheet, 300)
	ui.nav_event(&n, {kind = .Touch_Down, x = 340, y = 990, timestamp_us = 500000})
	ui.nav_event(&n, {kind = .Touch_Move, x = 340, y = 1450, timestamp_us = 600000})
	ui.nav_event(&n, {kind = .Touch_Up, x = 340, y = 1500, timestamp_us = 620000})
	expect("navigation.pull_down", n.depth == 1)
	ui.popover(&n, .Menu, {340, 710, 20, 30}, 200, 120)
	r := ui.nav_top(&n).bounds
	expect("navigation.anchor", r.x + r.w <= 348 && r.y + r.h <= 710)
	ui.nav_event(&n, {kind = .Touch_Down, x = 16, y = 100})
	ui.nav_event(&n, {kind = .Touch_Up, x = 16, y = 100})
	expect("navigation.outside", n.depth == 1)
	ui.present(&n, .Menu, .Overlay, 84, duration = 200 * time.Millisecond)
	ui.nav_draw(&n, c, nav_paint)
	expect("navigation.overlay", c.pixels[0] == ui.GROUND && ui.nav_delay(&n) >= 0)
	time.sleep(220 * time.Millisecond)
	ui.nav_step(&n)
	expect("navigation.timeout", n.depth == 1)
	for _ in 1 ..< len(n.stack) {ui.push(&n, .Detail)}
	expect(
		"navigation.capacity",
		n.depth == len(n.stack) && !ui.push(&n, .Menu) && ui.pop_to_root(&n),
	)
	ui.nav_destroy(&n)
	expect("navigation.destroy", n.depth == 0 && n.movement == nil && len(n.scratch) == 0)
}
