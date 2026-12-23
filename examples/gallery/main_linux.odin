package main
import ui "../../adapters/studio"
import v "../../violet"
import app "../../violet/app"
import "core:fmt"
import "core:os"


Page :: enum {
	Index,
	Controls,
	Studio,
	Actions,
	Fields,
	Type,
	Paper,
	Motion,
	List,
	Navigation,
	Details,
	Sheet,
	Confirm,
	Toast,
	Menu,
	Collection,
	Pickers,
	Viewer,
	Forms,
	Feedback,
	Appearance,
	Context,
}
names := [22]string {
	"Components",
	"Controls",
	"Studio",
	"Actions",
	"Text input",
	"Type & icons",
	"Paper",
	"Motion",
	"Swipe list",
	"Navigation",
	"Details",
	"Sheet",
	"Dialog",
	"Overlay",
	"Menu",
	"Lists and grids",
	"Pickers",
	"Image viewer",
	"Forms and tabs",
	"Feedback",
	"Appearance",
	"Context",
}
g: ui.Palette
// Register targets as each page draws, using logical coordinates.
targets: [32]v.Rect
down := -1
BACK :: 30
SLIDE :: 29
target :: proc(id: int, x, y, w, h: f32) {targets[id] = ui.rect(x, y, w, h)}
hit :: proc(e: v.Event) -> int {
	for r, i in targets {if r.w > 0 &&
		   int(e.x) >= r.x &&
		   int(e.x) < r.x + r.w &&
		   int(e.y) >= r.y &&
		   int(e.y) < r.y + r.h {return i}}
	return -1
}
go :: proc(p: Page) {
	ui.collection_cancel(&items)
	ui.toast_clear(&toast)
	ui.blur(&keyboard)
	down = -1
	if p == .Index {ui.navigate_back(&nav)} else {ui.push(&nav, p)}
	targets = {}
	ui.swipe_clear(swipe)
}
show_cards: bool

