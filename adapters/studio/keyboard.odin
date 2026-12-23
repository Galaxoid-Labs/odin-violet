package studio

import v "../../violet"
import "core:unicode/utf8"

Action :: enum u32 {
	Done,
	Return,
	Next,
	Search,
	Send,
	Go,
}
Appearance :: enum u32 {
	Light,
	Dark,
	Grey,
}
Keyboard :: struct {
	field:                             ^Editor,
	action:                            Action,
	native:                            rawptr,
	tracking, shift_left, shift_right: bool,
}
Edit_Result :: struct {
	handled, changed, submitted, rejected: bool,
}

foreign import keyboard_bridge "system:studio_bridge"
@(default_calling_convention = "c")
foreign keyboard_bridge {
	@(private)
	ovs_keyboard_new :: proc(mode: Field_Mode, action: Action, exact, animate: bool) -> rawptr ---
	@(private)
	ovs_keyboard_free :: proc(k: rawptr) ---
	@(private)
	ovs_keyboard_top :: proc(k: rawptr) -> f32 ---
	@(private)
	ovs_keyboard_wait :: proc(k: rawptr) -> i32 ---
	@(private)
	ovs_keyboard_draw :: proc(k: rawptr, data: [^]u32, theme: Appearance) ---
	@(private)
	ovs_keyboard_input :: proc(k: rawptr, kind: u16, code: u16, x, y, value: i32, prefix: Text, tick: bool, out: ^[4]i32) -> int ---
}

// A Keyboard has a single owner. Blur before releasing the focused Editor.
blur :: proc(k: ^Keyboard) {
	if k.native != nil {ovs_keyboard_free(k.native)}
	if k.field != nil {k.field.dragging = false}
	k^ = {}
}

focus :: proc(
	k: ^Keyboard,
	field: ^Editor,
	action: Action = .Done,
	exact := false,
	animate := false,
) {
	blur(k)
	if field == nil {return}
	k.field, k.action = field, action
	if field.mode == .Multiline && action == .Done {k.action = .Return}
	k.native = ovs_keyboard_new(field.mode, k.action, exact, animate)
}

keyboard_top :: proc(k: ^Keyboard) -> f32 {
	return k.native == nil ? HEIGHT : min(HEIGHT, ovs_keyboard_top(k.native))
}

// Pass to v.wait_readable. -1 waits indefinitely when the tray is idle.
keyboard_timeout :: proc(k: ^Keyboard) -> i32 {
	return k.native == nil ? -1 : ovs_keyboard_wait(k.native)
}

draw_keyboard :: proc(k: ^Keyboard, c: v.Canvas, appearance: Appearance = .Light) {
	if k.native != nil {ovs_keyboard_draw(k.native, pixels(c), appearance)}
}

@(private)
dispatch_keys :: proc(k: ^Keyboard, event: v.Event, tick: bool) -> (result: Edit_Result) {
	field := k.field
	prefix := field.mode == .Password ? "" : text(field)[:field.cursor]
	keys: [4]i32
	n := ovs_keyboard_input(
		k.native,
		u16(event.kind),
		event.code,
		event.x,
		event.y,
		event.value,
		borrow(prefix),
		tick,
		&keys,
	)
	result.handled = true
	for key in keys[:n] {
		if key < 0 {
			for _ in 0 ..< -key {
				if !erase(field) {break}
				result.changed = true
			}
		} else if key == 0 && (field.mode != .Multiline || k.action != .Return) {
			result.submitted = true
		} else {
			bytes, count := utf8.encode_rune(key == 0 ? '\n' : rune(key))
			if insert(
				field,
				string(bytes[:count]),
			) {result.changed = true} else {result.rejected = true}
		}
	}
	return
}

keyboard_tick :: proc(k: ^Keyboard) -> Edit_Result {
	if k.field == nil {return {}}
	return dispatch_keys(k, {}, true)
}

keyboard_event :: proc(k: ^Keyboard, event: v.Event) -> Edit_Result {
	if k.field == nil {return {}}
	if v.lifecycle(event) == .Focus_Lost || v.lifecycle(event) == .Quit {
		blur(k)
		return {}
	}
	#partial switch event.kind {
	case .Touch_Down:
		k.tracking = f32(event.y) >= keyboard_top(k) * SCALE
		if !k.tracking {return {}}
	case .Touch_Move, .Touch_Up:
		if !k.tracking {return {}}
		if event.kind == .Touch_Up {k.tracking = false}
	case .Key_Down, .Key_Up:
		down := event.kind == .Key_Down
		extend := k.shift_left || k.shift_right
		switch event.code {
		case 0x1e1:
			k.shift_left = down
		case 0x1e5:
			k.shift_right = down
		case:
			if !down {return {}}
			switch event.code {
			case 0x129:
				blur(k)
			case 0x12b:
				return {handled = true, submitted = true}
			case 0x14a:
				move_cursor(k.field, .Line_Start, extend)
			case 0x14d:
				move_cursor(k.field, .Line_End, extend)
			case 0x14f:
				move_cursor(k.field, .Right, extend)
			case 0x150:
				move_cursor(k.field, .Left, extend)
			case 0x14c:
				return {handled = true, changed = erase(k.field, forward = true)}
			case 0x128, 0x12a:
				return dispatch_keys(k, event, false)
			case:
				return {}
			}
		}
		return {handled = true}
	case .Text:
	case:
		return {}
	}
	return dispatch_keys(k, event, false)
}
