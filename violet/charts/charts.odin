// CPU plots for a Violet canvas. Coordinates and stroke widths are device pixels.
package charts
import v ".."
import "core:math"

Kind :: enum {
	Line,
	Area,
	Bar,
}
Domain :: struct {
	low, high: f64,
}
Style :: struct {
	kind:                      Kind,
	color, fill, grid, marker: u32,
	stroke, radius, divisions: int,
	bar_fraction:              f64,
}
DEFAULT :: Style {
	kind         = .Line,
	color        = 0xff3652c4,
	fill         = 0xffd5defe,
	grid         = 0xffdde0e8,
	marker       = 0xff171743,
	stroke       = 3,
	radius       = 5,
	divisions    = 4,
	bar_fraction = 0.65,
}
Stats :: struct {
	count:                  int,
	min_index, max_index:   int,
	minimum, maximum, mean: f64,
}
finite :: proc(x: f64) -> bool {return abs(x) <= max(f64)}
stats :: proc(values: []f64) -> (result: Stats) {
	result.min_index, result.max_index = -1, -1
	for x, i in values {
		if !finite(x) {continue}
		if result.count == 0 || x < result.minimum {result.minimum = x; result.min_index = i}
		if result.count == 0 || x > result.maximum {result.maximum = x; result.max_index = i}
		result.count += 1
		result.mean =
			result.mean * (f64(result.count - 1) / f64(result.count)) + x / f64(result.count)
	}
	return
}
domain :: proc(values: []f64, include_zero := false, padding: f64 = 0.1) -> (Domain, bool) {
	s := stats(values)
	if s.count == 0 {return {}, false}
	lo, hi := s.minimum, s.maximum
	if include_zero {lo = min(0, lo); hi = max(0, hi)}
	if lo == hi {
		span := max(1, abs(lo) * 0.1)
		lo -= span; hi += span
	}
	extra := (hi - lo) * clamp(padding, 0, 1)
	if !include_zero || lo != 0 {lo -= extra}
	if !include_zero || hi != 0 {hi += extra}
	return {lo, hi}, hi > lo && finite(hi - lo)
}
index_at :: proc(r: v.Rect, count, x: int, kind: Kind = .Line) -> int {
	if count <= 0 || r.w <= 0 || x < r.x || x >= r.x + r.w {return -1}
	if kind == .Bar {return min(count - 1, (x - r.x) * count / r.w)}
	if r.w == 1 {return 0}
	return int(math.round(f64(x - r.x) * f64(count - 1) / f64(r.w - 1)))
}
point :: proc(
	r: v.Rect,
	d: Domain,
	count, index: int,
	value: f64,
	kind: Kind = .Line,
) -> (
	x, y: int,
	ok: bool,
) {
	if index < 0 ||
	   index >= count ||
	   r.w < 1 ||
	   r.h < 1 ||
	   !finite(value) ||
	   !(d.high > d.low) ||
	   !finite(d.high - d.low) {return}
	if kind == .Bar {
		x = r.x + min(r.w - 1, int((f64(index) + 0.5) * f64(r.w) / f64(count)))
	} else {
		t := count == 1 ? 0.5 : f64(index) / f64(count - 1)
		x = r.x + int(math.round(f64(r.w - 1) * t))
	}
	y = r.y + int(math.round(f64(r.h - 1) * clamp((d.high - value) / (d.high - d.low), 0, 1)))
	return x, y, true
}
@(private)
disk :: proc(c: v.Canvas, r: v.Rect, x, y, radius: int, color: u32) {
	for j in max(y - radius, r.y) ..< min(y + radius + 1, r.y + r.h) {
		dx := int(math.sqrt(f64(radius * radius - (j - y) * (j - y))))
		a, b := max(x - dx, r.x), min(x + dx + 1, r.x + r.w)
		v.fill_rect(c, {a, j, b - a, 1}, color)
	}
}
// Coordinates are scaled to the supplied domain. Non-finite values break lines.
draw :: proc(
	c: v.Canvas,
	r: v.Rect,
	values: []f64,
	d: Domain,
	style := DEFAULT,
	selected := -1,
) -> bool {
	if len(values) == 0 ||
	   c.width <= 0 ||
	   c.height <= 0 ||
	   c.stride < c.width ||
	   c.height > len(c.pixels) / c.stride ||
	   r.w < 1 ||
	   r.h < 1 ||
	   r.x < 0 ||
	   r.y < 0 ||
	   r.w > c.width - r.x ||
	   r.h > c.height - r.y {return false}
	_, base, ok := point(r, d, 1, 0, 0)
	if !ok {return false}
	divs := clamp(style.divisions, 0, 100)
	if divs >
	   0 {for i in 0 ..= divs {v.fill_rect(c, {r.x, r.y + i * (r.h - 1) / divs, r.w, 1}, style.grid)}}
	radius := clamp(style.radius, 0, 32)
	stroke := clamp(style.stroke, 1, 32)
	bar := max(1, int(f64(r.w) / f64(len(values)) * clamp(style.bar_fraction, 0.05, 1)))
	for pass in 0 ..< 2 {
		if pass == 0 && style.kind != .Area {continue}
		last_x, last_y: int
		connected := false
		for value, i in values {
			x, y, good := point(r, d, len(values), i, value, style.kind)
			if !good {connected = false; continue}
			if style.kind == .Bar {
				start := max(r.x, x - bar / 2)
				if y != base {
					v.fill_rect(
						c,
						{start, min(y, base), min(bar, r.x + r.w - start), abs(base - y) + 1},
						i == selected ? style.marker : style.color,
					)
				} else if i == selected {
					disk(c, r, x, y, max(radius, 3), style.marker)
				}
			} else if connected {
				steps := max(1, pass == 0 ? x - last_x : max(x - last_x, abs(y - last_y)))
				for j in 0 ..= steps {
					xx := last_x + (x - last_x) * j / steps
					yy := last_y + (y - last_y) * j / steps
					if pass == 0 {
						v.fill_rect(c, {xx, min(yy, base), 1, abs(yy - base) + 1}, style.fill)
					} else {
						disk(c, r, xx, yy, stroke / 2, style.color)
					}
				}
			}
			last_x, last_y = x, y; connected = true
		}
	}
	if style.kind != .Bar {
		for value, i in values {
			x, y, good := point(r, d, len(values), i, value, style.kind)
			if good &&
			   (radius > 0 ||
					   len(values) == 1 ||
					   selected ==
						   i) {disk(c, r, x, y, i == selected ? radius + 4 : radius, i == selected ? style.marker : style.color)}
		}
	}
	return true
}
