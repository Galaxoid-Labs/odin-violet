package studio
import v "../../violet"
Tone :: enum u32 {
	Key,
	Well,
	Strong,
	Accent,
	Fault,
	Quiet,
}
Ring_Mode :: enum u32 {
	Idle,
	Listen,
	Think,
	Speak,
	Build,
	Load,
	Hand,
}
Size :: struct {
	w, h: f32,
}
Palette :: struct {
	chassis:        u32,
	recess:         u32,
	key:            u32,
	key_pressed:    u32,
	key_well:       u32,
	key_quiet:      u32,
	key_field:      u32,
	strong:         u32,
	strong_pressed: u32,
	on_strong:      u32,
	on_strong_2:    u32,
	strong_well:    u32,
	strong_line:    u32,
	ink_1:          u32,
	ink_2:          u32,
	ink_3:          u32,
	ink_4:          u32,
	line:           u32,
	line_strong:    u32,
	scrim:          u32,
	focus:          u32,
	lamp_off:       u32,
	accent:         u32,
	on_accent:      u32,
	accent_soft:    u32,
	accent_pressed: u32,
	active:         u32,
	on_active:      u32,
	active_soft:    u32,
	active_pressed: u32,
	level:          u32,
	on_level:       u32,
	level_soft:     u32,
	caution:        u32,
	on_caution:     u32,
	fault:          u32,
	on_fault:       u32,
	fault_soft:     u32,
	fault_pressed:  u32,
	fault_level:    u32,
	link:           u32,
	on_link:        u32,
	link_soft:      u32,
	system:         u32,
	on_system:      u32,
	system_soft:    u32,
}
@(private)
bounds_of :: proc(r: v.Rect) -> Bounds {return {i32(r.x), i32(r.y), i32(r.w), i32(r.h)}}

ground :: proc(c: v.Canvas) {
	ovf_ground(pixels(c))
}

back :: proc(c: v.Canvas, pressed := false) {
	ovf_back(pixels(c), pressed)
}

back_moving :: proc(c: v.Canvas, pressed: bool, travel: f32) {
	ovf_back_moving(pixels(c), pressed, travel)
}

back_hit :: proc(x: f32, y: f32) -> bool {
	return ovf_back_hit(x, y)
}

square_key :: proc(c: v.Canvas, x: f32, y: f32, name: string, pressed := false) {
	ovf_square_key(pixels(c), x, y, borrow(name), pressed)
}

square_key_moving :: proc(c: v.Canvas, x: f32, y: f32, name: string, pressed: f32, travel: f32) {
	ovf_square_key_moving(pixels(c), x, y, borrow(name), pressed, travel)
}

title_top :: proc(page_mode := false) -> f32 {
	return ovf_title_top(page_mode)
}

page_top :: proc() -> f32 {
	return ovf_page_top()
}

title :: proc(c: v.Canvas, text: string, page_mode := false) -> f32 {
	return ovf_title(pixels(c), borrow(text), page_mode)
}

head_follows :: proc(page_mode := false) -> f32 {
	return ovf_head_follows(page_mode)
}

head_foot :: proc(page_mode: bool, follows: f32) -> f32 {
	return ovf_head_foot(page_mode, follows)
}

head_search :: proc(
	c: v.Canvas,
	name: string,
	page_mode: bool,
	placeholder: string,
	text: string,
	caret: bool,
) -> f32 {
	return ovf_head_search(
		pixels(c),
		borrow(name),
		page_mode,
		borrow(placeholder),
		borrow(text),
		caret,
	)
}

scroll_window :: proc(c: v.Canvas, x: f32, y: f32, w: f32, h: f32, scroll: f32) {
	ovf_scroll_window(pixels(c), x, y, w, h, scroll)
}

round_window :: proc(c: v.Canvas, x: f32, y: f32, w: f32, h: f32) {
	ovf_round_window(pixels(c), x, y, w, h)
}

