package main

import "core:encoding/endian"
import "core:fmt"
import ui "../../adapters/studio"
import v "../../violet"
import fs "../../violet/fs"

// Match this prefix to the package ID in build.sh.
SAVE :: "sdktally.count"

main :: proc() {
	d, err := v.open_display()
	if err != .NONE {return}
	defer v.close_display(&d)
	fd, event_err := v.open_events()
	if event_err != .NONE {return}
	defer v.close(fd)

	buf: [8]byte
	data, generation, status := fs.load_snapshot(SAVE, buf[:])
	count: u64
	if status == .NONE {
		if len(data) != len(buf) {status = .EINVAL} else {count = endian.unchecked_get_u64le(data)}
	}
	can_save := status == .NONE || status == .ENOENT
	saved := count
	add := v.Button{bounds = ui.rect(12, 476, 336, ui.KEY_H)}
	undo := v.Button{bounds = ui.rect(12, 546, 336, ui.KEY_H)}
	exit := v.Button{bounds = ui.rect(12, 630, 336, ui.KEY_H)}
	for {
		num, detail: [64]byte
		ui.page(d.canvas)
		ui.name(d.canvas, "Tally")
		ui.figure(d.canvas, fmt.bprintf(num[:], "%d", count), "", 163)
		ui.words_centred(d.canvas, "Current count", 180, 246, ui.SOFT)
		title := generation == 0 ? "No saves yet" : "Last save"
		note := fmt.bprintf(detail[:], "Count %d  ·  Revision %d", saved, generation)
		if status != .NONE && status != .ENOENT {
			title = can_save ? "Save failed" : "Could not load"
			note = fmt.bprintf(detail[:], "%v", status)
		}
		ui.row(d.canvas, 327, title, note)
		ui.key(d.canvas, 12, 476, 336, "Add one", pressed = add.held ? 1 : 0)
		ui.key(d.canvas, 12, 546, 336, "Subtract one", dark = false, pressed = undo.held ? 1 : 0)
		ui.key(d.canvas, 12, 630, 336, can_save ? "Save and exit" : "Exit", pressed = exit.held ? 1 : 0)
		if v.show(&d) != .NONE {return}
		e, read_err := v.next_event(fd)
		if read_err != .NONE || v.lifecycle(e) == .Quit {return}
		if v.button_event(&add, e) && count < max(u64) {count += 1}
		if v.button_event(&undo, e) && count > 0 {count -= 1}
		if v.button_event(&exit, e) {
			if !can_save {return}
			_ = endian.put_u64(buf[:], .Little, count)
			status = fs.save_snapshot(SAVE, buf[:])
			if status == .NONE {return}
		}
	}
}
