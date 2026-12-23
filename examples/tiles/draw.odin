package main
import sdl "vendor:sdl3"
renderer: ^sdl.Renderer
rect :: proc(x, y, w, h: int, c: u32) {
	r := sdl.FRect{f32(x), f32(y), f32(w), f32(h)}
	sdl.SetRenderDrawColor(renderer, u8(c >> 16), u8(c >> 8), u8(c), u8(c >> 24))
	sdl.RenderFillRect(renderer, &r)
}
circle :: proc(x, y, r: int, c: u32) {
	span := r
	for dy in 0 ..= r {
		for span * span + dy * dy > r * r {span -= 1}
		rect(x - span, y + dy, 2 * span + 1, 1, c)
		if dy > 0 {rect(x - span, y - dy, 2 * span + 1, 1, c)}
	}
}
