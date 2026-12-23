// Pull-to-refresh for native scrolling surfaces. All distances are in points.
// Pass monotonic elapsed durations from the same origin to every operation.
package studio

import v "../../violet"
import "core:math"
import "core:time"

Refresh_Phase :: enum {
	Idle,
	Pulling,
	Armed,
	Refreshing,
	Success,
	Failure,
	Settling,
}
Refresh_Options :: struct {
	threshold:                f32,
	hold, settle:             time.Duration,
	reduced_motion, disabled: bool,
}
Refresh_Control :: struct {
	options:  Refresh_Options,
	phase:    Refresh_Phase,
	progress: f32,
	since:    time.Duration,
}
Refresh_Style :: struct {
	spinner_only:                          bool,
	pull, release, busy, success, failure: string,
	background, ink, accent, fault:        u32,
	width:                                 f32,
}
Refresh_Action :: enum {
	None,
	Armed,
	Released,
}

refresh_threshold :: proc(r: ^Refresh_Control) -> f32 {
	return r.options.threshold > 0 ? r.options.threshold : 48
}
refresh_reset :: proc(r: ^Refresh_Control) {
	r^ = {
		options = r.options,
	}
}
// Interrupt an unfinished drag without discarding an in-flight operation.
refresh_cancel :: proc(r: ^Refresh_Control, now: time.Duration) {
	if r.phase == .Pulling || r.phase == .Armed {
		r.phase = .Settling
		r.since = now
	}
}
refresh_begin :: proc(r: ^Refresh_Control, now: time.Duration) -> bool {
	if r.options.disabled || r.phase == .Refreshing {return false}
	r.phase = .Refreshing
	r.since = now
	r.progress = 1
	return true
}
refresh_finish :: proc(r: ^Refresh_Control, now: time.Duration, success := true) {
	if r.phase != .Refreshing {return}
	r.phase = success ? .Success : .Failure
	r.since = now
}
// distance is the displayed overscroll beyond the leading edge, after resistance.
refresh_pull :: proc(
	r: ^Refresh_Control,
	distance: f32,
	released: bool,
	now: time.Duration,
) -> Refresh_Action {
	if r.options.disabled {refresh_cancel(r, now); return .None}
	if r.phase == .Refreshing {return .None}
	if !(distance > 0) {
		if r.phase == .Pulling || r.phase == .Armed {refresh_reset(r)}
		return .None
	}
	was_armed := r.phase == .Armed
	r.progress = min(1, distance / refresh_threshold(r))
	r.phase = r.progress >= 1 ? .Armed : .Pulling
	if released {
		if r.phase == .Armed && refresh_begin(r, now) {return .Released}
		refresh_cancel(r, now)
	} else if !was_armed && r.phase == .Armed {return .Armed}
	return .None
}
// Replaces collection_event. The control owns the refresh lifecycle.
// Ordinary taps, long presses and scrolling still belong to the collection.
refresh_collection :: proc(
	r: ^Refresh_Control,
	s: ^Collection,
	e: v.Event,
	now: time.Duration,
) -> (
	event: Collection_Event,
	action: Refresh_Action,
) {
	tracked := s.active
	previous := s.refresh_distance
	s.refresh_distance = 0
	event = collection_event(s, e)
	s.refresh_distance = previous
	if v.lifecycle(e) == .Focus_Lost {refresh_cancel(r, now); return}
	if e.kind == .Touch_Down {refresh_cancel(r, now)}
	if (e.kind == .Touch_Move && s.active || e.kind == .Touch_Up && tracked) &&
	   s.dragged &&
	   !s.held {
		action = refresh_pull(r, max(0, -scroll_shown(s.scroll)), e.kind == .Touch_Up, now)
		if action == .Released {event = {.Refresh, -1}}
	} else if e.kind == .Touch_Up {refresh_cancel(r, now)}
	return
}
// Returns the next requested frame delay, or -1 when input or completion is needed.
refresh_tick :: proc(r: ^Refresh_Control, now: time.Duration) -> time.Duration {
	elapsed := max(0, now - r.since)
	frame := 16 * time.Millisecond
	if r.phase == .Refreshing {return r.options.reduced_motion ? -1 : frame}
	if r.phase == .Success || r.phase == .Failure {
		hold := r.options.hold > 0 ? r.options.hold : 600 * time.Millisecond
		if elapsed < hold {return hold - elapsed}
		elapsed -= hold
		r.since = now - elapsed
		r.phase = .Settling
	}
	if r.phase == .Settling {
		settle := r.options.settle > 0 ? r.options.settle : 180 * time.Millisecond
		if r.options.reduced_motion || elapsed >= settle {refresh_reset(r); return -1}
		return min(frame, settle - elapsed)
	}
	return -1
}
refresh_draw :: proc(
	r: ^Refresh_Control,
	c: v.Canvas,
	cx, top: f32,
	now: time.Duration,
	style := Refresh_Style{},
) {
	if r.phase == .Idle {return}
	p := palette(false)
	if style.spinner_only {
		if r.phase != .Pulling && r.phase != .Armed && r.phase != .Refreshing {return}
		if r.progress < 0.05 {return}
		color := style.accent != 0 ? style.accent : r.phase == .Armed ? p.ink_1 : p.ink_2
		refresh_spinner(r, c, cx, top + 12, now, r.progress, color, p.line)
		return
	}
	ink := style.ink != 0 ? style.ink : p.ink_1
	bg := style.background != 0 ? style.background : p.key
	accent := style.accent != 0 ? style.accent : p.ink_1
	w := style.width > 0 ? max(68, style.width) : 178
	progress := r.progress
	if r.phase == .Settling {
		settle := r.options.settle > 0 ? r.options.settle : 180 * time.Millisecond
		t := clamp(f32(now - r.since) / f32(settle), 0, 1)
		progress *= 1 - t * t
	}
	if progress < 0.04 {return}
	y := top + 20 + (r.options.reduced_motion ? 0 : progress * 12)
	left := cx - w / 2
	x := left + 22
	word := style.pull != "" ? style.pull : "Pull to refresh"
	#partial switch r.phase {
	case .Armed:
		word = style.release != "" ? style.release : "Release to refresh"
	case .Refreshing:
		word = style.busy != "" ? style.busy : "Refreshing…"
	case .Success:
		word = style.success != "" ? style.success : "Updated"
	case .Failure:
		word = style.failure != "" ? style.failure : "Refresh failed"
		accent = style.fault != 0 ? style.fault : p.fault
	}
	if r.phase == .Settling {word = ""}
	if word == "" {
		w = 40 + 25 * progress
		left = cx - w / 2
		x = cx
	}
	round_rect(c, rect(left - 1, y - 21, w + 2, 42), 21, p.line)
	round_rect(c, rect(left, y - 20, w, 40), 20, bg)
	if word != "" {label_mid(c, .Label, word, left + 34, left + w - 6, y - 11, ink)}
	if r.phase == .Success {
		line(c, (x - 8) * 2, y * 2, (x - 2) * 2, (y + 6) * 2, 4, accent)
		line(c, (x - 2) * 2, (y + 6) * 2, (x + 8) * 2, (y - 6) * 2, 4, accent)
	} else if r.phase == .Failure {
		label_mid(c, .Heading, "!", x - 10, x + 10, y - 15, accent)
	} else {
		refresh_spinner(r, c, x, y, now, progress, accent, p.line)
	}
}

@(private)
refresh_spinner :: proc(
	r: ^Refresh_Control,
	c: v.Canvas,
	x, y: f32,
	now: time.Duration,
	progress: f32,
	accent, track: u32,
) {
	offset: f32
	if r.phase == .Refreshing && !r.options.reduced_motion {
		offset = f32((now - r.since) % time.Second) / f32(time.Second) * 2 * math.PI
	}
	for i in 0 ..< 12 {
		angle := offset + f32(i) * math.PI / 6 - math.PI / 2
		color := f32(i) < progress * 12 ? accent : track
		radius: f32 = 1.55
		if r.phase == .Refreshing {radius = 0.6 + f32(i) * 0.14}
		circle(c, (x + math.cos(angle) * 9) * 2, (y + math.sin(angle) * 9) * 2, radius * 2, color)
	}
}
