package main
import ui "../../adapters/studio"
import v "../../violet"
import app "../../violet/app"
import "core:fmt"
import "core:time"

nav: ui.Navigation(Page)
transition: ui.Transition
saved: bool

draw :: proc(a: ^app.App) {
	g = ui.palette(false)
	ui.nav_draw(&nav, a.display.canvas, render, a)
	if delay := ui.nav_delay(&nav); delay >= 0 {app.request_frame(a, delay)}
}
render :: proc(c: v.Canvas, d: ui.Destination(Page), data: rawptr) {
	targets = {}
	if d.kind == .Page {
		draw_page(c, d.route, cast(^app.App)data)
	} else {
		modal(c, d)
	}
}
nav_button :: proc(c: v.Canvas, id: int, x, y, w: f32, label: string, tone: ui.Tone = .Key) {
	ui.action_key(c, x, y, w, 52, label, "", tone, down == id)
	target(id, x, y, w, 52)
}
navigation_page :: proc(c: v.Canvas) {
	styles := [6]string{"Slide", "Rise", "Fade", "Wipe", "Zoom", "Drop"}
	for label, i in styles {
		x, y := 12 + 114 * f32(i % 3), 96 + 54 * f32(i / 3)
		selected := ui.Transition(i + (i >= 3 ? 1 : 0)) == transition
		ui.action_key(c, x, y, 108, 48, label, "", selected ? .Strong : .Key, down == 10 + i)
		target(10 + i, x, y, 108, 48)
	}
	nav_button(c, 1, 12, 212, 336, "Open details", .Strong)
	ui.group_label(c, "Presentations", 12, 294, 336)
	nav_button(c, 2, 12, 334, 336, "Bottom sheet")
	nav_button(c, 3, 12, 396, 336, "Confirmation dialog")
	nav_button(c, 4, 12, 458, 336, "Timed overlay")
	nav_button(c, 6, 12, 520, 336, "Anchored menu")
	rows := [1]ui.Row {
		{label = "Reduce motion", trail = .Switch, progress = nav.reduce_motion ? 1 : 0},
	}
	h := ui.list(c, 12, 594, 336, rows[:], down == 5 ? 0 : -1)
	target(5, 12, 594, 336, h)
	ui.note(c, saved ? "Changes saved." : "Swipe from the left edge to go back.", 12, 680, 336)
}
details :: proc(c: v.Canvas) {
	buf: [64]byte
	ui.label(c, fmt.bprintf(buf[:], "Page %d", nav.depth), 20, 126, .Readout_MD, g.ink_1)
	ui.note(c, "Try a short edge drag, then swipe all the way back.", 12, 214, 336)
	if nav.depth < 10 {nav_button(c, 1, 12, 320, 336, "Push another page", .Strong)}
	nav_button(c, 2, 12, 390, 336, "Replace with Studio")
	nav_button(c, 3, 12, 460, 336, "Back to Navigation")
	nav_button(c, 4, 12, 530, 336, "Back to Components")
}
modal :: proc(c: v.Canvas, d: ui.Destination(Page)) {
	r := d.bounds
	x, y, w := r.x + 16, r.y, r.w - 32
	b := ui.palette(true)
	#partial switch d.route {
	case .Sheet:
		ui.label(c, "Quick actions", x, y + 40, .Title, b.ink_1)
		ui.one_line(c, .Body, "Drag the handle down to dismiss.", x, y + 87, w, b.ink_2)
		nav_button(c, 1, x, y + 140, w, "Review changes", .Strong)
		nav_button(c, 2, x, y + 208, w, "Close")
	case .Confirm:
		ui.label(c, "Save changes?", x, y + 24, .Heading, b.ink_1)
		ui.one_line(c, .Body, "This is a temporary demo.", x, y + 70, w, b.ink_2)
		nav_button(c, 1, x, y + 126, (w - 8) / 2, "Cancel")
		nav_button(c, 2, x + (w + 8) / 2, y + 126, (w - 8) / 2, "Save", .Strong)
	case .Context:
		context_rect = r
		ui.context_menu(c, r, commands[:])
		for i in 0 ..< 2 {targets[i] = ui.frame_rect(ui.menu_cell(r, 2, i))}
	case .Menu:
		nav_button(c, 1, x, y + 12, w, "Show details")
		nav_button(c, 2, x, y + 72, w, "Close")
	case .Toast:
		ui.label(c, "Preview notification", x, y + 16, .Label, b.ink_1)
		ui.one_line(c, .Caption, "Tap to dismiss", x, y + 46, w, b.ink_2)
		target(1, r.x, r.y, r.w, r.h)
	}
}
nav_action :: proc(page: Page, id: int, e: v.Event) {
	#partial switch page {
	case .Navigation:
		switch id {
		case 10 ..= 15:
			i := id - 10
			transition = ui.Transition(i + (i >= 3 ? 1 : 0))
		case 1:
			ui.push(&nav, .Details, transition)
		case 2:
			ui.present(&nav, .Sheet, .Sheet, 292)
		case 3:
			ui.present(&nav, .Confirm, .Dialog, 202, locked = true)
		case 4:
			ui.present(&nav, .Toast, .Overlay, 86, duration = 2500 * time.Millisecond)
		case 6:
			ui.popover(&nav, .Menu, {12, 520, 336, 52}, 240, 136)
		case 5:
			nav.reduce_motion = !nav.reduce_motion
		}
	case .Menu:
		ui.dismiss(&nav, animated = false)
		if id == 1 {ui.push(&nav, .Details, transition)}
	case .Details:
		switch id {
		case 1:
			ui.push(&nav, .Details, transition)
		case 2:
			ui.replace_page(&nav, .Studio)
		case 3:
			ui.pop_to(&nav, .Navigation)
		case 4:
			ui.pop_to_root(&nav)
		}
	case .Sheet:
		if id ==
		   1 {ui.present(&nav, .Confirm, .Dialog, 202, locked = true)} else {ui.dismiss(&nav)}
	case .Confirm:
		if id == 1 {ui.dismiss(&nav)} else {saved = true; ui.dismiss_all(&nav)}
	case .Toast:
		ui.dismiss(&nav)
	}
}
