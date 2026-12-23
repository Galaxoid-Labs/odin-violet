package main

import ui "../../adapters/studio"
import v "../../violet"
import app "../../violet/app"
import s "../../violet/sensors"
import "core:fmt"
import "core:math"
import "core:time"

motion: s.Motion
sample: s.Sample
transport: v.Error
sim, dragging, zeroed: bool
target := s.Vector{0, 0, 1}
seq: u32
shakes, pulse: int
tabs, zero, shake, reset: v.Button
origin: time.Tick
next_read: time.Duration

main :: proc() {
	tabs.bounds = ui.rect(12, 98, 336, 46)
	zero.bounds = ui.rect(12, 570, 162, 58)
	reset.bounds = ui.rect(186, 570, 162, 58)
	shake.bounds = ui.rect(12, 640, 336, 58)
	origin = time.tick_now()
	probe()
	sim = sample.status != .Ready
	app.run({
		fps = 25,
		event = input,
		draw = draw,
		resume = proc(
			a: ^app.App,
		) {s.reset(&motion, true); next_read = 0; dragging = false; pulse = 0},
	})
}
probe :: proc() {
	sample, transport = s.read()
}
clear :: proc() {
	s.reset(&motion)
	target = {0, 0, 1}
	dragging, zeroed = false, false
	shakes, pulse = 0, 0
	next_read = 0
}
input :: proc(a: ^app.App, e: v.Event) {
	if v.button_event(&tabs, e) {sim = e.x >= 360; clear()}
	if v.button_event(&reset, e) {clear()}
	if v.button_event(&zero, e) &&
	   !s.stale(&motion, time.tick_since(origin)) {zeroed = s.calibrate(&motion)}
	if !sim {return}
	if v.button_event(&shake, e) {pulse = 2}
	x, y := (f64(e.x) / 2 - 180) / 106, (f64(e.y) / 2 - 305) / 106
	r := math.sqrt(x * x + y * y)
	if e.kind == .Touch_Down {dragging = r <= 1.1}
	if dragging && (e.kind == .Touch_Down || e.kind == .Touch_Move) {
		target = {-x / max(1, r), y / max(1, r), math.sqrt(max(0, 1 - r * r))}
	}
	if e.kind == .Touch_Up {dragging = false}
}
draw :: proc(a: ^app.App) {
	now := time.tick_since(origin)
	events: s.Events
	if sim {
		g := target
		if pulse > 0 {g.x += pulse == 2 ? 3.0 : -3.0; pulse -= 1}
		seq += 1
		events = s.feed(&motion, g, seq, now)
	} else if now >= next_read {
		probe()
		events = s.update(&motion, sample, now)
		next_read = now + (sample.status == .Ready ? 40 : 500) * time.Millisecond
	}
	if events.shake {shakes += 1}
	c := a.display.canvas
	ui.ground(c)
	ui.title(c, "Motion Lab", false)
	ui.segmented(c, 12, 98, 336, {"Device", "Simulate"}, sim ? 1 : 0)
	p := ui.palette(false)
	buf: [128]byte
	status := fmt.bprintf(buf[:], "Sensor  •  %v", sample.status)
	if transport != .NONE {status = fmt.bprintf(buf[:], "Sensor  •  %v", transport)}
	if sim {status = sample.status == .Offline ? "Sensor offline  •  Drag to tilt" : "Simulation  •  Drag to tilt"}
	live := !s.stale(&motion, now)
	if !sim && !live && sample.status == .Ready {status = "Waiting for a fresh sample"}
	ui.one_line(c, .Label, status, 18, 156, 324, p.ink_1)
	ui.circle(c, 360, 610, 218, p.ink_3)
	ui.circle(c, 360, 610, 214, p.key)
	ui.line(c, 152, 610, 568, 610, 2, p.ink_3)
	ui.line(c, 360, 402, 360, 818, 2, p.ink_3)
	ui.circle(c, 360, 610, 44, p.ink_3)
	ui.circle(c, 360, 610, 40, p.key)
	if live {
		stick := s.steering(&motion)
		ui.circle(c, 360 + 182 * f32(stick.x), 610 + 182 * f32(stick.y), 30, p.strong)
		names := [?]string {
			"Between positions",
			"Portrait",
			"Inverted",
			"Left edge down",
			"Right edge down",
			"Face up",
			"Face down",
		}
		ui.one_line(c, .Heading, names[int(motion.orientation)], 18, 427, 324, p.ink_1)
		g := motion.gravity
		ui.one_line(
			c,
			.Label,
			fmt.bprintf(buf[:], "X %.2f   Y %.2f   Z %.2f g", g.x, g.y, g.z),
			18,
			464,
			324,
			p.ink_1,
		)
		angles, _ := s.tilt(g)
		ui.one_line(
			c,
			.Label,
			fmt.bprintf(buf[:], "Tilt %.0f° / %.0f°", angles.x, angles.y),
			18,
			494,
			324,
			p.ink_1,
		)
	} else {
		ui.one_line(c, .Heading, "No fresh reading", 18, 434, 324, p.ink_1)
		ui.one_line(c, .Label, "Choose Simulate to try the controls.", 18, 480, 324, p.ink_1)
	}
	ui.one_line(c, .Label, fmt.bprintf(buf[:], "Shakes  %d", shakes), 18, 526, 324, p.ink_1)
	ui.action_key(c, 12, 570, 162, 58, zeroed ? "Centered" : "Center", "", .Key, zero.held)
	ui.action_key(c, 186, 570, 162, 58, "Reset", "", .Key, reset.held)
	if sim {ui.action_key(c, 12, 640, 336, 58, "Simulate shake", "", .Strong, shake.held)} else {ui.one_line(c, .Label, "Tilt or shake the phone", 18, 653, 324, p.ink_1)}
	ui.home_indicator(c)
}
