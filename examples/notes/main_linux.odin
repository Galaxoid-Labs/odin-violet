package main
import app "../../violet/app"

import ui "../../adapters/studio"
import v "../../violet"
import "core:fmt"
import "core:time"
import nb "notebook"

SAVE :: "sdknotes.book"
LIMIT :: nb.LIMIT
TITLE :: nb.TITLE
BODY :: nb.BODY
ACCENT :: 0xff563acb
MUTED :: 0xff726f7d
PAPER :: 0xfff3f1fc

book: nb.Book
current := -1
title, body: ui.Editor
title_history: [TITLE]byte
body_history, clipboard: [BODY]byte
clip: string
keyboard: ui.Keyboard
confirm, dirty, read_only: bool
status: string
last_change: time.Tick

save :: proc() -> bool {
	if read_only {return false}
	if !dirty {return true}
	if current >= 0 {
		book.notes[current].title_len, book.notes[current].body_len = title.length, body.length
	}
	if !nb.save(&book, SAVE) {
		status = "Save failed"
		last_change = time.tick_now()
		return false
	}
	dirty = false
	status = "Saved"
	return true
}

changed :: proc() {
	dirty = true
	last_change = time.tick_now()
	status = "Editing"
}

open_note :: proc(i: int) {
	current = i
	n := &book.notes[i]
	title = {
		buffer  = n.title[:],
		history = title_history[:],
		length  = n.title_len,
	}
	body = {
		buffer  = n.body[:],
		history = body_history[:],
		mode    = .Multiline,
		length  = n.body_len,
	}
	ui.move_cursor(&title, .End)
	ui.move_cursor(&body, .End)
	status = "Saved"
	if i == book.count {
		book.count += 1
		changed()
		ui.focus(&keyboard, &title, .Next)
	} else {ui.focus(&keyboard, &body)}
}

fields :: proc() -> (ui.Field, ui.Field) {
	return ui.field(
		ui.rect(20, 107, 320, 48),
		"Title",
		.Title,
	), ui.field(ui.rect(20, 172, 320, ui.keyboard_top(&keyboard) - 246), "Start writing…")
}

tools := [?]string{"All", "Copy", "Cut", "Paste", "Undo", "Hide"}
tool :: proc(i: int) -> v.Rect {
	return ui.rect(f32(i * 60), ui.keyboard_top(&keyboard) - 59, 60, 49)
}
caption :: proc(c: v.Canvas, r: v.Rect, s: string, ink: u32) {
	ui.label(
		c,
		s,
		f32(r.x + r.w / 2) / 2 - ui.width(s, .Label) / 2,
		f32(r.y) / 2 + 12,
		.Label,
		ink,
	)
}

draw :: proc(c: v.Canvas) {
	ui.page(c)
	if current < 0 {
		ui.name(c, "Notes")
		if read_only {ui.words(c, "Could not load notes", 20, 170, 320, ui.PROBLEM); return}
		if book.count == 0 {
			ui.words_centred(c, "No notes yet", 180, 320, ui.SOFT)
		}
		for &n, i in book.notes[:book.count] {
			t := string(n.title[:n.title_len])
			s := string(n.body[:n.body_len])
			for r, j in s {if r == '\n' {s = s[:j]; break}}
			y := f32(132 + i * 86)
			ui.words(c, t == "" ? "Untitled" : t, 22, y, 312)
			ui.words(c, s == "" ? "Empty note" : s, 22, y + 31, 312, ui.SOFT)
			v.fill_rect(c, ui.rect(22, y + 69, 316, 1), ui.TILE)
		}
		if book.count <
		   LIMIT {ui.key(c, 12, 692, 336, "New note")} else {ui.words_centred(c, "Notebook full", 180, 704, ui.SOFT)}
		if dirty {ui.words(c, status, 20, 656, 320, ui.PROBLEM)}
		return
	}
	caption(c, ui.rect(8, 42, 78, 44), confirm ? "Cancel" : "Delete", ui.PROBLEM)
	caption(c, ui.rect(93, 42, 174, 44), confirm ? "Delete note?" : status, MUTED)
	caption(
		c,
		ui.rect(274, 42, 78, 44),
		confirm ? "Delete" : "Done",
		confirm ? ui.PROBLEM : ACCENT,
	)
	tf, bf := fields()
	ui.draw_field(c, &title, tf, keyboard.field == &title)
	v.fill_rect(c, ui.rect(20, 153, 320, 1), ui.FIELD)
	ui.draw_field(c, &body, bf, keyboard.field == &body)
	if keyboard.field != nil {
		for name, i in tools {
			r := tool(i)
			v.fill_rect(c, r, PAPER)
			caption(c, r, i == 4 && keyboard.field.undone ? "Redo" : name, ACCENT)
		}
		ui.draw_keyboard(&keyboard, c)
	} else if !confirm {
		caption(c, ui.rect(0, 725, 360, 50), "Tap to edit", MUTED)
	}
}

