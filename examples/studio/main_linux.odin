package main
import v "../../violet"
import app "../../violet/app"
main :: proc() {
	app.run({
		mode = .On_Demand,
		event = proc(a: ^app.App, e: v.Event) {input(e)},
		draw = proc(a: ^app.App) {draw(a.display.canvas)},
	})
}
