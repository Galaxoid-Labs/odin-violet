package studio
import v "../../violet"
Ring :: distinct rawptr
Edge_Memory :: distinct rawptr
Icon :: [16]u16
Metrics :: struct {
	key, row, control, key_radius, tile_radius, plate_radius, inner_radius: f32,
	dark, studio, dressed:                                                  bool,
}
Film :: struct {
	fps:         f64,
	count, from: int,
	turns:       bool,
}

ring_create :: proc(points: int, mode: Ring_Mode, seconds: f64) -> Ring {
	assert(points >= 3 && points <= 2048)
	return ovf_ring_create(uint(points), mode, seconds)
}

ring_destroy :: proc(state: Ring) {
	assert(state != nil)
	ovf_ring_destroy(state)
}

ring_points :: proc(state: Ring) -> int {
	assert(state != nil)
	return ovf_ring_points(state)
}

ring_mode :: proc(state: Ring) -> Ring_Mode {
	assert(state != nil)
	return ovf_ring_mode(state)
}

ring_set :: proc(state: Ring, mode: Ring_Mode) {
	assert(state != nil)
	ovf_ring_set(state, mode)
}

ring_push :: proc(state: Ring, level: f32) {
	assert(state != nil)
	ovf_ring_push(state, level)
}

ring_rest :: proc(state: Ring) {
	assert(state != nil)
	ovf_ring_rest(state)
}

ring_step :: proc(state: Ring, dt: f32) {
	assert(state != nil)
	ovf_ring_step(state, dt)
}

ring_advance :: proc(state: Ring, seconds: f64) {
	assert(state != nil)
	ovf_ring_advance(state, seconds)
}

ring_lively :: proc(state: Ring) -> bool {
	assert(state != nil)
	return ovf_ring_lively(state)
}

ring_draw :: proc(
	state: Ring,
	c: v.Canvas,
	cx: f32,
	cy: f32,
	size: f32,
	ink: u32,
	alpha: f32,
	grain: f32,
	fine: f32,
) {
	assert(state != nil)
	ovf_ring_draw(state, pixels(c), cx, cy, size, ink, alpha, grain, fine)
}

glass_rows :: proc(scroll: f32) -> int {
	return ovf_glass_rows(scroll)
}

glass_max_rows :: proc() -> int {
	return ovf_glass_max_rows()
}

glass_grown :: proc(scroll: f32) -> f32 {
	return ovf_glass_grown(scroll)
}

glass_radius_at :: proc(distance: f32) -> f32 {
	return ovf_glass_radius_at(distance)
}

glass_row_radius :: proc(y: f32, height: f32) -> f32 {
	return ovf_glass_row_radius(y, height)
}

glass_share :: proc(radius: f32) -> f32 {
	return ovf_glass_share(radius)
}

glass_level_radius :: proc(level: int) -> f32 {
	assert(level >= 0)
	return ovf_glass_level_radius(uint(level))
}

edge_with_radius :: proc(width: f32, radius: f32) -> Edge {
	return ovf_edge_with_radius(width, radius)
}

edge_smooth :: proc(x: f32) -> f32 {
	return ovf_edge_smooth(x)
}

edge_memory_create :: proc(up: f32, down: f32) -> Edge_Memory {
	return ovf_edge_memory_create(up, down)
}

edge_memory_destroy :: proc(state: Edge_Memory) {
	assert(state != nil)
	ovf_edge_memory_destroy(state)
}

edge_memory_step :: proc(state: Edge_Memory, dt: f32) {
	assert(state != nil)
	ovf_edge_memory_step(state, dt)
}

edge_memory_ago :: proc(state: Edge_Memory, seconds: f32) -> f32 {
	assert(state != nil)
	return ovf_edge_memory_ago(state, seconds)
}

edge_memory_now :: proc(state: Edge_Memory) -> f32 {
	assert(state != nil)
	return ovf_edge_memory_now(state)
}

edge_memory_clear :: proc(state: Edge_Memory) {
	assert(state != nil)
	ovf_edge_memory_clear(state)
}

look_metrics :: proc() -> Metrics {
	return ovf_look_metrics()
}

