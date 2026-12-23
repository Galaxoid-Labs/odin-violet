package studio
import v "../../violet"
Key_Hit :: struct {
	kind:      enum u32 {
		None,
		Char,
		Typed,
		Shift,
		Back,
		Space,
		Go,
		Letters,
		Numbers,
		Symbols,
	},
	character: rune,
}
Tray :: struct {
	top, up:         f32,
	visible, moving: bool,
}
Tray_Action :: enum u32 {
	Inspect,
	Show,
	Hide,
	Stand,
	Carry,
}
keyboard_hit :: proc(k: ^Keyboard, x, y: i32, text := "", contextual := true) -> Key_Hit {
	if k.native == nil {return {}}
	return ovx_hit(k.native, x, y, borrow(text), contextual)
}
keyboard_tray :: proc(k: ^Keyboard, action: Tray_Action = .Inspect, carry: f32 = 0) -> Tray {
	if k.native == nil {return {top = HEIGHT}}
	return ovx_tray(k.native, action, carry)
}
presses_moving_ids :: proc(p: Presses, ids: []u64) -> int {
	assert(p != nil)
	return ovx_presses(p, raw_data(ids), len(ids))
}
Sample :: struct {
	timestamp_us: u64,
	x, speed:     f32,
}
tracker_history :: proc(t: Tracker, out: []Sample) -> int {
	assert(t != nil)
	return ovx_history(t, raw_data(out), len(out))
}
mark_at :: proc(
	name: string,
	film: Film,
	elapsed_ms: f64,
	fidget := false,
) -> (
	frame: int,
	next_ms: f64,
) {
	if film.count <= 0 || film.from < 0 {return 0, -1}
	frame = ovx_mark(
		borrow(name),
		film.fps,
		film.count,
		film.from,
		film.turns,
		elapsed_ms,
		fidget,
		&next_ms,
	)
	return
}
dots :: proc(
	c: v.Canvas,
	rows: []u32,
	cols: int,
	x, y, side: f32,
	color: u32,
	shape := "pixel",
	join := "",
	alpha: f32 = 1,
	live: Live = nil,
) -> Frame {
	if len(rows) == 0 || cols < 1 || cols > 32 {return {}}
	return ovx_grid(
		pixels(c),
		raw_data(rows),
		len(rows),
		cols,
		x,
		y,
		side,
		color,
		borrow(shape),
		borrow(join),
		alpha,
		live,
	)
}
Stroke :: struct {
	kind:   rune,
	values: []f32,
}
drawing :: proc(c: v.Canvas, ops: []Stroke, x, y, side, width: f32, color: u32) {
	if len(ops) > 0 {ovx_moves(pixels(c), raw_data(ops), len(ops), x, y, side, width, color)}
}
foreign import detail_bridge "system:studio_bridge"
@(default_calling_convention = "c")
foreign detail_bridge {
	@(private)
	ovx_hit :: proc(k: rawptr, x, y: i32, text: Text, contextual: bool) -> Key_Hit ---
	@(private)
	ovx_tray :: proc(k: rawptr, action: Tray_Action, carry: f32) -> Tray ---
	@(private)
	ovx_presses :: proc(p: Presses, out: [^]u64, n: int) -> int ---
	@(private)
	ovx_history :: proc(t: Tracker, out: [^]Sample, n: int) -> int ---
	@(private)
	ovx_mark :: proc(name: Text, fps: f64, count, from: int, turns: bool, elapsed: f64, fidget: bool, next: ^f64) -> int ---
	@(private)
	ovx_grid :: proc(data: [^]u32, rows: [^]u32, n, cols: int, x, y, side: f32, color: u32, shape, join: Text, alpha: f32, live: Live) -> Frame ---
	@(private)
	ovx_moves :: proc(c: [^]u32, ops: [^]Stroke, n: int, x, y, side, width: f32, color: u32) ---
}
