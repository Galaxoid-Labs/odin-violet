// Allocation-free single pointer, slot multitouch and virtual controls.
package gesture

import v ".."
import "core:math"
import "core:time"

Point :: [2]f32
Mode :: enum {
	Touch,
	Slots,
}
Kind :: enum {
	Tap,
	Double_Tap,
	Long_Press,
	Drag_Start,
	Drag,
	Drag_End,
	Swipe,
	Transform_Start,
	Transform,
	Transform_End,
	Cancel,
}
Direction :: enum {
	None,
	Left,
	Right,
	Up,
	Down,
}
Event :: struct {
	kind:                              Kind,
	position, origin, delta, velocity: Point,
	direction:                         Direction,
	scale, rotation:                   f32,
	duration:                          time.Duration,
}
Batch :: struct {
	events: [4]Event,
	count:  int,
}
Settings :: struct {
	slop, double_radius, swipe_distance, swipe_speed: f32,
	hold, double_delay, tap_limit:                    time.Duration,
}
DEFAULT :: Settings {
	16,
	60,
	90,
	480,
	500 * time.Millisecond,
	320 * time.Millisecond,
	320 * time.Millisecond,
}
Recognizer :: struct {
	mode:                                       Mode,
	settings:                                   Settings,
	contacts:                                   v.Touches,
	active:                                     int,
	first, last, previous_tap, span:            Point,
	started, moved, tapped:                     time.Duration,
	held, dragging, paired, suppress, have_tap: bool,
}

@(private)
distance :: proc(p: Point) -> f32 {return math.sqrt(p.x * p.x + p.y * p.y)}

@(private)
emit :: proc(b: ^Batch, event: Event) {
	b.events[b.count] = event
	b.count += 1
}

@(private)
config :: proc(g: ^Recognizer) -> Settings {
	return g.settings == Settings{} ? DEFAULT : g.settings
}

reset :: proc(g: ^Recognizer) {g^ = {
		mode     = g.mode,
		settings = g.settings,
	}}

@(private)
pointer :: proc(mode: Mode, e: v.Event) -> (id: int, kind: v.Event_Kind, pos: Point, valid: bool) {
	pos = {f32(e.x), f32(e.y)}
	if mode == .Touch {
		return 0,
			e.kind,
			pos,
			e.kind == .Touch_Down || e.kind == .Touch_Move || e.kind == .Touch_Up
	}
	if e.code >= 16 {return}
	id = int(e.code)
	#partial switch e.kind {
	case .Slot_Down:
		kind = .Touch_Down
	case .Slot_Move:
		kind = .Touch_Move
	case .Slot_Up:
		kind = .Touch_Up
	case:
		return
	}
	valid = true
	return
}

// Use the same monotonic time base here and in feed, including synthetic events.
tick :: proc(g: ^Recognizer, now: time.Duration) -> (b: Batch) {
	if g.active == 1 &&
	   !g.suppress &&
	   !g.dragging &&
	   !g.held &&
	   now - g.started >= config(g).hold {
		g.held = true
		g.have_tap = false
		emit(
			&b,
			{kind = .Long_Press, position = g.last, origin = g.first, duration = now - g.started},
		)
	}
	return
}

@(private)
pair :: proc(g: ^Recognizer) -> (Point, Point) {
	var_first: Point
	found := false
	for p in g.contacts {
		if !p.active {continue}
		pos := Point{f32(p.x), f32(p.y)}
		if found {return (var_first + pos) * 0.5, pos - var_first}
		var_first, found = pos, true
	}
	return {}, {}
}

