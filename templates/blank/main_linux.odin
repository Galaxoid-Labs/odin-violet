package main
import ui "../../adapters/studio"
import app "../../violet/app"

main :: proc() {
	app.run({mode = .On_Demand, draw = draw})
}

draw :: proc(a: ^app.App) {
	c := a.display.canvas
	ui.ground(c)
	// Add your first control here. The event loop presents this frame.
	ui.home_indicator(c)
}