look_spacing :: proc(key: string) -> f32 {
	return ovf_look_spacing(borrow(key))
}

look_matches :: proc(key: string, value: string) -> bool {
	return ovf_look_matches(borrow(key), borrow(value))
}

look_count :: proc() -> int {
	return ovf_look_count()
}

preset_count :: proc() -> int {
	return ovf_preset_count()
}

set_look :: proc(key: string, value: string) {
	ovf_set_look(borrow(key), borrow(value))
}

apply_preset :: proc(index: int) -> bool {
	assert(index >= 0)
	return ovf_apply_preset(uint(index))
}

save_preset :: proc() -> bool {
	return ovf_save_preset()
}

drop_preset :: proc(name: string) {
	ovf_drop_preset(borrow(name))
}

own_icon :: proc(id: string, rows: ^Icon) -> bool {
	assert(rows != nil)
	return ovf_own_icon(borrow(id), rows)
}

set_own_icon :: proc(id: string, rows: ^Icon) -> bool {
	return ovf_set_own_icon(borrow(id), rows)
}

icon_frame :: proc(rows: ^Icon, step: int, out: ^Icon) {
	assert(out != nil)
	assert(rows != nil)
	assert(step >= 0)
	ovf_icon_frame(rows, uint(step), out)
}

icon_small :: proc(rows: ^Icon, out: ^[9]u32) {
	assert(out != nil)
	assert(rows != nil)
	ovf_icon_small(rows, out)
}

art_symbol :: proc(name: string, out: ^[9]u16) -> bool {
	assert(out != nil)
	return ovf_art_symbol(borrow(name), out)
}

art_small :: proc(name: string, out: ^[9]u16) -> bool {
	assert(out != nil)
	return ovf_art_small(borrow(name), out)
}

art_frame :: proc(name: string, frame: int, out: ^Icon) -> bool {
	assert(out != nil)
	assert(frame >= 0)
	return ovf_art_frame(borrow(name), uint(frame), out)
}

mark_info :: proc(name: string) -> Film {
	return ovf_mark_info(borrow(name))
}

mark_next_ms :: proc(name: string, elapsed_ms: f64, running: bool, rest_ms: f64) -> f64 {
	return ovf_mark_next_ms(borrow(name), elapsed_ms, running, rest_ms)
}

request_open :: proc(name: string) -> v.Error {
	return ovf_request_open(borrow(name))
}

write_agent_draft :: proc(request: string) -> v.Error {
	return ovf_write_agent_draft(borrow(request))
}

ask_agent :: proc(request: string) -> v.Error {
	return ovf_ask_agent(borrow(request))
}

write_agent_send :: proc(request: string) -> v.Error {
	return ovf_write_agent_send(borrow(request))
}

send_to_agent :: proc(request: string) -> v.Error {
	return ovf_send_to_agent(borrow(request))
}

tell_sound :: proc(app: string, level: f32) {
	ovf_tell_sound(borrow(app), level)
}

sound_of :: proc(app: string) -> f32 {
	return ovf_sound_of(borrow(app))
}

mask_outline :: proc(mask: Mask, x: f32, y: f32, radius: f32, width: f32, cut: bool) {
	assert(mask != nil)
	ovf_mask_outline(mask, x, y, radius, width, cut)
}

