package studio
import v "../../violet"
Mask :: distinct rawptr
Sprite :: distinct rawptr
Paper_Icon :: enum u32 {
	Ladybird,
	Agent,
	Music,
	Settings,
	Bitchat,
	Initial,
}

mask_create :: proc(width: int, height: int) -> Mask {
	assert(width > 0 && width <= 720)
	assert(height > 0 && height <= 1600)
	return ovf_mask_create(uint(width), uint(height))
}

mask_destroy :: proc(mask: Mask) {
	assert(mask != nil)
	ovf_mask_destroy(mask)
}

mask_icon :: proc(icon: Paper_Icon, title := "") -> Mask {
	return ovf_mask_icon(icon, borrow(title))
}

mask_circle :: proc(mask: Mask, cx: f32, cy: f32, radius: f32, cut := false) {
	assert(mask != nil)
	ovf_mask_circle(mask, cx, cy, radius, cut)
}

mask_box :: proc(
	mask: Mask,
	cx: f32,
	cy: f32,
	half_w: f32,
	half_h: f32,
	radius: f32,
	cut := false,
) {
	assert(mask != nil)
	ovf_mask_box(mask, cx, cy, half_w, half_h, radius, cut)
}

mask_segment :: proc(mask: Mask, x0: f32, y0: f32, x1: f32, y1: f32, width: f32, cut := false) {
	assert(mask != nil)
	ovf_mask_segment(mask, x0, y0, x1, y1, width, cut)
}

mask_ellipse :: proc(mask: Mask, cx: f32, cy: f32, rx: f32, ry: f32, angle: f32, cut := false) {
	assert(mask != nil)
	ovf_mask_ellipse(mask, cx, cy, rx, ry, angle, cut)
}

mask_text :: proc(mask: Mask, text: string, x: i32, y: i32, size: f32, bold: bool, cut := false) {
	assert(mask != nil)
	ovf_mask_text(mask, borrow(text), x, y, size, bold, cut)
}

mask_emboss :: proc(mask: Mask, tone: u32, depth: f32) -> Sprite {
	assert(mask != nil)
	return ovf_mask_emboss(mask, tone, depth)
}

sprite_destroy :: proc(sprite: Sprite) {
	assert(sprite != nil)
	ovf_sprite_destroy(sprite)
}

sprite_draw :: proc(sprite: Sprite, c: v.Canvas, x: i32, y: i32, centered := false) {
	assert(sprite != nil)
	ovf_sprite_draw(sprite, pixels(c), x, y, centered)
}

gradient :: proc(c: v.Canvas, frame: v.Rect, top: u32, bottom: u32) {
	ovf_gradient(pixels(c), bounds_of(frame), top, bottom)
}

round_rect :: proc(c: v.Canvas, frame: v.Rect, radius: f32, color: u32, alpha: f32 = 1) {
	ovf_round_rect(pixels(c), bounds_of(frame), radius, color, alpha)
}

circle :: proc(c: v.Canvas, cx: f32, cy: f32, radius: f32, color: u32) {
	ovf_circle(pixels(c), cx, cy, radius, color)
}

arc :: proc(
	c: v.Canvas,
	cx: f32,
	cy: f32,
	radius: f32,
	width: f32,
	start: f32,
	end: f32,
	color: u32,
) {
	ovf_arc(pixels(c), cx, cy, radius, width, start, end, color)
}

line :: proc(c: v.Canvas, x0: f32, y0: f32, x1: f32, y1: f32, width: f32, color: u32) {
	ovf_line(pixels(c), x0, y0, x1, y1, width, color)
}

triangle :: proc(c: v.Canvas, x0: f32, y0: f32, x1: f32, y1: f32, x2: f32, y2: f32, color: u32) {
	ovf_triangle(pixels(c), x0, y0, x1, y1, x2, y2, color)
}

luminance :: proc(color: u32) -> f64 {
	return ovf_luminance(color)
}

contrast :: proc(a: u32, b: u32) -> f64 {
	return ovf_contrast(a, b)
}

print_on :: proc(bg: u32, wish: u32, need: f64) -> u32 {
	return ovf_print_on(bg, wish, need)
}

window_amount :: proc(scroll: f32) -> f32 {
	return ovf_window_amount(scroll)
}

key_down :: proc(tone: Tone, square: bool) {
	ovf_key_down(tone, square)
}

haptic_rank :: proc(kind: string) -> u8 {
	return ovf_haptic_rank(borrow(kind))
}

foreign import paper_bridge "system:studio_bridge"
@(default_calling_convention = "c")
foreign paper_bridge {
	@(private)
	ovf_mask_create :: proc(width: uint, height: uint) -> Mask ---
	@(private)
	ovf_mask_destroy :: proc(mask: Mask) ---
	@(private)
	ovf_mask_icon :: proc(icon: Paper_Icon, title: Text) -> Mask ---
	@(private)
	ovf_mask_circle :: proc(mask: Mask, cx: f32, cy: f32, radius: f32, cut: bool) ---
	@(private)
	ovf_mask_box :: proc(mask: Mask, cx: f32, cy: f32, half_w: f32, half_h: f32, radius: f32, cut: bool) ---
	@(private)
	ovf_mask_segment :: proc(mask: Mask, x0: f32, y0: f32, x1: f32, y1: f32, width: f32, cut: bool) ---
	@(private)
	ovf_mask_ellipse :: proc(mask: Mask, cx: f32, cy: f32, rx: f32, ry: f32, angle: f32, cut: bool) ---
	@(private)
	ovf_mask_text :: proc(mask: Mask, text: Text, x: i32, y: i32, size: f32, bold: bool, cut: bool) ---
	@(private)
	ovf_mask_emboss :: proc(mask: Mask, tone: u32, depth: f32) -> Sprite ---
	@(private)
	ovf_sprite_destroy :: proc(sprite: Sprite) ---
	@(private)
	ovf_sprite_draw :: proc(sprite: Sprite, c: [^]u32, x: i32, y: i32, centered: bool) ---
	@(private)
	ovf_gradient :: proc(c: [^]u32, frame: Bounds, top: u32, bottom: u32) ---
	@(private)
	ovf_round_rect :: proc(c: [^]u32, frame: Bounds, radius: f32, color: u32, alpha: f32) ---
	@(private)
	ovf_circle :: proc(c: [^]u32, cx: f32, cy: f32, radius: f32, color: u32) ---
	@(private)
	ovf_arc :: proc(c: [^]u32, cx: f32, cy: f32, radius: f32, width: f32, start: f32, end: f32, color: u32) ---
	@(private)
	ovf_line :: proc(c: [^]u32, x0: f32, y0: f32, x1: f32, y1: f32, width: f32, color: u32) ---
	@(private)
	ovf_triangle :: proc(c: [^]u32, x0: f32, y0: f32, x1: f32, y1: f32, x2: f32, y2: f32, color: u32) ---
	@(private)
	ovf_luminance :: proc(color: u32) -> f64 ---
	@(private)
	ovf_contrast :: proc(a: u32, b: u32) -> f64 ---
	@(private)
	ovf_print_on :: proc(bg: u32, wish: u32, need: f64) -> u32 ---
	@(private)
	ovf_window_amount :: proc(scroll: f32) -> f32 ---
	@(private)
	ovf_key_down :: proc(tone: Tone, square: bool) ---
	@(private)
	ovf_haptic_rank :: proc(kind: Text) -> u8 ---
}
