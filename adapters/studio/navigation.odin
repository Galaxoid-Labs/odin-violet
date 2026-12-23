package studio

import v "../../violet"
import "base:runtime"
import "core:time"

@(private)
Nav_Allocator :: runtime.Allocator
Transition :: enum u32 {
	Slide,
	Rise,
	Fade,
	Instant,
	Wipe,
	Zoom,
	Drop,
}
Presentation :: enum {
	Page,
	Sheet,
	Dialog,
	Overlay,
	Popover,
}
Destination :: struct($T: typeid) {
	route:      T,
	kind:       Presentation,
	transition: Transition,
	bounds:     Frame,
	locked:     bool,
	duration:   time.Duration,
}
Navigation :: struct($T: typeid) {
	stack:                      [32]Destination(T),
	depth:                      int,
	reduce_motion:              bool,
	disable_back_gesture:       bool,
	progress:                   f32,
	// Private transition state. One owner, never copy after initialization.
	movement:                   Glide,
	trail:                      Tracker,
	scratch:                    []u32,
	allocator:                  Nav_Allocator,
	closing_to:                 int,
	replacing:                  bool,
	pending, dragging, outside: bool,
	start_x, start_y:           f32,
	shown_at:                   time.Tick,
}
nav_init :: proc(n: ^Navigation($T), root: T, allocator := context.allocator) {
	assert(n.depth == 0)
	n.allocator = allocator
	n.movement = glide_create(1)
	n.trail = tracker_create()
	n.depth = 1
	n.stack[0] = {
		route  = root,
		bounds = {0, 0, WIDTH, HEIGHT},
	}
	n.progress = 1
}
nav_destroy :: proc(n: ^Navigation($T)) {
	if n.depth == 0 {return}
	if len(n.scratch) > 0 {delete(n.scratch, n.allocator)}
	glide_destroy(n.movement)
	tracker_destroy(n.trail)
	n^ = {}
}
nav_top :: proc(n: ^Navigation($T)) -> Destination(T) {
	assert(n.depth > 0)
	return n.stack[n.depth - 1]
}
current :: proc(n: ^Navigation($T)) -> T {return nav_top(n).route}
nav_moving :: proc(n: ^Navigation($T)) -> bool {return n.dragging || glide_moving(n.movement)}
nav_finish :: proc(n: ^Navigation($T)) {
	if n.closing_to > 0 {
		for i in n.closing_to ..< n.depth {n.stack[i] = {}}
		n.depth = n.closing_to
	} else if n.replacing {
		n.stack[n.depth - 2] = nav_top(n)
		n.depth -= 1
		n.stack[n.depth] = {}
	}
	n.closing_to = 0
	n.replacing = false
	n.pending, n.dragging, n.outside = false, false, false
	n.progress = 1
	glide_set(n.movement, 1)
	n.shown_at = time.tick_now()
}
@(private)
nav_open :: proc(n: ^Navigation($T), d: Destination(T), replacing := false) -> bool {
	if n.depth >= len(n.stack) || nav_moving(n) || n.pending || n.outside {return false}
	if d.kind == .Page && nav_top(n).kind != .Page {return false}
	n.stack[n.depth] = d
	n.depth += 1
	n.replacing = replacing
	if n.reduce_motion || d.transition == .Instant {nav_finish(n)} else {
		n.progress = 0
		glide_set(n.movement, 0)
		glide_to(n.movement, 1, true, 0)
	}
	return true
}
push :: proc(n: ^Navigation($T), route: T, transition: Transition = .Slide) -> bool {
	return nav_open(
		n,
		Destination(T){route = route, transition = transition, bounds = {0, 0, WIDTH, HEIGHT}},
	)
}
replace_page :: proc(n: ^Navigation($T), route: T, transition: Transition = .Fade) -> bool {
	return nav_open(
		n,
		Destination(T){route = route, transition = transition, bounds = {0, 0, WIDTH, HEIGHT}},
		true,
	)
}
@(private)
nav_close :: proc(n: ^Navigation($T), depth: int, animated: bool) -> bool {
	if depth < 1 || depth >= n.depth || nav_moving(n) || n.pending || n.outside {return false}
	n.closing_to = depth
	if !animated ||
	   n.reduce_motion ||
	   nav_top(n).transition == .Instant {nav_finish(n)} else {glide_to(n.movement, 0, false, 0)}
	return true
}
pop :: proc(n: ^Navigation($T), animated := true) -> bool {
	return nav_top(n).kind == .Page && nav_close(n, n.depth - 1, animated)
}
pop_to_root :: proc(n: ^Navigation($T), animated := true) -> bool {
	return nav_top(n).kind == .Page && nav_close(n, 1, animated)
}
pop_to :: proc(n: ^Navigation($T), route: T, animated := true) -> bool {
	if nav_top(n).kind != .Page {return false}
	for i := n.depth - 2;
	    i >= 0;
	    i -= 1 {if n.stack[i].route == route {return nav_close(n, i + 1, animated)}}
	return false
}
present :: proc(
	n: ^Navigation($T),
	route: T,
	kind: Presentation = .Sheet,
	height: f32 = 320,
	locked := false,
	duration: time.Duration = 0,
	animated := true,
) -> bool {
	if kind == .Page ||
	   kind == .Popover ||
	   !(height >= 64 && height <= 700) ||
	   duration < 0 {return false}
	frame := Frame{12, HEIGHT - height - 20, 336, height}
	if kind == .Dialog {frame = {22, (HEIGHT - height) / 2, 316, height}}
	if kind == .Overlay {frame.y = 48}
	return nav_open(
		n,
		Destination(T) {
			route = route,
			kind = kind,
			bounds = frame,
			locked = locked,
			duration = duration,
			transition = animated ? .Rise : .Instant,
		},
	)
}
// Anchor a menu below a control, flipping above when the lower edge is crowded.
popover :: proc(
	n: ^Navigation($T),
	route: T,
	anchor: Frame,
	width, height: f32,
	locked := false,
	animated := true,
) -> bool {
	if !(width >= 64 && width <= 336 && height >= 44 && height <= 700) {return false}
	x := clamp(anchor.x + (anchor.w - width) / 2, 12, WIDTH - width - 12)
	y := anchor.y + anchor.h + 8
	if y + height > HEIGHT - 32 {y = anchor.y - height - 8}
	y = clamp(y, 44, HEIGHT - height - 32)
	return nav_open(
		n,
		Destination(T) {
			route = route,
			kind = .Popover,
			bounds = {x, y, width, height},
			locked = locked,
			transition = animated ? .Fade : .Instant,
		},
	)
}
dismiss :: proc(n: ^Navigation($T), animated := true) -> bool {
	return nav_top(n).kind != .Page && nav_close(n, n.depth - 1, animated)
}
dismiss_all :: proc(n: ^Navigation($T), animated := true) -> bool {
	depth := n.depth
	for depth > 1 && n.stack[depth - 1].kind != .Page {depth -= 1}
	return nav_close(n, depth, animated)
}
navigate_back :: proc(n: ^Navigation($T), animated := true) -> bool {
	if nav_top(n).kind == .Page {return pop(n, animated)}
	return !nav_top(n).locked && dismiss(n, animated)
}
// Finish a committed transition or cancel an uncommitted gesture on focus loss.
nav_cancel :: proc(n: ^Navigation($T)) {
	nav_finish(n)
	tracker_clear(n.trail)
}
nav_event :: proc(n: ^Navigation($T), e: v.Event) -> bool {
	if v.lifecycle(e) == .Focus_Lost {nav_cancel(n); return false}
	if e.kind != .Touch_Down && e.kind != .Touch_Move && e.kind != .Touch_Up {return false}
	if glide_moving(n.movement) {return true}
	d := nav_top(n)
	x, y := f32(e.x) / SCALE, f32(e.y) / SCALE
	t := scroll_stamp(e.timestamp_us)
	r := d.bounds
	inside := x >= r.x && x < r.x + r.w && y >= r.y && y < r.y + r.h
	sheet := d.kind == .Sheet
	if e.kind == .Touch_Down {
		n.outside = d.kind != .Page && !inside
		if n.outside {return true}
		n.pending =
			!d.locked &&
			((sheet && y < r.y + 40) ||
					(d.kind == .Page && n.depth > 1 && x < back_edge() && !n.disable_back_gesture))
		if n.pending {
			n.start_x, n.start_y = x, y
			tracker_start(n.trail, t, x, y)
		}
		return false
	}
	if n.outside {
		if e.kind == .Touch_Up {
			n.outside = false
			if !inside && !d.locked {dismiss(n)}
		}
		return true
	}
	if !n.pending && !n.dragging {return false}
	tracker_add(n.trail, t, x, y)
	delta := sheet ? y - n.start_y : x - n.start_x
	cross := sheet ? x - n.start_x : y - n.start_y
	if n.pending {
		if abs(cross) > ovn_slop() && abs(cross) > delta ||
		   delta < -ovn_slop() {n.pending = false; return false}
		if delta <= ovn_slop() {
			if e.kind == .Touch_Up {n.pending = false}
			return false
		}
		n.pending = false
		n.dragging = true
	}
	distance := sheet ? HEIGHT - r.y : WIDTH
	share := clamp(delta / distance, 0, 1)
	n.progress = 1 - share
	glide_set(n.movement, n.progress)
	if e.kind == .Touch_Up {
		n.dragging = false
		speed: f32
		commit: bool
		if sheet {
			speed = tracker_velocity(n.trail).y
			commit = ovn_sheet_release(share, speed)
		} else {
			release := tracker_back_release(n.trail, share, distance)
			commit, speed = release.commit, release.velocity
		}
		if commit {n.closing_to = n.depth - 1}
		glide_release(n.movement, commit ? 0 : 1, !commit, -speed / distance)
		if n.reduce_motion || d.transition == .Instant || !glide_moving(n.movement) {nav_finish(n)}
	}
	return true
}
nav_step :: proc(n: ^Navigation($T)) {
	if glide_moving(n.movement) {
		n.progress = clamp(glide_advance(n.movement), 0, 1)
		if !glide_moving(n.movement) {nav_finish(n)}
	} else if !n.dragging &&
	   nav_top(n).duration > 0 &&
	   time.tick_since(n.shown_at) >= nav_top(n).duration {
		dismiss(n)
	}
}
nav_delay :: proc(n: ^Navigation($T)) -> time.Duration {
	if glide_moving(n.movement) {return 16 * time.Millisecond}
	d := nav_top(n)
	if d.duration > 0 &&
	   !n.outside &&
	   !n.dragging &&
	   !n.pending {return max(0, d.duration - time.tick_since(n.shown_at))}
	return -1
}
nav_draw :: proc(
	n: ^Navigation($T),
	c: v.Canvas,
	draw: proc(c: v.Canvas, d: Destination(T), data: rawptr),
	data: rawptr = nil,
) {
	nav_step(n)
	d := nav_top(n)
	moving := nav_moving(n)
	if d.kind == .Page && !moving {draw(c, d, data); return}
	// Render the destination behind a departing page, skipping intermediate routes.
	under := n.closing_to > 0 ? n.closing_to : n.depth - 1
	base := under - 1
	for base > 0 && n.stack[base].kind != .Page {base -= 1}
	draw(c, n.stack[base], data)
	if d.kind == .Page {
		if len(n.scratch) == 0 {n.scratch = make([]u32, 720 * 1600, n.allocator)}
		front := v.Canvas{n.scratch, 720, 1600, 720}
		draw(front, d, data)
		ovn_compose(pixels(c), pixels(front), n.progress, d.transition)
		return
	}
	for i in base + 1 ..< n.depth {
		layer := n.stack[i]
		amount: f32 = 1
		if i == n.depth - 1 || n.closing_to > 0 && i >= n.closing_to {amount = n.progress}
		if layer.kind != .Overlay &&
		   layer.kind != .Popover {ovn_dim(pixels(c), ovn_scrim() * amount)}
		r := layer.bounds
		if layer.kind == .Overlay {
			r.y -= (r.y + r.h) * (1 - amount)
		} else if layer.kind == .Popover {
			r.y -= 12 * (1 - amount)
			if amount < 1 {
				if len(n.scratch) == 0 {n.scratch = make([]u32, 720 * 1600, n.allocator)}
				copy(n.scratch, c.pixels[:720 * 1600])
			}
			round_rect(c, rect(r.x - 2, r.y, r.w + 4, r.h + 5), 22, 0xff000000, 0.12)
		} else {r.y += (HEIGHT - r.y) * (1 - amount)}
		layer.bounds = r
		panel(c, frame_rect(r), raised())
		if layer.kind == .Sheet &&
		   !layer.locked {round_rect(c, rect(158, r.y + 10, 44, 4), 4, palette(true).ink_3, 1)}
		draw(c, layer, data)
		if layer.kind == .Popover &&
		   amount < 1 {ovn_compose(pixels(c), raw_data(n.scratch), 1 - amount, .Fade)}
	}
}
foreign import navigation_bridge "system:studio_bridge"
@(default_calling_convention = "c")
foreign navigation_bridge {
	@(private)
	ovn_compose :: proc(dst, src: [^]u32, visible: f32, style: Transition) ---
	@(private)
	ovn_dim :: proc(dst: [^]u32, opacity: f32) ---
	@(private)
	ovn_slop :: proc() -> f32 ---
	@(private)
	ovn_scrim :: proc() -> f32 ---
	@(private)
	ovn_sheet_release :: proc(travel, speed: f32) -> bool ---
}