hairline :: proc(c: v.Canvas, x: f32, y: f32, w: f32, boxed := false) {
	ovf_hairline(pixels(c), x, y, w, boxed)
}

note :: proc(c: v.Canvas, text: string, x: f32, y: f32, w: f32) -> f32 {
	return ovf_note(pixels(c), borrow(text), x, y, w)
}

note_height :: proc(text: string, w: f32) -> f32 {
	return ovf_note_height(borrow(text), w)
}

group_label :: proc(c: v.Canvas, text: string, x: f32, y: f32, w: f32) -> f32 {
	return ovf_group_label(pixels(c), borrow(text), x, y, w)
}

group_label_height :: proc(text: string, w: f32) -> f32 {
	return ovf_group_label_height(borrow(text), w)
}

one_line :: proc(
	c: v.Canvas,
	role: Role,
	text: string,
	x: f32,
	top: f32,
	w: f32,
	ink: u32,
) -> f32 {
	return ovf_one_line(pixels(c), role, borrow(text), x, top, w, ink)
}

one_line_end :: proc(
	c: v.Canvas,
	role: Role,
	text: string,
	right: f32,
	top: f32,
	w: f32,
	ink: u32,
) -> f32 {
	return ovf_one_line_end(pixels(c), role, borrow(text), right, top, w, ink)
}

one_line_mid :: proc(
	c: v.Canvas,
	role: Role,
	text: string,
	left: f32,
	right: f32,
	top: f32,
	ink: u32,
) -> f32 {
	return ovf_one_line_mid(pixels(c), role, borrow(text), left, right, top, ink)
}

clip :: proc(c: v.Canvas, role: Role, text: string, x: f32, top: f32, w: f32, ink: u32) {
	ovf_clip(pixels(c), role, borrow(text), x, top, w, ink)
}

switch_size :: proc() -> Size {
	return ovf_switch_size()
}

toggle :: proc(c: v.Canvas, x: f32, y: f32, on: bool, boxed := false) {
	ovf_toggle(pixels(c), x, y, on, boxed)
}

toggle_moving :: proc(c: v.Canvas, x: f32, y: f32, progress: f32, held: f32, boxed := false) {
	ovf_toggle_moving(pixels(c), x, y, progress, held, boxed)
}

knob_stretch :: proc(held: f32, travel: f32) -> f32 {
	return ovf_knob_stretch(held, travel)
}

search_field :: proc(
	c: v.Canvas,
	x: f32,
	y: f32,
	w: f32,
	placeholder: string,
	text: string,
	caret: bool,
) {
	ovf_search_field(pixels(c), x, y, w, borrow(placeholder), borrow(text), caret)
}

search_clear_hit :: proc(x: f32, field_x: f32, w: f32) -> bool {
	return ovf_search_clear_hit(x, field_x, w)
}

segment_at :: proc(x: f32, left: f32, w: f32, count: int) -> int {
	assert(count >= 0)
	return ovf_segment_at(x, left, w, uint(count))
}

well :: proc(boxed := false) -> u32 {
	return ovf_well(boxed)
}

well_key :: proc() -> u32 {
	return ovf_well_key()
}

sunk :: proc() -> u32 {
	return ovf_sunk()
}

raised :: proc() -> u32 {
	return ovf_raised()
}

field_tone :: proc() -> u32 {
	return ovf_field_tone()
}

toned :: proc(rest: u32, pressed: u32, tone: f32) -> u32 {
	return ovf_toned(rest, pressed, tone)
}

grained :: proc() -> bool {
	return ovf_grained()
}

grain_live :: proc() -> bool {
	return ovf_grain_live()
}

grain_step :: proc() -> int {
	return ovf_grain_step()
}

grain_wait_ms :: proc() -> int {
	return ovf_grain_wait_ms()
}