edit :: proc(result: ui.Edit_Result) {
	if result.changed {changed()}
	if result.rejected {status = "Limit reached"}
	if result.submitted {
		if keyboard.field ==
		   &title {ui.focus(&keyboard, &body)} else {ui.focus(&keyboard, &title, .Next)}
	}
}

input :: proc(e: v.Event) {
	if read_only {return}
	if current < 0 {
		if book.count < LIMIT &&
		   v.pressed(ui.rect(12, 692, 336, 63), e) {open_note(book.count); return}
		for i in 0 ..< book.count {
			if v.pressed(ui.rect(12, f32(122 + i * 86), 336, 86), e) {open_note(i); return}
		}
		return
	}
	if e.kind == .Key_Down && keyboard.field == &body && (e.code == 0x151 || e.code == 0x152) {
		_, bf := fields()
		ui.move_vertical(
			&body,
			bf,
			e.code == 0x151 ? 1 : -1,
			keyboard.shift_left || keyboard.shift_right,
		)
		return
	}
	result := ui.keyboard_event(&keyboard, e)
	if result.handled {edit(result); return}
	if v.pressed(ui.rect(8, 42, 78, 44), e) {
		confirm = !confirm
		ui.blur(&keyboard)
		return
	}
	if v.pressed(ui.rect(274, 42, 78, 44), e) {
		if confirm {
			for i in current ..< book.count - 1 {book.notes[i] = book.notes[i + 1]}
			book.count -= 1
			book.notes[book.count] = {}
			current = -1
			confirm = false
			changed()
		}
		if save() {ui.blur(&keyboard); current = -1}
		return
	}
	if confirm {return}
	if field := keyboard.field; field != nil {
		for _, i in tools {
			if !v.pressed(tool(i), e) {continue}
			switch i {
			case 0:
				ui.select_all(field)
			case 1, 2:
				s, ok := ui.copy_selection(field, clipboard[:], cut = i == 2)
				if ok {
					clip = s
					if i == 2 {changed()} else {status = "Copied"}
				} else {status = "Select text"}
			case 3:
				if clip != "" && ui.insert(field, clip) {changed()} else {status = "Cannot paste"}
			case 4:
				if field.undone ? ui.redo(field) : ui.undo(field) {changed()}
			case 5:
				ui.blur(&keyboard)
			}
			return
		}
	}
	tf, bf := fields()
	if ui.field_event(&title, tf, e) {
		if keyboard.field != &title {ui.focus(&keyboard, &title, .Next)}
	} else if ui.field_event(&body, bf, e) {
		if keyboard.field != &body {ui.focus(&keyboard, &body)}
	}
}

main :: proc() {
	read_only = !nb.load(&book, SAVE)
	if read_only {fmt.println("Notes: unable to read notebook")}
	defer ui.blur(&keyboard)
	defer save()
	app.run({
		mode = .On_Demand,
		pause = proc(a: ^app.App) {save()},
		event = proc(a: ^app.App, e: v.Event) {input(e)},
		draw = render,
	})
}

render :: proc(a: ^app.App) {
	if ui.keyboard_timeout(&keyboard) >= 0 {edit(ui.keyboard_tick(&keyboard))}
	if dirty {
		if time.tick_since(last_change) >= 550 * time.Millisecond {save()}
		if dirty {app.request_frame(a, 550 * time.Millisecond - time.tick_since(last_change))}
	}
	draw(a.display.canvas)
	if ms := ui.keyboard_timeout(&keyboard); ms >= 0 {
		app.request_frame(a, time.Duration(ms) * time.Millisecond)
	}
}
