package studio
import v "../../violet"
Orb_Form :: enum u32 {
	Orb,
	Ring,
	Grain,
}
Velocity :: struct {
	x, y: f32,
}
Release :: struct {
	commit:   bool,
	velocity: f32,
}
Lift :: struct {
	id:    int,
	flash: bool,
}
Scroller :: distinct rawptr
Swipe :: distinct rawptr
Presses :: distinct rawptr
Offer_Clock :: distinct rawptr
Dropping :: distinct rawptr
Motion :: distinct rawptr
Glide :: distinct rawptr
Tracker :: distinct rawptr
Held :: distinct rawptr
Orb :: distinct rawptr
Tape :: distinct rawptr
Voice :: distinct rawptr
Glass :: distinct rawptr
Edge :: distinct rawptr

project :: proc(velocity: f32, deceleration: f32) -> f32 {
	return ovf_project(velocity, deceleration)
}

rubberband :: proc(x: f32, dim: f32) -> f32 {
	return ovf_rubberband(x, dim)
}

smoothstep :: proc(a: f32, b: f32, x: f32) -> f32 {
	return ovf_smoothstep(a, b, x)
}

ease :: proc(t: f32) -> f32 {
	return ovf_ease(t)
}

scroll_create :: proc(view: f32, max_offset: f32, hard_start := false) -> Scroller {
	return ovf_scroll_create(view, max_offset, hard_start)
}

scroll_destroy :: proc(state: Scroller) {
	assert(state != nil)
	ovf_scroll_destroy(state)
}

scroll_past_start :: proc(state: Scroller) -> f32 {
	assert(state != nil)
	return ovf_scroll_past_start(state)
}

scroll_offset :: proc(state: Scroller) -> f32 {
	assert(state != nil)
	return ovf_scroll_offset(state)
}

scroll_shown :: proc(state: Scroller) -> f32 {
	assert(state != nil)
	return ovf_scroll_shown(state)
}

scroll_grab :: proc(state: Scroller, offset: f32, y: f32, time_us: u64) {
	assert(state != nil)
	ovf_scroll_grab(state, offset, y, time_us)
}

scroll_tracking :: proc(state: Scroller) -> bool {
	assert(state != nil)
	return ovf_scroll_tracking(state)
}

scroll_edge :: proc(state: Scroller) -> f32 {
	assert(state != nil)
	return ovf_scroll_edge(state)
}

scroll_set :: proc(state: Scroller, offset: f32) {
	assert(state != nil)
	ovf_scroll_set(state, offset)
}

scroll_resize :: proc(state: Scroller, view: f32, max_offset: f32) {
	assert(state != nil)
	ovf_scroll_resize(state, view, max_offset)
}

scroll_moving :: proc(state: Scroller) -> bool {
	assert(state != nil)
	return ovf_scroll_moving(state)
}

scroll_down :: proc(state: Scroller, y: f32, time_us: u64) -> bool {
	assert(state != nil)
	return ovf_scroll_down(state, y, time_us)
}

scroll_sample :: proc(state: Scroller, y: f32, time_us: u64) {
	assert(state != nil)
	ovf_scroll_sample(state, y, time_us)
}

scroll_moved :: proc(state: Scroller, y: f32, time_us: u64) {
	assert(state != nil)
	ovf_scroll_moved(state, y, time_us)
}

scroll_up :: proc(state: Scroller, time_us: u64) {
	assert(state != nil)
	ovf_scroll_up(state, time_us)
}

scroll_cancel :: proc(state: Scroller) {
	assert(state != nil)
	ovf_scroll_cancel(state)
}

scroll_at :: proc(state: Scroller) -> f32 {
	assert(state != nil)
	return ovf_scroll_at(state)
}

scroll_step :: proc(state: Scroller) -> bool {
	assert(state != nil)
	return ovf_scroll_step(state)
}

swipe_create :: proc() -> Swipe {
	return ovf_swipe_create()
}

swipe_destroy :: proc(state: Swipe) {
	assert(state != nil)
	ovf_swipe_destroy(state)
}

swipe_clear :: proc(state: Swipe) {
	assert(state != nil)
	ovf_swipe_clear(state)
}

swipe_close :: proc(state: Swipe) {
	assert(state != nil)
	ovf_swipe_close(state)
}

swipe_engaged :: proc(state: Swipe) -> bool {
	assert(state != nil)
	return ovf_swipe_engaged(state)
}

