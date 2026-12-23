package studio
import v "../../violet"
Spring_Preset :: enum u32 {
	Press,
	Snap,
	Move,
	Sheet,
	Push,
	Throw,
	Settle,
}
Spring_Settings :: struct {
	response, damping, stiffness, friction: f32,
}
Row_Profile :: enum u32 {
	Chosen,
	Two,
	Ramp,
}
Notches :: distinct rawptr
Notch :: enum u32 {
	None,
	Tick,
	Commit,
}
Ramp :: [13]u32

module_size :: proc(width: f32, columns: f32) -> f32 {
	return ovf_module_size(width, columns)
}

press_scale :: proc(side: f32) -> f32 {
	return ovf_press_scale(side)
}

spring_preset :: proc(preset: Spring_Preset) -> Spring_Settings {
	return ovf_spring_preset(preset)
}

keyboard_foot :: proc(up: f32) -> f32 {
	return ovf_keyboard_foot(up)
}

keyboard_key_height :: proc(unit: f32, up: f32) -> f32 {
	return ovf_keyboard_key_height(unit, up)
}

notches_create :: proc(share: f32) -> Notches {
	return ovf_notches_create(share)
}

notches_destroy :: proc(state: Notches) {
	assert(state != nil)
	ovf_notches_destroy(state)
}

notches_start :: proc(state: Notches, share: f32) {
	assert(state != nil)
	ovf_notches_start(state, share)
}

notches_moved :: proc(state: Notches, share: f32) -> Notch {
	assert(state != nil)
	return ovf_notches_moved(state, share)
}

feedback_passes :: proc(ms: f32, rank: u8, last: u8) -> bool {
	return ovf_feedback_passes(ms, rank, last)
}

edge_rows_create :: proc(width: f32, radius: f32, rows: Row_Profile) -> Edge {
	return ovf_edge_rows_create(width, radius, rows)
}

edge_row_count :: proc(state: Edge) -> int {
	assert(state != nil)
	return ovf_edge_row_count(state)
}

orb_chosen :: proc() -> int {
	return ovf_orb_chosen()
}

marks_on :: proc(theme: string) -> bool {
	return ovf_marks_on(borrow(theme))
}

mark_pixels :: proc(name: string, side: f32) -> bool {
	return ovf_mark_pixels(borrow(name), side)
}

mark_scaled :: proc(
	c: v.Canvas,
	name: string,
	frame: int,
	x: f32,
	y: f32,
	side: f32,
	from: u16,
	color: u32,
) -> bool {
	assert(frame >= 0)
	if side <= 0 || from == 0 {return false}
	return ovf_mark_scaled(pixels(c), borrow(name), uint(frame), x, y, side, from, color)
}

art_pixel_small :: proc(name: string, out: ^[17]u32) -> bool {
	assert(out != nil)
	return ovf_art_pixel_small(borrow(name), out)
}

art_pixel_frame :: proc(name: string, frame: int, out: ^[31]u32) -> bool {
	assert(out != nil)
	assert(frame >= 0)
	return ovf_art_pixel_frame(borrow(name), uint(frame), out)
}

art_small_frame :: proc(name: string, frame: int, out: ^[9]u16) -> bool {
	assert(out != nil)
	assert(frame >= 0)
	return ovf_art_small_frame(borrow(name), uint(frame), out)
}

art_numeral :: proc(character: rune, out: ^[7]u16) -> int {
	assert(out != nil)
	return ovf_art_numeral(character, out)
}

ramp_dark :: proc(ramp: ^Ramp, step: int) -> bool {
	assert(ramp != nil && step < 13)
	assert(step >= 0)
	return ovf_ramp_dark(ramp, uint(step))
}

ramp_beside :: proc(ramp: ^Ramp, step: int, distance: i32, guard: f64, both: bool) -> int {
	assert(ramp != nil && step < 13)
	assert(step >= 0)
	return ovf_ramp_beside(ramp, uint(step), distance, guard, both)
}

ramp_inks :: proc(ramp: ^Ramp, step: int, out: ^[4]u32) {
	assert(out != nil)
	assert(ramp != nil && step < 13)
	assert(step >= 0)
	ovf_ramp_inks(ramp, uint(step), out)
}

@(private)
offer_bounds :: proc(x: f32, y: f32) -> Bounds {
	return ovf_offer_bounds(x, y)
}

