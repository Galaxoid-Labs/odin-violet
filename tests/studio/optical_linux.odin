package main

import ui "../../adapters/studio"
import v "../../violet"

check_optical :: proc(c: v.Canvas) -> bool {
	box := ui.Frame{20, 30, 300, 112}
	for s in ([?]string{"", "   ", "a\nb"}) {
		b, ok := ui.ink_bounds(s)
		if ok || b.h != ui.text_style().line {return false}
	}
	if ui.optical_label(c, {0, 0, 1, 1}, "Wide") {return false}
	for sample, i in ([?]string{"08", ":", "Ågj", "AM", "7:01 PM"}) {
		roles := [?]ui.Role{.Readout_LG, .Readout_MD, .Heading, .Caption, .Readout_SM}
		role := roles[i]
		v.fill_rect(c, ui.rect(0, 0, 360, 180), 0xff000000)
		b, ok := ui.ink_bounds(sample, role)
		if !ok || b.w <= 0 || b.h <= 0 {return false}
		x, y := ui.optical_origin(box, b)
		if y != ui.optical_top(b, 86) || x + b.x + b.w / 2 != 170 {return false}
		l, t := ui.optical_origin(box, b, .Start, .Start)
		r, d := ui.optical_origin(box, b, .End, .End)
		if l + b.x != 20 ||
		   t + b.y != 30 ||
		   r + b.x + b.w != 320 ||
		   d + b.y + b.h != 142 {return false}
		if !ui.optical_label(c, box, sample, role, 0xffffffff) {return false}
		left, top, right, bottom := 720, 360, 0, 0
		for pixel, j in c.pixels[:720 * 360] {
			if pixel & 255 <= 32 {continue}
			left = min(left, j % 720); right = max(right, j % 720 + 1)
			top = min(top, j / 720); bottom = max(bottom, j / 720 + 1)
		}
		// Native text snaps to whole logical points.
		if abs(left + right - 680) > 2 || abs(top + bottom - 344) > 2 {return false}
	}
	return true
}

// Return the center of the painted rows in device pixels, or -1 for no ink.
paint_center :: proc(c: v.Canvas, color: u32 = 0) -> f32 {
	first, last := 300, -1
	for pixel, j in c.pixels[:720 * 300] {
		if color == 0 ? pixel & 255 > 32 : pixel == color {
			first = min(first, j / 720)
			last = max(last, j / 720)
		}
	}
	if last < 0 {return -1}
	return f32(first + last + 1) / 2
}

check_fields :: proc(c: v.Canvas) -> bool {
	buf: [128]byte
	e := ui.Editor {
		buffer = buf[:],
	}
	f := ui.field(ui.rect(20, 40, 300, 64), "Hg")
	f.hint, f.ink, f.caret, f.selection = 0xffffffff, 0xffffffff, 0xffff0000, 0xff00ff00
	bg := ui.rect(0, 0, 360, 150)
	for mode in ([?]ui.Field_Mode{.Text, .Address, .Integer, .Decimal, .Password, .Multiline}) {
		e.mode = mode
		v.fill_rect(c, bg, 0xff000000)
		if !ui.set_text(&e, mode == .Integer || mode == .Decimal ? "08" : "Hg") {return false}
		ui.draw_field(c, &e, f, false)
		mid := paint_center(c)
		if mode == .Multiline {
			if mid < 80 || mid >= 130 {return false}
			continue
		}
		if abs(mid - 144) > 2 {return false}
	}
	e.mode = .Text
	ui.set_text(&e, "")
	v.fill_rect(c, bg, 0xff000000)
	ui.draw_field(c, &e, f, true)
	if abs(paint_center(c) - 144) > 2 || abs(paint_center(c, f.caret) - 144) > 1 {return false}
	ui.set_text(&e, "Hg")
	e.anchor = 0
	e.cursor = e.length
	v.fill_rect(c, bg, 0xff000000)
	ui.draw_field(c, &e, f, true)
	return abs(paint_center(c, f.selection) - 144) <= 1 && abs(paint_center(c, f.caret) - 144) <= 1
}
