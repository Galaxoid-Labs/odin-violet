package violet

import "core:encoding/json"
import p "core:sys/posix"

// Blocking IPv4 stream. Requires caps: net. Close the returned fd.
connect_tcp :: proc(ip: [4]u8, port: u16) -> (fd: p.FD, err: Error) {
	if port == 0 {return -1, .EINVAL}
	addr: p.sockaddr_in
	when ODIN_OS == .Darwin {addr.sin_len = size_of(addr)}
	addr.sin_family = .INET
	addr.sin_port = u16be(port)
	addr.sin_addr.s_addr = transmute(u32be)ip
	fd = p.socket(.INET, .STREAM)
	if fd < 0 {return -1, p.errno()}
	if p.connect(fd, cast(^p.sockaddr)&addr, size_of(addr)) == .FAIL {
		reason := p.errno()
		close(fd)
		return -1, reason
	}
	return
}

// Send one text request on an open agent channel. Read status, done or error
// messages with receive_frame. The temporary JSON bytes are released here.
send_prompt :: proc(fd: p.FD, prompt: string, allocator := context.allocator) -> Error {
	if len(prompt) == 0 {return .EINVAL}
	Request :: struct {
		prompt: string,
		images: [0]string,
	}
	data, err := json.marshal(Request{prompt = prompt}, allocator = allocator)
	if err != nil {return .EINVAL}
	defer delete(data, allocator)
	return send_frame(fd, data)
}
