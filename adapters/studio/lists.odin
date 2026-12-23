package studio
import v "../../violet"

Trail :: enum u32 {
	None,
	Chevron,
	Switch,
	Check,
}
Row :: struct {
	label, caption, value, icon: string,
	trail:                       Trail,
	progress, held:              f32,
	small, disabled:             bool,
}
Frame :: struct {
	x, y, w, h: f32,
}
frame_rect :: proc(f: Frame) -> v.Rect {return rect(f.x, f.y, f.w, f.h)}
list_height :: proc(rows: []Row, w: f32) -> f32 {return ovf_list(
		nil,
		0,
		0,
		w,
		raw_data(rows),
		len(rows),
		-1,
		nil,
	)}
// Edges are absolute logical y positions, including the bottom of the final row.
list :: proc(
	c: v.Canvas,
	x, y, w: f32,
	rows: []Row,
	pressed: int = -1,
	edges: []f32 = nil,
) -> f32 {
	assert(len(edges) == 0 || len(edges) > len(rows))
	if len(rows) == 0 && len(edges) > 0 {edges[0] = y}
	return ovf_list(
		pixels(c),
		x,
		y,
		w,
		raw_data(rows),
		len(rows),
		pressed,
		len(edges) > 0 ? raw_data(edges) : nil,
	)
}
list_row_at :: proc(edges: []f32, y: f32) -> int {
	for i in 1 ..< len(edges) {if edges[i - 1] <= y && y < edges[i] {return i - 1}}
	return -1
}
segmented :: proc(
	c: v.Canvas,
	x, y, w: f32,
	options: []string,
	chosen: int,
	at: f32 = -1,
	boxed := false,
) {
	if chosen < 0 || chosen >= len(options) {return}
	ovf_segments(
		pixels(c),
		x,
		y,
		w,
		cast([^]Text)raw_data(options),
		len(options),
		at < 0 ? f32(chosen) : at,
		chosen,
		boxed,
	)
}
level :: proc(c: v.Canvas, x, y, w, share: f32, value: string, unit := "", icon := "") {
	ovf_level(pixels(c), x, y, w, share, borrow(value), borrow(unit), borrow(icon))
}
notice_frames :: proc(heading, message: string, y: f32, action := "") -> (frame, button: Frame) {
	frame = ovf_notice(nil, borrow(heading), borrow(message), borrow(action), y, false, &button)
	return
}
notice :: proc(
	c: v.Canvas,
	heading, message: string,
	y: f32,
	action := "",
	pressed := false,
) -> (
	frame, button: Frame,
) {
	frame = ovf_notice(
		pixels(c),
		borrow(heading),
		borrow(message),
		borrow(action),
		y,
		pressed,
		&button,
	)
	return
}
// A short buffer stays untouched. The required size is in UTF-8 bytes.
fit_text :: proc(
	buf: []byte,
	text: string,
	role: Role,
	w: f32,
	wrap := false,
) -> (
	result: string,
	required: int,
) {
	required = ovf_fit(raw_data(buf), len(buf), borrow(text), role, w, wrap)
	if required <= len(buf) {result = string(buf[:required])}
	return
}
foreign import list_bridge "system:studio_bridge"
@(default_calling_convention = "c")
foreign list_bridge {
	@(private)
	ovf_list :: proc(data: [^]u32, x, y, w: f32, rows: [^]Row, n, pressed: int, edges: [^]f32) -> f32 ---
	@(private)
	ovf_segments :: proc(data: [^]u32, x, y, w: f32, options: [^]Text, n: int, at: f32, chosen: int, boxed: bool) ---
	@(private)
	ovf_level :: proc(data: [^]u32, x, y, w, share: f32, value, unit, icon: Text) ---
	@(private)
	ovf_notice :: proc(data: [^]u32, heading, message, action: Text, y: f32, pressed: bool, button: ^Frame) -> Frame ---
	@(private)
	ovf_fit :: proc(out: [^]byte, n: int, text: Text, role: Role, w: f32, wrap: bool) -> int ---
}
