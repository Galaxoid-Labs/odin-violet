package assets

import v ".."
import img "core:image"
import _ "core:image/bmp"
import _ "core:image/jpeg"
import _ "core:image/netpbm"
import _ "core:image/png"
import _ "core:image/qoi"
import _ "core:image/tga"

@(private)
decode_image :: proc(e: ^Entry, src: []byte, limit: int) -> v.Error {
	if len(src) < 8 {return .EINVAL}
	im, err := img.load_from_bytes(src)
	if err != nil || im == nil {return .EINVAL}
	defer img.destroy(im)
	w, h, n := im.width, im.height, im.channels
	if w <= 0 || h <= 0 || n < 1 || n > 4 || im.depth != 8 {return .EINVAL}
	if w > limit / 4 / h {return .ENOSPC}
	if len(im.pixels) < w * h * n {return .EINVAL}
	pixels, ae := make([]u32, w * h)
	if ae != nil {return .ENOMEM}
	for &pixel, i in pixels {
		p := im.pixels[i * n:][:n]
		r, g, b, a := p[0], p[0], p[0], u8(255)
		if n >= 3 {g, b = p[1], p[2]}
		if n == 2 || n == 4 {a = p[n - 1]}
		pixel = u32(a) << 24 | u32(r) << 16 | u32(g) << 8 | u32(b)
	}
	e.image = {pixels, w, h, w}
	e.size = w * h * 4
	return .NONE
}

@(private)
valid :: proc(c: v.Canvas) -> bool {
	return(
		c.width > 0 &&
		c.height > 0 &&
		c.stride >= c.width &&
		c.height - 1 <= len(c.pixels) / c.stride &&
		(c.height - 1) * c.stride <= len(c.pixels) - c.width \
	)
}

// Strided, borrowed view for sprite sheets. Keep the parent handle pinned.
region :: proc(c: v.Canvas, r: v.Rect) -> (v.Canvas, bool) {
	if !valid(c) ||
	   r.x < 0 ||
	   r.y < 0 ||
	   r.w <= 0 ||
	   r.h <= 0 ||
	   r.x > c.width - r.w ||
	   r.y > c.height - r.h {return {}, false}
	start := r.y * c.stride + r.x
	return {c.pixels[start:][:c.stride * (r.h - 1) + r.w], r.w, r.h, c.stride}, true
}

tile :: proc(c: v.Canvas, w, h, index: int) -> (v.Canvas, bool) {
	if w <= 0 || h <= 0 || index < 0 || w > c.width || h > c.height {return {}, false}
	cols := c.width / w
	if index / cols >= c.height / h {return {}, false}
	return region(c, {index % cols * w, index / cols * h, w, h})
}

// Nearest-neighbor scale and straight-alpha blend onto an opaque display.
blit :: proc(dst, src: v.Canvas, r: v.Rect, opacity: u8 = 255) {
	if !valid(dst) ||
	   !valid(src) ||
	   opacity == 0 ||
	   r.w <= 0 ||
	   r.h <= 0 ||
	   r.w > int(max(i32)) ||
	   r.h > int(max(i32)) {return}
	if r.x >= dst.width || r.y >= dst.height || r.x <= -r.w || r.y <= -r.h {return}
	for y in max(0, r.y) ..< min(dst.height, r.y + r.h) {
		row := (y - r.y) * src.height / r.h * src.stride
		for x in max(0, r.x) ..< min(dst.width, r.x + r.w) {
			p := src.pixels[row + (x - r.x) * src.width / r.w]
			alpha := ((p >> 24) * u32(opacity) + 127) / 255
			if alpha == 0 {continue}
			ptr := &dst.pixels[y * dst.stride + x]
			if alpha == 255 {ptr^ = p; continue}
			out: u32 = 0xff000000
			for shift in 0 ..< 3 {
				k := uint(8 * shift)
				out |=
					((((p >> k) & 255) * alpha + ((ptr^ >> k) & 255) * (255 - alpha) + 127) /
						255) <<
					k
			}
			ptr^ = out
		}
	}
}
