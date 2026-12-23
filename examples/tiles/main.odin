package main
import vs "../../adapters/sdl3"
import v "../../violet"
import app "../../violet/app"
import "core:fmt"
import sdl "vendor:sdl3"
surface: vs.Surface
prism: vs.Shader
scene: ^sdl.Texture
release :: proc() {
	if scene != nil {sdl.DestroyTexture(scene)}
	vs.unload_shader(prism)
	vs.destroy(&surface)
}
frame :: proc(a: ^app.App) {
	if score % 2 == 0 {draw(); return}
	if !sdl.SetRenderTarget(renderer, scene) {app.quit(a, .EIO); return}
	draw()
	if !sdl.SetRenderTarget(renderer, nil) ||
	   !vs.uniform(prism, "phase", f32(score)) ||
	   !vs.draw_shader(surface, prism, {0, 0, 720, 1600}, scene) {app.quit(a, .EIO)}
}
main :: proc() {
	app.run({
		mode = .On_Demand,
		init = proc(a: ^app.App) -> v.Error {
			s, ok := vs.create(a.display.canvas, .Validate)
			if !ok {return .EIO}
			surface, renderer, target = s, s.renderer, 4
			prism = vs.load_shader("prism.frag")
			scene = sdl.CreateTexture(renderer, .ARGB8888, .TARGET, 720, 1600)
			if scene == nil ||
			   !vs.uniform(prism, "amount", 0.9) ||
			   !vs.uniform(prism, "tint", 1, 1, 1) {
				release()
				return .EIO
			}
			return .NONE
		},
		draw = frame,
		present = proc(a: ^app.App) -> v.Error {err := vs.present(surface, &a.display)
			fmt.println("Tiles renderer", vs.path(surface), vs.vertices(surface))
			return err},
		event = proc(a: ^app.App, e: v.Event) {
			if e.kind == .Touch_Down {tap(int(e.x), int(e.y), int(e.timestamp_us))}
		},
		shutdown = proc(a: ^app.App) {release()},
	})
}
