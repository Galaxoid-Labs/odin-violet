package studio
import v "../../violet"
import "core:fmt"
import "core:time"

// Stateless layout. Use matching frames with v.button_event or frame_at.
Form :: struct {
	bounds: Frame,
	gap:    f32,
	cursor: f32,
}
form :: proc(bounds: Frame, gap: f32 = 8) -> Form {return {bounds, gap, bounds.y}}
form_row :: proc(f: ^Form, height: f32) -> Frame {
	r := Frame{f.bounds.x, f.cursor, f.bounds.w, height}
	f.cursor += height + f.gap
	return r
}
form_section :: proc(c: v.Canvas, f: ^Form, title: string) {
	r := form_row(f, group_label_height(title, f.bounds.w))
	group_label(c, title, r.x, r.y, r.w)
}
frame_at :: proc(r: Frame, e: v.Event) -> bool {return v.contains(
		frame_rect(r),
		int(e.x),
		int(e.y),
	)}
bar_cell :: proc(r: Frame, count, index: int, gap: f32 = 6) -> Frame {
	if count <= 0 || index < 0 || index >= count {return {}}
	w := (r.w - gap * f32(count - 1)) / f32(count)
	if w <= 0 {return {}}
	return {r.x + (w + gap) * f32(index), r.y, w, r.h}
}
bar_at :: proc(r: Frame, count: int, e: v.Event, gap: f32 = 6) -> int {
	if !frame_at(r, e) {return -1}
	for i in 0 ..< count {if frame_at(bar_cell(r, count, i, gap), e) {return i}}
	return -1
}
Tool :: struct {
	label, icon: string,
	tone:        Tone,
	disabled:    bool,
}
toolbar :: proc(c: v.Canvas, r: Frame, tools: []Tool, pressed := -1) {
	for tool, i in tools {
		a := bar_cell(r, len(tools), i)
		if a.w <= 0 {continue}
		if tool.disabled {one_line_mid(c, .Label, tool.label, a.x, a.x + a.w, a.y + (a.h - 22) / 2, palette(false).ink_4)} else {action_key(c, a.x, a.y, a.w, a.h, tool.label, tool.icon, tool.tone, i == pressed)}
	}
}
tab_bar :: proc(c: v.Canvas, r: Frame, labels: []string, selected: int, pressed := -1) {
	for word, i in labels {
		a := bar_cell(r, len(labels), i)
		if a.w >
		   0 {action_key(c, a.x, a.y, a.w, a.h, word, "", i == selected ? .Strong : .Key, i == pressed)}
	}
}
navigation_bar :: proc(
	c: v.Canvas,
	title_text: string,
	show_back := true,
	trailing := "",
	pressed := -1,
) {
	if show_back {back(c, pressed == 0)}
	label_mid(c, .Title, title_text, 56, 304, 45, palette(false).ink_1)
	if trailing != "" {square_key(c, 310, 44, trailing, pressed == 1)}
}
navigation_bar_at :: proc(e: v.Event) -> int {
	if back_hit(f32(e.x) / SCALE, f32(e.y) / SCALE) {return 0}
	return frame_at({304, 36, 48, 48}, e) ? 1 : -1
}
settings_group :: proc(
	c: v.Canvas,
	f: ^Form,
	rows: []Row,
	edges: []f32 = nil,
	pressed := -1,
) -> Frame {
	h := list_height(rows, f.bounds.w)
	r := form_row(f, h)
	list(c, r.x, r.y, r.w, rows, pressed, edges)
	return r
}
context_menu :: proc(c: v.Canvas, r: Frame, actions: []Tool, pressed := -1) {
	for tool, i in actions {
		cell := menu_cell(r, len(actions), i)
		toolbar(c, cell, {tool}, i == pressed ? 0 : -1)
	}
}
menu_cell :: proc(r: Frame, count, index: int) -> Frame {
	if count <= 0 || index < 0 || index >= count {return {}}
	h := (r.h - 16 - 4 * f32(count - 1)) / f32(count)
	if h <= 0 {return {}}
	return {r.x + 8, r.y + 8 + f32(index) * (h + 4), r.w - 16, h}
}
menu_at :: proc(r: Frame, actions: []Tool, e: v.Event) -> int {
	for a, i in actions {if !a.disabled && frame_at(menu_cell(r, len(actions), i), e) {return i}}
	return -1
}
Date :: struct {
	year, month, day: int,
}
Clock_Time :: struct {
	hour, minute: int,
}
month_days :: proc(year, month: int) -> int {
	switch month {
	case 2:
		return year % 4 == 0 && (year % 100 != 0 || year % 400 == 0) ? 29 : 28
	case 4, 6, 9, 11:
		return 30
	case:
		return 31
	}
}
date_step :: proc(d: ^Date, part, step: int) {
	switch part {
	case 0:
		d.year = clamp(d.year + step, 1, 9999)
	case 1:
		d.month = clamp(d.month + step, 1, 12)
	case 2:
		d.day += step
	}
	d.day = clamp(d.day, 1, month_days(d.year, d.month))
}
clock_step :: proc(t: ^Clock_Time, part, step: int) {
	if part == 0 {t.hour = ((t.hour + step) % 24 + 24) % 24}
	if part == 1 {t.minute = ((t.minute + step) % 60 + 60) % 60}
}
picker_at :: proc(r: Frame, count: int, e: v.Event) -> (part, step: int) {
	part = bar_at(r, count, e)
	if part < 0 {return -1, 0}
	y := f32(e.y) / SCALE - r.y
	return part, y < r.h / 3 ? 1 : y >= 2 * r.h / 3 ? -1 : 0
}
picker :: proc(c: v.Canvas, r: Frame, values: []string) {
	for word, i in values {
		cell := bar_cell(r, len(values), i)
		h := cell.h / 3
		action_key(c, cell.x, cell.y, cell.w, h, "", "plus", .Key, false)
		one_line_mid(
			c,
			.Heading,
			word,
			cell.x,
			cell.x + cell.w,
			cell.y + (cell.h - text_style(.Heading).line) / 2,
			palette(false).ink_1,
		)
		action_key(c, cell.x, cell.y + 2 * h, cell.w, h, "", "minus", .Key, false)
	}
}
date_picker :: proc(c: v.Canvas, r: Frame, d: Date) {
	a, b, k: [16]byte
	picker(
		c,
		r,
		{
			fmt.bprintf(a[:], "%04d", d.year),
			fmt.bprintf(b[:], "%02d", d.month),
			fmt.bprintf(k[:], "%02d", d.day),
		},
	)
}
time_picker :: proc(c: v.Canvas, r: Frame, t: Clock_Time) {
	a, b: [16]byte
	picker(c, r, {fmt.bprintf(a[:], "%02d", t.hour), fmt.bprintf(b[:], "%02d", t.minute)})
}
option_step :: proc(index, step, count: int) -> int {
	if count <= 0 {return -1}
	return ((index + step) % count + count) % count
}
option_picker :: proc(c: v.Canvas, r: Frame, options: []string, selected: int) {
	if selected >= 0 && selected < len(options) {picker(c, r, {options[selected]})}
}
loading :: proc(c: v.Canvas, r: Frame, word: string, seconds: f64) {
	color := palette(false).ink_1
	ring(c, r.x + r.w / 2, r.y + r.h / 2 - 14, min(58, r.h / 2), .Load, seconds, color)
	one_line_mid(c, .Label, word, r.x, r.x + r.w, r.y + r.h / 2 + 26, color)
}
empty_state :: proc(c: v.Canvas, r: Frame, title_text, detail: string, glyph := "") {
	g := palette(false)
	if glyph != "" {icon(c, glyph, r.x + r.w / 2 - 16, r.y + 12, 32, g.ink_2)}
	one_line_mid(c, .Heading, title_text, r.x, r.x + r.w, r.y + 54, g.ink_1)
	one_line_mid(c, .Body, detail, r.x, r.x + r.w, r.y + 92, g.ink_2)
}
// Nonmodal, unlike a navigation overlay. Text is borrowed until cleared.
Toast :: struct {
	heading, message, action: string,
	animation:                Dropping,
	button:                   Frame,
}
toast_clear :: proc(t: ^Toast) {
	if t.animation != nil {dropping_destroy(t.animation)}
	t^ = {}
}
toast_show :: proc(t: ^Toast, heading: string, message := "", action := "", stay_ms: u64 = 2200) {
	toast_clear(t)
	t^ = {
		heading   = heading,
		message   = message,
		action    = action,
		animation = dropping_create(stay_ms),
	}
}
toast_draw :: proc(t: ^Toast, c: v.Canvas) -> time.Duration {
	if t.animation == nil {return -1}
	dropping_step(t.animation, false)
	if dropping_gone(t.animation) {toast_clear(t); return -1}
	_, t.button = notice(c, t.heading, t.message, dropping_top(t.animation), t.action)
	if dropping_moving(t.animation) {return 16 * time.Millisecond}
	return max(1, time.Duration(dropping_due_ms(t.animation))) * time.Millisecond
}
toast_event :: proc(t: ^Toast, e: v.Event) -> bool {
	if t.animation != nil && e.kind == .Touch_Down && frame_at(t.button, e) {
		dropping_leave(t.animation)
		t.button = {}
		return true
	}
	return false
}
