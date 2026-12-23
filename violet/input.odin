package violet

import "core:math"
import "core:strconv"

Status :: struct {
	battery, volume:                                  int,
	headphones, focused, listening, paired, emulator: bool,
}
parse_status :: proc(reply: string) -> Status {
	s := Status {
		battery = -1,
		volume  = -1,
	}
	if val, ok := field(reply, "battery"); ok {s.battery = strconv.parse_int(val, 10) or_else -1}
	if val, ok := field(reply, "volume"); ok {s.volume = strconv.parse_int(val, 10) or_else -1}
	s.headphones = (field(reply, "headphones") or_else "") == "1"
	s.focused = (field(reply, "focused") or_else "") == "1"
	s.listening = (field(reply, "listening") or_else "") == "1"
	s.paired = (field(reply, "paired") or_else "") == "1"
	s.emulator = (field(reply, "emulator") or_else "") == "1"
	return s
}
get_status :: proc() -> (info: Status, err: Error) {
	buf: [4096]byte
	reply := status(buf[:]) or_return
	if (field(reply, "focused") or_else "") == "" {return {}, .EIO}
	return parse_status(reply), .NONE
}

Contact :: struct {
	active: bool,
	x, y:   i32,
}
Touches :: [16]Contact
// Feed only slot events after multitouch(). On focus loss discard stale contacts.
update :: proc(t: ^Touches, e: Event) {
	if lifecycle(e) == .Focus_Lost {t^ = {}; return}
	if int(e.code) >= len(t) {return}
	#partial switch e.kind {
	case .Slot_Down, .Slot_Move:
		t[e.code] = {true, e.x, e.y}
	case .Slot_Up:
		t[e.code] = {}
	}
}
Pinch :: struct {
	x, y, span: f32,
}
pinch :: proc(t: Touches) -> (Pinch, bool) {
	first: Contact
	for p in t {
		if !p.active {continue}
		if !first.active {first = p; continue}
		a, b := f32(first.x), f32(first.y)
		x, y := f32(p.x), f32(p.y)
		return {(a + x) / 2, (b + y) / 2, math.sqrt((a - x) * (a - x) + (b - y) * (b - y))}, true
	}
	return {}, false
}

Button :: struct {
	bounds: Rect,
	held:   bool,
}
// Returns true on release inside a button that received the initial press.
button_event :: proc(b: ^Button, e: Event) -> bool {
	if lifecycle(e) == .Focus_Lost {b.held = false}
	#partial switch e.kind {
	case .Touch_Down:
		b.held = pressed(b.bounds, e)
	case .Touch_Up:
		activate := b.held && contains(b.bounds, int(e.x), int(e.y))
		b.held = false
		return activate
	}
	return false
}
