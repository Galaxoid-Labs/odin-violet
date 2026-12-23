package main

import "core:fmt"
import ui "../../adapters/studio"
import v "../../violet"

goals := [3]string{"1.5 L", "2 L", "2.5 L"}
selected := 1
glasses := 0
add, undo, tabs: v.Button

main :: proc() {
	d, err := v.open_display()
	if err != .NONE {return}
	defer v.close_display(&d)
	fd, event_err := v.open_events()
	if event_err != .NONE {return}
	defer v.close(fd)

	add.bounds = ui.rect(12, 608, 336, ui.KEY_H)
	undo.bounds = ui.rect(12, 536, 336, ui.KEY_H)
	tabs.bounds = ui.rect(12, 412, 336, ui.PLACES_H)
	for {
		draw(d.canvas)
		if v.show(&d) != .NONE {return}
		e, read_err := v.next_event(fd)
		if read_err != .NONE || v.lifecycle(e) == .Quit {return}
		if v.button_event(&tabs, e) {
			selected = ui.place_at(f32(e.x)/ui.SCALE, len(goals))
		}
		if v.button_event(&add, e) {glasses += 1}
		if v.button_event(&undo, e) && glasses > 0 {glasses -= 1}
	}
}

draw :: proc(c: v.Canvas) {
	goal := 6 + 2*selected
	share := min(f32(glasses)/f32(goal), 1)
	amount, progress: [32]u8
	ui.page(c)
	ui.name(c, "Water")
	ui.figure(c, fmt.bprintf(amount[:], "%d", glasses*250), " ml", 112)
	ui.slider(c, 12, 218, 336, share, fmt.bprintf(progress[:], "%d%%", int(share*100)))
	ui.row(c, 288, glasses >= goal ? "Goal reached" : "Today", "One glass is 250 ml")
	if glasses >= goal {ui.check(c, 306, 331)}
	ui.group(c, "Daily goal", 386)
	ui.places(c, 412, goals[:], selected)
	ui.key(c, 12, 536, 336, "Undo", dark = false, pressed = undo.held ? 1 : 0)
	ui.key(c, 12, 608, 336, "Add a glass", pressed = add.held ? 1 : 0)
}
