package main
import ui "../../adapters/studio"
import v "../../violet"
import app "../../violet/app"

Page :: enum {
	Home,
	Details,
	Options,
}
nav: ui.Navigation(Page)
tab: int
buttons: [4]v.Button
labels := [2]string{"Today", "Saved"}
pinned: bool

main :: proc() {
	ui.nav_init(&nav, .Home)
	defer ui.nav_destroy(&nav)
	app.run({
		mode = .On_Demand,
		event = input,
		draw = draw,
		pause = proc(a: ^app.App) {ui.nav_cancel(&nav); buttons = {}},
	})
}

input :: proc(a: ^app.App, e: v.Event) {
	if ui.nav_event(&nav, e) {buttons = {}; return}
	switch ui.current(&nav) {
	case .Home:
		if v.button_event(&buttons[0], e) {ui.push(&nav, .Details)}
		if v.button_event(&buttons[1], e) {tab = e.x < 360 ? 0 : 1}
	case .Details:
		if v.button_event(&buttons[0], e) {ui.pop(&nav)}
		if v.button_event(&buttons[2], e) {ui.present(&nav, .Options, .Sheet, 240)}
	case .Options:
		if v.button_event(&buttons[3], e) {pinned = !pinned; ui.dismiss(&nav)}
	}
}

draw :: proc(a: ^app.App) {
	ui.nav_draw(&nav, a.display.canvas, render)
	if d := ui.nav_delay(&nav); d >= 0 {app.request_frame(a, d)}
}

key :: proc(c: v.Canvas, i: int, y: f32, title: string) {
	buttons[i].bounds = ui.rect(24, y, 312, 58)
	ui.action_key(c, 24, y, 312, 58, title, "", .Strong, buttons[i].held)
}
render :: proc(c: v.Canvas, d: ui.Destination(Page), data: rawptr) {
	p := ui.palette(false)
	if d.kind == .Page {ui.ground(c)}
	switch d.route {
	case .Home:
		ui.title(c, APP_TITLE, false)
		ui.group_label(c, labels[tab], 16, 124, 328)
		ui.one_line(
			c,
			.Heading,
			tab == 1 && !pinned ? "Nothing saved yet" : "Morning walk",
			24,
			181,
			312,
			p.ink_1,
		)
		key(c, 0, 256, "Open details")
		bar := ui.Frame{12, 652, 336, 58}
		buttons[1].bounds = ui.frame_rect(bar)
		ui.tab_bar(c, bar, labels[:], tab)
	case .Details:
		ui.title(c, "Morning walk", false)
		ui.note(
			c,
			"Take the path beside the lake. Swipe from the left edge to return.",
			20,
			142,
			320,
		)
		key(c, 2, 270, "Options")
		key(c, 0, 350, "Back")
	case .Options:
		ui.label(c, "Saved places", 28, d.bounds.y + 42, .Heading, ui.palette(true).ink_1)
		key(c, 3, d.bounds.y + 104, pinned ? "Remove from saved" : "Save this walk")
	}
}
