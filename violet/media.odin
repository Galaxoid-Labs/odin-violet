package violet

import "core:mem"
import p "core:sys/posix"
import raw "raw"

Audio :: struct {
	fd:       p.FD,
	channels: int,
}
open_audio :: proc(channels := 2) -> (out: Audio, err: Error) {
	if channels != 1 && channels != 2 {return {}, .EINVAL}
	fd := raw.open(.Audio, {.WRONLY}) or_return
	cfg := raw.Audio_Config{48000, u32(channels), .S16LE, 0}
	if raw.ioctl(fd, raw.AUDIO_IOC_CONFIG, &cfg) != 0 {
		reason := p.errno()
		close(fd)
		return {}, reason
	}
	return {fd, channels}, .NONE
}
play :: proc(out: Audio, samples: []i16) -> Error {
	if out.channels <= 0 || len(samples) % out.channels != 0 {return .EINVAL}
	return raw.write_all(out.fd, mem.slice_to_bytes(samples))
}
open_microphone :: proc() -> (p.FD, Error) {return raw.open(.Microphone)}
record :: proc(fd: p.FD, samples: []i16) -> (count: int, err: Error) {
	n := raw.read(fd, mem.slice_to_bytes(samples)) or_return
	if n % 2 != 0 {return 0, .EIO}
	return n / 2, .NONE
}
open_camera :: proc() -> (p.FD, Error) {return raw.open(.Camera)}
Frame :: struct {
	info: raw.Camera_Frame,
	data: []byte,
}
parse_frame :: proc(buf: []byte) -> (Frame, Error) {
	h: raw.Camera_Frame
	if len(buf) < size_of(h) {return {}, .EIO}
	copy(mem.ptr_to_bytes(&h), buf[:size_of(h)])
	if h.magic != raw.CAMERA_MAGIC || h.state & 255 == raw.CAMERA_FAILED {return {}, .EIO}
	if h.state & raw.CAMERA_TORN != 0 || h.state & 255 != raw.CAMERA_STREAMING {return {}, .EAGAIN}
	row := u64(h.width)
	switch h.format & 255 {
	case raw.CAMERA_RAW8:
	case raw.CAMERA_RAW10:
		row = (row + 3) / 4 * 5
	case:
		return {}, .EINVAL
	}
	if h.width == 0 || h.height == 0 || u64(h.stride) < row {return {}, .EINVAL}
	n := u64(h.stride) * u64(h.height)
	if n > u64(len(buf) - size_of(h)) {return {}, .ENOBUFS}
	return {h, buf[size_of(h):][:int(n)]}, .NONE
}
read_frame :: proc(fd: p.FD, buf: []byte) -> (frame: Frame, err: Error) {
	n := raw.read(fd, buf) or_return
	return parse_frame(buf[:n])
}
// Return the upper 8 bits of a raw Bayer sample.
sample :: proc(frame: Frame, x, y: int) -> (u8, bool) {
	h := frame.info
	if uint(x) >= uint(h.width) || uint(y) >= uint(h.height) {return 0, false}
	offset := x
	if h.format & 255 == raw.CAMERA_RAW10 {offset += x / 4}
	index := y * int(h.stride) + offset
	if uint(index) >= uint(len(frame.data)) {return 0, false}
	return frame.data[index], true
}
