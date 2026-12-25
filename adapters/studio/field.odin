package studio

import v "../../violet"

// Same rectangle and role for hit testing and rendering. Bounds are in pixels.
Field :: struct {
	bounds:                      v.Rect,
	role:                        Role,
	placeholder:                 string,
	ink, caret, selection, hint: u32,
}
field :: proc(bounds: v.Rect, placeholder := "", role: Role = .Body) -> Field {
	return {bounds, role, placeholder, INK, 0xff325dca, 0xffdbe7ff, SOFT}
}

@(private)
measure :: proc(e: ^Editor, s: string, role: Role) -> f32 {
	if len(s) == 0 {return 0}
	if e.mode == .Password {
		n := 0
		for i := 0; i < len(s); i = next_cluster(s, i) {n += 1}
		return f32(n) * width("*", role)
	}
	return width(s, role)
}

@(private)
Line :: struct {
	start, end, next: int,
}

// Keep explicit newlines separate from soft wraps. A trailing newline
// produces a final empty line so the caret can sit after it.
@(private)
line_at :: proc(e: ^Editor, f: Field, start: int) -> Line {
	s := text(e)
	w := f32(f.bounds.w - 4) / SCALE
	i, last_space := start, start
	for i < len(s) {
		if s[i] == '\n' {return {start, i, i + 1}}
		j := step(s, i, false)
		if measure(e, s[start:j], f.role) > w {
			if i == start {i = j}
			if e.mode == .Multiline && last_space > start {i = last_space}
			return {start, i, i}
		}
		if s[i] == ' ' {last_space = j}
		i = j
	}
	return {start, i, i + 1}
}

@(private)
line_height :: proc(f: Field) -> int {return max(1, int(text_style(f.role).line * SCALE + 0.5))}

@(private)
caret_row :: proc(e: ^Editor, f: Field) -> int {
	s := text(e)
	if e.mode != .Multiline {
		// After deleting or replacing text the old offset may bisect a rune.
		i := min(e.first_byte, e.cursor)
		if !boundary(s, i) || e.cursor - i > 256 {i = e.cursor}
		w := f32(f.bounds.w - 4) / SCALE
		for i < e.cursor && measure(e, s[i:e.cursor], f.role) > w {i = step(s, i, false)}
		for i > 0 {
			j := step(s, i, true)
			if measure(e, s[j:e.cursor], f.role) > w {break}
			i = j
		}
		e.first_byte = i
		return 0
	}
	row, start := 0, 0
	for {
		line := line_at(e, f, start)
		if e.cursor < line.next || line.next >= len(s) && line.end == len(s) {return row}
		start = line.next
		row += 1
	}
}

@(private)
row_at :: proc(e: ^Editor, f: Field, row: int) -> Line {
	start := e.first_byte
	if e.mode == .Multiline {
		start = 0
		for _ in 0 ..< row {
			l := line_at(e, f, start)
			if l.next > e.length || l.end == e.length {break}
			start = l.next
		}
	}
	return line_at(e, f, start)
}

@(private)
hit :: proc(e: ^Editor, f: Field, l: Line, x: f32) -> int {
	s := text(e)
	previous: f32
	for i := l.start; i < l.end; {
		j := step(s, i, false)
		right := measure(e, s[l.start:j], f.role)
		if x < (previous + right) / 2 {return i}
		previous = right
		i = j
	}
	return l.end
}

// Up/down in wrapped text. Preserve the horizontal position as closely as possible.
move_vertical :: proc(e: ^Editor, f: Field, rows: int, extend := false) {
	if e.mode != .Multiline {return}
	r := caret_row(e, f)
	l := row_at(e, f, r)
	x := measure(e, text(e)[l.start:e.cursor], f.role)
	e.cursor = hit(e, f, row_at(e, f, max(0, r + rows)), x)
	if !extend {e.anchor = e.cursor}
}

