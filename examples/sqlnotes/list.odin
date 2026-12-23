package main

import ui "../../adapters/studio"
import v "../../violet"
import db "../../violet/sqlite"
import "core:fmt"
import nb "library"

database: db.Database
offset: int
search: ui.Editor
query_buf: [100]byte
search_field :: proc() -> ui.Field {return ui.field(ui.rect(20, 102, 272, 48), "Search notes…")}

refresh :: proc() {
	err := nb.load(database, &book, string(query_buf[:search.length]), offset)
	if err != .OK {
		fmt.println("SQL Notes search", err, db.message(database))
		status = "Search failed"
	} else {status = ""}
}
search_edit :: proc(result: ui.Edit_Result) {
	if result.changed {offset = 0; refresh()}
	if result.submitted {ui.blur(&keyboard)}
}
list_input :: proc(e: v.Event) {
	result := ui.keyboard_event(&keyboard, e)
	if result.handled {search_edit(result); return}
	if ui.field_event(&search, search_field(), e) {
		if keyboard.field != &search {ui.focus(&keyboard, &search, .Search)}
		return
	}
	if v.pressed(ui.rect(292, 102, 68, 48), e) {
		if keyboard.field == &search {ui.blur(&keyboard)} else {search = {
				buffer = query_buf[:],
			}; offset = 0; refresh()}
		return
	}
	for i in 0 ..< book.count {
		if v.pressed(
			ui.rect(12, f32(164 + i * 104), 336, 102),
			e,
		) {ui.blur(&keyboard); open_note(i); return}
	}
	if keyboard.field != nil {return}
	if offset > 0 && v.pressed(ui.rect(8, 600, 110, 58), e) {offset -= LIMIT; refresh()}
	if book.more && v.pressed(ui.rect(242, 600, 110, 58), e) {offset += LIMIT; refresh()}
	if v.pressed(ui.rect(12, 692, 336, 63), e) {book.notes[book.count] = {}; open_note(book.count)}
}
draw_list :: proc(c: v.Canvas) {
	ui.name(c, "SQL Notes")
	if read_only {ui.words(c, "Could not open database", 20, 170, 320, ui.PROBLEM); return}
	ui.draw_field(c, &search, search_field(), keyboard.field == &search)
	caption(c, ui.rect(292, 102, 68, 48), keyboard.field != nil ? "Done" : "Clear", ACCENT)
	if status != "" {ui.words(c, status, 22, 190, 310, ui.PROBLEM)} else if book.count == 0 {
		ui.words_centred(c, search.length > 0 ? "No matches" : "No notes yet", 180, 228, ui.SOFT)
	}
	for &n, i in book.notes[:book.count] {
		y := f32(172 + i * 104)
		t, b := string(n.title[:n.title_len]), string(n.body[:n.body_len])
		for r, j in b {if r == '\n' {b = b[:j]; break}}
		ui.one_line(c, .Body, t == "" ? "Untitled" : t, 22, y, 312, ui.INK)
		ui.one_line(c, .Body, b == "" ? "Empty note" : b, 22, y + 29, 312, ui.SOFT)
		ui.label(c, string(n.modified[:]), 22, y + 59, .Label, MUTED)
		v.fill_rect(c, ui.rect(22, y + 90, 316, 1), ui.TILE)
	}
	if keyboard.field != nil {ui.draw_keyboard(&keyboard, c); return}
	if offset > 0 {caption(c, ui.rect(8, 600, 110, 58), "Previous", ACCENT)}
	if book.more {caption(c, ui.rect(242, 600, 110, 58), "Next", ACCENT)}
	buf: [32]byte
	caption(
		c,
		ui.rect(120, 600, 120, 58),
		fmt.bprintf(buf[:], "Page %d", 1 + offset / LIMIT),
		MUTED,
	)
	ui.key(c, 12, 692, 336, "New note")
}