swipe_animating :: proc(state: Swipe) -> bool {
	assert(state != nil)
	return ovf_swipe_animating(state)
}

swipe_committed :: proc(state: Swipe) -> int {
	assert(state != nil)
	return ovf_swipe_committed(state)
}

swipe_advance :: proc(state: Swipe) -> int {
	assert(state != nil)
	return ovf_swipe_advance(state)
}

swipe_begin :: proc(state: Swipe, index: int, frame: v.Rect, x: i32, y: i32, time_us: u64) {
	assert(state != nil)
	ovf_swipe_begin(state, index, bounds_of(frame), x, y, time_us)
}

swipe_follow :: proc(state: Swipe, x: i32, y: i32, time_us: u64) -> bool {
	assert(state != nil)
	return ovf_swipe_follow(state, x, y, time_us)
}

swipe_release :: proc(state: Swipe, x: i32, y: i32, time_us: u64) -> bool {
	assert(state != nil)
	return ovf_swipe_release(state, x, y, time_us)
}

swipe_draw :: proc(state: Swipe, c: v.Canvas) {
	assert(state != nil)
	ovf_swipe_draw(state, pixels(c))
}

presses_create :: proc() -> Presses {
	return ovf_presses_create()
}

presses_destroy :: proc(state: Presses) {
	assert(state != nil)
	ovf_presses_destroy(state)
}

presses_travel :: proc(state: Presses, id: u64, held: bool) -> f32 {
	assert(state != nil)
	return ovf_presses_travel(state, id, held)
}

presses_tone :: proc(state: Presses, id: u64, held: bool) -> f32 {
	assert(state != nil)
	return ovf_presses_tone(state, id, held)
}

presses_moving :: proc(state: Presses) -> bool {
	assert(state != nil)
	return ovf_presses_moving(state)
}

presses_let_go :: proc(state: Presses) {
	assert(state != nil)
	ovf_presses_let_go(state)
}

presses_clear :: proc(state: Presses) {
	assert(state != nil)
	ovf_presses_clear(state)
}

offer_clock_create :: proc() -> Offer_Clock {
	return ovf_offer_clock_create()
}

offer_clock_destroy :: proc(state: Offer_Clock) {
	assert(state != nil)
	ovf_offer_clock_destroy(state)
}

offer_clock_track :: proc(state: Offer_Clock, words: string) -> bool {
	assert(state != nil)
	return ovf_offer_clock_track(state, borrow(words))
}

offer_clock_frame :: proc(state: Offer_Clock) -> int {
	assert(state != nil)
	return ovf_offer_clock_frame(state)
}

offer_clock_playing :: proc(state: Offer_Clock) -> bool {
	assert(state != nil)
	return ovf_offer_clock_playing(state)
}

offer_clock_changed :: proc(state: Offer_Clock) -> bool {
	assert(state != nil)
	return ovf_offer_clock_changed(state)
}

offer_clock_next_ms :: proc(state: Offer_Clock) -> int {
	assert(state != nil)
	return ovf_offer_clock_next_ms(state)
}

dropping_create :: proc(stay_ms: u64) -> Dropping {
	return ovf_dropping_create(stay_ms)
}

dropping_destroy :: proc(state: Dropping) {
	assert(state != nil)
	ovf_dropping_destroy(state)
}

dropping_top :: proc(state: Dropping) -> f32 {
	assert(state != nil)
	return ovf_dropping_top(state)
}

dropping_moving :: proc(state: Dropping) -> bool {
	assert(state != nil)
	return ovf_dropping_moving(state)
}

dropping_gone :: proc(state: Dropping) -> bool {
	assert(state != nil)
	return ovf_dropping_gone(state)
}

dropping_step :: proc(state: Dropping, stay: bool) {
	assert(state != nil)
	ovf_dropping_step(state, stay)
}

dropping_leave :: proc(state: Dropping) {
	assert(state != nil)
	ovf_dropping_leave(state)
}

dropping_due_ms :: proc(state: Dropping) -> int {
	assert(state != nil)
	return ovf_dropping_due_ms(state)
}

motion_create :: proc(value: f32) -> Motion {
	return ovf_motion_create(value)
}

motion_destroy :: proc(state: Motion) {
	assert(state != nil)
	ovf_motion_destroy(state)
}

motion_set :: proc(state: Motion, value: f32) {
	assert(state != nil)
	ovf_motion_set(state, value)
}

