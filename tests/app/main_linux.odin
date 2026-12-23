package main
import v "../../violet"
import app "../../violet/app"
import jobs "../../violet/async"
import "core:fmt"
import "core:time"

passed, failed: int
check :: proc(name: string, ok: bool) {
	fmt.println("ODCOMPAT", ok ? "PASS" : "FAIL", name)
	if ok {passed += 1} else {failed += 1}
}
pauses, resumes, low, closes, events, ticks, draws: int
correct := true

wake :: proc(loop: ^jobs.Loop, ev: jobs.Event, data: rawptr) {
	a := cast(^app.App)data
	app.dispatch(a, {kind = .Lifecycle, value = 1})
	app.dispatch(a, {kind = .Lifecycle, value = 1})
}

setup :: proc(a: ^app.App) -> v.Error {
	if a.display.width != 720 {return .EINVAL}
	app.dispatch(a, {kind = .Lifecycle, value = 2})
	app.dispatch(a, {kind = .Lifecycle, value = 2})
	app.dispatch(a, {kind = .Lifecycle, value = 4})
	_, err := jobs.after(&a.loop, 25 * time.Millisecond, wake, a)
	return err
}

draw :: proc(a: ^app.App) {
	v.clear_screen(a.display.canvas, 0xff0e2441)
	draws += 1
	if a.clock.frame == 0 {correct = correct && a.clock.delta == 0 && !a.paused}
	if a.clock.frame == 1 {time.sleep(85 * time.Millisecond)}
	if a.clock.frame == 5 {
		check("app.fixed", ticks > 0 && ticks == int(a.clock.updates) && correct)
		check("app.clamp", a.clock.dropped > 0 && a.clock.alpha >= 0 && a.clock.alpha < 1)
		app.quit(a)
	}
}
idle :: proc(a: ^app.App) {
	if a.clock.frame == 0 {app.request_frame(a, 20 * time.Millisecond); return}
	check("app.on_demand", a.clock.delta >= 18 * time.Millisecond)
	app.dispatch(a, {kind = .Lifecycle, value = 3})
}
main :: proc() {
	fmt.println("ODCOMPAT BEGIN")
	animation_tests()
	debug_tests()
	gesture_tests()
	asset_tests()
	check("app.invalid", app.run({}) == .EINVAL)
	err := app.run({
		init = setup,
		draw = draw,
		fps = 50,
		fixed_step = 5 * time.Millisecond,
		max_steps = 2,
		max_delta = 50 * time.Millisecond,
		event = proc(a: ^app.App, e: v.Event) {events += 1},
		pause = proc(a: ^app.App) {pauses += 1},
		resume = proc(a: ^app.App) {resumes += 1},
		low_memory = proc(a: ^app.App) {low += 1},
		update = proc(
			a: ^app.App,
			dt: time.Duration,
		) {ticks += 1; correct = correct && dt == 5 * time.Millisecond},
		shutdown = proc(a: ^app.App) {closes += 1},
	})

	check("app.lifecycle", err == .NONE && events >= 5 && pauses == 1 && resumes == 1 && low == 1)
	check("app.shutdown", closes == 1 && draws == 6)
	err = app.run({draw = idle, mode = .On_Demand})
	check("app.reopen", err == .NONE)
	err = app.run({
		init = proc(a: ^app.App) -> v.Error {return .EINVAL},
		draw = idle,
		shutdown = proc(a: ^app.App) {closes += 1},
	})
	check("app.init_failure", err == .EINVAL && closes == 1)
	err = app.run({
		draw = proc(a: ^app.App) {},
		present = proc(a: ^app.App) -> v.Error {return .EIO},
		shutdown = proc(a: ^app.App) {closes += 1},
	})
	check("app.present_failure", err == .EIO && closes == 2)
	fmt.println("ODCOMPAT END", passed, failed)
}
