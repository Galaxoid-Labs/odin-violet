package studio

import v "../../violet"

// Studio positions are logical points. Display and input coordinates are pixels.
SCALE :: 2.0
WIDTH :: 360.0
HEIGHT :: 800.0
GROUND :: 0xFFFFFFFF
TILE :: 0xFFF0F0F0
PRESSED :: 0xFFE8E8E8
CHOSEN :: 0xFFE0E0E0
FIELD :: 0xFFE8E8E8
INK :: 0xFF000000
SOFT :: 0x8F000000
FAINT :: 0x70000000
TILE_INK :: 0xFF5C5C5C
KEY :: 0xFF000000
KEY_PRESSED :: 0xFF262626
ON_KEY :: 0xFFFFFFFF
PROBLEM :: 0xFFB04A3C
GOAL :: 0xFF3D7A4E
ROW_RADIUS :: 23.0
KEY_RADIUS :: 19.0
EDGE :: 8.0
IN :: 32.0
ROW_H :: 86.0
KEY_H :: 63.0
FOOT_SIDE :: 12.0
FOOT_BOTTOM :: 12.0
PLACES_H :: 56.0
FIELD_H :: 52.0
NAME_TOP :: 48.0
FOOT_EDGE :: 28.0
HEAD_EDGE :: 52.0

Role :: enum u32 {
	Display,
	Readout_XL,
	Readout_LG,
	Readout_MD,
	Readout_SM,
	Title,
	Heading,
	Body,
	Label,
	Caption,
	Micro,
	Fine,
	Data,
	Data_LG,
	Stamp,
}
Style :: struct {
	size, line, tracking_em: f32,
	weight: u16,
	mono, uppercase: bool,
}

@(private)
Bounds :: struct {x, y, w, h: i32}
@(private)
Pair :: struct {head, foot: f32}
@(private)
Text :: struct {data: [^]u8, len: int}
#assert(size_of(Text) == size_of(string))

@(private)
borrow :: proc(s: string) -> Text {
	return {raw_data(s), len(s)}
}

valid :: proc(c: v.Canvas) -> bool {
	return c.width == 720 && c.height == 1600 && c.stride == 720 && len(c.pixels) >= 720*1600
}

@(private)
pixels :: proc(c: v.Canvas) -> [^]u32 {
	if !valid(c) {panic("Studio needs a packed 720x1600 display canvas")}
	return raw_data(c.pixels)
}

on :: proc() -> bool {
	return ovs_on()
}

gap :: proc() -> f32 {
	return ovs_gap()
}

rect :: proc(x: f32, y: f32, w: f32, h: f32) -> v.Rect {
	result := ovs_rect(x, y, w, h)
	return {int(result.x), int(result.y), int(result.w), int(result.h)}
}

page :: proc(c: v.Canvas) {
	ovs_page(pixels(c))
}

tile :: proc(c: v.Canvas, x: f32, y: f32, w: f32, h: f32, fill: u32 = TILE) {
	ovs_tile(pixels(c), x, y, w, h, fill)
}

name :: proc(c: v.Canvas, text: string, top: f32 = NAME_TOP) {
	ovs_name(pixels(c), borrow(text), top)
}

words :: proc(c: v.Canvas, text: string, x: f32, top: f32, w: f32, ink: u32 = INK) {
	ovs_words(pixels(c), borrow(text), x, top, w, ink)
}

words_centred :: proc(c: v.Canvas, text: string, cx: f32, top: f32, ink: u32 = INK) {
	ovs_words_centred(pixels(c), borrow(text), cx, top, ink)
}

figure :: proc(c: v.Canvas, value: string, unit: string, top: f32) {
	ovs_figure(pixels(c), borrow(value), borrow(unit), top)
}

group :: proc(c: v.Canvas, text: string, top: f32, see_all: bool = false) {
	ovs_group(pixels(c), borrow(text), top, see_all)
}