accent_surface :: proc(c: v.Canvas, frame: v.Rect, radius: f32, step: int) {
	assert(step >= 0)
	ovf_accent_surface(pixels(c), bounds_of(frame), radius, uint(step))
}

grain_surface :: proc(c: v.Canvas, frame: v.Rect, radius: f32, accent: u32, step: int) {
	assert(step >= 0)
	ovf_grain_surface(pixels(c), bounds_of(frame), radius, accent, uint(step))
}

key_plate :: proc(c: v.Canvas, frame: v.Rect, tone: Tone, pressed: f32) {
	ovf_key_plate(pixels(c), bounds_of(frame), tone, pressed)
}

action_key :: proc(
	c: v.Canvas,
	x: f32,
	y: f32,
	w: f32,
	h: f32,
	word: string,
	glyph: string,
	tone: Tone,
	pressed: bool,
) {
	ovf_action_key(pixels(c), x, y, w, h, borrow(word), borrow(glyph), tone, pressed)
}

action_key_moving :: proc(
	c: v.Canvas,
	x: f32,
	y: f32,
	w: f32,
	h: f32,
	word: string,
	glyph: string,
	tone: Tone,
	pressed: f32,
	travel: f32,
) {
	ovf_action_key_moving(
		pixels(c),
		x,
		y,
		w,
		h,
		borrow(word),
		borrow(glyph),
		tone,
		pressed,
		travel,
	)
}

large_key :: proc(
	c: v.Canvas,
	x: f32,
	y: f32,
	w: f32,
	h: f32,
	word: string,
	glyph: string,
	tone: Tone,
	pressed: bool,
) {
	ovf_large_key(pixels(c), x, y, w, h, borrow(word), borrow(glyph), tone, pressed)
}

large_key_moving :: proc(
	c: v.Canvas,
	x: f32,
	y: f32,
	w: f32,
	h: f32,
	word: string,
	glyph: string,
	tone: Tone,
	pressed: f32,
	travel: f32,
) {
	ovf_large_key_moving(pixels(c), x, y, w, h, borrow(word), borrow(glyph), tone, pressed, travel)
}

offer_height :: proc() -> f32 {
	return ovf_offer_height()
}

offer_frame :: proc(elapsed_ms: f64) -> int {
	return ovf_offer_frame(elapsed_ms)
}

offer :: proc(
	c: v.Canvas,
	x: f32,
	y: f32,
	w: f32,
	verb: string,
	words: string,
	frame: int,
	in_tray: bool,
	pressed: bool,
) {
	assert(frame >= 0)
	ovf_offer(pixels(c), x, y, w, borrow(verb), borrow(words), uint(frame), in_tray, pressed)
}

offer_hit :: proc(x: f32, y: f32, bar_x: f32, bar_y: f32, w: f32) -> bool {
	return ovf_offer_hit(x, y, bar_x, bar_y, w)
}

lamp :: proc(c: v.Canvas, cx: f32, cy: f32, side: f32, tone: u32) {
	ovf_lamp(pixels(c), cx, cy, side, tone)
}

palette :: proc(boxed := false) -> Palette {
	return ovf_palette(boxed)
}

refresh_look :: proc() -> bool {
	return ovf_refresh_look()
}

snap :: proc(logical: f32) -> f32 {
	return ovf_snap(logical)
}

px :: proc(logical: f32) -> i32 {
	return ovf_px(logical)
}

plate :: proc(c: v.Canvas, frame: v.Rect, fill: u32) {
	ovf_plate(pixels(c), bounds_of(frame), fill)
}

panel :: proc(c: v.Canvas, frame: v.Rect, fill: u32) {
	ovf_panel(pixels(c), bounds_of(frame), fill)
}

inner :: proc(c: v.Canvas, frame: v.Rect, fill: u32) {
	ovf_inner(pixels(c), bounds_of(frame), fill)
}

home_indicator :: proc(c: v.Canvas) {
	ovf_home_indicator(pixels(c))
}

