package main
import ui "../../../adapters/studio"
import v "../../../violet"

detail_checks :: proc(c: v.Canvas) {
	n := ui.notches_create(0)
	defer ui.notches_destroy(n)
	ui.notches_start(n, 0)
	expect("detail.tick", ui.notches_moved(n, 0.5) == .Tick)
	expect("detail.commit", ui.notches_moved(n, 1) == .Commit)
	expect("detail.feedback", ui.feedback_passes(1000, 2, 0))
	edge := ui.edge_rows_create(360, 12, .Ramp)
	defer ui.edge_destroy(edge)
	expect("detail.rows", ui.edge_row_count(edge) == 3)
	r: ui.Ramp
	for i in 0 ..< 13 {r[i] = 0xff000000 | u32(255 - i * 21) * 0x010101}
	inks: [4]u32
	ui.ramp_inks(&r, 0, &inks)
	expect("detail.inks", inks[0] != inks[3])
	expect("detail.ramp", !ui.ramp_dark(&r, 0) && ui.ramp_dark(&r, 12))
	expect(
		"detail.motion",
		ui.spring_preset(.Move).response > 0 &&
		ui.module_size(360, 3) > 0 &&
		ui.press_scale(48) > 0 &&
		ui.rubber_band(-80, 360) < 0 &&
		ui.rubber_band(80, 360) < 80,
	)
	glyph: [7]u16
	grid: [5]u32
	refined := ui.fine_grid({2, 7, 2}, 3, grid[:])
	expect(
		"detail.glyph",
		ui.art_numeral('1', &glyph) > 0 &&
		len(refined) == 5 &&
		refined[2] & 4 != 0 &&
		len(ui.fine_grid({1}, 17, grid[:])) == 0,
	)
	ui.on_phone()
	ui.mark_scaled(c, "music", 0, 100, 100, 32, 32, ui.INK)
	ui.dots(c, {2, 7, 2}, 3, 12, 12, 24, ui.INK)
	ui.drawing(c, {{'l', {0, 0, 24, 24}}, {'d', {12, 12, 4}}}, 80, 80, 24, 2, ui.INK)
	t := ui.tracker_create()
	defer ui.tracker_destroy(t)
	ui.tracker_start(t, 1000, 1, 2)
	ui.tracker_add(t, 6000, 10, 2)
	ui.tracker_add(t, 12000, 20, 2)
	history: [16]ui.Sample
	count := ui.tracker_history(t, history[:])
	expect(
		"detail.samples",
		count > 0 && count <= len(history) && history[count - 1].timestamp_us == 12000,
	)
	k: ui.Keyboard
	buf: [64]byte
	ed := ui.Editor {
		buffer = buf[:],
	}
	ui.focus(&k, &ed)
	defer ui.blur(&k)
	ui.keyboard_tray(&k, .Carry, 12)
	expect("detail.tray", ui.keyboard_tray(&k, .Stand).visible)
	expect("detail.hit", ui.keyboard_hit(&k, 41, 1220).kind != .None)
}
