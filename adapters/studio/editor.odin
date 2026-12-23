package studio

import "core:unicode"
import "core:unicode/utf8"

Field_Mode :: enum u32 {
	Text,
	Multiline,
	Password,
	Integer,
	Decimal,
	Address,
}
Movement :: enum {
	Left,
	Right,
	Word_Left,
	Word_Right,
	Line_Start,
	Line_End,
	Start,
	End,
}
Validator :: #type proc(before, replacement, after: string) -> bool

// The caller owns the buffers. Offsets and limits are UTF-8 byte counts.
// Give history a separate, equally sized buffer to enable one undo/redo.
Editor :: struct {
	buffer:                                   []byte,
	mode:                                     Field_Mode,
	validate:                                 Validator,
	length, cursor, anchor:                   int,
	history:                                  []byte,
	prior_length, prior_cursor, prior_anchor: int,
	has_history, undone:                      bool,
	changed:                                  bool,
	first_line, first_byte:                   int,
	dragging:                                 bool,
}

text :: proc(e: ^Editor) -> string {return string(e.buffer[:e.length])}

selection :: proc(e: ^Editor) -> (lo, hi: int) {
	return min(e.anchor, e.cursor), max(e.anchor, e.cursor)
}

@(private)
next_cluster :: proc(s: string, i: int) -> int {
	if i >= len(s) {return len(s)}
	if s[i] < 128 && (i + 1 == len(s) || s[i + 1] < 128) {return i + 1}
	it := utf8.decode_grapheme_iterator_make(s[i:])
	_, g, ok := utf8.decode_grapheme_iterate(&it)
	return ok && len(g.text) > 0 ? i + len(g.text) : len(s)
}

@(private)
at_or_after :: proc(s: string, offset: int) -> int {
	if offset == 0 || offset == len(s) || s[offset] < 128 && s[offset - 1] < 128 {return offset}
	i := 0
	for i < offset {i = next_cluster(s, i)}
	return i
}

@(private)
boundary :: proc(s: string, i: int) -> bool {
	return i >= 0 && i <= len(s) && at_or_after(s, i) == i
}

@(private)
step :: proc(s: string, i: int, backwards: bool) -> int {
	if !backwards {return next_cluster(s, i)}
	if i == 0 {return 0}
	if s[i - 1] < 128 && (i == 1 || s[i - 2] < 128) {return i - 1}
	j := 0
	for {
		next := next_cluster(s, j)
		if next >= i {return j}
		j = next
	}
}

select_range :: proc(e: ^Editor, anchor, cursor: int) -> bool {
	if !boundary(text(e), anchor) || !boundary(text(e), cursor) {return false}
	e.anchor, e.cursor = anchor, cursor
	return true
}

select_all :: proc(e: ^Editor) {e.anchor, e.cursor = 0, e.length}

@(private)
space :: proc(s: string, i: int) -> bool {
	if i == len(s) {return false}
	r, _ := utf8.decode_rune_in_bytes((transmute([]byte)s)[i:])
	return unicode.is_space(r)
}

move_cursor :: proc(e: ^Editor, direction: Movement, extend := false) {
	s, i := text(e), e.cursor
	lo, hi := selection(e)
	switch direction {
	case .Start:
		i = 0
	case .End:
		i = len(s)
	case .Left:
		i = !extend && lo != hi ? lo : step(s, i, true)
	case .Right:
		i = !extend && lo != hi ? hi : step(s, i, false)
	case .Line_Start:
		for i > 0 && s[i - 1] != '\n' {i = step(s, i, true)}
	case .Line_End:
		for i < len(s) && s[i] != '\n' {i = step(s, i, false)}
	case .Word_Left:
		for i > 0 && space(s, step(s, i, true)) {i = step(s, i, true)}
		for i > 0 && !space(s, step(s, i, true)) {i = step(s, i, true)}
	case .Word_Right:
		for i < len(s) && !space(s, i) {i = step(s, i, false)}
		for i < len(s) && space(s, i) {i = step(s, i, false)}
	}
	e.cursor = i
	if !extend {e.anchor = i}
}

