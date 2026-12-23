package main
import ui "../../../adapters/studio"

import "core:fmt"

passed, failed: int
check :: proc(name: string, ok: bool) {
	if ok {passed += 1} else {failed += 1}
	fmt.println("ODCOMPAT", ok ? "PASS" : "FAIL", name)
}
main :: proc() {
	fmt.println("ODCOMPAT BEGIN")
	s, err := ui.compositor_start()
	check("compositor.start", err == .NONE)
	if err != .NONE {return}
	defer ui.compositor_stop(&s)
	_, again := ui.compositor_start()
	check("compositor.exclusive", again == .EBUSY)
	view := ui.add_view(s, {0, 200, 720, 900})
	second := ui.add_view(s, {0, 1110, 720, 400})
	check(
		"compositor.views",
		view == 0 && second == 1 && ui.set_viewport(s, second, {0, 1110, 720, 420}),
	)
	check(
		"compositor.bounds",
		ui.add_view(s, {-1, 0, 10, 10}) < 0 && !ui.set_viewport(s, 99, {0, 0, 10, 10}),
	)
	check("compositor.indicator", ui.view_style(s, view, ui.INK, true))
	layer, ok := ui.layer_create(720, 1600)
	if !ok {return}
	defer ui.layer_destroy(&layer)
	c := ui.layer_canvas(&layer)
	ui.page(c)
	ui.name(c, "Scrolling")
	ui.chrome(s, c, {0, 0, 720, 200})
	c.pixels[0] = ui.GOAL
	check("compositor.transfer", ui.set_layer(s, view, &layer, 0, 5000) && layer.handle == nil)
	check(
		"compositor.jump",
		ui.set_scroll(s, view, 680) == 680 &&
		ui.view_scroll(s, view) == 680 &&
		ui.view_scroll(s, second) == 0,
	)
	band := false
	for _ in 0 ..< 20 {
		e, status := ui.compositor_next(s, 50)
		if status == .Event &&
		   e.kind == ui.BAND &&
		   e.code == 0 &&
		   e.value == 680 {band = true; break}
	}
	check("compositor.band", band)
	layer, ok = ui.take_layer(s, view)
	check("compositor.reuse", ok && ui.layer_canvas(&layer).pixels[0] == ui.GOAL)
	check(
		"compositor.refill",
		ui.set_layer(s, view, &layer, 400, 5000) && ui.set_scroll(s, view, 5000) == 1100,
	)
	layer, ok = ui.layer_create(720, 440)
	check(
		"compositor.second",
		ok && ui.set_layer(s, second, &layer, 0, 20) && ui.set_scroll(s, second, 40) == 20,
	)
	ui.compositor_stop(&s)
	check("compositor.stop", s == nil)
	fmt.println("ODCOMPAT END", passed, failed)
}
