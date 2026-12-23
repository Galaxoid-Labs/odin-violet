package main
import a "../../../adapters/sdl3"
import v "../../../violet"
import "core:fmt"
import s "vendor:sdl3"

shader_test :: proc(d: ^v.Display) -> bool {
	ctx, ok := a.create(d.canvas)
	if !ok {return false}
	defer a.destroy(&ctx)
	r := ctx.renderer
	sh := a.load_shader("prism.frag")
	if sh == 0 {return false}
	defer a.unload_shader(sh)
	if a.uniform(sh, "amount", 1, 2) ||
	   !a.uniform(sh, "amount", 1) ||
	   !a.uniform(sh, "tint", 1, 1, 1) {return false}
	fmt.println("ODCOMPAT PASS sdl3.uniform")
	target := s.CreateTexture(r, .ARGB8888, .TARGET, 32, 32)
	if target == nil {return false}
	defer s.DestroyTexture(target)
	if !s.SetRenderTarget(r, target) ||
	   !s.SetRenderDrawColor(r, 255, 0, 0, 255) ||
	   !s.RenderClear(r) {return false}
	if a.draw_shader(ctx, sh, {0, 0, 32, 32}, target) || !s.SetRenderTarget(r, nil) {return false}
	fmt.println("ODCOMPAT PASS sdl3.target")
	s.SetRenderDrawColor(r, 0, 0, 0, 255)
	s.RenderClear(r)
	if !a.draw_shader(ctx, sh, {0, 0, 32, 32}, target) ||
	   !a.uniform(sh, "phase", 3.14) ||
	   !a.draw_shader(ctx, sh, {64, 0, 32, 32}, target) ||
	   a.present(ctx, d) != .NONE {return false}
	row := 8 * d.stride + 8
	c := d.pixels[row]
	fmt.println("DRAW shader", c, d.pixels[row + 64])
	if c >> 16 != 0xff00 || ((c >> 8) & 255) + (c & 255) < 254 {return false}
	fmt.println("ODCOMPAT PASS sdl3.fragment")
	if c == d.pixels[row + 64] {return false}
	fmt.println("ODCOMPAT PASS sdl3.shader_phase")
	cut := a.load_shader("cut.frag")
	if cut == 0 {return false}
	defer a.unload_shader(cut)
	if !a.uniform(cut, "size", 100, 1600) ||
	   !a.draw_shader(ctx, cut, {0, 0, 100, 100}) ||
	   a.present(ctx, d) != .NONE {return false}
	if d.pixels[row] != c {return false}
	fmt.println("ODCOMPAT PASS sdl3.discard")
	if (d.pixels[40 * d.stride + 50] & 255) != 255 {return false}
	fmt.println("ODCOMPAT PASS sdl3.shader_branch")
	return true
}
