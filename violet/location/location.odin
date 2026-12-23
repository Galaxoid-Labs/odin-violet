package location
import v ".."
import "core:math"
import "core:time"
read :: v.get_location
Fix :: v.Location
State :: v.Location_State
Point :: struct {
	latitude, longitude: f64,
}
Tracker :: struct {
	current:          Point,
	valid, simulated: bool,
	state:            State,
	last, next_poll:  time.Duration,
	metres:           f64,
}
RADIUS :: 6371008.8
RAD :: math.PI / 180
valid :: proc(p: Point) -> bool {return abs(p.latitude) <= 90 && abs(p.longitude) <= 180}
distance :: proc(a, b: Point) -> f64 {
	x := (b.latitude - a.latitude) * RAD / 2
	y := (b.longitude - a.longitude) * RAD / 2
	h :=
		math.sin(x) * math.sin(x) +
		math.cos(a.latitude * RAD) * math.cos(b.latitude * RAD) * math.sin(y) * math.sin(y)
	return 2 * RADIUS * math.asin(math.sqrt(clamp(h, 0, 1)))
}
bearing :: proc(a, b: Point) -> (degrees: f64, ok: bool) {
	if !valid(a) || !valid(b) {return}
	x, y, d := a.latitude * RAD, b.latitude * RAD, (b.longitude - a.longitude) * RAD
	east := math.sin(d) * math.cos(y)
	north := math.cos(x) * math.sin(y) - math.sin(x) * math.cos(y) * math.cos(d)
	if abs(east) + abs(north) < 1e-12 {return}
	degrees = math.atan2(east, north) / RAD
	if degrees < 0 {degrees += 360}
	return degrees, true
}
update :: proc(t: ^Tracker, fix: Fix, now: time.Duration, min_movement: f64 = 0) -> bool {
	p := Point{fix.latitude, fix.longitude}
	if now < 0 || now < t.last {return false}
	t.last = now
	t.state = fix.state
	if fix.state != .Fix && fix.state != .Test_Fix {t.valid = false; return false}
	if !valid(p) {t.valid = false; t.state = .Unavailable; return false}
	sim := fix.state == .Test_Fix
	if sim != t.simulated {t.metres = 0; t.valid = false}
	if t.valid {
		d := distance(t.current, p)
		if d <= max(0, min_movement) {t.last = now; return false}
		t.metres += d
	}
	t.valid = true; t.current = p; t.simulated = sim; t.last = now
	return true
}
poll :: proc(
	t: ^Tracker,
	now: time.Duration,
	interval := time.Second,
	min_movement: f64 = 0,
) -> (
	changed: bool,
	err: v.Error,
) {
	if now < 0 || now < t.last || now < t.next_poll || t.state == .Denied {return}
	t.next_poll = now + max(100 * time.Millisecond, interval)
	fix, e := read()
	if e != .NONE {t.valid = false; t.state = .Unavailable; return false, e}
	return update(t, fix, now, min_movement), .NONE
}
pause :: proc(t: ^Tracker) {t.valid = false; t.next_poll = 0}
reset :: proc(t: ^Tracker) {t^ = {}}
