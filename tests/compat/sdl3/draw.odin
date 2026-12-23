package main
import a "../../../adapters/sdl3"
import v "../../../violet"
import "core:fmt"
import s "vendor:sdl3"
drawing :: proc(d: ^v.Display) -> bool {
	ctx, ok := a.create(d.canvas, .Validate)
	if !ok {return false}
	defer a.destroy(&ctx)
	r := ctx.renderer
	s.SetRenderDrawColor(r, 20, 40, 60, 255)
	s.RenderClear(r)
	rect := s.FRect{10, 20, 100, 80}
	s.SetRenderDrawColor(r, 255, 0, 0, 255)
	s.RenderFillRect(r, &rect)
	vs := [3]s.Vertex {
		{position = {200, 200}, color = {0, 1, 0, 1}},
		{position = {200, 300}, color = {0, 1, 0, 1}},
		{position = {300, 300}, color = {0, 1, 0, 1}},
	}
	if !s.RenderGeometry(r, nil, raw_data(vs[:]), 3, nil, 0) {return false}
	if a.present(ctx, d) != .NONE {return false}
	fmt.println("DRAW sdl", a.path(ctx), a.vertices(ctx))
	if a.path(ctx) != .Validate || a.vertices(ctx) != 9 {return false}
	fmt.println("ODCOMPAT PASS sdl3.encode")
	if d.pixels[40 * d.stride + 35] != 0xffff0000 ||
	   d.pixels[280 * d.stride + 220] != 0xff00ff00 {return false}
	fmt.println("ODCOMPAT PASS sdl3.geometry")
	t := s.CreateTexture(r, .ARGB8888, .STATIC, 2, 2)
	if t == nil {return false}
	defer s.DestroyTexture(t)
	pixels := [4]u32{0xff0088ff, 0xff0088ff, 0xff0088ff, 0xff0088ff}
	if !s.UpdateTexture(t, nil, &pixels, 8) ||
	   !s.RenderClear(r) ||
	   !s.RenderTexture(r, t, nil, &rect) {return false}
	if a.present(ctx, d) != .NONE ||
	   a.path(ctx) != .Software ||
	   d.pixels[40 * d.stride + 35] != 0xff0088ff {return false}
	fmt.println("ODCOMPAT PASS sdl3.texture")
	if !s.RenderFillRect(r, &rect) ||
	   a.present(ctx, d) != .NONE ||
	   a.path(ctx) != .Software {return false}
	fmt.println("ODCOMPAT PASS sdl3.partial")
	s.SetRenderDrawColor(r, 0, 0, 0, 255)
	s.RenderClear(r)
	s.SetRenderDrawBlendMode(r, s.BLENDMODE_BLEND)
	s.SetRenderDrawColor(r, 255, 0, 0, 128)
	s.RenderFillRect(r, &rect)
	if a.present(ctx, d) != .NONE || a.path(ctx) != .Validate {return false}
	red := (d.pixels[40 * d.stride + 35] >> 16) & 255
	if red < 126 || red > 129 {return false}
	fmt.println("ODCOMPAT PASS sdl3.blend")
	return true
}

device_fallback :: proc(d: ^v.Display) -> bool {
	ctx, ok := a.create(d.canvas, .Adreno)
	if !ok {return false}
	defer a.destroy(&ctx)
	s.SetRenderDrawColor(ctx.renderer, 0, 0, 0, 255)
	s.RenderClear(ctx.renderer)
	s.SetRenderDrawColor(ctx.renderer, 10, 20, 30, 255)
	rect := s.FRect{0, 0, 44, 44}
	s.RenderFillRect(ctx.renderer, &rect)
	if a.present(ctx, d) != .NONE ||
	   a.path(ctx) != .Software ||
	   d.pixels[20 * d.stride + 20] != 0xff0a141e {return false}
	fmt.println("ODCOMPAT PASS sdl3.no_device")
	return true
}