feed :: proc(g: ^Recognizer, e: v.Event, now: time.Duration) -> (b: Batch) {
	if v.lifecycle(e) == .Focus_Lost || v.lifecycle(e) == .Quit {
		if g.active > 0 {emit(&b, {kind = .Cancel, position = g.last})}
		reset(g)
		return
	}
	id, kind, pos, ok := pointer(g.mode, e)
	if !ok {return}
	p := &g.contacts[id]
	cfg := config(g)
	if kind == .Touch_Down {
		if p.active {return}
		p^ = {true, e.x, e.y}
		g.active += 1
		if g.active == 1 {
			g.first, g.last = pos, pos
			g.started, g.moved = now, now
			g.held, g.dragging, g.suppress = false, false, false
		} else {
			g.have_tap, g.suppress = false, true
			if g.active == 2 {
				if g.dragging || g.held {emit(&b, {kind = .Cancel, position = g.last})}
				g.first, g.span = pair(g)
				g.last, g.paired = g.first, true
				emit(
					&b,
					{kind = .Transform_Start, position = g.first, origin = g.first, scale = 1},
				)
			} else if g.paired {
				emit(&b, {kind = .Cancel, position = g.last})
				g.paired = false
			}
		}
		return
	}
	if !p.active {return}
	p.x, p.y = e.x, e.y
	up := kind == .Touch_Up
	defer {if up {p.active = false; g.active -= 1}}
	if g.paired {
		center, span := pair(g)
		if distance(g.span) < 1 {g.span = span}
		scale := distance(span) / max(1, distance(g.span))
		angle := math.atan2(
			g.span.x * span.y - g.span.y * span.x,
			g.span.x * span.x + g.span.y * span.y,
		)
		emit(
			&b,
			{
				kind = up ? .Transform_End : .Transform,
				position = center,
				origin = g.first,
				delta = center - g.last,
				scale = scale,
				rotation = angle,
			},
		)
		g.last, g.paired = center, !up
		return
	}
	if g.suppress {return}
	travel := pos - g.first
	age := max(time.Duration(0), now - g.started)
	ev := Event {
		origin   = g.first,
		position = pos,
		delta    = pos - g.last,
		duration = age,
	}
	if now > g.moved {ev.velocity = ev.delta * (f32(time.Second) / f32(now - g.moved))}
	g.last, g.moved = pos, now
	if !g.dragging && distance(travel) > cfg.slop {
		g.dragging, g.have_tap = true, false
		ev.kind = .Drag_Start
		emit(&b, ev)
	}
	if g.dragging {
		ev.kind = up ? .Drag_End : .Drag
		emit(&b, ev)
		if up && distance(travel) >= cfg.swipe_distance && age > 0 {
			ev.velocity = travel * (f32(time.Second) / f32(age))
			if distance(ev.velocity) >= cfg.swipe_speed {
				ev.kind = .Swipe
				if abs(travel.x) >=
				   abs(
					   travel.y,
				   ) {ev.direction = travel.x > 0 ? .Right : .Left} else {ev.direction = travel.y > 0 ? .Down : .Up}
				emit(&b, ev)
			}
		}
	} else if !g.held {
		if age >= cfg.hold {return tick(g, now)}
		if up && age <= cfg.tap_limit {
			double :=
				g.have_tap &&
				now >= g.tapped &&
				now - g.tapped <= cfg.double_delay &&
				distance(pos - g.previous_tap) <= cfg.double_radius
			ev.kind = double ? .Double_Tap : .Tap
			g.tapped, g.previous_tap, g.have_tap = now, pos, !double
			emit(&b, ev)
		}
	}
	return
}

Stick :: struct {
	center:            Point,
	radius, dead_zone: f32,
	active:            bool,
	slot:              int,
	axis:              Point,
}

// A captured finger continues to control the stick outside its radius.
stick_event :: proc(s: ^Stick, e: v.Event, mode: Mode = .Touch) -> bool {
	if v.lifecycle(e) == .Focus_Lost || v.lifecycle(e) == .Quit {
		s.active, s.axis = false, {}
		return false
	}
	id, kind, p, ok := pointer(mode, e)
	if !ok || s.radius <= 0 {return false}
	offset := p - s.center
	d := distance(offset)
	if kind == .Touch_Down && !s.active && d <= s.radius {s.slot, s.active = id, true}
	if !s.active || id != s.slot {return false}
	dead := clamp(s.dead_zone, 0, 0.99)
	if kind == .Touch_Up {s.active = false}
	s.axis = {}
	if s.active && d / s.radius > dead {
		s.axis = offset * (min(1, (d / s.radius - dead) / (1 - dead)) / d)
	}
	return true
}

Button :: struct {
	bounds:         v.Rect,
	captured, held: bool,
	slot:           int,
}
button_event :: proc(b: ^Button, e: v.Event, mode: Mode = .Touch) -> (pressed, released: bool) {
	if v.lifecycle(e) == .Focus_Lost || v.lifecycle(e) == .Quit {
		released = b.held
		b.held, b.captured = false, false
		return
	}
	id, kind, pos, ok := pointer(mode, e)
	if !ok {return}
	inside := v.contains(b.bounds, int(pos.x), int(pos.y))
	if kind == .Touch_Down && !b.captured && inside {b.slot, b.captured = id, true}
	if !b.captured || b.slot != id {return}
	old := b.held
	if kind == .Touch_Up {b.captured = false}
	b.held = inside && b.captured
	return b.held && !old, old && !b.held
}
