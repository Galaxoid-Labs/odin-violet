package images
import v ".."
import assets "../assets"
import fs "../fs"
import img "core:image"
import "core:image/png"
import "core:image/qoi"
Cache :: assets.Store
Handle :: assets.Handle
init :: assets.init
destroy :: assets.destroy
acquire :: assets.load_image
release :: assets.release
trim :: assets.trim
image :: assets.image
resource :: assets.resource
file :: assets.file
embedded :: assets.embedded
Format :: enum {
	PNG,
	QOI,
}
Rotation :: enum {
	None,
	Clockwise,
	Half,
	Counterclockwise,
}
valid :: proc(c: v.Canvas) -> bool {return(
		c.width > 0 &&
		c.height > 0 &&
		c.stride >= c.width &&
		len(c.pixels) >= c.width &&
		c.height - 1 <= (len(c.pixels) - c.width) / c.stride \
	)}
create :: proc(w, h: int, allocator := context.allocator) -> (v.Canvas, v.Error) {
	if w <= 0 || h <= 0 || w > 16777216 / h {return {}, .EINVAL}
	px, err := make([]u32, w * h, allocator)
	if err != nil {return {}, .ENOMEM}
	return {px, w, h, w}, .NONE
}
free :: proc(c: ^v.Canvas, allocator := context.allocator) {delete(c.pixels, allocator); c^ = {}}
crop :: proc(c: v.Canvas, r: v.Rect) -> (v.Canvas, bool) {
	if !valid(c) ||
	   r.x < 0 ||
	   r.y < 0 ||
	   r.w <= 0 ||
	   r.h <= 0 ||
	   r.x > c.width - r.w ||
	   r.y > c.height - r.h {return {}, false}
	return assets.region(c, r)
}
// Nearest neighbour scale, clockwise rotation and optional horizontal mirror.
transform :: proc(dst, src: v.Canvas, rotation: Rotation = .None, mirror := false) -> bool {
	if !valid(dst) || !valid(src) {return false}
	d, s := uintptr(raw_data(dst.pixels)), uintptr(raw_data(src.pixels))
	if d < s + uintptr(len(src.pixels)) * 4 && s < d + uintptr(len(dst.pixels)) * 4 {return false}
	w, h := src.width, src.height
	if rotation == .Clockwise || rotation == .Counterclockwise {w, h = h, w}
	for y in 0 ..< dst.height {
		for x in 0 ..< dst.width {
			u := (mirror ? dst.width - 1 - x : x) * w / dst.width
			t := y * h / dst.height
			a, b := u, t
			switch rotation {
			case .None:
			case .Clockwise:
				a, b = t, src.height - 1 - u
			case .Half:
				a, b = src.width - 1 - u, src.height - 1 - t
			case .Counterclockwise:
				a, b = src.width - 1 - t, u
			}
			dst.pixels[y * dst.stride + x] = src.pixels[b * src.stride + a]
		}
	}
	return true
}
resize :: proc(
	src: v.Canvas,
	w, h: int,
	rotation: Rotation = .None,
	mirror := false,
	allocator := context.allocator,
) -> (
	out: v.Canvas,
	err: v.Error,
) {
	if !valid(src) {return {}, .EINVAL}
	out = create(w, h, allocator) or_return
	transform(out, src, rotation, mirror)
	return
}
encode :: proc(
	c: v.Canvas,
	format: Format = .PNG,
	allocator := context.allocator,
) -> (
	data: [dynamic]byte,
	err: v.Error,
) {
	if !valid(c) || c.width > 16777216 / c.height {return nil, .EINVAL}
	im := img.Image {
		width    = c.width,
		height   = c.height,
		channels = 4,
		depth    = 8,
	}
	im.pixels = make([dynamic]byte, c.width * c.height * 4)
	defer delete(im.pixels)
	for y in 0 ..< c.height {
		for x in 0 ..< c.width {
			q := c.pixels[y * c.stride + x]
			i := (y * c.width + x) * 4
			im.pixels[i] = u8(
				q >> 16,
			); im.pixels[i + 1] = u8(q >> 8); im.pixels[i + 2] = u8(q); im.pixels[i + 3] = u8(q >> 24)
		}
	}
	data = make([dynamic]byte, 0, allocator)
	ok := false
	switch format {
	case .PNG:
		ok = png.save_to_buffer(&data, &im, allocator = allocator) == nil
	case .QOI:
		ok = qoi.save_to_buffer(&data, &im, allocator = allocator) == nil
	}
	if !ok {delete(data); return nil, .EIO}
	return
}
save :: proc(name: string, c: v.Canvas, format: Format = .PNG) -> v.Error {
	bytes := encode(c, format) or_return
	defer delete(bytes)
	return fs.write_file(name, bytes[:])
}
