package main
import ui "../../adapters/studio"
import v "../../violet"
import app "../../violet/app"
import "core:fmt"
import "core:time"

more: bool
items: ui.Collection
toast: ui.Toast
chosen := -1
grid := false
picked := ui.Date{2026, 12, 23}
clock_value := ui.Clock_Time{12, 30}
option: int
viewer: ui.Image_Viewer
picture: [320 * 320]u32
start: time.Tick
ambience: ui.Ring
glass: ui.Glass
tab: int
dark_sample: bool
state: int
field_rect :: ui.Frame{12, 175, 336, 534}
tools := [3]ui.Tool{{label = "Top"}, {label = "Last"}, {label = "Refresh", tone = .Strong}}
commands := [2]ui.Tool{{label = "Select", tone = .Strong}, {label = "Cancel"}}
context_index: int
context_rect: ui.Frame
refresh_started: time.Tick
extras_init :: proc() {
	start = time.tick_now()
	ui.collection_init(&items, field_rect, 10000, 62, 1, 6)
	items.refresh_distance = 43
	ambience = ui.ring_create(100, .Listen, 0)
	glass = ui.glass_create()
	src := v.Canvas{picture[:], 320, 320, 320}
	for y in 0 ..< 320 {for x in 0 ..< 320 {
			dx, dy := x - 160, y - 160
			d := dx * dx + dy * dy
			color: u32 = 0xff262344
			if d < 145 * 145 {color = 0xfff2ac62}
			if d < 115 * 115 {color = 0xffe75c52}
			if d < 82 * 82 {color = 0xff763d79}
			if d < 48 * 48 {color = 0xff262344}
			if y > 180 && y % 14 < 3 {color = 0xff262344}
			if d > 145 * 145 && (x * 53 + y * 19) % 997 == 0 {color = 0xfffcd7cb}
			picture[y * 320 + x] = color
		}}
	ui.viewer_init(&viewer, {12, 152, 336, 336}, src)
}
extras_destroy :: proc() {
	ui.collection_destroy(&items)
	ui.ring_destroy(ambience)
	ui.glass_destroy(glass)
	ui.toast_clear(&toast)
}
extras_index :: proc(c: v.Canvas) {
	labels := [7]string {
		"Lists and grids",
		"Pickers",
		"Image viewer",
		"Forms and tabs",
		"Feedback",
		"Appearance",
		"Retained list",
	}
	captions := [7]string {
		"10,000 items, hold for menu",
		"Date, time and options",
		"Pinch, pan and double tap",
		"Settings and toolbars",
		"Loading, empty state and toast",
		"Glass, artwork and sound",
		"Compositor • Done exits",
	}
	rows: [7]ui.Row
	for &row, i in rows {row = {
			label   = labels[i],
			caption = captions[i],
			trail   = .Chevron,
		}}
	edges: [8]f32
	ui.list(c, 12, 162, 336, rows[:], down - 1, edges[:])
	for i in 0 ..< 7 {target(i + 1, 12, edges[i], 336, edges[i + 1] - edges[i])}
}
cell :: proc(c: v.Canvas, i: int, r: ui.Frame, pressed: bool, data: rawptr) {
	buf: [32]byte
	b := ui.palette(true)
	ui.panel(c, ui.frame_rect(r), pressed ? b.key_pressed : i == chosen ? b.accent : b.key)
	ui.label_mid(
		c,
		.Label,
		fmt.bprintf(buf[:], grid ? "%d" : "Item %d", i + 1),
		r.x,
		r.x + r.w,
		r.y + r.h / 2 - 12,
		i == chosen ? b.on_accent : b.ink_1,
	)
}
refresh :: proc() {
	items.refreshing = true
	refresh_started = time.tick_now()
}
extras_input :: proc(p: Page, e: v.Event) -> bool {
	if ui.toast_event(&toast, e) {state = 1 - state; return true}
	if p == .Viewer {ui.viewer_event(&viewer, e, time.tick_since(start))}
	if p == .Collection {
		result := ui.collection_event(&items, e)
		if result.kind == .Select {chosen = result.index}
		if result.kind == .Refresh {refresh()}
	}
	return false
}
extras_action :: proc(p: Page, id: int, e: v.Event) {
	#partial switch p {
	case .Collection:
		if id == 0 {
			grid = !grid
			ui.collection_layout(&items, field_rect, 10000, grid ? 92 : 62, grid ? 3 : 1, 6)
			ui.collection_jump(&items, 0)
		} else {
			switch ui.bar_at({12, 715, 336, 46}, 3, e) {
			case 0:
				ui.collection_jump(&items, 0)
			case 1:
				ui.collection_jump(&items, 9999)
			case 2:
				refresh()
			}
		}
	case .Context:
		if ui.menu_at(context_rect, commands[:], e) == 0 {chosen = context_index}
		ui.dismiss(&nav)
	case .Pickers:
		part, step := ui.picker_at(ui_frame(targets[id]), 3 - id, e)
		switch id {
		case 0:
			ui.date_step(&picked, part, step)
		case 1:
			ui.clock_step(&clock_value, part, step)
		case 2:
			option = ui.option_step(option, step, len(options))
		}
	case .Viewer:
		switch ui.bar_at({12, 580, 336, 56}, 3, e) {
		case 0:
			ui.viewer_zoom(&viewer, viewer.zoom / 1.5, 180, 320)
		case 1:
			ui.viewer_reset(&viewer)
		case 2:
			ui.viewer_zoom(&viewer, viewer.zoom * 1.5, 180, 320)
		}
	case .Forms:
		if id ==
		   0 {tab = ui.bar_at({12, 650, 336, 56}, 3, e); if tab < 0 {tab = 0}} else if id == 1 {enabled = !enabled} else if id == 2 {checked = !checked} else if id == 3 {go(.Pickers)}
	case .Feedback:
		if id ==
		   0 {state = 1 - state} else {state = 1 - state; ui.toast_show(&toast, "Saved", "Preferences", "Undo")}
	case .Appearance:
		if id ==
		   0 {dark_sample = !dark_sample} else {ui.ring_set(ambience, ui.ring_mode(ambience) == .Listen ? .Think : .Listen)}
	}
}
ui_frame :: proc(r: v.Rect) -> ui.Frame {return{
		f32(r.x) / 2,
		f32(r.y) / 2,
		f32(r.w) / 2,
		f32(r.h) / 2,
	}}

