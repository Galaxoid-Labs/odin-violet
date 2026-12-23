package studio
Axis :: enum {
	Horizontal,
	Vertical,
}
Alignment :: enum {
	Start,
	Center,
	End,
	Stretch,
}
Track :: struct {
	size, weight, cross: f32,
	align:               Alignment,
}
inset :: proc(r: Frame, horizontal, vertical: f32) -> Frame {
	x := clamp(horizontal, 0, max(0, r.w / 2))
	y := clamp(vertical, 0, max(0, r.h / 2))
	return {r.x + x, r.y + y, max(0, r.w - 2 * x), max(0, r.h - 2 * y)}
}
intrinsic :: proc(text: string, role: Role = .Body, padding: f32 = 0) -> [2]f32 {
	return {width(text, role) + 2 * padding, text_style(role).line + 2 * padding}
}
// Fixed bases shrink proportionally when there is insufficient space.
stack :: proc(
	r: Frame,
	axis: Axis,
	tracks: []Track,
	out: []Frame,
	gap: f32 = 0,
	rtl := false,
) -> bool {
	if len(tracks) > len(out) || r.w < 0 || r.h < 0 {return false}
	if len(tracks) == 0 {return true}
	horizontal := axis == .Horizontal
	extent := horizontal ? r.w : r.h
	across := horizontal ? r.h : r.w
	count := f32(len(tracks) - 1)
	space := clamp(gap, 0, extent / max(1, count))
	available := max(0, extent - space * count)
	base, weights: f32
	for t in tracks {base += max(0, t.size); weights += max(0, t.weight)}
	cursor: f32
	for t, i in tracks {
		n := max(0, t.size)
		if base >
		   available {n *= available / base} else if weights > 0 {n += (available - base) * max(0, t.weight) / weights}
		cross := t.align == .Stretch || t.cross <= 0 ? across : min(t.cross, across)
		offset: f32
		if t.align ==
		   .Center {offset = (across - cross) / 2} else if t.align == .End {offset = across - cross}
		if horizontal {out[i] = {r.x + (rtl ? extent - cursor - n : cursor), r.y + offset, n, cross}} else {out[i] = {r.x + (rtl ? across - offset - cross : offset), r.y + cursor, cross, n}}
		cursor += n + space
	}
	return true
}
adaptive_grid :: proc(
	r: Frame,
	out: []Frame,
	min_width, row_height: f32,
	gap: f32 = 0,
	rtl := false,
) -> (
	columns: int,
	height: f32,
) {
	if len(out) == 0 || r.w <= 0 || min_width <= 0 || row_height <= 0 {return}
	space := max(0, gap)
	columns = clamp(int((r.w + space) / (min_width + space)), 1, len(out))
	w := (r.w - space * f32(columns - 1)) / f32(columns)
	for &cell, i in out {
		col := i % columns
		if rtl {col = columns - 1 - col}
		cell = {
			r.x + f32(col) * (w + space),
			r.y + f32(i / columns) * (row_height + space),
			w,
			row_height,
		}
	}
	return columns, out[len(out) - 1].y + row_height - r.y
}
flow :: proc(
	r: Frame,
	sizes: [][2]f32,
	out: []Frame,
	gap: f32 = 0,
	rtl := false,
) -> (
	height: f32,
	ok: bool,
) {
	if len(out) < len(sizes) || r.w <= 0 {return}
	x, y, h: f32
	space := max(0, gap)
	for size, i in sizes {
		w := clamp(size.x, 0, r.w)
		if x > 0 && x + w > r.w {x = 0; y += h + space; h = 0}
		out[i] = {r.x + (rtl ? r.w - w - x : x), r.y + y, w, max(0, size.y)}
		x += w + space; h = max(h, size.y)
	}
	return y + h, true
}
