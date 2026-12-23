package studio
import v "../../violet"
import "base:runtime"
Name_Kind :: enum u32 {
	Setting,
	Look,
	Preset,
	Picture,
	Join,
	Figure,
	Layer,
	Option_Key,
	Option_Value,
}
Surface :: enum u32 {
	Ground,
	Box,
	Opposite,
	Opposite_Part,
}
Setting :: struct {
	key, value: string,
}
look_text :: proc(
	buf: []byte,
	key: string,
	kind: Name_Kind = .Setting,
	index := 0,
) -> (
	text: string,
	required: int,
) {
	if index < 0 {return "", 0}
	required = ovd_text(raw_data(buf), len(buf), kind, borrow(key), index)
	if required <= len(buf) {text = string(buf[:required])}
	return
}
preview_palette :: proc(
	settings: []Setting = nil,
	surface: Surface = .Ground,
) -> Palette {return ovd_palette(raw_data(settings), len(settings), surface)}
mask_polygon :: proc(mask: Mask, points: [][2]f32, cut := false) {
	assert(mask != nil)
	ovd_poly(mask, raw_data(points), len(points), cut)
}
Distance :: #type proc(x, y: f32, data: rawptr) -> f32
@(private)
Shape_State :: struct {
	ctx:      runtime.Context,
	distance: Distance,
	data:     rawptr,
}
@(private)
sample_shape :: proc "c" (s: ^Shape_State, x, y: f32) -> f32 {
	context = s.ctx
	return s.distance(x, y, s.data)
}
mask_shape :: proc(mask: Mask, distance: Distance, data: rawptr = nil, cut := false) {
	assert(mask != nil && distance != nil)
	s := Shape_State{context, distance, data}
	ovd_shape(mask, &s, sample_shape, cut)
}
glass_plain :: proc(strip: []u32) -> bool {return ovd_plain(raw_data(strip), len(strip))}
glass_strip :: proc(g: Glass, src, dst: []u32, width: int, scroll: f32, tint: u32 = 0) -> int {
	assert(g != nil)
	if width != 720 {return 0}
	h := min(len(src) / width, len(dst) / width, glass_rows(scroll))
	if h <= 0 {return 0}
	return ovd_glass(g, raw_data(src), raw_data(dst), width, h, scroll, tint)
}
line_art :: proc(
	c: v.Canvas,
	name: string,
	x, y, side, width: f32,
	color: u32,
	app := false,
) -> bool {return ovd_art(pixels(c), borrow(name), x, y, side, width, color, app)}
custom_picture :: proc(
	c: v.Canvas,
	rows: ^Icon,
	frame: int,
	x, y, side: f32,
	color: u32,
	small := false,
) {
	assert(rows != nil && frame >= 0)
	ovd_picture(pixels(c), rows, frame, x, y, side, color, small)
}
option_count :: proc(key := "") -> int {return ovd_count(borrow(key))}
edge_memory_level :: proc(state: Edge_Memory, level: f32) {assert(state != nil); ovd_level(
		state,
		level,
	)}
foreign import design_bridge "system:studio_bridge"
@(default_calling_convention = "c")
foreign design_bridge {
	@(private)
	ovd_count :: proc(key: Text) -> int ---
	@(private)
	ovd_level :: proc(state: Edge_Memory, level: f32) ---
	@(private)
	ovd_text :: proc(out: [^]u8, cap: int, kind: Name_Kind, key: Text, index: int) -> int ---
	@(private)
	ovd_palette :: proc(values: [^]Setting, n: int, part: Surface) -> Palette ---
	@(private)
	ovd_poly :: proc(mask: Mask, p: [^][2]f32, n: int, cut: bool) ---
	@(private)
	ovd_shape :: proc(mask: Mask, ctx: ^Shape_State, shape: proc "c" (_: ^Shape_State, _: f32, _: f32) -> f32, cut: bool) ---
	@(private)
	ovd_plain :: proc(data: [^]u32, n: int) -> bool ---
	@(private)
	ovd_glass :: proc(g: Glass, src, dst: [^]u32, w, h: int, scroll: f32, tint: u32) -> int ---
	@(private)
	ovd_art :: proc(data: [^]u32, name: Text, x, y, side, width: f32, color: u32, app: bool) -> bool ---
	@(private)
	ovd_picture :: proc(data: [^]u32, rows: ^Icon, frame: int, x, y, side: f32, color: u32, small: bool) ---
}