motion_to :: proc(state: Motion, target: f32, velocity: f32) {
	assert(state != nil)
	ovf_motion_to(state, target, velocity)
}

motion_aim :: proc(state: Motion, target: f32) {
	assert(state != nil)
	ovf_motion_aim(state, target)
}

motion_moving :: proc(state: Motion) -> bool {
	assert(state != nil)
	return ovf_motion_moving(state)
}

motion_step :: proc(state: Motion, dt: f32, response: f32, damping: f32, precision: f32) {
	assert(state != nil)
	ovf_motion_step(state, dt, response, damping, precision)
}

motion_advance :: proc(state: Motion, response: f32, damping: f32, precision: f32) {
	assert(state != nil)
	ovf_motion_advance(state, response, damping, precision)
}

motion_value :: proc(state: Motion) -> f32 {
	assert(state != nil)
	return ovf_motion_value(state)
}

motion_target :: proc(state: Motion) -> f32 {
	assert(state != nil)
	return ovf_motion_target(state)
}

motion_velocity :: proc(state: Motion) -> f32 {
	assert(state != nil)
	return ovf_motion_velocity(state)
}

glide_create :: proc(value: f32) -> Glide {
	return ovf_glide_create(value)
}

glide_destroy :: proc(state: Glide) {
	assert(state != nil)
	ovf_glide_destroy(state)
}

glide_set :: proc(state: Glide, value: f32) {
	assert(state != nil)
	ovf_glide_set(state, value)
}

glide_to :: proc(state: Glide, target: f32, opening: bool, speed: f32) {
	assert(state != nil)
	ovf_glide_to(state, target, opening, speed)
}

glide_release :: proc(state: Glide, target: f32, opening: bool, speed: f32) {
	assert(state != nil)
	ovf_glide_release(state, target, opening, speed)
}

glide_speed :: proc(state: Glide) -> f32 {
	assert(state != nil)
	return ovf_glide_speed(state)
}

glide_velocity :: proc(state: Glide) -> f32 {
	assert(state != nil)
	return ovf_glide_velocity(state)
}

glide_moving :: proc(state: Glide) -> bool {
	assert(state != nil)
	return ovf_glide_moving(state)
}

glide_advance :: proc(state: Glide) -> f32 {
	assert(state != nil)
	return ovf_glide_advance(state)
}

tracker_create :: proc() -> Tracker {
	return ovf_tracker_create()
}

tracker_destroy :: proc(state: Tracker) {
	assert(state != nil)
	ovf_tracker_destroy(state)
}

tracker_start :: proc(state: Tracker, time_us: u64, x: f32, y: f32) {
	assert(state != nil)
	ovf_tracker_start(state, time_us, x, y)
}

tracker_clear :: proc(state: Tracker) {
	assert(state != nil)
	ovf_tracker_clear(state)
}

tracker_add :: proc(state: Tracker, time_us: u64, x: f32, y: f32) {
	assert(state != nil)
	ovf_tracker_add(state, time_us, x, y)
}

tracker_velocity :: proc(state: Tracker) -> Velocity {
	assert(state != nil)
	return ovf_tracker_velocity(state)
}

tracker_slowest :: proc(state: Tracker) -> f32 {
	assert(state != nil)
	return ovf_tracker_slowest(state)
}

tracker_last :: proc(state: Tracker) -> u64 {
	assert(state != nil)
	return ovf_tracker_last(state)
}

tracker_back_release :: proc(state: Tracker, share: f32, width: f32) -> Release {
	assert(state != nil)
	return ovf_tracker_back_release(state, share, width)
}

held_create :: proc() -> Held {
	return ovf_held_create()
}

held_destroy :: proc(state: Held) {
	assert(state != nil)
	ovf_held_destroy(state)
}

held_down :: proc(state: Held, id: int, in_list: bool) -> int {
	assert(state != nil)
	return ovf_held_down(state, id, in_list)
}

held_shown :: proc(state: Held) -> int {
	assert(state != nil)
	return ovf_held_shown(state)
}

held_step :: proc(state: Held) -> int {
	assert(state != nil)
	return ovf_held_step(state)
}

held_cancel :: proc(state: Held) -> bool {
	assert(state != nil)
	return ovf_held_cancel(state)
}

held_lift :: proc(state: Held) -> Lift {
	assert(state != nil)
	return ovf_held_lift(state)
}