foreign import system_bridge "system:studio_bridge"
@(default_calling_convention = "c")
foreign system_bridge {
	@(private)
	ovf_ring_create :: proc(points: uint, mode: Ring_Mode, seconds: f64) -> Ring ---
	@(private)
	ovf_ring_destroy :: proc(state: Ring) ---
	@(private)
	ovf_ring_points :: proc(state: Ring) -> int ---
	@(private)
	ovf_ring_mode :: proc(state: Ring) -> Ring_Mode ---
	@(private)
	ovf_ring_set :: proc(state: Ring, mode: Ring_Mode) ---
	@(private)
	ovf_ring_push :: proc(state: Ring, level: f32) ---
	@(private)
	ovf_ring_rest :: proc(state: Ring) ---
	@(private)
	ovf_ring_step :: proc(state: Ring, dt: f32) ---
	@(private)
	ovf_ring_advance :: proc(state: Ring, seconds: f64) ---
	@(private)
	ovf_ring_lively :: proc(state: Ring) -> bool ---
	@(private)
	ovf_ring_draw :: proc(state: Ring, c: [^]u32, cx: f32, cy: f32, size: f32, ink: u32, alpha: f32, grain: f32, fine: f32) ---
	@(private)
	ovf_glass_rows :: proc(scroll: f32) -> int ---
	@(private)
	ovf_glass_max_rows :: proc() -> int ---
	@(private)
	ovf_glass_grown :: proc(scroll: f32) -> f32 ---
	@(private)
	ovf_glass_radius_at :: proc(distance: f32) -> f32 ---
	@(private)
	ovf_glass_row_radius :: proc(y: f32, height: f32) -> f32 ---
	@(private)
	ovf_glass_share :: proc(radius: f32) -> f32 ---
	@(private)
	ovf_glass_level_radius :: proc(level: uint) -> f32 ---
	@(private)
	ovf_edge_with_radius :: proc(width: f32, radius: f32) -> Edge ---
	@(private)
	ovf_edge_smooth :: proc(x: f32) -> f32 ---
	@(private)
	ovf_edge_memory_create :: proc(up: f32, down: f32) -> Edge_Memory ---
	@(private)
	ovf_edge_memory_destroy :: proc(state: Edge_Memory) ---
	@(private)
	ovf_edge_memory_step :: proc(state: Edge_Memory, dt: f32) ---
	@(private)
	ovf_edge_memory_ago :: proc(state: Edge_Memory, seconds: f32) -> f32 ---
	@(private)
	ovf_edge_memory_now :: proc(state: Edge_Memory) -> f32 ---
	@(private)
	ovf_edge_memory_clear :: proc(state: Edge_Memory) ---
	@(private)
	ovf_look_metrics :: proc() -> Metrics ---
	@(private)
	ovf_look_spacing :: proc(key: Text) -> f32 ---
	@(private)
	ovf_look_matches :: proc(key: Text, value: Text) -> bool ---
	@(private)
	ovf_look_count :: proc() -> int ---
	@(private)
	ovf_preset_count :: proc() -> int ---
	@(private)
	ovf_set_look :: proc(key: Text, value: Text) ---
	@(private)
	ovf_apply_preset :: proc(index: uint) -> bool ---
	@(private)
	ovf_save_preset :: proc() -> bool ---
	@(private)
	ovf_drop_preset :: proc(name: Text) ---
	@(private)
	ovf_own_icon :: proc(id: Text, rows: ^Icon) -> bool ---
	@(private)
	ovf_set_own_icon :: proc(id: Text, rows: ^Icon) -> bool ---
	@(private)
	ovf_icon_frame :: proc(rows: ^Icon, step: uint, out: ^Icon) ---
	@(private)
	ovf_icon_small :: proc(rows: ^Icon, out: ^[9]u32) ---
	@(private)
	ovf_art_symbol :: proc(name: Text, out: ^[9]u16) -> bool ---
	@(private)
	ovf_art_small :: proc(name: Text, out: ^[9]u16) -> bool ---
	@(private)
	ovf_art_frame :: proc(name: Text, frame: uint, out: ^Icon) -> bool ---
	@(private)
	ovf_mark_info :: proc(name: Text) -> Film ---
	@(private)
	ovf_mark_next_ms :: proc(name: Text, elapsed_ms: f64, running: bool, rest_ms: f64) -> f64 ---
	@(private)
	ovf_request_open :: proc(name: Text) -> v.Error ---
	@(private)
	ovf_write_agent_draft :: proc(request: Text) -> v.Error ---
	@(private)
	ovf_ask_agent :: proc(request: Text) -> v.Error ---
	@(private)
	ovf_write_agent_send :: proc(request: Text) -> v.Error ---
	@(private)
	ovf_send_to_agent :: proc(request: Text) -> v.Error ---
	@(private)
	ovf_tell_sound :: proc(app: Text, level: f32) ---
	@(private)
	ovf_sound_of :: proc(app: Text) -> f32 ---
	@(private)
	ovf_mask_outline :: proc(mask: Mask, x: f32, y: f32, radius: f32, width: f32, cut: bool) ---
}
