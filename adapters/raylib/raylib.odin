package violet_raylib
import v "../../violet"
import gfx "../graphics"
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

Mode :: gfx.Mode
@(private)
backend: rawptr
foreign import bridge "system:violet_graphics"
@(default_calling_convention = "c")
foreign bridge {
	ov_ray_open :: proc(pixels: rawptr, w, h, pitch: i32, mode: Mode) -> rawptr ---
	ov_ray_flush :: proc() -> i32 ---
	ov_ray_close :: proc() ---
}
init :: proc(c: v.Canvas, mode: Mode = .Software) -> bool {
	if backend != nil ||
	   c.width <= 0 ||
	   c.height <= 0 ||
	   c.stride < c.width ||
	   c.stride > int(max(i32)) / 4 ||
	   c.height > len(c.pixels) / c.stride {return false}
	backend = ov_ray_open(raw_data(c.pixels), i32(c.width), i32(c.height), i32(c.stride * 4), mode)
	return backend != nil
}
shutdown :: proc() {ov_ray_close(); backend = nil}
present :: proc(d: ^v.Display) -> v.Error {
	if backend == nil {return .EINVAL}
	rc := ov_ray_flush()
	if rc < 0 {return .EIO}
	if rc > 0 {return .NONE}
	return v.show(d)
}
path :: proc() -> Mode {return gfx.ov_renderer_path(backend)}
vertices :: proc() -> int {return int(gfx.ov_renderer_vertices(backend))}