extras_page :: proc(a: ^app.App, c: v.Canvas, p: Page) {
	seconds := time.duration_seconds(time.tick_since(start))
	#partial switch p {
	case .Collection:
		result, delay := ui.collection_tick(&items)
		if delay >= 0 {app.request_frame(a, delay)}
		if result.kind == .Context && !ui.nav_moving(&nav) && ui.current(&nav) == .Collection {
			context_index = result.index
			anchor := ui.collection_cell(&items, result.index)
			ui.collection_cancel(&items)
			ui.popover(&nav, .Context, anchor, 225, 136)
			app.request_frame(a)
		}
		if items.refreshing {
			if time.tick_since(refresh_started) > 800 * time.Millisecond {
				items.refreshing = false
				chosen = -1
				ui.collection_jump(&items, 0)
			}
			app.request_frame(a, 40 * time.Millisecond)
		}
		ui.action_key(c, 234, 100, 114, 52, grid ? "List" : "Grid", "", .Strong, down == 0)
		target(0, 234, 100, 114, 52)
		hint := "Pull to refresh"
		if items.refreshing {hint = "Refreshing…"} else if -ui.scroll_shown(items.scroll) >= items.refresh_distance {hint = "Release to refresh"}
		ui.one_line(c, .Label, hint, 14, 115, 210, g.ink_1)
		ui.collection_draw(&items, c, cell)
		ui.toolbar(c, {12, 715, 336, 46}, tools[:])
		target(1, 12, 715, 336, 46)
	case .Pickers:
		f := ui.form({12, 104, 336, 640})
		for label, i in ([3]string{"Year · Month · Day", "Hour · Minute", "Priority"}) {
			ui.form_section(c, &f, label)
			r := ui.form_row(&f, 150)
			targets[i] = ui.frame_rect(r)
			switch i {
			case 0:
				ui.date_picker(c, r, picked)
			case 1:
				ui.time_picker(c, r, clock_value)
			case 2:
				ui.option_picker(c, r, options[:], option)
			}
		}
	case .Viewer:
		ui.viewer_draw(&viewer, c)
		ui.note(c, "Pinch or double tap to zoom. Drag to pan.", 12, 510, 336)
		ui.toolbar(c, {12, 580, 336, 56}, {{icon = "minus"}, {label = "Reset"}, {icon = "plus"}})
		target(0, 12, 580, 336, 56)
	case .Forms:
		f := ui.form({12, 122, 336, 500})
		labels := [3]string{"General", "Alerts", "Schedule"}
		ui.form_section(c, &f, labels[tab])
		all := [3]ui.Row {
			{label = "Enabled", trail = .Switch, progress = enabled ? 1 : 0},
			{label = "Favourite", trail = .Check, progress = checked ? 1 : 0},
			{label = "Pickers", trail = .Chevron},
		}
		edges: [4]f32
		rows := all[tab:]
		r := ui.settings_group(c, &f, rows, edges[:])
		for i in 0 ..< len(rows) {target(1 + i + tab, r.x, edges[i], r.w, edges[i + 1] - edges[i])}
		ui.tab_bar(c, {12, 650, 336, 56}, labels[:], tab)
		target(0, 12, 650, 336, 56)
	case .Feedback:
		if state == 0 {
			ui.loading(c, {12, 175, 336, 200}, "Loading", seconds)
			app.request_frame(a, 45 * time.Millisecond)
		} else {ui.empty_state(
				c,
				{12, 200, 336, 180},
				"No matches",
				"Try changing your filters.",
				"search",
			)}
		nav_button(c, 0, 12, 492, 336, state == 0 ? "Show empty state" : "Show loading")
		nav_button(c, 1, 12, 558, 336, "Change and show toast", .Strong)
		if delay := ui.toast_draw(&toast, c); delay >= 0 {app.request_frame(a, delay)}
	case .Appearance:
		settings := [1]ui.Setting{{"appearance", dark_sample ? "dark" : "light"}}
		colors := ui.preview_palette(settings[:])
		ui.panel(c, ui.rect(12, 120, 336, 350), colors.chassis)
		ui.one_line_mid(c, .Heading, dark_sample ? "Dark" : "Light", 20, 340, 152, colors.ink_1)
		ui.ring_push(ambience, 0.6)
		ui.ring_step(ambience, 0.05)
		ui.ring_draw(ambience, c, 180, 290, 142, colors.ink_1, 1, 1, 1)
		icon := ui.Icon {
			0,
			0x0180,
			0x03c0,
			0x07e0,
			0x0ff0,
			0x1ff8,
			0x3ffc,
			0x7ffe,
			0x7ffe,
			0x3ffc,
			0x1ff8,
			0xff0,
			0x7e0,
			0x3c0,
			0x180,
			0,
		}
		ui.custom_picture(c, &icon, int(seconds * 10), 156, 389, 48, colors.accent)
		ui.glass_draw(glass, c, 32, 0)
		nav_button(c, 0, 12, 520, 336, "Toggle sample theme")
		nav_button(c, 1, 12, 584, 336, "Change ring mode", .Strong)
		ui.note(c, "The sample leaves your system theme unchanged.", 12, 668, 336)
		app.request_frame(a, 50 * time.Millisecond)
	}
}
