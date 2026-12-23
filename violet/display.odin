package violet

import "core:mem"
import p "core:sys/posix"
import raw "raw"

Error :: p.Errno
Event :: raw.Input_Event
Event_Kind :: raw.Event_Kind
Lifecycle :: raw.Lifecycle
Key :: raw.Key
Rect :: struct {
	x, y, w, h: int,
}
Canvas :: struct {
	pixels:                []u32,
	width, height, stride: int,
}
Display :: struct {
	using canvas: Canvas,
	info:         raw.Surface_Info,
	fd:           p.FD,
}
open_display :: proc() -> (d: Display, err: Error) {
	fd := raw.open(.Screen, {.RDWR}) or_return
	defer if err != .NONE {p.close(fd)}
	info: raw.Surface_Info
	if raw.ioctl(fd, raw.SCREEN_IOC_INFO, &info) != 0 {return {}, p.errno()}
	if info.format != raw.PIXEL_FORMAT_BGRA8888 ||
	   info.stride_bytes % 4 != 0 ||
	   info.width == 0 ||
	   info.height == 0 ||
	   info.width > info.stride_bytes / 4 ||
	   u64(info.stride_bytes) * u64(info.height) > u64(info.buffer_bytes) {return {}, .EINVAL}
	addr := p.mmap(nil, uint(info.buffer_bytes), {.READ, .WRITE}, {.SHARED}, fd)
	if addr == p.MAP_FAILED {return {}, p.errno()}
	d.fd = fd
	d.info = info
	d.canvas = {
		([^]u32)(addr)[:int(info.buffer_bytes / 4)],
		int(info.width),
		int(info.height),
		int(info.stride_bytes / 4),
	}
	return
}
close_display :: proc(d: ^Display) {
	if d.pixels == nil {return}
	p.munmap(raw_data(d.pixels), uint(d.info.buffer_bytes))
	p.close(d.fd)
	d^ = {}
}
present :: proc(d: ^Display, area: Rect, wait := false) -> Error {
	if d.pixels == nil {return .EBADF}
	r := clip(area, d.width, d.height)
	if r.w == 0 || r.h == 0 {return .NONE}
	cmd := raw.Present_Rect{u32(r.x), u32(r.y), u32(r.w), u32(r.h), 0, u32(wait)}
	return raw.write_all(d.fd, mem.ptr_to_bytes(&cmd))
}
show :: proc(d: ^Display, wait := false) -> Error {
	return present(d, {0, 0, d.width, d.height}, wait)
}
vsync :: proc(d: ^Display, wait := false) -> (info: raw.Vsync_Info, err: Error) {
	if d.pixels == nil {return {}, .EBADF}
	req: u32 = wait ? raw.SCREEN_IOC_WAIT_VSYNC : raw.SCREEN_IOC_VSYNC_INFO
	if raw.ioctl(d.fd, req, &info) != 0 {err = p.errno()}
	return
}
open_events :: proc(nonblocking := false) -> (p.FD, Error) {
	flags: p.O_Flags
	if nonblocking {flags += {.NONBLOCK}}
	return raw.open(.Events, flags)
}
next_event :: proc(fd: p.FD) -> (e: Event, err: Error) {
	err = raw.read_exact(fd, mem.ptr_to_bytes(&e))
	return
}
lifecycle :: proc(e: Event) -> Lifecycle {
	return e.kind == .Lifecycle ? Lifecycle(e.value) : .Unknown
}
close :: proc(fd: p.FD) -> Error {
	if p.close(fd) == .FAIL {return p.errno()}
	return .NONE
}

wait_readable :: proc(fd: p.FD, timeout_ms: i32 = 0) -> (bool, Error) {
	item := p.pollfd {
		fd     = fd,
		events = {.IN},
	}
	n := p.poll(&item, 1, timeout_ms)
	if n < 0 {return false, p.errno()}
	if n > 0 && .IN not_in item.revents {return false, .EIO}
	return n > 0, .NONE
}
