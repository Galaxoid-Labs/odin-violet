package main
import ui "../../adapters/studio"
import v "../../violet"
import app "../../violet/app"
import cache "../../violet/cache"
import charts "../../violet/charts"
import dt "../../violet/datetime"
import "core:fmt"
import "core:time"

labels := [3]string{"Temperature", "Rain", "Wind"}
units := [3]string{"°C", "mm", "km/h"}
series := [3][8]f64 {
	{14, 15, 18, 21, 23, 20, 17, 15},
	{0, 0, 2, 6, 3, 1, 0, 0},
	{8, 10, 9, 13, 18, 21, 16, 12},
}
metric, selected: int
tabs, refresh: v.Button
start_y: i32
pulling: bool
pull: ui.Refresh_Control

plot: v.Rect
kinds := [3]charts.Kind{.Line, .Bar, .Area}
rows: ui.Collection
updated: time.Time
zone: dt.Zone
timer := cache.Refresh {
	interval = time.Minute,
}
main :: proc() {
	plot = ui.rect(30, 311, 300, 132)
	tabs.bounds = ui.rect(12, 110, 336, 48)
	refresh.bounds = ui.rect(12, 684, 336, 52)
	ui.collection_init(&rows, {12, 526, 336, 144}, 8, 46, 1, 4)
	defer ui.collection_destroy(&rows)
	pull.options.threshold = 32
	zone = dt.device_zone()
	updated = time.now()
	timer.next = time.Minute
	app.run({mode = .On_Demand, event = input, draw = draw, pause = pause})
}
pause :: proc(a: ^app.App) {
	pulling = false
	ui.collection_cancel(&rows)
	ui.refresh_cancel(&pull, time.tick_since(a.origin))
}
reload :: proc(a: ^app.App) {
	updated = time.now()
	zone = dt.device_zone()
	cache.finish(&timer, time.tick_since(a.origin), true)
	ui.refresh_finish(&pull, time.tick_since(a.origin))

	for &row in series {
		first := row[0]
		for i in 0 ..< len(row) - 1 {row[i] = row[i + 1]}
		row[len(row) - 1] = first
	}
	selected = 0
}
input :: proc(a: ^app.App, e: v.Event) {
	if v.button_event(&tabs, e) {metric = clamp(ui.segment_at(f32(e.x) / 2, 12, 336, 3), 0, 2)}
	if v.button_event(&refresh, e) {reload(a); return}
	now := time.tick_since(a.origin)
	result, _ := ui.refresh_collection(&pull, &rows, e, now)
	if result.kind == .Select {selected = result.index}
	if result.kind == .Refresh {reload(a)}
	if e.kind == .Touch_Down {start_y = e.y; pulling = e.y > 340 && e.y < 1030}
	if pulling && (e.kind == .Touch_Move || e.kind == .Touch_Up) {
		action := ui.refresh_pull(&pull, f32(e.y - start_y) / 4, e.kind == .Touch_Up, now)
		if e.kind != .Touch_Up {return}
		pulling = false
		if action == .Released {reload(a); return}
		i := charts.index_at(plot, 8, int(e.x), kinds[metric])
		if i >= 0 && e.y >= i32(plot.y) && e.y < i32(plot.y + plot.h) {selected = i}
	}
}
stamp :: proc(buf: []byte, i: int) -> string {
	return dt.format(buf, time.time_add(updated, time.Duration(i) * time.Hour), zone, .Short)
}
row_draw :: proc(c: v.Canvas, i: int, r: ui.Frame, pressed: bool, data: rawptr) {
	p := ui.palette(false)
	b: [64]byte
	ui.panel(c, ui.frame_rect(r), pressed || i == selected ? p.key_pressed : p.key)
	ui.label(c, stamp(b[:], i), r.x + 14, r.y + 12, .Label, p.ink_2)
	ui.label(
		c,
		fmt.bprintf(b[:], "%.0f %s", series[metric][i], units[metric]),
		r.x + 220,
		r.y + 12,
		.Label,
		p.ink_1,
	)
}
draw :: proc(a: ^app.App) {
	now := time.tick_since(a.origin)
	if cache.due(timer, now) {reload(a)}
	app.request_frame(a, timer.next - now)
	_, delay := ui.collection_tick(&rows)
	if delay >= 0 {app.request_frame(a, delay)}
	c := a.display.canvas
	p := ui.palette(false)
	ui.ground(c); ui.title(c, APP_TITLE, false)
	ui.segmented(c, 12, 110, 336, labels[:], metric)
	ui.panel(c, ui.rect(12, 182, 336, 300), p.key)
	buf: [96]byte
	ui.label(
		c,
		fmt.bprintf(buf[:], "Sample  /  %s", stamp(buf[64:], selected)),
		26,
		202,
		.Label,
		p.ink_2,
	)
	ui.one_line(
		c,
		.Readout_LG,
		fmt.bprintf(buf[:], "%.0f %s", series[metric][selected], units[metric]),
		26,
		244,
		300,
		p.ink_1,
	)
	values := series[metric][:]
	style := charts.DEFAULT
	style.kind = kinds[metric]
	d, ok := charts.domain(values, style.kind != .Line)
	if ok {charts.draw(c, plot, values, d, style, selected)}
	stats := charts.stats(values)
	ui.label(
		c,
		fmt.bprintf(
			buf[:],
			"Low %.0f    High %.0f    Avg %.1f",
			stats.minimum,
			stats.maximum,
			stats.mean,
		),
		28,
		450,
		.Label,
		p.ink_2,
	)
	ui.label(c, "Tap a point or pull down to refresh", 16, 490, .Label, p.ink_2)
	ui.collection_draw(&rows, c, row_draw)
	ui.action_key(c, 12, 684, 336, 52, "Refresh sample", "", .Strong, refresh.held)
	if wait := ui.refresh_tick(&pull, now); wait >= 0 {app.request_frame(a, wait)}
	ui.refresh_draw(&pull, c, 180, 163, now)
	ui.home_indicator(c)
}
