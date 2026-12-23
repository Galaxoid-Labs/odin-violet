package main
import ui "../../adapters/studio"
import v "../../violet"
import app "../../violet/app"
import "core:fmt"

goals := [3]string{"1.5 L", "2 L", "2.5 L"}
selected := 1
glasses := 0
show_left := false
add, undo, tabs, units: v.Button

main :: proc() {
	add.bounds = ui.rect(12, 608, 336, ui.KEY_H)
	undo.bounds = ui.rect(12, 536, 336, ui.KEY_H)
	tabs.bounds = ui.rect(12, 412, 336, 48)
	app.run({
		mode = .On_Demand,
		event = on_event,
		draw = proc(a: ^app.App) {draw(a.display.canvas)},
	})
}
on_event :: proc(a: ^app.App, e: v.Event) {
	if v.button_event(
		&tabs,
		e,
	) {selected = ui.segment_at(f32(e.x) / ui.SCALE, 12, 336, len(goals))}
	if v.button_event(&add, e) {glasses += 1}
	if v.button_event(&undo, e) && glasses > 0 {glasses -= 1}
	if v.button_event(&units, e) {show_left = !show_left}
}
draw :: proc(c: v.Canvas) {
	goal := 6 + 2 * selected
	share := min(f32(glasses) / f32(goal), 1)
	amount, progress: [32]byte
	ui.ground(c)
	g := ui.palette(false)
	ui.title(c, "Water", false)
	count := show_left ? max(goal - glasses, 0) : glasses
	ui.one_line(
		c,
		.Readout_LG,
		fmt.bprintf(amount[:], "%d ml", count * 250),
		20,
		112,
		320,
		g.ink_1,
	)
	ui.level(c, 12, 200, 336, share, fmt.bprintf(progress[:], "%d", int(share * 100)), "%", "sun")
	rows := [1]ui.Row {
		{
			label = "Show remaining",
			caption = glasses >= goal ? "Goal reached" : "One glass is 250 ml",
			trail = .Switch,
			progress = show_left ? 1 : 0,
			held = units.held ? 1 : 0,
		},
	}
	h := ui.list(c, 12, 282, 336, rows[:], units.held ? 0 : -1)
	units.bounds = ui.rect(12, 282, 336, h)
	ui.group_label(c, "Daily goal", 12, 377, 336)
	ui.segmented(c, 12, 412, 336, goals[:], selected)
	ui.action_key(c, 12, 536, 336, ui.KEY_H, "Undo", "minus", .Key, undo.held)
	ui.action_key(c, 12, 608, 336, ui.KEY_H, "Add a glass", "plus", .Strong, add.held)
	ui.home_indicator(c)
}