row :: proc(c: v.Canvas, y: f32, first: string, second: string = "", h: f32 = ROW_H, second_ink: u32 = SOFT, trail: f32 = 0, pressed: f32 = 0) {
	ovs_row(pixels(c), y, borrow(first), borrow(second), h, second_ink, trail, pressed)
}

key :: proc(c: v.Canvas, x: f32, y: f32, w: f32, word: string, h: f32 = KEY_H, dark: bool = true, pressed: f32 = 0, glyph: string = "", mark: f32 = 18) {
	ovs_key(pixels(c), x, y, w, borrow(word), h, dark, pressed, borrow(glyph), mark)
}

places :: proc(c: v.Canvas, y: f32, names: []string, chosen: int, at: f32 = -1) {
	if len(names) == 0 || chosen < 0 || chosen >= len(names) {return}
	ovs_places(pixels(c), y, cast([^]Text)raw_data(names), len(names), chosen, at)
}

place_at :: proc(tx: f32, count: int) -> int {
	if count <= 0 {return -1}
	return ovs_place_at(tx, count)
}

search :: proc(c: v.Canvas, x: f32, y: f32, w: f32, placeholder: string, text: string = "") {
	ovs_search(pixels(c), x, y, w, borrow(placeholder), borrow(text))
}

foot_edge :: proc(c: v.Canvas, top: f32, k: f32 = 1) {
	ovs_foot_edge(pixels(c), top, k)
}

foot_edge_between :: proc(c: v.Canvas, from_y: f32, to_y: f32, k: f32 = 1) {
	ovs_foot_edge_between(pixels(c), from_y, to_y, k)
}

head_edge :: proc(c: v.Canvas, top: f32, height: f32, k: f32 = 1) {
	ovs_head_edge(pixels(c), top, height, k)
}

head_edge_at :: proc(c: v.Canvas, reach: f32, k: f32 = 1) {
	ovs_head_edge_at(pixels(c), reach, k)
}

edges :: proc(offset: f32, maximum: f32) -> (head, foot: f32) {
	result := ovs_edges(offset, maximum)
	return result.head, result.foot
}

edge_share :: proc(curve: [][2]f32, u: f32) -> f32 {
	if len(curve) == 0 {return 0}
	return ovs_edge_share(raw_data(curve), len(curve), u)
}

fade_above :: proc(c: v.Canvas, y: f32, h: f32) {
	ovs_fade_above(pixels(c), y, h)
}

check :: proc(c: v.Canvas, cx: f32, cy: f32) {
	ovs_check(pixels(c), cx, cy)
}

round_key :: proc(c: v.Canvas, x: f32, y: f32, pressed: f32 = 0) {
	ovs_round_key(pixels(c), x, y, pressed)
}

round_key_over :: proc(c: v.Canvas, x: f32, y: f32, pressed: f32, over: f32) {
	ovs_round_key_over(pixels(c), x, y, pressed, over)
}

pressed_fill :: proc(rest: u32, pressed: u32, tone: f32) -> u32 {
	return ovs_pressed_fill(rest, pressed, tone)
}

picture_ink :: proc() -> u32 {
	return ovs_picture_ink()
}

at :: proc(value: f32) -> f32 {
	return ovs_at(value)
}

slider :: proc(c: v.Canvas, x: f32, y: f32, w: f32, share: f32, value: string, glyph: string = "", held: f32 = 0, stretch: f32 = 0) {
	ovs_slider(pixels(c), x, y, w, share, borrow(value), borrow(glyph), held, stretch)
}

slider_stretch :: proc(over: f32) -> f32 {
	return ovs_slider_stretch(over)
}

icon :: proc(c: v.Canvas, glyph: string, x: f32, y: f32, side: f32, ink: u32 = INK) {
	ovs_icon(pixels(c), borrow(glyph), x, y, side, ink)
}

width :: proc(text: string, role: Role = .Body) -> f32 {
	return ovs_width(borrow(text), role)
}

label :: proc(c: v.Canvas, text: string, x: f32, top: f32, role: Role = .Body, ink: u32 = INK) {
	ovs_label(pixels(c), borrow(text), x, top, role, ink)
}

