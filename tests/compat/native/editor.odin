package main

import ui "../../../adapters/studio"
import nb "../../../examples/notes/notebook"
import v "../../../violet"
import fs "../../../violet/fs"
import "core:fmt"
import "core:time"

total, failures: int
expect :: proc(name: string, ok: bool) {
	total += 1
	if !ok {failures += 1}
	fmt.println("ODCOMPAT", ok ? "PASS" : "FAIL", name)
}

tap :: proc(k: ^ui.Keyboard, x, y: i32) -> ui.Edit_Result {
	down := ui.keyboard_event(k, {kind = .Touch_Down, x = x, y = y})
	up := ui.keyboard_event(k, {kind = .Touch_Up, x = x, y = y})
	return down.changed || down.submitted || down.rejected ? down : up
}

limit :: proc(a, b, c: string) -> bool {return len(a) + len(b) + len(c) <= 4}

editor_checks :: proc(c: v.Canvas) {
	buf, history, clip: [256]byte
	e := ui.Editor {
		buffer  = buf[:],
		history = history[:],
	}
	expect("editor.utf8", ui.set_text(&e, "aé界!") && !ui.select_range(&e, 2, 2))
	ui.move_cursor(&e, .Left)
	expect("editor.backspace", ui.erase(&e) && ui.text(&e) == "aé!")
	ui.move_cursor(&e, .Left, true)
	expect("editor.replace", ui.insert(&e, "bc") && ui.text(&e) == "abc!")
	expect(
		"editor.undo",
		ui.undo(&e) && ui.text(&e) == "aé!" && ui.redo(&e) && ui.text(&e) == "abc!",
	)
	ui.move_cursor(&e, .Start)
	expect("editor.delete", ui.erase(&e, true) && ui.text(&e) == "bc!")
	ui.select_range(&e, 2, 0)
	s, copied := ui.copy_selection(&e, clip[:], true)
	expect(
		"editor.clipboard",
		copied && s == "bc" && ui.text(&e) == "!" && ui.insert(&e, s) && ui.text(&e) == "bc!",
	)
	ui.select_all(&e)
	expect("editor.alias", ui.insert(&e, ui.text(&e)[1:]) && ui.text(&e) == "c!")
	ui.set_text(&e, "e\u0301👩‍💻")
	expect(
		"editor.grapheme",
		!ui.select_range(&e, 1, 1) &&
		ui.erase(&e) &&
		ui.text(&e) == "e\u0301" &&
		ui.erase(&e) &&
		e.length == 0,
	)
	ui.set_text(&e, "one two")
	ui.move_cursor(&e, .Word_Left)
	expect("editor.word", e.cursor == 4 && ui.erase(&e, word = true) && ui.text(&e) == "two")
	e.validate = limit
	expect(
		"editor.validation",
		!ui.insert(&e, "xx") && !ui.insert(&e, "\n") && ui.text(&e) == "two",
	)
	e.validate = nil
	bad := [2]byte{0xc2, 0xff}
	expect("editor.invalid_utf8", !ui.set_text(&e, string(bad[:])) && ui.text(&e) == "two")
	small := ui.Editor {
		buffer = clip[:2],
	}
	expect(
		"editor.capacity",
		ui.insert(&small, "é") && !ui.insert(&small, "b") && small.cursor == 2,
	)
	e.mode = .Integer
	expect("editor.integer", ui.set_text(&e, "-17") && !ui.insert(&e, ".5") && !ui.insert(&e, "-"))
	e.mode = .Decimal
	expect("editor.decimal", ui.insert(&e, ".5") && !ui.insert(&e, ".") && ui.text(&e) == "-17.5")
	e.mode = .Password
	ui.set_text(&e, "abcd")
	ui.select_all(&e)
	_, leaked := ui.copy_selection(&e, clip[:])
	expect("editor.password", !leaked && ui.erase(&e) && buf[3] == 0 && !ui.undo(&e))
	f := ui.field(ui.rect(14, 130, 240, 60))
	ui.set_text(&e, "abc")
	ui.page(c)
	ui.draw_field(c, &e, f, false)
	first := checksum(c)
	ui.set_text(&e, "XYZ")
	ui.page(c)
	ui.draw_field(c, &e, f, false)
	expect("editor.mask", first == checksum(c))
	e.mode = .Text
	ui.set_text(&e, "a very long single line string")
	ui.draw_field(c, &e, ui.field(ui.rect(20, 210, 72, 64)))
	expect("editor.horizontal", e.first_byte > 0)
	e.mode = .Multiline
	ui.set_text(&e, "12\n34\n56\n78\n")
	ui.draw_field(c, &e, f)
	expect("editor.scroll", e.first_line > 0)
	ui.move_vertical(&e, f, -1)
	expect("editor.vertical", e.cursor == 9)
	ui.move_cursor(&e, .Line_End)
	expect("editor.line_end", e.cursor == 11)
	ui.set_text(&e, "a very long line with enough words to wrap")
	ui.draw_field(c, &e, ui.field(ui.rect(14, 210, 90, 60)))
	expect("editor.wrap", e.first_line > 0)
	ui.set_text(&e, "abcd")
	ui.field_event(&e, f, {kind = .Touch_Down, x = 29, y = 274})
	ui.field_event(&e, f, {kind = .Touch_Move, x = 430, y = 274})
	ui.field_event(&e, f, {kind = .Touch_Up, x = 430, y = 274})
	expect("editor.drag", e.anchor == 0 && e.cursor == 4 && !e.dragging)
}