numerals :: proc(c: v.Canvas, value: string, x: f32, y: f32, height: f32, color: u32) {
	ovf_numerals(pixels(c), borrow(value), x, y, height, color)
}

numerals_width :: proc(value: string, height: f32) -> f32 {
	return ovf_numerals_width(borrow(value), height)
}

application_picture :: proc(
	c: v.Canvas,
	name: string,
	frame: int,
	x: f32,
	y: f32,
	side: f32,
	color: u32,
) {
	assert(frame >= 0)
	ovf_application_picture(pixels(c), borrow(name), uint(frame), x, y, side, color)
}

film_frame :: proc(name: string, elapsed_ms: f64, running: bool) -> int {
	return ovf_film_frame(borrow(name), elapsed_ms, running)
}

mark :: proc(
	c: v.Canvas,
	name: string,
	frame: int,
	x: f32,
	y: f32,
	side: f32,
	color: u32,
) -> bool {
	assert(frame >= 0)
	return ovf_mark(pixels(c), borrow(name), uint(frame), x, y, side, color)
}

mark_strokes :: proc(
	c: v.Canvas,
	name: string,
	frame: int,
	x: f32,
	y: f32,
	side: f32,
	color: u32,
) -> bool {
	assert(frame >= 0)
	return ovf_mark_strokes(pixels(c), borrow(name), uint(frame), x, y, side, color)
}

ring :: proc(c: v.Canvas, cx: f32, cy: f32, size: f32, mode: Ring_Mode, seconds: f64, ink: u32) {
	ovf_ring(pixels(c), cx, cy, size, mode, seconds, ink)
}

ring_moving :: proc(mode: Ring_Mode) -> bool {
	return ovf_ring_moving(mode)
}

paper_slab :: proc(c: v.Canvas, frame: v.Rect, radius: f32, tone: u32) {
	ovf_paper_slab(pixels(c), bounds_of(frame), radius, tone)
}

paper_well :: proc(c: v.Canvas, frame: v.Rect, radius: f32) {
	ovf_paper_well(pixels(c), bounds_of(frame), radius)
}

paper_switch :: proc(c: v.Canvas, x: i32, y: i32, on: bool) {
	ovf_paper_switch(pixels(c), x, y, on)
}

paper_wallpaper :: proc(c: v.Canvas) {
	ovf_paper_wallpaper(pixels(c))
}

glass_height :: proc(scroll: f32) -> f32 {
	return ovf_glass_height(scroll)
}

glass_radius :: proc() -> f32 {
	return ovf_glass_radius()
}

glass_frost :: proc(t: f32) -> f32 {
	return ovf_glass_frost(t)
}

back_edge :: proc() -> f32 {
	return ovf_back_edge()
}

