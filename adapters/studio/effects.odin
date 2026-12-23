package studio
import v "../../violet"
Fading :: distinct rawptr
Live :: distinct rawptr
Hold :: enum u32 {
	Grid,
	Start,
	Centre,
	End,
}
Signal :: enum u32 {
	Tick,
	Press,
	Commit,
	Success,
	Warning,
	Error,
}
Key_Tones :: struct {
	fill, ink: u32,
	has_fill:  bool,
}
Bounce :: struct {
	offset, speed: f32,
}

fading_create :: proc() -> Fading {
	return ovf_fading_create()
}

fading_destroy :: proc(state: Fading) {
	assert(state != nil)
	ovf_fading_destroy(state)
}

fading_see :: proc(state: Fading, id: int) {
	assert(state != nil)
	ovf_fading_see(state, id)
}

fading_tone :: proc(state: Fading, id: int) -> f32 {
	assert(state != nil)
	return ovf_fading_tone(state, id)
}

fading_moving :: proc(state: Fading) -> bool {
	assert(state != nil)
	return ovf_fading_moving(state)
}

fading_clear :: proc(state: Fading) {
	assert(state != nil)
	ovf_fading_clear(state)
}

released :: proc(elapsed_ms: u64) -> f32 {
	return ovf_released(elapsed_ms)
}

key_tones :: proc(tone: Tone, pressed: f32) -> Key_Tones {
	return ovf_key_tones(tone, pressed)
}

caption_style :: proc() -> Style {
	return ovf_caption_style()
}

label_end :: proc(c: v.Canvas, role: Role, value: string, right: f32, top: f32, color: u32) {
	ovf_label_end(pixels(c), role, borrow(value), right, top, color)
}

label_mid :: proc(
	c: v.Canvas,
	role: Role,
	value: string,
	left: f32,
	right: f32,
	top: f32,
	color: u32,
) {
	ovf_label_mid(pixels(c), role, borrow(value), left, right, top, color)
}

dot_figure :: proc(c: v.Canvas, name: string, cx: f32, cy: f32, pitch: f32, color: u32) {
	ovf_dot_figure(pixels(c), borrow(name), cx, cy, pitch, color)
}

live_create :: proc() -> Live {
	return ovf_live_create()
}

live_destroy :: proc(state: Live) {
	assert(state != nil)
	ovf_live_destroy(state)
}

live_push :: proc(state: Live, level: f32, dt: f32) {
	assert(state != nil)
	ovf_live_push(state, level, dt)
}

live_stop :: proc(state: Live) {
	assert(state != nil)
	ovf_live_stop(state)
}

live_active :: proc(state: Live) -> bool {
	assert(state != nil)
	return ovf_live_active(state)
}

picture :: proc(
	c: v.Canvas,
	name: string,
	frame: int,
	x: f32,
	y: f32,
	side: f32,
	horizontal: Hold,
	vertical: Hold,
	color: u32,
	live: Live,
) {
	assert(frame >= 0)
	ovf_picture(
		pixels(c),
		borrow(name),
		uint(frame),
		x,
		y,
		side,
		horizontal,
		vertical,
		color,
		live,
	)
}

film_frame_with :: proc(name: string, elapsed_ms: f64, running: bool, rest_ms: f64) -> int {
	return ovf_film_frame_with(borrow(name), elapsed_ms, running, rest_ms)
}

home_rest_ms :: proc() -> f64 {
	return ovf_home_rest_ms()
}

scroll_stamp :: proc(time_us: u64) -> u64 {
	return ovf_scroll_stamp(time_us)
}

bounce :: proc(offset: f32, speed: f32, seconds: f32) -> Bounce {
	return ovf_bounce(offset, speed, seconds)
}

bounced :: proc(offset: f32, speed: f32) -> bool {
	return ovf_bounced(offset, speed)
}

crossing :: proc(offset: f32, speed: f32, seconds: f32) -> f32 {
	return ovf_crossing(offset, speed, seconds)
}

bezier :: proc(x1: f32, y1: f32, x2: f32, y2: f32, t: f32) -> f32 {
	return ovf_bezier(x1, y1, x2, y2, t)
}

glide_tau :: proc(distance: f32, speed: f32, tau: f32) -> f32 {
	return ovf_glide_tau(distance, speed, tau)
}

haptic :: proc(signal: Signal) -> bool {
	return ovf_haptic(signal)
}

foreign import effects_bridge "system:studio_bridge"
@(default_calling_convention = "c")
foreign effects_bridge {
	@(private)
	ovf_fading_create :: proc() -> Fading ---
	@(private)
	ovf_fading_destroy :: proc(state: Fading) ---
	@(private)
	ovf_fading_see :: proc(state: Fading, id: int) ---
	@(private)
	ovf_fading_tone :: proc(state: Fading, id: int) -> f32 ---
	@(private)
	ovf_fading_moving :: proc(state: Fading) -> bool ---
	@(private)
	ovf_fading_clear :: proc(state: Fading) ---
	@(private)
	ovf_released :: proc(elapsed_ms: u64) -> f32 ---
	@(private)
	ovf_key_tones :: proc(tone: Tone, pressed: f32) -> Key_Tones ---
	@(private)
	ovf_caption_style :: proc() -> Style ---
	@(private)
	ovf_label_end :: proc(c: [^]u32, role: Role, value: Text, right: f32, top: f32, color: u32) ---
	@(private)
	ovf_label_mid :: proc(c: [^]u32, role: Role, value: Text, left: f32, right: f32, top: f32, color: u32) ---
	@(private)
	ovf_dot_figure :: proc(c: [^]u32, name: Text, cx: f32, cy: f32, pitch: f32, color: u32) ---
	@(private)
	ovf_live_create :: proc() -> Live ---
	@(private)
	ovf_live_destroy :: proc(state: Live) ---
	@(private)
	ovf_live_push :: proc(state: Live, level: f32, dt: f32) ---
	@(private)
	ovf_live_stop :: proc(state: Live) ---
	@(private)
	ovf_live_active :: proc(state: Live) -> bool ---
	@(private)
	ovf_picture :: proc(c: [^]u32, name: Text, frame: uint, x: f32, y: f32, side: f32, horizontal: Hold, vertical: Hold, color: u32, live: Live) ---
	@(private)
	ovf_film_frame_with :: proc(name: Text, elapsed_ms: f64, running: bool, rest_ms: f64) -> int ---
	@(private)
	ovf_home_rest_ms :: proc() -> f64 ---
	@(private)
	ovf_scroll_stamp :: proc(time_us: u64) -> u64 ---
	@(private)
	ovf_bounce :: proc(offset: f32, speed: f32, seconds: f32) -> Bounce ---
	@(private)
	ovf_bounced :: proc(offset: f32, speed: f32) -> bool ---
	@(private)
	ovf_crossing :: proc(offset: f32, speed: f32, seconds: f32) -> f32 ---
	@(private)
	ovf_bezier :: proc(x1: f32, y1: f32, x2: f32, y2: f32, t: f32) -> f32 ---
	@(private)
	ovf_glide_tau :: proc(distance: f32, speed: f32, tau: f32) -> f32 ---
	@(private)
	ovf_haptic :: proc(signal: Signal) -> bool ---
}