held_due :: proc(state: Held, force: bool) -> int {
	assert(state != nil)
	return ovf_held_due(state, force)
}

held_pending :: proc(state: Held) -> bool {
	assert(state != nil)
	return ovf_held_pending(state)
}

held_wait_ms :: proc(state: Held) -> int {
	assert(state != nil)
	return ovf_held_wait_ms(state)
}

orb_create :: proc(form: Orb_Form) -> Orb {
	return ovf_orb_create(form)
}

orb_destroy :: proc(state: Orb) {
	assert(state != nil)
	ovf_orb_destroy(state)
}

orb_push :: proc(state: Orb, level: f32) {
	assert(state != nil)
	ovf_orb_push(state, level)
}

orb_lively :: proc(state: Orb) -> bool {
	assert(state != nil)
	return ovf_orb_lively(state)
}

orb_advance :: proc(state: Orb, dt: f32) {
	assert(state != nil)
	ovf_orb_advance(state, dt)
}

orb_draw :: proc(state: Orb, c: v.Canvas, x: f32, y: f32, w: f32, h: f32, color: u32) {
	assert(state != nil)
	ovf_orb_draw(state, pixels(c), x, y, w, h, color)
}

tape_create :: proc(w: f32, h: f32) -> Tape {
	return ovf_tape_create(w, h)
}

tape_destroy :: proc(state: Tape) {
	assert(state != nil)
	ovf_tape_destroy(state)
}

tape_start :: proc(state: Tape) {
	assert(state != nil)
	ovf_tape_start(state)
}

tape_push :: proc(state: Tape, agent: f32, you: f32) {
	assert(state != nil)
	ovf_tape_push(state, agent, you)
}

tape_step :: proc(state: Tape, dt: f32) {
	assert(state != nil)
	ovf_tape_step(state, dt)
}

tape_lively :: proc(state: Tape) -> bool {
	assert(state != nil)
	return ovf_tape_lively(state)
}

tape_draw :: proc(state: Tape, c: v.Canvas, x: f32, y: f32, ink: u32, accent: u32) {
	assert(state != nil)
	ovf_tape_draw(state, pixels(c), x, y, ink, accent)
}

voice_create :: proc() -> Voice {
	return ovf_voice_create()
}

voice_destroy :: proc(state: Voice) {
	assert(state != nil)
	ovf_voice_destroy(state)
}

voice_push :: proc(state: Voice, level: f32) {
	assert(state != nil)
	ovf_voice_push(state, level)
}

voice_clear :: proc(state: Voice) {
	assert(state != nil)
	ovf_voice_clear(state)
}

voice_advance :: proc(state: Voice, dt: f32) {
	assert(state != nil)
	ovf_voice_advance(state, dt)
}

voice_lively :: proc(state: Voice) -> bool {
	assert(state != nil)
	return ovf_voice_lively(state)
}

voice_draw :: proc(
	state: Voice,
	c: v.Canvas,
	x: f32,
	y: f32,
	color: u32,
	mirror: bool,
	boxed: bool,
) {
	assert(state != nil)
	ovf_voice_draw(state, pixels(c), x, y, color, mirror, boxed)
}

voice_bars :: proc(state: Voice, c: v.Canvas, x: f32, y: f32, color: u32, mirror := false) {
	assert(state != nil)
	ovf_voice_bars(state, pixels(c), x, y, color, mirror)
}

voice_wave :: proc(
	state: Voice,
	c: v.Canvas,
	x: f32,
	y: f32,
	w: f32,
	color: u32,
	mirror := false,
) {
	assert(state != nil)
	ovf_voice_wave(state, pixels(c), x, y, w, color, mirror)
}

glass_create :: proc() -> Glass {
	return ovf_glass_create()
}

glass_destroy :: proc(state: Glass) {
	assert(state != nil)
	ovf_glass_destroy(state)
}

glass_draw :: proc(state: Glass, c: v.Canvas, scroll: f32, tint: u32) -> int {
	assert(state != nil)
	return ovf_glass_draw(state, pixels(c), scroll, tint)
}

edge_create :: proc(width: f32) -> Edge {
	return ovf_edge_create(width)
}

edge_destroy :: proc(state: Edge) {
	assert(state != nil)
	ovf_edge_destroy(state)
}

edge_count :: proc(state: Edge) -> int {
	assert(state != nil)
	return ovf_edge_count(state)
}

