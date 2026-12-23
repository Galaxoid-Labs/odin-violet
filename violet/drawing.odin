package violet

rgb :: proc(r, g, b: u8) -> u32 {
	return 0xff000000 | u32(r) << 16 | u32(g) << 8 | u32(b)
}
clip :: proc(r: Rect, w, h: int) -> Rect {
	if w <= 0 || h <= 0 || r.w <= 0 || r.h <= 0 || r.x >= w || r.y >= h {return {}}
	x, y := max(0, r.x), max(0, r.y)
	rw := min(w - x, r.w + min(0, r.x))
	rh := min(h - y, r.h + min(0, r.y))
	if rw <= 0 || rh <= 0 {return {}}
	return {x, y, rw, rh}
}
contains :: proc(r: Rect, x, y: int) -> bool {
	return(
		r.w > 0 &&
		r.h > 0 &&
		x >= r.x &&
		y >= r.y &&
		uint(x) - uint(r.x) < uint(r.w) &&
		uint(y) - uint(r.y) < uint(r.h) \
	)
}
pressed :: proc(r: Rect, e: Event) -> bool {
	return e.kind == .Touch_Down && contains(r, int(e.x), int(e.y))
}
fill_rect :: proc(c: Canvas, r: Rect, color: u32) {
	a := clip(r, c.width, c.height)
	for y in a.y ..< a.y + a.h {
		start := y * c.stride + a.x
		for &pixel in c.pixels[start:start + a.w] {pixel = color}
	}
}
clear_screen :: proc(c: Canvas, color: u32) {fill_rect(c, {0, 0, c.width, c.height}, color)}
circle :: proc(c: Canvas, x, y, r: int, color: u32) {
	if r < 0 || r > 65535 {return}
	span := r
	for dy in 0 ..= r {
		for span * span + dy * dy > r * r {span -= 1}
		fill_rect(c, {x - span, y + dy, 2 * span + 1, 1}, color)
		if dy != 0 {fill_rect(c, {x - span, y - dy, 2 * span + 1, 1}, color)}
	}
}