checksum :: proc(c: v.Canvas) -> u64 {
	n: u64
	for pixel in c.pixels {n += u64(pixel)}
	return n
}

keyboard_checks :: proc(c: v.Canvas) {
	buf: [128]byte
	e := ui.Editor {
		buffer = buf[:],
	}
	k: ui.Keyboard
	ui.focus(&k, &e, .Next, exact = true)
	defer ui.blur(&k)
	ui.page(c)
	blank := checksum(c)
	ui.draw_keyboard(&k, c)
	expect("keyboard.native", ui.keyboard_top(&k) < 650 && checksum(c) != blank)
	ui.keyboard_event(&k, {kind = .Touch_Down, x = 41, y = 1220})
	expect(
		"keyboard.release",
		e.length == 0 &&
		ui.keyboard_event(&k, {kind = .Touch_Up, x = 41, y = 1220}).changed &&
		ui.text(&e) == "q",
	)
	tap(&k, 54, 1412)
	tap(&k, 41, 1220)
	expect("keyboard.shift", ui.text(&e) == "qQ")
	tap(&k, 90, 1510)
	tap(&k, 41, 1220)
	expect("keyboard.numbers", ui.text(&e) == "qQ1")
	tap(&k, 54, 1412)
	tap(&k, 41, 1220)
	expect("keyboard.symbols", ui.text(&e) == "qQ1[")
	expect("keyboard.action", tap(&k, 630, 1510).submitted)
	ui.keyboard_event(&k, {kind = .Text, value = '界'})
	expect("keyboard.typed", ui.text(&e) == "qQ1[界")
	ui.keyboard_event(&k, {kind = .Key_Down, code = 0x12a})
	expect("keyboard.hardware_back", ui.text(&e) == "qQ1[")
	ui.keyboard_event(&k, {kind = .Key_Down, code = 0x1e1})
	ui.keyboard_event(&k, {kind = .Key_Down, code = 0x150})
	ui.keyboard_event(&k, {kind = .Key_Up, code = 0x1e1})
	expect("keyboard.hardware_selection", e.anchor == 4 && e.cursor == 3)
	ui.move_cursor(&e, .End)
	ui.keyboard_event(&k, {kind = .Touch_Down, x = 662, y = 1412})
	time.sleep(500 * time.Millisecond)
	ui.keyboard_tick(&k)
	ui.keyboard_event(&k, {kind = .Touch_Up, x = 662, y = 1412})
	expect("keyboard.repeat", e.length < 3)
	e.mode = .Multiline
	ui.focus(&k, &e)
	expect("keyboard.return", tap(&k, 630, 1510).changed && ui.text(&e)[e.length - 1] == '\n')
	e.mode = .Integer
	ui.set_text(&e, "")
	ui.focus(&k, &e)
	tap(&k, 41, 1220)
	expect(
		"keyboard.numeric",
		ui.text(&e) == "1" && ui.keyboard_event(&k, {kind = .Text, value = 'x'}).rejected,
	)
	e.mode = .Address
	ui.focus(&k, &e)
	ui.draw_keyboard(&k, c, .Dark)
	expect("keyboard.address", ui.keyboard_event(&k, {kind = .Key_Down, code = 0x128}).submitted)
	ui.focus(&k, &e, animate = true)
	first := ui.keyboard_top(&k)
	time.sleep(60 * time.Millisecond)
	ui.keyboard_tick(&k)
	expect("keyboard.animation", ui.keyboard_top(&k) < first)
	ui.keyboard_event(&k, {kind = .Lifecycle, value = 2})
	expect(
		"keyboard.focus_loss",
		k.field == nil && ui.keyboard_timeout(&k) == -1 && ui.keyboard_top(&k) == 800,
	)
}

// Keep the compatibility journal isolated from the user's notebook.
notebook_checks :: proc() {
	path :: "sdkcpui.test"
	defer fs.remove(path + ".a")
	defer fs.remove(path + ".b")
	book := nb.Book {
		count = 2,
	}
	book.notes[0].title_len = copy(book.notes[0].title[:], transmute([]byte)string("Café"))
	book.notes[0].body_len = copy(book.notes[0].body[:], transmute([]byte)string("First\nSecond"))
	book.notes[1].body_len = nb.BODY
	for &b in book.notes[1].body {b = 'x'}
	saved := nb.save(&book, path)
	loaded: nb.Book
	expect("notes.roundtrip", saved && nb.load(&loaded, path) && loaded == book)
	book.notes[0] = book.notes[1]
	book.notes[1] = {}
	book.count = 1
	expect("notes.delete", nb.save(&book, path) && nb.load(&loaded, path) && loaded == book)
	invalid := [5]byte{'N', 'O', 'T', 'E', 2}
	expect(
		"notes.truncated",
		fs.save_snapshot(path, invalid[:]) == .NONE && !nb.load(&loaded, path) && loaded == book,
	)
}
