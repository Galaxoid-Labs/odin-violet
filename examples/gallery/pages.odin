package main
import ui "../../adapters/studio"
import v "../../violet"
import app "../../violet/app"
import "core:math"
import "core:time"

field, body: ui.Editor
keyboard: ui.Keyboard
buffer, history: [128]byte
notes: [512]byte
search_box :: proc() -> ui.Field {return ui.field(ui.rect(22, 136, 316, 50), "Search")}
body_box :: proc() -> ui.Field {return ui.field(
		ui.rect(22, 246, 316, 130),
		"Write a few lines…",
	)}
fields :: proc(a: ^app.App, c: v.Canvas) {
	if ui.keyboard_timeout(&keyboard) >= 0 {
		result := ui.keyboard_tick(&keyboard)
		if result.submitted {ui.blur(&keyboard)}
	}
	ui.group_label(c, "Search field", 12, 96, 336)
	ui.group_label(c, "Multiline", 12, 206, 336)
	ui.panel(c, ui.rect(12, 130, 336, 62), ui.TILE)
	ui.panel(c, ui.rect(12, 240, 336, 142), ui.TILE)
	ui.draw_field(c, &field, search_box(), keyboard.field == &field)
	ui.draw_field(c, &body, body_box(), keyboard.field == &body)
	if keyboard.field != nil {
		ui.action_key(c, 255, 390, 93, 44, "Hide", "", .Key, down == 0)
		target(0, 255, 390, 93, 44)
		ui.draw_keyboard(&keyboard, c)
		if ms := ui.keyboard_timeout(&keyboard);
		   ms >= 0 {app.request_frame(a, time.Duration(ms) * time.Millisecond)}
	} else {
		ui.note(c, "Tap a field to type. Drag across text to select it.", 12, 410, 336)
		for label, i in ([3]string{"Clear", "Undo", "Redo"}) {
			x := f32(12 + 114 * i)
			ui.action_key(c, x, 530, 108, 56, label, "", .Key, down == i + 1)
			target(i + 1, x, 530, 108, 56)
		}
		ui.note(c, "Undo and redo apply to the search field.", 12, 605, 336)
	}
}
ink: int
typography :: proc(c: v.Canvas) {
	colors := [3]u32{g.ink_1, g.accent, g.fault}
	color := colors[ink]
	ui.numerals(c, "12:45", 20, 116, 52, color)
	ui.label(c, "A headline", 20, 202, .Title, color)
	ui.label(c, "Section heading", 20, 254, .Heading, color)
	ui.label(c, "Body text in Café", 20, 302, .Body, color)
	ui.label(c, "Label", 20, 344, .Label, color)
	ui.label(c, "Caption", 20, 384, .Caption, color)
	ui.label(c, "0123456789", 20, 418, .Data, color)
	for name, i in ([5]string{"plus", "minus", "close", "search", "chevron-left"}) {
		ui.icon(c, name, f32(24 + i * 66), 476, 28, color)
	}
	for name, i in ([5]string{"settings", "music", "maps", "recorder", "calculator"}) {
		ui.application_picture(c, name, 0, f32(24 + i * 66), 548, 36, color)
	}
	ui.action_key(c, 12, 650, 336, 60, "Change ink", "", .Strong, down == 0)
	target(0, 12, 650, 336, 60)
}
paper_on := true
paper :: proc(c: v.Canvas) {
	ui.paper_slab(c, ui.rect(16, 118, 328, 224), 42, 0xffd9d4c9)
	for icon, i in ([3]ui.Paper_Icon{.Music, .Settings, .Agent}) {
		mask := ui.mask_icon(icon)
		defer ui.mask_destroy(mask)
		sprite := ui.mask_emboss(mask, paper_on ? 0xff536991 : 0xff94846e, 6)
		defer ui.sprite_destroy(sprite)
		ui.sprite_draw(sprite, c, i32(154 + i * 206), 452, true)
	}
	ui.paper_well(c, ui.rect(16, 378, 328, 108), 32)
	ui.label(c, "Blue ink", 36, 417, .Label, ui.GROUND)
	ui.paper_switch(c, 486, 832, paper_on)
	target(0, 16, 378, 328, 108)
	ui.note(c, "Tap the switch to change the embossed icons.", 16, 524, 328)
}
orb: ui.Orb
voice: ui.Voice
tape: ui.Tape
playing := true
elapsed: f64
motion :: proc(a: ^app.App, c: v.Canvas) {
	if playing {
		elapsed += 0.05
		sample := f32(0.5 + 0.45 * math.sin(elapsed * 5))
		ui.orb_push(orb, sample)
		ui.orb_advance(orb, 0.05)
		ui.voice_push(voice, sample)
		ui.voice_advance(voice, 0.05)
		ui.tape_push(tape, sample, 1 - sample)
		ui.tape_step(tape, 0.05)
		app.request_frame(a, 50 * time.Millisecond)
	}
	ui.group_label(c, "Ring and orb", 12, 118, 336)
	ui.ring(c, 90, 239, 112, .Listen, elapsed, g.ink_1)
	ui.orb_draw(orb, c, 198, 175, 130, 130, g.ink_1)
	ui.group_label(c, "Voice and tape", 12, 336, 336)
	ui.voice_wave(voice, c, 28, 408, 300, g.ink_1, false)
	ui.tape_draw(tape, c, 32, 478, g.ink_1, g.accent)
	ui.note(c, "Simulated audio levels", 12, 570, 336)
	ui.action_key(c, 12, 648, 336, 62, playing ? "Pause" : "Play", "", .Strong, down == 0)
	target(0, 12, 648, 336, 62)
}
swipe: ui.Swipe
removed, selected: [6]bool
swipe_input :: proc(e: v.Event) -> bool {
	t := ui.scroll_stamp(e.timestamp_us)
	#partial switch e.kind {
	case .Touch_Down:
		id := hit(e)
		if id >= 0 &&
		   id <
			   6 {ui.swipe_begin(swipe, id, targets[id], e.x, e.y, t)} else {ui.swipe_begin(swipe, -1, {}, e.x, e.y, t)}
	case .Touch_Move:
		return ui.swipe_follow(swipe, e.x, e.y, t)
	case .Touch_Up:
		return ui.swipe_release(swipe, e.x, e.y, t)
	}
	return false
}
list_page :: proc(a: ^app.App, c: v.Canvas) {
	if id := ui.swipe_advance(swipe); id >= 0 && id < 6 {removed[id] = true}
	ui.note(c, "Tap to select. Swipe left to remove a row.", 12, 106, 336)
	y: f32 = 168
	for label, i in ([6]string{"Violet", "Iris", "Indigo", "Plum", "Orchid", "Lavender"}) {
		if removed[i] {continue}
		rows := [1]ui.Row{{label = label, trail = .Check, progress = selected[i] ? 1 : 0}}
		h := ui.list(c, 12, y, 336, rows[:], down == i ? 0 : -1)
		target(i, 12, y, 336, h)
		y += h + 5
	}
	ui.swipe_draw(swipe, c)
	if ui.swipe_animating(swipe) {app.request_frame(a, 16 * time.Millisecond)}
	ui.action_key(c, 12, 662, 336, 60, "Restore rows", "", .Strong, down == 12)
	target(12, 12, 662, 336, 60)
}
