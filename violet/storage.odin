package violet
import p "core:sys/posix"
import raw "raw"

// Only a single name is accepted. VioletOS checks ownership against the app ID.
data_path :: proc(name: string, buf: ^[23]byte) -> (cstring, Error) {
	if len(name) < 1 || len(name) > 16 || name[0] == '.' {return nil, .EINVAL}
	for ch in name {
		if !(ch >= 'a' && ch <= 'z' ||
			   ch >= '0' && ch <= '9' ||
			   ch == '-' ||
			   ch == '_' ||
			   ch == '.') {
			return nil, .EINVAL
		}
	}
	copy(buf[:], "/data/")
	copy(buf[6:], name)
	buf[6 + len(name)] = 0
	return cstring(raw_data(buf[:])), .NONE
}
save :: proc(name: string, data: []byte) -> Error {
	if len(data) > 4096 {return .EFBIG}
	buf: [23]byte
	path := data_path(name, &buf) or_return
	fd := p.open(path, {.WRONLY, .CREAT, .TRUNC}, {.IRUSR, .IWUSR})
	if fd < 0 {return p.errno()}
	err := raw.write_all(fd, data)
	closed := close(fd)
	return err == .NONE ? closed : err
}
load :: proc(name: string, buf: []byte) -> (data: []byte, err: Error) {
	storage: [23]byte
	path := data_path(name, &storage) or_return
	fd := p.open(path, {})
	if fd < 0 {return nil, p.errno()}
	defer close(fd)
	used := 0
	for used < len(buf) {
		n := raw.read(fd, buf[used:]) or_return
		if n == 0 {return buf[:used], .NONE}
		used += n
	}
	extra: [1]byte
	n := raw.read(fd, extra[:]) or_return
	if n != 0 {return nil, .ENOBUFS}
	return buf, .NONE
}
