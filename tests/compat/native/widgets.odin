package main
import ui "../../../adapters/studio"
import v "../../../violet"
import "core:time"

widgets_checks :: proc(c: v.Canvas) {
	buf: [128]byte
	name, n := ui.look_text(buf[:], "theme")
	metrics := ui.look_metrics()
	expect("design.metrics", metrics.row > 0 && metrics.key > 0 && n == len(name) && n > 0)
	_, unknown := ui.look_text(buf[:], "missing")
	expect(
		"design.safe_keys",
		unknown == 0 && !ui.look_matches("missing", "invalid") && ui.look_spacing("missing") == 0,
	)
	option, _ := ui.look_text(buf[:], "", .Option_Key)
	expect(
		"design.options",
		ui.option_count() > 1 &&
		ui.option_count(option) > 0 &&
		ui.look_count() > 0 &&
		ui.preset_count() > 0,
	)
	preset, _ := ui.look_text(buf[:], "", .Preset)
	expect("design.preset", len(preset) > 0 && !ui.apply_preset(999999))
	light := ui.preview_palette({{"appearance", "light"}})
	dark := ui.preview_palette({{"appearance", "dark"}})
	expect(
		"design.preview",
		light.chassis != dark.chassis && ui.preview_palette() == ui.palette(false),
	)
	expect("design.open_validation", ui.request_open("bad/name") != .NONE)
	frame: ui.Icon
	small: [9]u32
	symbol: [9]u16
	icon := ui.Icon{1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768}
	ui.icon_frame(&icon, 0, &frame)
	ui.icon_small(&icon, &small)
	ui.custom_picture(c, &icon, 0, 20, 80, 42, ui.INK)
	expect("design.icon", frame == icon && small != ([9]u32{}))
	expect(
		"design.art",
		ui.art_small("music", &symbol) &&
		ui.art_symbol("plus", &symbol) &&
		ui.line_art(c, "plus", 100, 100, 24, 2, ui.INK),
	)
	ui.art_frame("music", 0, &frame)
	ui.own_icon("sdkcpui", &frame)
	ui.mark_info("music")
	ui.mark_next_ms("music", 0, true, 0)
	m := ui.mask_create(64, 64)
	defer ui.mask_destroy(m)
	ui.mask_polygon(m, {{2, 2}, {32, 60}, {60, 2}})
	ui.mask_outline(m, 32, 32, 28, 4, false)
	ui.mask_shape(
		m,
		proc(x, y: f32, data: rawptr) -> f32 {return abs(x - 32) + abs(y - 32) - 10},
		cut = true,
	)
	sprite := ui.mask_emboss(m, ui.INK, 4)
	defer ui.sprite_destroy(sprite)
	ui.sprite_draw(sprite, c, 150, 200, false)
	expect("design.shapes", sprite != nil)
	r := ui.ring_create(90, .Listen, 0)
	defer ui.ring_destroy(r)
	ui.ring_push(r, 0.6)
	ui.ring_step(r, 0.05)
	ui.ring_set(r, .Think)
	ui.ring_advance(r, 0.1)
	ui.ring_draw(r, c, 115, 180, 60, ui.INK, 1, 1, 1)
	expect(
		"design.ring",
		ui.ring_points(r) == 90 && ui.ring_mode(r) == .Think && ui.ring_lively(r),
	)
	ui.ring_rest(r)
	memory := ui.edge_memory_create(10, 5)
	defer ui.edge_memory_destroy(memory)
	ui.edge_memory_level(memory, 0.8)
	ui.edge_memory_step(memory, 0.05)
	ui.edge_memory_ago(memory, 0.01)
	expect("design.memory", ui.edge_memory_now(memory) > 0 && ui.edge_smooth(1) > 0)
	ui.edge_memory_clear(memory)
	edge := ui.edge_with_radius(360, 12)
	defer ui.edge_destroy(edge)
	ui.edge_draw(edge, c, 10, ui.INK, ui.GOAL)
	glass := ui.glass_create()
	defer ui.glass_destroy(glass)
	ui.glass_grown(22)
	ui.glass_radius_at(3)
	ui.glass_share(2)
	ui.glass_row_radius(0, 12)
	ui.glass_level_radius(1)
	expect(
		"design.glass",
		ui.glass_plain({1, 1, 1}) &&
		!ui.glass_plain({0, 1}) &&
		ui.glass_rows(0) <= ui.glass_max_rows() &&
		ui.glass_strip(glass, c.pixels, c.pixels, 720, 20) > 0,
	)
	s: ui.Collection
	ui.collection_init(&s, {12, 150, 336, 350}, 10000, 60, 3, 6)
	defer ui.collection_destroy(&s)
	first, limit := ui.collection_range(&s)
	expect(
		"collection.range",
		first == 0 &&
		limit <= 18 &&
		ui.collection_index(&s, 15, 151) == 0 &&
		ui.collection_index(&s, 122, 151) == -1,
	)
	ui.collection_jump(&s, 9999)
	first, limit = ui.collection_range(&s)
	expect("collection.last", first > 9900 && limit == 10000)
	ui.collection_layout(&s, s.viewport, 0, 64)
	first, limit = ui.collection_range(&s)
	expect("collection.empty", first == limit && ui.collection_index(&s, 30, 160) == -1)
	ui.collection_layout(&s, s.viewport, 10000, 64)
	ui.collection_event(&s, {kind = .Touch_Down, x = 160, y = 360, timestamp_us = 1})
	tap_result := ui.collection_event(
		&s,
		{kind = .Touch_Up, x = 160, y = 360, timestamp_us = 10000},
	)
	expect("collection.tap", tap_result.kind == .Select && tap_result.index == 0)
	ui.collection_event(&s, {kind = .Touch_Down, x = 160, y = 360, timestamp_us = 20000})
	time.sleep(510 * time.Millisecond)
	held, _ := ui.collection_tick(&s)
	lifted := ui.collection_event(&s, {kind = .Touch_Up, x = 160, y = 360, timestamp_us = 550000})
	expect("collection.context", held.kind == .Context && lifted.kind == .None)
	s.refresh_distance = 30
	ui.collection_event(&s, {kind = .Touch_Down, x = 160, y = 360, timestamp_us = 600000})
	ui.collection_event(&s, {kind = .Touch_Move, x = 160, y = 700, timestamp_us = 620000})
	refresh := ui.collection_event(&s, {kind = .Touch_Up, x = 160, y = 710, timestamp_us = 640000})
	expect("collection.refresh", refresh.kind == .Refresh && s.refreshing)
	ui.collection_cancel(&s)
	ui.collection_jump(&s, 0)
	c.pixels[0] = ui.GOAL
	ui.collection_draw(
		&s,
		c,
		proc(canvas: v.Canvas, i: int, r: ui.Frame, pressed: bool, data: rawptr) {v.fill_rect(
				canvas,
				ui.frame_rect(r),
				ui.PROBLEM,
			)},
	)
	expect("collection.clip", c.pixels[0] == ui.GOAL && c.pixels[320 * 720 + 40] == ui.PROBLEM)
	widget_layout_checks(c)
}
widget_layout_checks :: proc(c: v.Canvas) {
	r := ui.Frame{12, 100, 336, 150}
	e := v.Event {
		kind = .Touch_Down,
		x    = 356,
		y    = 225,
	}
	f := ui.form(r)
	ui.form_section(c, &f, "Options")
	edges: [2]f32
	group := ui.settings_group(c, &f, {{label = "Row"}}, edges[:])
	expect("widgets.settings", edges[0] == group.y && edges[1] > edges[0] && f.cursor > edges[1])
	tools := [2]ui.Tool{{label = "One"}, {label = "Two", disabled = true}}
	ui.navigation_bar(c, "Gallery", true, "plus")
	ui.toolbar(c, r, tools[:])
	ui.tab_bar(c, r, {"A", "B", "C"}, 1)
	expect(
		"widgets.bars",
		ui.bar_at(r, 3, e) == 1 && ui.navigation_bar_at({x = 640, y = 112}) == 1,
	)
	ui.context_menu(c, r, tools[:])
	expect(
		"widgets.menu",
		ui.menu_at(r, tools[:], e) == 0 && ui.menu_at(r, tools[:], {x = 100, y = 420}) == -1,
	)
	d := ui.Date{2024, 2, 29}
	ui.date_step(&d, 0, 1)
	ui.date_picker(c, r, d)
	expect(
		"widgets.date",
		d.day == 28 && ui.month_days(1900, 2) == 28 && ui.month_days(2000, 2) == 29,
	)
	t := ui.Clock_Time{23, 59}
	ui.clock_step(&t, 0, 1)
	ui.clock_step(&t, 1, 1)
	ui.time_picker(c, r, t)
	expect("widgets.clock", t.hour == 0 && t.minute == 0)
	index, step := ui.picker_at(r, 3, e)
	ui.option_picker(c, r, {"One", "Two"}, 0)
	expect(
		"widgets.option",
		index == 1 && step == 1 && ui.option_step(0, -1, 3) == 2 && ui.option_step(0, 1, 0) == -1,
	)
	ui.loading(c, r, "Loading", 0.1)
	ui.empty_state(c, r, "Empty", "Try again")
	toast: ui.Toast
	ui.toast_show(&toast, "Saved", "Changes", "Undo")
	expect("widgets.toast", ui.toast_draw(&toast, c) >= 0 && toast.animation != nil)
	ui.toast_clear(&toast)
	pix := [4]u32{ui.INK, ui.GOAL, ui.PROBLEM, ui.TILE}
	viewer: ui.Image_Viewer
	ui.viewer_init(&viewer, {12, 100, 336, 336}, {pix[:], 2, 2, 2})
	ui.viewer_event(&viewer, {kind = .Slot_Down, x = 200, y = 450}, 0)
	ui.viewer_event(&viewer, {kind = .Slot_Down, code = 1, x = 400, y = 450}, 1 * time.Millisecond)
	ui.viewer_event(&viewer, {kind = .Slot_Move, code = 1, x = 600, y = 450}, 2 * time.Millisecond)
	expect("widgets.pinch", viewer.zoom == 2)
	ui.viewer_zoom(&viewer, 100, 180, 260)
	expect("widgets.zoom", viewer.zoom == 8)
	ui.viewer_reset(&viewer)
	ui.viewer_draw(&viewer, c)
	expect("widgets.viewer", viewer.zoom == 1 && c.pixels[300 * 720 + 60] == ui.INK)
}