foreign import controls_bridge "system:studio_bridge"
@(default_calling_convention = "c")
foreign controls_bridge {
	@(private)
	ovf_ground :: proc(c: [^]u32) ---
	@(private)
	ovf_back :: proc(c: [^]u32, pressed: bool) ---
	@(private)
	ovf_back_moving :: proc(c: [^]u32, pressed: bool, travel: f32) ---
	@(private)
	ovf_back_hit :: proc(x: f32, y: f32) -> bool ---
	@(private)
	ovf_square_key :: proc(c: [^]u32, x: f32, y: f32, name: Text, pressed: bool) ---
	@(private)
	ovf_square_key_moving :: proc(c: [^]u32, x: f32, y: f32, name: Text, pressed: f32, travel: f32) ---
	@(private)
	ovf_title_top :: proc(page_mode: bool) -> f32 ---
	@(private)
	ovf_page_top :: proc() -> f32 ---
	@(private)
	ovf_title :: proc(c: [^]u32, text: Text, page_mode: bool) -> f32 ---
	@(private)
	ovf_head_follows :: proc(page_mode: bool) -> f32 ---
	@(private)
	ovf_head_foot :: proc(page_mode: bool, follows: f32) -> f32 ---
	@(private)
	ovf_head_search :: proc(c: [^]u32, name: Text, page_mode: bool, placeholder: Text, text: Text, caret: bool) -> f32 ---
	@(private)
	ovf_scroll_window :: proc(c: [^]u32, x: f32, y: f32, w: f32, h: f32, scroll: f32) ---
	@(private)
	ovf_round_window :: proc(c: [^]u32, x: f32, y: f32, w: f32, h: f32) ---
	@(private)
	ovf_hairline :: proc(c: [^]u32, x: f32, y: f32, w: f32, boxed: bool) ---
	@(private)
	ovf_note :: proc(c: [^]u32, text: Text, x: f32, y: f32, w: f32) -> f32 ---
	@(private)
	ovf_note_height :: proc(text: Text, w: f32) -> f32 ---
	@(private)
	ovf_group_label :: proc(c: [^]u32, text: Text, x: f32, y: f32, w: f32) -> f32 ---
	@(private)
	ovf_group_label_height :: proc(text: Text, w: f32) -> f32 ---
	@(private)
	ovf_one_line :: proc(c: [^]u32, role: Role, text: Text, x: f32, top: f32, w: f32, ink: u32) -> f32 ---
	@(private)
	ovf_one_line_end :: proc(c: [^]u32, role: Role, text: Text, right: f32, top: f32, w: f32, ink: u32) -> f32 ---
	@(private)
	ovf_one_line_mid :: proc(c: [^]u32, role: Role, text: Text, left: f32, right: f32, top: f32, ink: u32) -> f32 ---
	@(private)
	ovf_clip :: proc(c: [^]u32, role: Role, text: Text, x: f32, top: f32, w: f32, ink: u32) ---
	@(private)
	ovf_switch_size :: proc() -> Size ---
	@(private)
	ovf_toggle :: proc(c: [^]u32, x: f32, y: f32, on: bool, boxed: bool) ---
	@(private)
	ovf_toggle_moving :: proc(c: [^]u32, x: f32, y: f32, progress: f32, held: f32, boxed: bool) ---
	@(private)
	ovf_knob_stretch :: proc(held: f32, travel: f32) -> f32 ---
	@(private)
	ovf_search_field :: proc(c: [^]u32, x: f32, y: f32, w: f32, placeholder: Text, text: Text, caret: bool) ---
	@(private)
	ovf_search_clear_hit :: proc(x: f32, field_x: f32, w: f32) -> bool ---
	@(private)
	ovf_segment_at :: proc(x: f32, left: f32, w: f32, count: uint) -> int ---
	@(private)
	ovf_well :: proc(boxed: bool) -> u32 ---
	@(private)
	ovf_well_key :: proc() -> u32 ---
	@(private)
	ovf_sunk :: proc() -> u32 ---
	@(private)
	ovf_raised :: proc() -> u32 ---
	@(private)
	ovf_field_tone :: proc() -> u32 ---
	@(private)
	ovf_toned :: proc(rest: u32, pressed: u32, tone: f32) -> u32 ---
	@(private)
	ovf_grained :: proc() -> bool ---
	@(private)
	ovf_grain_live :: proc() -> bool ---
	@(private)
	ovf_grain_step :: proc() -> int ---
	@(private)
	ovf_grain_wait_ms :: proc() -> int ---
	@(private)
	ovf_accent_surface :: proc(c: [^]u32, frame: Bounds, radius: f32, step: uint) ---
	@(private)
	ovf_grain_surface :: proc(c: [^]u32, frame: Bounds, radius: f32, accent: u32, step: uint) ---
	@(private)
	ovf_key_plate :: proc(c: [^]u32, frame: Bounds, tone: Tone, pressed: f32) ---
	@(private)
	ovf_action_key :: proc(c: [^]u32, x: f32, y: f32, w: f32, h: f32, word: Text, glyph: Text, tone: Tone, pressed: bool) ---
	@(private)
	ovf_action_key_moving :: proc(c: [^]u32, x: f32, y: f32, w: f32, h: f32, word: Text, glyph: Text, tone: Tone, pressed: f32, travel: f32) ---
	@(private)
	ovf_large_key :: proc(c: [^]u32, x: f32, y: f32, w: f32, h: f32, word: Text, glyph: Text, tone: Tone, pressed: bool) ---
	@(private)
	ovf_large_key_moving :: proc(c: [^]u32, x: f32, y: f32, w: f32, h: f32, word: Text, glyph: Text, tone: Tone, pressed: f32, travel: f32) ---
	@(private)
	ovf_offer_height :: proc() -> f32 ---
	@(private)
	ovf_offer_frame :: proc(elapsed_ms: f64) -> int ---
	@(private)
	ovf_offer :: proc(c: [^]u32, x: f32, y: f32, w: f32, verb: Text, words: Text, frame: uint, in_tray: bool, pressed: bool) ---
	@(private)
	ovf_offer_hit :: proc(x: f32, y: f32, bar_x: f32, bar_y: f32, w: f32) -> bool ---
	@(private)
	ovf_lamp :: proc(c: [^]u32, cx: f32, cy: f32, side: f32, tone: u32) ---
	@(private)
	ovf_palette :: proc(boxed: bool) -> Palette ---
	@(private)
	ovf_refresh_look :: proc() -> bool ---
	@(private)
	ovf_snap :: proc(logical: f32) -> f32 ---
	@(private)
	ovf_px :: proc(logical: f32) -> i32 ---
	@(private)
	ovf_plate :: proc(c: [^]u32, frame: Bounds, fill: u32) ---
	@(private)
	ovf_panel :: proc(c: [^]u32, frame: Bounds, fill: u32) ---
	@(private)
	ovf_inner :: proc(c: [^]u32, frame: Bounds, fill: u32) ---
	@(private)
	ovf_home_indicator :: proc(c: [^]u32) ---
	@(private)
	ovf_numerals :: proc(c: [^]u32, value: Text, x: f32, y: f32, height: f32, color: u32) ---
	@(private)
	ovf_numerals_width :: proc(value: Text, height: f32) -> f32 ---
	@(private)
	ovf_application_picture :: proc(c: [^]u32, name: Text, frame: uint, x: f32, y: f32, side: f32, color: u32) ---
	@(private)
	ovf_film_frame :: proc(name: Text, elapsed_ms: f64, running: bool) -> int ---
	@(private)
	ovf_mark :: proc(c: [^]u32, name: Text, frame: uint, x: f32, y: f32, side: f32, color: u32) -> bool ---
	@(private)
	ovf_mark_strokes :: proc(c: [^]u32, name: Text, frame: uint, x: f32, y: f32, side: f32, color: u32) -> bool ---
	@(private)
	ovf_ring :: proc(c: [^]u32, cx: f32, cy: f32, size: f32, mode: Ring_Mode, seconds: f64, ink: u32) ---
	@(private)
	ovf_ring_moving :: proc(mode: Ring_Mode) -> bool ---
	@(private)
	ovf_paper_slab :: proc(c: [^]u32, frame: Bounds, radius: f32, tone: u32) ---
	@(private)
	ovf_paper_well :: proc(c: [^]u32, frame: Bounds, radius: f32) ---
	@(private)
	ovf_paper_switch :: proc(c: [^]u32, x: i32, y: i32, on: bool) ---
	@(private)
	ovf_paper_wallpaper :: proc(c: [^]u32) ---
	@(private)
	ovf_glass_height :: proc(scroll: f32) -> f32 ---
	@(private)
	ovf_glass_radius :: proc() -> f32 ---
	@(private)
	ovf_glass_frost :: proc(t: f32) -> f32 ---
	@(private)
	ovf_back_edge :: proc() -> f32 ---
}
