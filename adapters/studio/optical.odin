package studio
import v "../../violet"

Optical_Align :: enum {
	Start,
	Center,
	End,
}

// Relative to the native label origin, in logical points. A blank or
// unsupported sample falls back to the role's line box and returns false.
ink_bounds :: proc(
	sample: string,
	role := Role.Body,
) -> (
	bounds: Frame,
	visible: bool,
) #optional_ok {
	b := ovs_ink_bounds(borrow(sample), role)
	if b.h == 0 {return {0, 0, 0, text_style(role).line}, false}
	return {f32(b.x) / SCALE, f32(b.y) / SCALE, f32(b.w) / SCALE, f32(b.h) / SCALE}, true
}

// A cached reference sample such as "08" keeps changing numerals steady.
optical_top :: proc(ink: Frame, center_y: f32) -> f32 {
	return center_y - ink.y - ink.h / 2
}

optical_origin :: proc(
	box, ink: Frame,
	horizontal := Optical_Align.Center,
	vertical := Optical_Align.Center,
) -> (
	x, y: f32,
) {
	x = box.x - ink.x
	y = box.y - ink.y
	switch horizontal {
	case .Start:
	case .Center:
		x += (box.w - ink.w) / 2
	case .End:
		x += box.w - ink.w
	}
	switch vertical {
	case .Start:
	case .Center:
		y += (box.h - ink.h) / 2
	case .End:
		y += box.h - ink.h
	}
	return
}

// Draw a whole label only when its measured ink fits. No clipping or ellipsis.
optical_label :: proc(
	c: v.Canvas,
	box: Frame,
	text: string,
	role := Role.Body,
	ink := u32(INK),
	horizontal := Optical_Align.Center,
	vertical := Optical_Align.Center,
) -> bool {
	if !valid(c) {return false}
	b, ok := ink_bounds(text, role)
	if !ok || b.w > box.w || b.h > box.h {return false}
	x, y := optical_origin(box, b, horizontal, vertical)
	label(c, text, x, y, role, ink)
	return true
}