text_style :: proc(role: Role = .Body) -> Style {
	return ovs_text_style(role)
}

foreign import bridge "system:studio_bridge"
@(default_calling_convention="c")
foreign bridge {
	@(private) ovs_ink_bounds :: proc(text: Text, role: Role) -> Bounds ---
	@(private) ovs_on :: proc() -> bool ---
	@(private) ovs_gap :: proc() -> f32 ---
	@(private) ovs_rect :: proc(x: f32, y: f32, w: f32, h: f32) -> Bounds ---
	@(private) ovs_page :: proc(data: [^]u32) ---
	@(private) ovs_tile :: proc(data: [^]u32, x: f32, y: f32, w: f32, h: f32, fill: u32) ---
	@(private) ovs_name :: proc(data: [^]u32, text: Text, top: f32) ---
	@(private) ovs_words :: proc(data: [^]u32, text: Text, x: f32, top: f32, w: f32, ink: u32) ---
	@(private) ovs_words_centred :: proc(data: [^]u32, text: Text, cx: f32, top: f32, ink: u32) ---
	@(private) ovs_figure :: proc(data: [^]u32, value: Text, unit: Text, top: f32) ---
	@(private) ovs_group :: proc(data: [^]u32, text: Text, top: f32, see_all: bool) ---
	@(private) ovs_row :: proc(data: [^]u32, y: f32, first: Text, second: Text, h: f32, second_ink: u32, trail: f32, pressed: f32) ---
	@(private) ovs_key :: proc(data: [^]u32, x: f32, y: f32, w: f32, word: Text, h: f32, dark: bool, pressed: f32, glyph: Text, mark: f32) ---
	@(private) ovs_places :: proc(data: [^]u32, y: f32, names: [^]Text, n: int, chosen: int, at: f32) ---
	@(private) ovs_place_at :: proc(tx: f32, count: int) -> int ---
	@(private) ovs_search :: proc(data: [^]u32, x: f32, y: f32, w: f32, placeholder: Text, text: Text) ---
	@(private) ovs_foot_edge :: proc(data: [^]u32, top: f32, k: f32) ---
	@(private) ovs_foot_edge_between :: proc(data: [^]u32, from_y: f32, to_y: f32, k: f32) ---
	@(private) ovs_head_edge :: proc(data: [^]u32, top: f32, height: f32, k: f32) ---
	@(private) ovs_head_edge_at :: proc(data: [^]u32, reach: f32, k: f32) ---
	@(private) ovs_edges :: proc(offset: f32, maximum: f32) -> Pair ---
	@(private) ovs_edge_share :: proc(curve: [^][2]f32, n: int, u: f32) -> f32 ---
	@(private) ovs_fade_above :: proc(data: [^]u32, y: f32, h: f32) ---
	@(private) ovs_check :: proc(data: [^]u32, cx: f32, cy: f32) ---
	@(private) ovs_round_key :: proc(data: [^]u32, x: f32, y: f32, pressed: f32) ---
	@(private) ovs_round_key_over :: proc(data: [^]u32, x: f32, y: f32, pressed: f32, over: f32) ---
	@(private) ovs_pressed_fill :: proc(rest: u32, pressed: u32, tone: f32) -> u32 ---
	@(private) ovs_picture_ink :: proc() -> u32 ---
	@(private) ovs_at :: proc(value: f32) -> f32 ---
	@(private) ovs_slider :: proc(data: [^]u32, x: f32, y: f32, w: f32, share: f32, value: Text, glyph: Text, held: f32, stretch: f32) ---
	@(private) ovs_slider_stretch :: proc(over: f32) -> f32 ---
	@(private) ovs_icon :: proc(data: [^]u32, glyph: Text, x: f32, y: f32, side: f32, ink: u32) ---
	@(private) ovs_width :: proc(text: Text, role: Role) -> f32 ---
	@(private) ovs_label :: proc(data: [^]u32, text: Text, x: f32, top: f32, role: Role, ink: u32) ---
	@(private) ovs_text_style :: proc(role: Role) -> Style ---
}