main :: proc() {
	gallery()
	// Violet owns display and input for the lifetime of this final screen.
	if show_compositor {compositor_demo(); return}
	if show_cards {ui.run_ui("System cards", cards)}
}
cards :: proc(frame: ui.UI, state: rawptr) {
	buf: [32]byte
	ui.card_stat(frame, "Items", fmt.bprintf(buf[:], "%d", count))
	ui.canvas(frame, 130, proc(c: v.Canvas, r: v.Rect, state: rawptr) {
		for i in 0 ..< min(count, 10) {
			ui.circle(c, f32(r.x + 44 + i * 60), f32(r.y + 65), 19, 0xff7454be)
		}
	})
	ui.spacer(frame, 12)
	ui.status(frame, "Done closes Components")
	switch ui.button_row(frame, {{"Remove", false}, {"Add", true}}) {
	case 0:
		count = max(count - 1, 0)
	case 1:
		count = min(count + 1, 10)
	}
	if ui.button(frame, "Reset") {count = 0}
	if ui.primary_button(frame, "Done") {os.exit(0)}
}
gallery :: proc() {
	extras_init()
	defer extras_destroy()
	ui.nav_init(&nav, .Index)
	defer ui.nav_destroy(&nav)
	orb = ui.orb_create(.Orb)
	defer ui.orb_destroy(orb)
	voice = ui.voice_create()
	defer ui.voice_destroy(voice)
	tape = ui.tape_create(288, 74)
	defer ui.tape_destroy(tape)
	ui.tape_start(tape)
	swipe = ui.swipe_create()
	defer ui.swipe_destroy(swipe)
	defer ui.blur(&keyboard)
	field.buffer = buffer[:]
	field.history = history[:]
	body.buffer = notes[:]
	body.mode = .Multiline
	app.run({
		mode = .On_Demand,
		multitouch = true,
		event = input,
		draw = draw,
		pause = proc(
			a: ^app.App,
		) {ui.collection_cancel(&items); ui.nav_cancel(&nav); down = -1; ui.blur(&keyboard); ui.swipe_clear(swipe)},
	})
}
input :: proc(a: ^app.App, e: v.Event) {
	if ui.nav_event(
		&nav,
		e,
	) {down = -1; if nav.dragging {ui.collection_cancel(&items); ui.blur(&keyboard); ui.swipe_clear(swipe)}; return}
	page := ui.current(&nav)
	if extras_input(page, e) {return}
	if page == .Fields {
		result := ui.keyboard_event(&keyboard, e)
		if result.submitted {ui.blur(&keyboard)}
		if result.handled {return}
		if ui.field_event(
			&field,
			search_box(),
			e,
		) {if keyboard.field != &field {ui.focus(&keyboard, &field, .Search)}; return}
		if ui.field_event(
			&body,
			body_box(),
			e,
		) {if keyboard.field != &body {ui.focus(&keyboard, &body)}; return}
	}
	if page == .List && swipe_input(e) {down = -1; return}
	if e.kind == .Touch_Down {down = hit(e)}
	if down == SLIDE && (e.kind == .Touch_Down || e.kind == .Touch_Move || e.kind == .Touch_Up) {
		level = clamp((f32(e.x) / ui.SCALE - 12) / 336, 0, 1)
	}
	if e.kind != .Touch_Up {return}
	id := down
	down = -1
	if id < 0 || id != hit(e) || id == SLIDE {return}
	if id == BACK {go(.Index); return}
	switch page {
	case .Navigation, .Details, .Sheet, .Confirm, .Toast, .Menu:
		nav_action(page, id, e)
	case .Collection, .Pickers, .Viewer, .Forms, .Feedback, .Appearance, .Context:
		extras_action(page, id, e)
	case .Index:
		if id == 21 {more = ui.segment_at(f32(e.x) / 2, 12, 336, 2) == 1; return}
		if more {
			if id == 7 {show_compositor = true; app.quit(a); return}
			go(Page(int(Page.Collection) + id - 1)); return
		}
		if id == 10 {show_cards = true; count = min(count, 10); app.quit(a); return}
		go(Page(id))
	case .Controls:
		switch id {
		case 0:
			enabled = !enabled
		case 1:
			checked = !checked
		case 2:
			go(.Actions)
		case 3:
			choice = ui.segment_at(f32(e.x) / 2, 12, 336, 3)
		case 4:
			enabled = true; checked = false; choice = 1; level = 0.6
		}
	case .Studio:
		switch id {
		case 0:
			go(.Fields)
		case 1:
			checked = !checked
		case 2:
			choice = ui.place_at(f32(e.x) / 2, 3)
		case 3:
			count = max(0, count - 1)
		case 4, 5:
			count += 1
		}
	case .Actions:
		if id ==
		   8 {message = ""} else if id == 9 {go(.Studio)} else {message = tones[id]; ui.key_down(ui.Tone(id), false)}
	case .Fields:
		switch id {
		case 0:
			ui.blur(&keyboard)
		case 1:
			field = {
				buffer  = buffer[:],
				history = history[:],
			}; body = {
				buffer = notes[:],
				mode   = .Multiline,
			}; ui.blur(&keyboard)
		case 2:
			ui.undo(&field)
		case 3:
			ui.redo(&field)
		}
	case .Type:
		ink = (ink + 1) % 3
	case .Paper:
		paper_on = !paper_on
	case .Motion:
		playing = !playing
	case .List:
		if id == 12 {removed = {}} else {selected[id] = !selected[id]}
	}
}
draw_page :: proc(c: v.Canvas, page: Page, a: ^app.App) {
	targets = {}
	g = ui.palette(false)
	ui.ground(c)
	if page == .Index {
		ui.title(c, "Components", false)
		ui.segmented(c, 12, 100, 336, {"Essentials", "More"}, more ? 1 : 0)
		target(21, 12, 100, 336, 48)
		if more {extras_index(c); return}
		rows: [10]ui.Row
		captions := [10]string {
			"Switches, segments and level",
			"Places, slider and counter",
			"Keys, notice and offer",
			"Search, editor and keyboard",
			"Text styles and symbols",
			"Embossing and switches",
			"Ring, orb and voice",
			"Swipe to remove, tap to select",
			"Transitions, sheets and dialogs",
			"System UI • Done closes the app",
		}
		for &r, i in rows {r = {
				label   = i == 9 ? "System cards" : names[i + 1],
				caption = captions[i],
				trail   = .Chevron,
			}}
		edges: [11]f32
		ui.list(c, 12, 162, 336, rows[:], down - 1, edges[:])
		for i in 0 ..< 10 {target(i + 1, 12, edges[i], 336, edges[i + 1] - edges[i])}
		return
	}
	if page == .Studio {ui.page(c)}
	ui.back(c, down == BACK)
	target(BACK, 4, 33, 62, 57)
	ui.label_mid(c, .Title, names[int(page)], 56, 304, 45, page == .Studio ? ui.INK : g.ink_1)
	switch page {
	case .Index, .Sheet, .Confirm, .Toast, .Menu, .Context:
	case .Collection, .Pickers, .Viewer, .Forms, .Feedback, .Appearance:
		extras_page(a, c, page)
	case .Navigation:
		navigation_page(c)
	case .Details:
		details(c)
	case .Controls:
		controls(c)
	case .Studio:
		studio(c)
	case .Actions:
		actions(c)
	case .Fields:
		fields(a, c)
	case .Type:
		typography(c)
	case .Paper:
		paper(c)
	case .Motion:
		motion(a, c)
	case .List:
		list_page(a, c)
	}
}
enabled := true
checked := false
level: f32 = 0.6
choice := 1
count := 3
options := [3]string{"Low", "Medium", "High"}
controls :: proc(c: v.Canvas) {
	rows := [3]ui.Row {
		{
			label = "Notifications",
			trail = .Switch,
			progress = enabled ? 1 : 0,
			held = down == 0 ? 1 : 0,
		},
		{label = "Favourites", trail = .Check, progress = checked ? 1 : 0},
		{label = "Button styles", trail = .Chevron},
	}
	edges: [4]f32
	ui.list(c, 12, 116, 336, rows[:], down, edges[:])
	for i in 0 ..< 3 {target(i, 12, edges[i], 336, edges[i + 1] - edges[i])}
	ui.group_label(c, "Priority", 12, 340, 336)
	ui.segmented(c, 12, 378, 336, options[:], choice)
	target(3, 12, 378, 336, 48)
	ui.group_label(c, "Brightness", 12, 454, 336)
	buf: [16]byte
	ui.level(c, 12, 492, 336, level, fmt.bprintf(buf[:], "%d", int(level * 100)), "%", "sun")
	target(SLIDE, 12, 492, 336, 64)
	ui.note(c, "Drag across the bar to adjust the level.", 12, 570, 336)
	ui.action_key(c, 12, 654, 336, 62, "Reset", "", .Strong, down == 4)
	target(4, 12, 654, 336, 62)
}
studio :: proc(c: v.Canvas) {
	ui.search(c, 12, 110, 336, "Search", string(field.buffer[:field.length]))
	target(0, 12, 110, 336, 52)
	ui.row(c, 178, "Pinned", "Tap to toggle", trail = 60, pressed = down == 1 ? 1 : 0)
	if checked {ui.check(c, 304, 221)}
	target(1, 12, 178, 336, 86)
	ui.places(c, 284, options[:], choice)
	target(2, 12, 284, 336, 56)
	buf: [32]byte
	ui.slider(
		c,
		12,
		366,
		336,
		level,
		fmt.bprintf(buf[:], "%d%%", int(level * 100)),
		held = down == SLIDE ? 1 : 0,
	)
	target(SLIDE, 12, 366, 336, 60)
	ui.figure(c, fmt.bprintf(buf[:], "%d", count), " items", 454)
	for i in 0 ..< 2 {
		x := f32(12 + i * 292)
		ui.round_key(c, x, 562, down == 3 + i ? 1 : 0)
		ui.icon(c, i == 0 ? "minus" : "plus", x + 12, 574, 20)
		target(3 + i, x, 562, 44, 44)
	}
	ui.key(c, 12, 636, 336, "Add item", glyph = "plus", pressed = down == 5 ? 1 : 0)
	target(5, 12, 636, 336, 63)
}
tones := [6]string{"Key", "Well", "Strong", "Accent", "Fault", "Quiet"}
message := "Accent"
actions :: proc(c: v.Canvas) {
	for name, i in tones {
		x, y := f32(12 + i % 2 * 172), f32(110 + i / 2 * 89)
		if i <
		   2 {ui.large_key(c, x, y, 164, 78, name, "plus", ui.Tone(i), down == i)} else {ui.action_key(c, x, y, 164, 78, name, "", ui.Tone(i), down == i)}
		target(i, x, y, 164, 78)
	}
	if message != "" {
		_, button := ui.notice(c, message, "Button selected", 404, "Dismiss", down == 8)
		targets[8] = ui.frame_rect(button)
	} else {ui.note(c, "Choose a button to display a notice.", 12, 414, 336)}
	ui.offer(c, 12, 604, 336, "Open", "Studio", 0, false, down == 9)
	target(9, 12, 604, 336, ui.offer_height())
}