foreign import tokens_bridge "system:studio_bridge"
@(default_calling_convention = "c")
foreign tokens_bridge {
	@(private)
	ovf_module_size :: proc(width: f32, columns: f32) -> f32 ---
	@(private)
	ovf_press_scale :: proc(side: f32) -> f32 ---
	@(private)
	ovf_spring_preset :: proc(preset: Spring_Preset) -> Spring_Settings ---
	@(private)
	ovf_keyboard_foot :: proc(up: f32) -> f32 ---
	@(private)
	ovf_keyboard_key_height :: proc(unit: f32, up: f32) -> f32 ---
	@(private)
	ovf_notches_create :: proc(share: f32) -> Notches ---
	@(private)
	ovf_notches_destroy :: proc(state: Notches) ---
	@(private)
	ovf_notches_start :: proc(state: Notches, share: f32) ---
	@(private)
	ovf_notches_moved :: proc(state: Notches, share: f32) -> Notch ---
	@(private)
	ovf_feedback_passes :: proc(ms: f32, rank: u8, last: u8) -> bool ---
	@(private)
	ovf_edge_rows_create :: proc(width: f32, radius: f32, rows: Row_Profile) -> Edge ---
	@(private)
	ovf_edge_row_count :: proc(state: Edge) -> int ---
	@(private)
	ovf_orb_chosen :: proc() -> int ---
	@(private)
	ovf_marks_on :: proc(theme: Text) -> bool ---
	@(private)
	ovf_mark_pixels :: proc(name: Text, side: f32) -> bool ---
	@(private)
	ovf_mark_scaled :: proc(c: [^]u32, name: Text, frame: uint, x: f32, y: f32, side: f32, from: u16, color: u32) -> bool ---
	@(private)
	ovf_art_pixel_small :: proc(name: Text, out: ^[17]u32) -> bool ---
	@(private)
	ovf_art_pixel_frame :: proc(name: Text, frame: uint, out: ^[31]u32) -> bool ---
	@(private)
	ovf_art_small_frame :: proc(name: Text, frame: uint, out: ^[9]u16) -> bool ---
	@(private)
	ovf_art_numeral :: proc(character: rune, out: ^[7]u16) -> int ---
	@(private)
	ovf_ramp_dark :: proc(ramp: ^Ramp, step: uint) -> bool ---
	@(private)
	ovf_ramp_beside :: proc(ramp: ^Ramp, step: uint, distance: i32, guard: f64, both: bool) -> int ---
	@(private)
	ovf_ramp_inks :: proc(ramp: ^Ramp, step: uint, out: ^[4]u32) ---
	@(private)
	ovf_offer_bounds :: proc(x: f32, y: f32) -> Bounds ---
}

offer_film :: proc(x, y: f32) -> v.Rect {
	r := offer_bounds(x, y)
	return {int(r.x), int(r.y), int(r.w), int(r.h)}
}

rubber_band :: proc(distance, extent: f32) -> f32 {
	if extent <= 0 {return 0}
	offset := ovf_band_distance(abs(distance), extent)
	return distance < 0 ? -offset : offset
}
on_phone :: proc() -> bool {return ovf_on_phone()}

// Refine a bitmapped mark into 2*cols-1 columns and 2*len(rows)-1 rows.
fine_grid :: proc(rows: []u32, cols: int, out: []u32) -> []u32 {
	n := 2 * len(rows) - 1
	if cols < 1 || cols > 16 || n < 1 || len(out) < n {return nil}
	ovf_fine_grid(raw_data(rows), len(rows), cols, raw_data(out))
	return out[:n]
}

tree_path :: proc(app: string, buf: []byte) -> (path: string, required: int) {
	required = ovf_tree_path(borrow(app), raw_data(buf), len(buf))
	if required <= len(buf) {path = string(buf[:required])}
	return
}
@(default_calling_convention = "c")
foreign tokens_bridge {
	@(private)
	ovf_band_distance :: proc(x, d: f32) -> f32 ---
	@(private)
	ovf_on_phone :: proc() -> bool ---
	@(private)
	ovf_fine_grid :: proc(rows: [^]u32, n, cols: int, out: [^]u32) ---
	@(private)
	ovf_tree_path :: proc(app: Text, out: [^]byte, n: int) -> int ---
}