@(private)
accept :: proc(e: ^Editor, before, value, after: string) -> bool {
	if !utf8.valid_string(value) {return false}
	for r in value {
		if r == '\n' && e.mode == .Multiline {continue}
		if r < 32 || (r >= 127 && r <= 159) {return false}
	}
	if e.mode == .Integer || e.mode == .Decimal {
		point := false
		index := 0
		parts := [?]string{before, value, after}
		for part in parts {
			for r in part {
				if r == '.' &&
				   e.mode == .Decimal &&
				   !point {point = true} else if !(r >= '0' && r <= '9') && !(index == 0 && r == '-') {return false}
				index += 1
			}
		}
	}
	return e.validate == nil || e.validate(before, value, after)
}

@(private)
replace :: proc(e: ^Editor, lo, hi: int, value: string, remember := true) -> bool {
	n := e.length - (hi - lo) + len(value)
	if n > len(e.buffer) || !accept(e, text(e)[:lo], value, text(e)[hi:]) {return false}
	// A replacement may itself be a slice of the current value.
	src := transmute([]byte)value
	tmp: []byte
	if len(src) > 0 &&
	   uintptr(raw_data(src)) >= uintptr(raw_data(e.buffer)) &&
	   uintptr(raw_data(src)) < uintptr(raw_data(e.buffer)) + uintptr(len(e.buffer)) {
		allocated, err := make([]byte, len(src))
		if err != nil {return false}
		tmp = allocated
		copy(tmp, src)
		src = tmp
	}
	defer {if tmp != nil {delete(tmp)}}
	e.has_history =
		remember && e.mode != .Password && len(e.history) >= len(e.buffer) && len(e.history) > 0
	e.undone = false
	if e.has_history {
		copy(e.history, e.buffer[:e.length])
		e.prior_length, e.prior_anchor, e.prior_cursor = e.length, e.anchor, e.cursor
	}
	copy(e.buffer[lo + len(src):n], e.buffer[hi:e.length])
	copy(e.buffer[lo:], src)
	if e.mode == .Password && n < e.length {
		for &b in e.buffer[n:e.length] {b = 0}
	}
	e.length = n
	e.cursor = at_or_after(text(e), lo + len(src))
	e.anchor = e.cursor
	e.changed = true
	return true
}

// Loading resets history and marks the field clean. Rejected edits leave it intact.
set_text :: proc(e: ^Editor, value: string) -> bool {
	if !replace(e, 0, e.length, value, false) {return false}
	e.changed, e.dragging = false, false
	e.first_byte, e.first_line = 0, 0
	return true
}

insert :: proc(e: ^Editor, value: string) -> bool {
	lo, hi := selection(e)
	return replace(e, lo, hi, value)
}

erase :: proc(e: ^Editor, forward := false, word := false) -> bool {
	lo, hi := selection(e)
	if lo == hi {
		if word {
			move_cursor(e, forward ? .Word_Right : .Word_Left, true)
			lo, hi = selection(e)
			e.cursor = e.anchor
		} else if forward {hi = step(text(e), hi, false)} else {lo = step(text(e), lo, true)}
	}
	return lo != hi && replace(e, lo, hi, "")
}

@(private)
swap_edit :: proc(e: ^Editor, redo: bool) -> bool {
	if !e.has_history || e.undone != redo || e.mode == .Password {return false}
	for i in 0 ..< max(e.length, e.prior_length) {
		e.buffer[i], e.history[i] = e.history[i], e.buffer[i]
	}
	e.length, e.prior_length = e.prior_length, e.length
	e.cursor, e.prior_cursor = e.prior_cursor, e.cursor
	e.anchor, e.prior_anchor = e.prior_anchor, e.anchor
	e.undone, e.changed = !redo, true
	return true
}

undo :: proc(e: ^Editor) -> bool {return swap_edit(e, false)}
redo :: proc(e: ^Editor) -> bool {return swap_edit(e, true)}

// App-local clipboard. Paste with insert. Password fields cannot export text.
copy_selection :: proc(e: ^Editor, dst: []byte, cut := false) -> (string, bool) {
	lo, hi := selection(e)
	if lo == hi || e.mode == .Password || hi - lo > len(dst) {return "", false}
	copy(dst, e.buffer[lo:hi])
	if cut && !erase(e) {return "", false}
	return string(dst[:hi - lo]), true
}
