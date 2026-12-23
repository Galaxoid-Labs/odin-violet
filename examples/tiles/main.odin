package main
import vs "../../adapters/sdl3"
import v "../../violet"
import app "../../violet/app"
surface: vs.Surface
main :: proc() {
	app.run({
		mode = .On_Demand,
		init = proc(a: ^app.App) -> v.Error {
			s, ok := vs.create(a.display.canvas)
			if !ok {return .EIO}
			surface, renderer, target = s, s.renderer, 4
			return .NONE
		},
		draw = proc(a: ^app.App) {draw()},
		present = proc(a: ^app.App) -> v.Error {return vs.present(surface, &a.display)},
		event = proc(a: ^app.App, e: v.Event) {
			if e.kind == .Touch_Down {tap(int(e.x), int(e.y), int(e.timestamp_us))}
		},
		shutdown = proc(a: ^app.App) {vs.destroy(&surface)},
	})
}