edge_start :: proc(state: Edge) {
	assert(state != nil)
	ovf_edge_start(state)
}

edge_push :: proc(state: Edge, agent: f32, you: f32) {
	assert(state != nil)
	ovf_edge_push(state, agent, you)
}

edge_step :: proc(state: Edge, dt: f32) {
	assert(state != nil)
	ovf_edge_step(state, dt)
}

edge_shown :: proc(state: Edge) -> f32 {
	assert(state != nil)
	return ovf_edge_shown(state)
}

edge_draw :: proc(state: Edge, c: v.Canvas, top: f32, accent: u32, ink: u32) {
	assert(state != nil)
	ovf_edge_draw(state, pixels(c), top, accent, ink)
}

foreign import motion_bridge "system:studio_bridge"
@(default_calling_convention = "c")
foreign motion_bridge {
	@(private)
	ovf_project :: proc(velocity: f32, deceleration: f32) -> f32 ---
	@(private)
	ovf_rubberband :: proc(x: f32, dim: f32) -> f32 ---
	@(private)
	ovf_smoothstep :: proc(a: f32, b: f32, x: f32) -> f32 ---
	@(private)
	ovf_ease :: proc(t: f32) -> f32 ---
	@(private)
	ovf_scroll_create :: proc(view: f32, max_offset: f32, hard_start: bool) -> Scroller ---
	@(private)
	ovf_scroll_destroy :: proc(state: Scroller) ---
	@(private)
	ovf_scroll_past_start :: proc(state: Scroller) -> f32 ---
	@(private)
	ovf_scroll_offset :: proc(state: Scroller) -> f32 ---
	@(private)
	ovf_scroll_shown :: proc(state: Scroller) -> f32 ---
	@(private)
	ovf_scroll_grab :: proc(state: Scroller, offset: f32, y: f32, time_us: u64) ---
	@(private)
	ovf_scroll_tracking :: proc(state: Scroller) -> bool ---
	@(private)
	ovf_scroll_edge :: proc(state: Scroller) -> f32 ---
	@(private)
	ovf_scroll_set :: proc(state: Scroller, offset: f32) ---
	@(private)
	ovf_scroll_resize :: proc(state: Scroller, view: f32, max_offset: f32) ---
	@(private)
	ovf_scroll_moving :: proc(state: Scroller) -> bool ---
	@(private)
	ovf_scroll_down :: proc(state: Scroller, y: f32, time_us: u64) -> bool ---
	@(private)
	ovf_scroll_sample :: proc(state: Scroller, y: f32, time_us: u64) ---
	@(private)
	ovf_scroll_moved :: proc(state: Scroller, y: f32, time_us: u64) ---
	@(private)
	ovf_scroll_up :: proc(state: Scroller, time_us: u64) ---
	@(private)
	ovf_scroll_cancel :: proc(state: Scroller) ---
	@(private)
	ovf_scroll_at :: proc(state: Scroller) -> f32 ---
	@(private)
	ovf_scroll_step :: proc(state: Scroller) -> bool ---
	@(private)
	ovf_swipe_create :: proc() -> Swipe ---
	@(private)
	ovf_swipe_destroy :: proc(state: Swipe) ---
	@(private)
	ovf_swipe_clear :: proc(state: Swipe) ---
	@(private)
	ovf_swipe_close :: proc(state: Swipe) ---
	@(private)
	ovf_swipe_engaged :: proc(state: Swipe) -> bool ---
	@(private)
	ovf_swipe_animating :: proc(state: Swipe) -> bool ---
	@(private)
	ovf_swipe_committed :: proc(state: Swipe) -> int ---
	@(private)
	ovf_swipe_advance :: proc(state: Swipe) -> int ---
	@(private)
	ovf_swipe_begin :: proc(state: Swipe, index: int, frame: Bounds, x: i32, y: i32, time_us: u64) ---
	@(private)
	ovf_swipe_follow :: proc(state: Swipe, x: i32, y: i32, time_us: u64) -> bool ---
	@(private)
	ovf_swipe_release :: proc(state: Swipe, x: i32, y: i32, time_us: u64) -> bool ---
	@(private)
	ovf_swipe_draw :: proc(state: Swipe, c: [^]u32) ---
	@(private)
	ovf_presses_create :: proc() -> Presses ---
	@(private)
	ovf_presses_destroy :: proc(state: Presses) ---
	@(private)
	ovf_presses_travel :: proc(state: Presses, id: u64, held: bool) -> f32 ---
	@(private)
	ovf_presses_tone :: proc(state: Presses, id: u64, held: bool) -> f32 ---
	@(private)
	ovf_presses_moving :: proc(state: Presses) -> bool ---
	@(private)
	ovf_presses_let_go :: proc(state: Presses) ---
	@(private)
	ovf_presses_clear :: proc(state: Presses) ---
	@(private)
	ovf_offer_clock_create :: proc() -> Offer_Clock ---
	@(private)
	ovf_offer_clock_destroy :: proc(state: Offer_Clock) ---
	@(private)
	ovf_offer_clock_track :: proc(state: Offer_Clock, words: Text) -> bool ---
	@(private)
	ovf_offer_clock_frame :: proc(state: Offer_Clock) -> int ---
	@(private)
	ovf_offer_clock_playing :: proc(state: Offer_Clock) -> bool ---
	@(private)
	ovf_offer_clock_changed :: proc(state: Offer_Clock) -> bool ---
	@(private)
	ovf_offer_clock_next_ms :: proc(state: Offer_Clock) -> int ---
	@(private)
	ovf_dropping_create :: proc(stay_ms: u64) -> Dropping ---
	@(private)
	ovf_dropping_destroy :: proc(state: Dropping) ---
	@(private)
	ovf_dropping_top :: proc(state: Dropping) -> f32 ---
	@(private)
	ovf_dropping_moving :: proc(state: Dropping) -> bool ---
	@(private)
	ovf_dropping_gone :: proc(state: Dropping) -> bool ---
	@(private)
	ovf_dropping_step :: proc(state: Dropping, stay: bool) ---
	@(private)
	ovf_dropping_leave :: proc(state: Dropping) ---
	@(private)
	ovf_dropping_due_ms :: proc(state: Dropping) -> int ---
	@(private)
	ovf_motion_create :: proc(value: f32) -> Motion ---
	@(private)
	ovf_motion_destroy :: proc(state: Motion) ---
	@(private)
	ovf_motion_set :: proc(state: Motion, value: f32) ---
	@(private)
	ovf_motion_to :: proc(state: Motion, target: f32, velocity: f32) ---
	@(private)
	ovf_motion_aim :: proc(state: Motion, target: f32) ---
	@(private)
	ovf_motion_moving :: proc(state: Motion) -> bool ---
	@(private)
	ovf_motion_step :: proc(state: Motion, dt: f32, response: f32, damping: f32, precision: f32) ---
	@(private)
	ovf_motion_advance :: proc(state: Motion, response: f32, damping: f32, precision: f32) ---
	@(private)
	ovf_motion_value :: proc(state: Motion) -> f32 ---
	@(private)
	ovf_motion_target :: proc(state: Motion) -> f32 ---
	@(private)
	ovf_motion_velocity :: proc(state: Motion) -> f32 ---
	@(private)
	ovf_glide_create :: proc(value: f32) -> Glide ---
	@(private)
	ovf_glide_destroy :: proc(state: Glide) ---
	@(private)
	ovf_glide_set :: proc(state: Glide, value: f32) ---
	@(private)
	ovf_glide_to :: proc(state: Glide, target: f32, opening: bool, speed: f32) ---
	@(private)
	ovf_glide_release :: proc(state: Glide, target: f32, opening: bool, speed: f32) ---
	@(private)
	ovf_glide_speed :: proc(state: Glide) -> f32 ---
	@(private)
	ovf_glide_velocity :: proc(state: Glide) -> f32 ---
	@(private)
	ovf_glide_moving :: proc(state: Glide) -> bool ---
	@(private)
	ovf_glide_advance :: proc(state: Glide) -> f32 ---
	@(private)
	ovf_tracker_create :: proc() -> Tracker ---
	@(private)
	ovf_tracker_destroy :: proc(state: Tracker) ---
	@(private)
	ovf_tracker_start :: proc(state: Tracker, time_us: u64, x: f32, y: f32) ---
	@(private)
	ovf_tracker_clear :: proc(state: Tracker) ---
	@(private)
	ovf_tracker_add :: proc(state: Tracker, time_us: u64, x: f32, y: f32) ---
	@(private)
	ovf_tracker_velocity :: proc(state: Tracker) -> Velocity ---
	@(private)
	ovf_tracker_slowest :: proc(state: Tracker) -> f32 ---
	@(private)
	ovf_tracker_last :: proc(state: Tracker) -> u64 ---
	@(private)
	ovf_tracker_back_release :: proc(state: Tracker, share: f32, width: f32) -> Release ---
	@(private)
	ovf_held_create :: proc() -> Held ---
	@(private)
	ovf_held_destroy :: proc(state: Held) ---
	@(private)
	ovf_held_down :: proc(state: Held, id: int, in_list: bool) -> int ---
	@(private)
	ovf_held_shown :: proc(state: Held) -> int ---
	@(private)
	ovf_held_step :: proc(state: Held) -> int ---
	@(private)
	ovf_held_cancel :: proc(state: Held) -> bool ---
	@(private)
	ovf_held_lift :: proc(state: Held) -> Lift ---
	@(private)
	ovf_held_due :: proc(state: Held, force: bool) -> int ---
	@(private)
	ovf_held_pending :: proc(state: Held) -> bool ---
	@(private)
	ovf_held_wait_ms :: proc(state: Held) -> int ---
	@(private)
	ovf_orb_create :: proc(form: Orb_Form) -> Orb ---
	@(private)
	ovf_orb_destroy :: proc(state: Orb) ---
	@(private)
	ovf_orb_push :: proc(state: Orb, level: f32) ---
	@(private)
	ovf_orb_lively :: proc(state: Orb) -> bool ---
	@(private)
	ovf_orb_advance :: proc(state: Orb, dt: f32) ---
	@(private)
	ovf_orb_draw :: proc(state: Orb, c: [^]u32, x: f32, y: f32, w: f32, h: f32, color: u32) ---
	@(private)
	ovf_tape_create :: proc(w: f32, h: f32) -> Tape ---
	@(private)
	ovf_tape_destroy :: proc(state: Tape) ---
	@(private)
	ovf_tape_start :: proc(state: Tape) ---
	@(private)
	ovf_tape_push :: proc(state: Tape, agent: f32, you: f32) ---
	@(private)
	ovf_tape_step :: proc(state: Tape, dt: f32) ---
	@(private)
	ovf_tape_lively :: proc(state: Tape) -> bool ---
	@(private)
	ovf_tape_draw :: proc(state: Tape, c: [^]u32, x: f32, y: f32, ink: u32, accent: u32) ---
	@(private)
	ovf_voice_create :: proc() -> Voice ---
	@(private)
	ovf_voice_destroy :: proc(state: Voice) ---
	@(private)
	ovf_voice_push :: proc(state: Voice, level: f32) ---
	@(private)
	ovf_voice_clear :: proc(state: Voice) ---
	@(private)
	ovf_voice_advance :: proc(state: Voice, dt: f32) ---
	@(private)
	ovf_voice_lively :: proc(state: Voice) -> bool ---
	@(private)
	ovf_voice_draw :: proc(state: Voice, c: [^]u32, x: f32, y: f32, color: u32, mirror: bool, boxed: bool) ---
	@(private)
	ovf_voice_bars :: proc(state: Voice, c: [^]u32, x: f32, y: f32, color: u32, mirror: bool) ---
	@(private)
	ovf_voice_wave :: proc(state: Voice, c: [^]u32, x: f32, y: f32, w: f32, color: u32, mirror: bool) ---
	@(private)
	ovf_glass_create :: proc() -> Glass ---
	@(private)
	ovf_glass_destroy :: proc(state: Glass) ---
	@(private)
	ovf_glass_draw :: proc(state: Glass, c: [^]u32, scroll: f32, tint: u32) -> int ---
	@(private)
	ovf_edge_create :: proc(width: f32) -> Edge ---
	@(private)
	ovf_edge_destroy :: proc(state: Edge) ---
	@(private)
	ovf_edge_count :: proc(state: Edge) -> int ---
	@(private)
	ovf_edge_start :: proc(state: Edge) ---
	@(private)
	ovf_edge_push :: proc(state: Edge, agent: f32, you: f32) ---
	@(private)
	ovf_edge_step :: proc(state: Edge, dt: f32) ---
	@(private)
	ovf_edge_shown :: proc(state: Edge) -> f32 ---
	@(private)
	ovf_edge_draw :: proc(state: Edge, c: [^]u32, top: f32, accent: u32, ink: u32) ---
}
