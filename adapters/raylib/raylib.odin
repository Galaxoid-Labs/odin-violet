package violet_raylib
import v "../../violet"
import rl "vendor:raylib"

// Borrow the pixels. Do not resize, unload, or keep the image after closing its display.
image :: proc(c: v.Canvas) -> (rl.Image, bool) {
	if c.width != c.stride ||
	   c.width <= 0 ||
	   c.height <= 0 ||
	   len(c.pixels) < c.height * c.stride {return {}, false}
	return {raw_data(c.pixels), i32(c.width), i32(c.height), 1, .UNCOMPRESSED_R8G8B8A8}, true
}
// For use with raylib ImageDraw* on the BGRA display.
ink :: proc(rgb: u32) -> rl.Color {return {u8(rgb), u8(rgb >> 8), u8(rgb >> 16), 255}}
