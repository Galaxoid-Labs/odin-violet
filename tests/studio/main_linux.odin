package main

import ui "../../adapters/studio"
import v "../../violet"

// A link and runtime check for every public Studio operation. Keep the
// success message last so an early ABI failure cannot look like a pass.
main :: proc() {
	d, err := v.open_display()
	if err != .NONE {return}
	defer v.close_display(&d)
	fd, event_err := v.open_events()
	if event_err != .NONE {return}
	defer v.close(fd)

	c := d.canvas
	if !ui.valid(c) || ui.valid({}) {return}
	if !check_optical(c) || !check_fields(c) {return}
	r := ui.rect(1, 2, 3, 4)
	if r != (v.Rect{2, 4, 6, 8}) {return}
	style := ui.text_style()
	if style.size <= 0 || style.line <= 0 || ui.width("Café") <= 0 {return}
	if ui.width("") != 0 || ui.place_at(5, 0) != -1 || ui.place_at(300, 2) != 1 {return}
	head, foot := ui.edges(0, 500)
	stops := [2][2]f32{{0, 0}, {1, 1}}
	if head != 0 || foot != 1 || ui.edge_share(stops[:], 0.5) != 0.5 {return}
	if ui.edge_share(nil, 1) != 0 || ui.at(2.4) != 2.5 {return}
	if ui.pressed_fill(ui.TILE, ui.PRESSED, 0) != ui.TILE {return}

	ui.page(c)
	ui.figure(c, "1", "h", 120)
	ui.fade_above(c, 200, 50)
	ui.foot_edge(c, 600)
	ui.foot_edge_between(c, 600, 650)
	ui.head_edge(c, 40, 52)
	ui.head_edge_at(c, 92)
	ui.page(c)
	ui.search(c, 12, 100, 336, "Search")
	ui.group(c, "Components", 170)
	ui.row(c, 200, "Café", "Studio", trail = 60)
	ui.check(c, 308, 243)
	ui.tile(c, 12, 300, 336, 60)
	ui.words(c, "UTF-8", 34, 320, 90)
	ui.label(c, "Hello", 210, 320, .Title, ui.picture_ink())
	labels := [2]string{"One", "Two"}
	ui.places(c, 376, labels[:], 1)
	ui.places(c, 376, nil, -1)
	ui.slider(c, 12, 450, 336, 0.5, "50%", stretch = ui.slider_stretch(0))
	ui.round_key(c, 12, 530)
	ui.icon(c, "plus", 24, 542, 20)
	ui.round_key_over(c, 304, 530, 0, 1)
	ui.words_centred(c, ui.on() ? "Studio" : "Custom", 180, 542)
	ui.key(c, 12, 600 + ui.gap(), 336, "Ready", glyph = "plus")
	ui.name(c, "Studio checks passed")
	for {
		if v.show(&d) != .NONE {return}
		e, read_err := v.next_event(fd)
		if read_err != .NONE || v.lifecycle(e) == .Quit {return}
	}
}
