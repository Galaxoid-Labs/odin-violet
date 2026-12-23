package violet_sdl
import v "../../violet"
import s "vendor:sdl3"
Surface :: struct {
	surface:  ^s.Surface,
	renderer: ^s.Renderer,
}
create :: proc(c: v.Canvas) -> (Surface, bool) {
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
	return {surface, r}, true
}
destroy :: proc(ctx: ^Surface) {
	if ctx.renderer != nil {s.DestroyRenderer(ctx.renderer)}
	if ctx.surface != nil {s.DestroySurface(ctx.surface)}
	ctx^ = {}
}
present :: proc(ctx: Surface, d: ^v.Display) -> v.Error {
	if !s.FlushRenderer(ctx.renderer) {return .EIO}
	return v.show(d)
}
