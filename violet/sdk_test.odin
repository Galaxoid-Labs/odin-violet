package violet

import "core:mem"
import "core:strings"
import p "core:sys/posix"
import t "core:testing"
import raw "raw"

@(test)
abi :: proc(test: ^t.T) {
	t.expect(test, raw.VIOLET_PRESENT == 0x4010647f)
	t.expect(test, raw.MSM_GET_PARAM == 0xc0106440)
	t.expect(test, u16(Event_Kind.Slot_Up) == 12)
	t.expect(test, lifecycle({kind = .Lifecycle, value = 3}) == .Quit)
	t.expect(test, lifecycle({kind = .Text, value = 3}) == .Unknown)
}
@(test)
clipping :: proc(test: ^t.T) {
	data: [12]u32
	c := Canvas{data[:], 3, 3, 4}
	fill_rect(c, {-2, -2, 4, 4}, 7)
	t.expect(test, data == [12]u32{7, 7, 0, 0, 7, 7, 0, 0, 0, 0, 0, 0})
	clear_screen(c, 1)
	circle(c, 0, 0, 1, 9)
	t.expect(test, data == [12]u32{9, 9, 1, 0, 9, 1, 1, 0, 1, 1, 1, 0})
	t.expect(test, clip({-3, 0, 3, 1}, 3, 3) == Rect{})
	t.expect(test, rgb(1, 2, 3) == 0xff010203)
}
@(test)
touch :: proc(test: ^t.T) {
	b := Button {
		bounds = {1, 1, 10, 10},
	}
	button_event(&b, {kind = .Touch_Down, x = 2, y = 2})
	t.expect(test, button_event(&b, {kind = .Touch_Up, x = 10, y = 10}))
	t.expect(test, !button_event(&b, {kind = .Touch_Up, x = 10, y = 10}))
	button_event(&b, {kind = .Touch_Down, x = 2, y = 2})
	button_event(&b, {kind = .Lifecycle, value = 2})
	t.expect(test, !b.held)
	t.expect(test, !contains(b.bounds, 11, 1))
	ts: Touches
	update(&ts, {kind = .Slot_Down, code = 1})
	update(&ts, {kind = .Slot_Down, code = 2, x = 6, y = 8})
	update(&ts, {kind = .Slot_Down, code = 999})
	gesture, ok := pinch(ts)
	t.expect(test, ok && gesture == Pinch{3, 4, 10})
	update(&ts, {kind = .Slot_Up, code = 2})
	_, two := pinch(ts)
	t.expect(test, !two)
}
@(test)
system_reply :: proc(test: ^t.T) {
	info := parse_status("battery=85 volume=11 headphones=0 focused=1 paired=0 emulator=1")
	t.expect(
		test,
		info.battery == 85 && info.volume == 11 && info.focused && info.emulator && !info.paired,
	)
	t.expect(test, parse_status("").volume == -1)
	t.expect(test, send_line(-1, "time\nhome") == .EINVAL)
	t.expect(test, set_volume(16) == .EINVAL)
}
@(test)
storage_names :: proc(test: ^t.T) {
	buf: [23]byte
	path, err := data_path("myapp.save", &buf)
	t.expect(test, err == .NONE && string(path) == "/data/myapp.save")
	invalid := []string{"", "../abc", "a/b", "a\x00b", "12345678901234567"}
	for name in invalid {
		_, why := data_path(name, &buf)
		t.expect(test, why == .EINVAL)
	}
}
@(test)
camera :: proc(test: ^t.T) {
	buf: [37]byte
	h := raw.Camera_Frame {
		magic  = raw.CAMERA_MAGIC,
		width  = 4,
		height = 1,
		stride = 5,
		format = 2,
		state  = 2,
	}
	copy(buf[:], mem.ptr_to_bytes(&h))
	buf[35] = 123
	frame, err := parse_frame(buf[:])
	pixel, ok := sample(frame, 3, 0)
	t.expect(test, err == .NONE && ok && pixel == 123)
	_, short := parse_frame(buf[:36])
	t.expect(test, short == .ENOBUFS)
	h.state |= raw.CAMERA_TORN
	copy(buf[:], mem.ptr_to_bytes(&h))
	_, torn := parse_frame(buf[:])
	t.expect(test, torn == .EAGAIN)
}
@(test)
messages :: proc(test: ^t.T) {
	ends: [2]p.FD
	if p.pipe(&ends) != .OK {t.expect(test, false); return}
	defer close(ends[0])
	defer close(ends[1])
	buf: [256]byte
	t.expect(test, send_line(ends[1], "scan on") == .NONE)
	text, err := read_line(ends[0], buf[:])
	t.expect(test, err == .NONE && text == "scan on")
	t.expect(test, send_prompt(ends[1], "Hi \"Odin\"") == .NONE)
	ready, poll_err := wait_readable(ends[0])
	t.expect(test, ready && poll_err == .NONE)
	answer, frame_err := receive_frame(ends[0], buf[:])
	t.expect(
		test,
		frame_err == .NONE &&
		strings.contains(string(answer), "Hi \\\"Odin\\\"") &&
		strings.contains(string(answer), "[]"),
	)
	t.expect(test, send_frame(ends[1], []byte{1, 2, 3}) == .NONE)
	_, small := receive_frame(ends[0], buf[:2])
	t.expect(test, small == .ENOBUFS)
}
@(test)
lettering :: proc(test: ^t.T) {
	pixels: [35]u32
	c := Canvas{pixels[:], 5, 7, 5}
	center_text(c, "a", 0, 1, 7)
	t.expect(test, pixels[1] == 7 && pixels[0] == 0 && pixels[34] == 7)
	t.expect(test, text_width("OK", 2) == 22 && text_width("", 3) == 0)
}

@(test)
locations :: proc(test: ^t.T) {
	t.expect(
		test,
		parse_location("test-fix 3ff0000000000000 c000000000000000") == Location{.Test_Fix, 1, -2},
	)
	t.expect(test, parse_location("fix 7ff8000000000000 0000000000000000").state == .Unavailable)
	t.expect(test, parse_location("error denied").state == .Denied)
}
