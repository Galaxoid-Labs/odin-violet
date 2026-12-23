package violet

import "core:mem"
import p "core:sys/posix"
import raw "raw"

open_bluetooth :: proc() -> (p.FD, Error) {return raw.open(.Bluetooth, {.RDWR, .NONBLOCK})}
scan :: proc(fd: p.FD, enable: bool) -> Error {return send_line(
		fd,
		enable ? "scan on" : "scan off",
	)}
read_line :: proc(fd: p.FD, buf: []byte) -> (text: string, err: Error) {
	n := raw.read(fd, buf) or_return
	if n == 0 {return "", .EIO}
	if buf[n - 1] != '\n' {return "", .ENOBUFS}
	return string(buf[:n - 1]), .NONE
}
open_gpu :: proc() -> (p.FD, Error) {
	fd, err := raw.open(.Render, {.RDWR})
	if err == .ENOENT {return raw.open(.GPU, {.RDWR})}
	return fd, err
}
gpu_id :: proc(fd: p.FD) -> (chip: u64, err: Error) {
	query := raw.GPU_Param {
		pipe  = 1,
		param = 3,
	}
	if raw.ioctl(fd, raw.MSM_GET_PARAM, &query) != 0 {return 0, p.errno()}
	return query.value, .NONE
}
open_agent :: proc() -> (p.FD, Error) {return raw.open(.Agent, {.RDWR})}
// Send a JSON header or one image body. Request and response lengths are little endian.
send_frame :: proc(fd: p.FD, data: []byte) -> Error {
	if len(data) > 0xffffffff {return .EINVAL}
	n := u32le(len(data))
	raw.write_all(fd, mem.ptr_to_bytes(&n)) or_return
	return raw.write_all(fd, data)
}
receive_frame :: proc(fd: p.FD, buf: []byte) -> (data: []byte, err: Error) {
	n: u32le
	raw.read_exact(fd, mem.ptr_to_bytes(&n)) or_return
	if int(n) > min(len(buf), 1 << 20) {return nil, .ENOBUFS}
	data = buf[:int(n)]
	raw.read_exact(fd, data) or_return
	return
}
