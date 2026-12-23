package violet_sdl
import v "../../violet"
import gfx "../graphics"
import s "vendor:sdl3"
Mode :: gfx.Mode
Surface :: struct {
	surface:  ^s.Surface,
	backend:  rawptr,
	renderer: ^s.Renderer,
}
create :: proc(c: v.Canvas, mode: Mode = .Software) -> (Surface, bool) {
	if s.GetVersion() != s.VERSION {return {}, false}
	if c.width <= 0 ||
	   c.height <= 0 ||
	   c.width > c.stride ||
	   len(c.pixels) < c.stride * c.height {return {}, false}
	surface := s.CreateSurfaceFrom(
		i32(c.width),
		i32(c.height),
		.ARGB8888,
		raw_data(c.pixels),
		i32(c.stride * 4),
	)
	if surface == nil {return {}, false}
	r := s.CreateSoftwareRenderer(surface)
	if r == nil {s.DestroySurface(surface); return {}, false}
	backend := gfx.ov_renderer_new(r, i32(c.width), i32(c.height), mode)
	if backend == nil {s.DestroyRenderer(r); s.DestroySurface(surface); return {}, false}
	return {surface = surface, renderer = r, backend = backend}, true
}
destroy :: proc(ctx: ^Surface) {
	gfx.ov_renderer_free(ctx.backend)
	if ctx.renderer != nil {s.DestroyRenderer(ctx.renderer)}
	if ctx.surface != nil {s.DestroySurface(ctx.surface)}
	ctx^ = {}
}
present :: proc(ctx: Surface, d: ^v.Display) -> v.Error {
	rc := gfx.ov_renderer_flush(ctx.backend)
	if rc < 0 {return .EIO}
	if rc > 0 {return .NONE}
	return v.show(d)
}
path :: proc(ctx: Surface) -> Mode {return gfx.ov_renderer_path(ctx.backend)}
vertices :: proc(ctx: Surface) -> int {return int(gfx.ov_renderer_vertices(ctx.backend))}
