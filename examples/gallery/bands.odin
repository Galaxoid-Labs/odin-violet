package main
import ui "../../adapters/studio"
import v "../../violet"
import "core:fmt"

// The compositor takes over after app.run releases the display and event reader.
show_compositor: bool
BAND_ROWS :: 1000
ROW_PX :: 120
VIEW_PX :: 1020
MAX_Y :: BAND_ROWS * ROW_PX - VIEW_PX
paint_band :: proc(s: ui.Compositor, id: ui.View_ID, y: i32) -> bool {
	layer, ok := ui.take_layer(s, id)
	if !ok {layer, ok = ui.layer_create(720, 1600)}
	if !ok {return false}
	defer ui.layer_destroy(&layer)
	origin := clamp(y - (1600 - VIEW_PX) / 2, 0, BAND_ROWS * ROW_PX - 1600)
	c := ui.layer_canvas(&layer)
	ui.ground(c)
	for i in origin / ROW_PX ..< min(BAND_ROWS, (origin + 1600 + ROW_PX - 1) / ROW_PX) {
		top := f32(i * ROW_PX - origin) / 2
		buf: [40]byte
		ui.panel(c, ui.rect(12, top + 2, 336, 56), ui.palette(true).key)
		ui.label(
			c,
			fmt.bprintf(buf[:], "Item %d", i + 1),
			30,
			top + 17,
			.Label,
			ui.palette(true).ink_1,
		)
		ui.lamp(c, 310, top + 30, 10, i % 3 == 0 ? ui.GOAL : ui.PROBLEM)
	}
	return ui.set_layer(s, id, &layer, origin, MAX_Y)
}
compositor_demo :: proc() {
	s, err := ui.compositor_start()
	if err != .NONE {fmt.println("Compositor", err); return}
	defer ui.compositor_stop(&s)
	fixed, ok := ui.layer_create(720, 1600)
	if !ok {return}
	defer ui.layer_destroy(&fixed)
	c := ui.layer_canvas(&fixed)
	ui.ground(c)
	ui.title(c, "Retained list", false)
	ui.group_label(c, "1,000 rows • Scroll the list", 12, 104, 336)
	ui.action_key(c, 12, 686, 336, 58, "Done", "", .Strong, false)
	ui.chrome(s, c, {0, 0, 720, 1600})
	id := ui.add_view(s, {0, 292, 720, VIEW_PX})
	if id < 0 || !paint_band(s, id, 0) {return}
	ui.view_style(s, id, ui.palette(false).ink_3, true)
	for {
		e, status := ui.compositor_next(s)
		if status == .Closed || v.lifecycle(e) == .Quit {return}
		if status != .Event {continue}
		if e.kind == ui.BAND && ui.View_ID(e.code) == id {
			if !paint_band(s, id, ui.view_scroll(s, id)) {return}
		} else if v.lifecycle(e) == .Focus_Gained {
			ui.chrome(s, c, {0, 0, 720, 292})
			ui.chrome(s, c, {0, 292 + VIEW_PX, 720, 1600 - 292 - VIEW_PX})
			ui.set_scroll(s, id, ui.view_scroll(s, id))
		} else if e.kind == .Touch_Down && ui.frame_at({12, 686, 336, 58}, e) {return}
	}
}
