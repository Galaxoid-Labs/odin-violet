package main
import ui "../../adapters/studio"
import v "../../violet"
import app "../../violet/app"
import db "../../violet/sqlite"
import "core:strings"
import "core:time"

database: db.Database
keyboard: ui.Keyboard
editor: ui.Editor
buffer: [72]byte
ids: [4]i64
rows: [4]v.Button
buttons: [3]v.Button
editing: i64
offset, count: int
more: bool
message: string
field :: proc() -> ui.Field {return ui.field(
		ui.rect(20, 120, 320, 52),
		editing == 0 ? "Search or enter an item" : "Item name",
	)}

main :: proc() {
	err: db.Error
	database, err = db.open(APP_ID + ".db")
	if err == .OK {
		defer db.close(database)
		err = db.migrate(
			database,
			[]string {
				`
 CREATE TABLE items(id INTEGER PRIMARY KEY, name TEXT NOT NULL);
 INSERT INTO items(name) VALUES ('Notebook'),('Camera'),('Water bottle');
 `,
			},
		)
		if err == .OK {
			editor.buffer = buffer[:]
			defer ui.blur(&keyboard)
			app.run({
				mode = .On_Demand,
				event = input,
				draw = draw,
				pause = proc(a: ^app.App) {ui.blur(&keyboard)},
			})
			return
		}
	}
	app.run({
		mode = .On_Demand,
		draw = proc(
			a: ^app.App,
		) {ui.ground(a.display.canvas); ui.note(a.display.canvas, "Could not open the database.", 20, 140, 320)},
	})
}
clear :: proc() {editing = 0; offset = 0; ui.set_text(&editor, ""); ui.blur(&keyboard)}
save :: proc() {
	name := strings.trim_space(ui.text(&editor))
	if name == "" {message = "Enter a name first"; return}
	err: db.Error
	if editing ==
	   0 {err = db.exec(database, "INSERT INTO items(name) VALUES(?)", name)} else {err = db.exec(database, "UPDATE items SET name=? WHERE id=?", name, editing)}
	if err != .OK {message = "Could not save"; return}
	clear(); message = "Saved"
}
input :: proc(a: ^app.App, e: v.Event) {
	result := ui.keyboard_event(&keyboard, e)
	if result.changed {offset = 0; message = ""}
	if result.submitted {save(); return}
	if result.handled {return}
	if ui.field_event(
		&editor,
		field(),
		e,
	) {if keyboard.field == nil {ui.focus(&keyboard, &editor)}; return}
	if v.button_event(&buttons[0], e) {save(); return}
	if v.button_event(
		&buttons[1],
		e,
	) {if editing == 0 && keyboard.field != nil {ui.blur(&keyboard)} else {clear()}; message = ""; return}
	if keyboard.field != nil {return}
	if v.button_event(&buttons[2], e) {offset = more ? offset + 4 : 0; return}
	for &b, i in rows[:count] {
		if v.button_event(&b, e) {
			s, err := db.query(database, "SELECT name FROM items WHERE id=?", ids[i])
			if err != .OK {return}
			defer db.close(s)
			found, step := db.next(s)
			if step == .OK &&
			   found &&
			   ui.set_text(
				   &editor,
				   db.text(s, 0),
			   ) {editing = ids[i]; message = ""; ui.focus(&keyboard, &editor)}
			return
		}
	}
}
list :: proc(c: v.Canvas) -> db.Error {
	count = 0; more = false
	query := strings.trim_space(ui.text(&editor))
	s := db.query(
		database,
		"SELECT id,name FROM items WHERE instr(lower(name),lower(?))>0 ORDER BY id DESC LIMIT 5 OFFSET ?",
		query,
		offset,
	) or_return
	defer db.close(s)
	for {
		found := db.next(s) or_return
		if !found {break}
		if count == 4 {more = true; break}
		y := 306 + f32(count) * 72
		ids[count] = db.integer(s, 0)
		rows[count].bounds = ui.rect(12, y, 336, 64)
		ui.panel(c, rows[count].bounds, ui.palette(false).key)
		ui.one_line(c, .Label, db.text(s, 1), 26, y + 17, 306, ui.palette(false).ink_1)
		count += 1
	}
	return .OK
}
draw :: proc(a: ^app.App) {
	c := a.display.canvas
	ui.ground(c); ui.title(c, APP_TITLE, false)
	if ui.keyboard_timeout(&keyboard) >= 0 {ui.keyboard_tick(&keyboard)}
	ui.draw_field(c, &editor, field(), keyboard.field != nil)
	buttons[0].bounds = ui.rect(12, 182, 164, 56)
	buttons[1].bounds = ui.rect(184, 182, 164, 56)
	ui.action_key(c, 12, 182, 164, 56, editing == 0 ? "Add" : "Save", "", .Strong, buttons[0].held)
	ui.action_key(
		c,
		184,
		182,
		164,
		56,
		editing == 0 ? (keyboard.field == nil ? "Clear" : "Search") : "Cancel",
		"",
		.Key,
		buttons[1].held,
	)

	ui.note(c, message == "" ? "Tap a row to edit it." : message, 20, 254, 320)
	if list(c) !=
	   .OK {ui.note(c, "Query failed", 20, 315, 320)} else if count == 0 {ui.note(c, "No matches", 20, 315, 320)}
	buttons[2].bounds = {}
	if more || offset > 0 {
		buttons[2].bounds = ui.rect(12, 610, 336, 56)
		ui.action_key(
			c,
			12,
			610,
			336,
			56,
			more ? "Next page" : "First page",
			"",
			.Key,
			buttons[2].held,
		)
	}
	ui.draw_keyboard(&keyboard, c)
	if ms := ui.keyboard_timeout(&keyboard);
	   ms >= 0 {app.request_frame(a, time.Duration(ms) * time.Millisecond)}
}
