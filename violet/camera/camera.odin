package camera
import v ".."
import im "../images"
import raw "../raw"
import p "core:sys/posix"
BUFFER_SIZE :: size_of(raw.Camera_Frame) + 4096 * 1024
Camera :: struct {
	fd:       p.FD,
	opened:   bool,
	buffer:   []byte,
	sequence: u32,
	seen:     bool,
}
Frame :: v.Frame
parse :: v.parse_frame
sample :: v.sample
save :: im.save
open :: proc(cam: ^Camera, buffer: []byte) -> v.Error {
	if cam.opened {return .EBUSY}
	if len(buffer) < size_of(raw.Camera_Frame) {return .ENOBUFS}
	fd := v.open_camera() or_return
	cam^ = {
		fd     = fd,
		opened = true,
		buffer = buffer,
	}
	return .NONE
}
close :: proc(cam: ^Camera) {if cam.opened {v.close(cam.fd); cam^ = {}}}
capture :: proc(cam: ^Camera, fresh := true) -> (frame: Frame, err: v.Error) {
	if !cam.opened {return {}, .EBADF}
	frame = v.read_frame(cam.fd, cam.buffer) or_return
	if fresh && cam.seen && cam.sequence == frame.info.sequence {return {}, .EAGAIN}
	cam.sequence = frame.info.sequence; cam.seen = true
	return
}
// One RGB pixel per 2x2 Bayer cell. Destination dimensions select preview resolution.
convert :: proc(dst: v.Canvas, f: Frame, grey := false, mirror := false) -> bool {
	w, h := int(f.info.width) / 2, int(f.info.height) / 2
	if w < 1 || h < 1 || !im.valid(dst) {return false}
	fmt := f.info.format & 255
	if fmt != raw.CAMERA_RAW8 && fmt != raw.CAMERA_RAW10 {return false}
	order := int((f.info.format >> 8) & 255)
	if order > 3 {return false}
	for y in 0 ..< dst.height {
		for x in 0 ..< dst.width {
			sx := 2 * ((mirror ? dst.width - 1 - x : x) * w / dst.width)
			sy := 2 * (y * h / dst.height)
			values: [4]u32
			for &v8, i in values {
				px, ok := sample(f, sx + i % 2, sy + i / 2)
				if !ok {return false}
				v8 = u32(px)
			}
			r, b := values[order], values[3 - order]
			g := (values[0] + values[1] + values[2] + values[3] - r - b) / 2
			if grey {g = (77 * r + 150 * g + 29 * b) >> 8; r, b = g, g}
			dst.pixels[y * dst.stride + x] = 0xff000000 | r << 16 | g << 8 | b
		}
	}
	return true
}
preview :: proc(cam: ^Camera, dst: v.Canvas, grey := false, mirror := false) -> v.Error {
	f := capture(cam) or_return
	if !convert(dst, f, grey, mirror) {return .EINVAL}
	return .NONE
}