field_event :: proc(e: ^Editor, f: Field, event: v.Event) -> bool {
	if v.lifecycle(event) == .Focus_Lost {e.dragging = false}
	x, y := int(event.x), int(event.y)
	#partial switch event.kind {
	case .Touch_Down:
		e.dragging = v.contains(f.bounds, x, y)
	case .Touch_Move, .Touch_Up:
	case:
		return false
	}
	if !e.dragging {return false}
	height := line_height(f)
	row :=
		e.first_line + clamp(max(0, y - f.bounds.y) / height, 0, max(0, f.bounds.h / height - 1))
	if event.kind == .Touch_Move && y < f.bounds.y {row = max(0, e.first_line - 1)}
	if event.kind == .Touch_Move && y >= f.bounds.y + f.bounds.h {row += 1}
	if event.kind != .Touch_Up {
		e.cursor = hit(e, f, row_at(e, f, row), f32(x - f.bounds.x) / SCALE)
		if event.kind == .Touch_Down {e.anchor = e.cursor}
	} else {e.dragging = false}
	return true
}

// Cache a stable representative baseline, never the user's text. In particular
// changing the selection or typing a descender must not shift the whole line.
@(private)
Field_Ink :: struct {
	style:  Style,
	bounds: Frame,
}

@(private, thread_local)
field_inks: [Role][3]Field_Ink

@(private)
field_text_top :: proc(f: Field, mode: Field_Mode, empty: bool) -> f32 {
	b := f.bounds
	if mode == .Multiline {return f32(b.y) / SCALE}
	i := mode == .Password && !empty ? 2 : mode == .Integer || mode == .Decimal ? 1 : 0
	entry := &field_inks[f.role][i]
	style := text_style(f.role)
	if entry.bounds.h == 0 || entry.style != style {
		entry.style = style
		entry.bounds = ink_bounds(i == 2 ? "*" : i == 1 ? "08" : "Hg", f.role)
	}
	center := (f32(b.y) + f32(b.h) / 2) / SCALE
	return optical_top(entry.bounds, center)
}

draw_field :: proc(c: v.Canvas, e: ^Editor, f: Field, focused := true) {
	b := f.bounds
	height := line_height(f)
	if b.w < 5 || b.h < height {return}
	count := e.mode == .Multiline ? b.h / height : 1
	current := caret_row(e, f)
	e.first_line = clamp(e.first_line, max(0, current - count + 1), current)
	l := row_at(e, f, e.first_line)
	x := f32(b.x) / SCALE
	s := text(e)
	text_y := field_text_top(f, e.mode, len(s) == 0)
	if e.mode != .Multiline {b.y += (b.h - height) / 2}
	if len(s) == 0 && f.placeholder != "" {
		hint := f.placeholder
		for len(hint) > 0 &&
		    width(hint, f.role) > f32(b.w) / SCALE {hint = hint[:step(hint, len(hint), true)]}
		label(c, hint, x, text_y, f.role, f.hint)
	}
	lo, hi := selection(e)
	for i in 0 ..< count {
		y := b.y + i * height
		top := text_y + f32(i * height) / SCALE
		a, z := max(lo, l.start), min(hi, l.end)
		if focused && a < z {
			from := int(measure(e, s[l.start:a], f.role) * SCALE)
			to := int(measure(e, s[l.start:z], f.role) * SCALE)
			v.fill_rect(c, {b.x + from, y, to - from, height}, f.selection)
		}
		if e.mode == .Password {
			left := x
			for j := l.start; j < l.end; j = next_cluster(s, j) {
				label(c, "*", left, top, f.role, f.ink)
				left += width("*", f.role)
			}
		} else {label(c, s[l.start:l.end], x, top, f.role, f.ink)}
		if focused && current == e.first_line + i {
			offset := int(measure(e, s[l.start:e.cursor], f.role) * SCALE)
			v.fill_rect(c, {b.x + offset, y + 2, 3, height - 4}, f.caret)
		}
		if l.end == len(s) || l.next > len(s) {break}
		l = line_at(e, f, l.next)
	}
}
