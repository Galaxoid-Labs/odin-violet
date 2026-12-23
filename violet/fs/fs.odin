// Paths are relative to /data, including the app ID. Violet enforces ownership.
package violet_fs

import "core:strings"
import p "core:sys/posix"
import raw "../raw"

Error :: p.Errno
Mode :: enum {Read, Update, Create, Replace, Append, Exclusive}
Origin :: enum {Start, Current, End}
File :: struct {
	fd: p.FD,
	valid: bool,
}
Info :: struct {
	size: i64,
	is_dir: bool,
}
Directory :: struct {handle: p.DIR}

MAX_PATH :: 1024
MAX_COMPONENT :: 255
DEFAULT_LIMIT :: 4*1024*1024

@(private)
Path :: [MAX_PATH+1]byte

// Reject ambiguous paths before passing any bytes to libc.
@(private)
path_c :: proc(name: string, buf: ^Path) -> (cstring, Error) {
	if len(name) == 0 || name[0] == '.' {return nil, .EINVAL}
	if len(name) > MAX_PATH-6 {return nil, .ENAMETOOLONG}
	start := 0
	for i in 0 ..= len(name) {
		if i < len(name) {
			if name[i] == 0 {return nil, .EINVAL}
			if name[i] != '/' {continue}
		}
		part := name[start:i]
		if len(part) == 0 || part == "." || part == ".." {return nil, .EINVAL}
		if len(part) > MAX_COMPONENT {return nil, .ENAMETOOLONG}
		start = i+1
	}
	copy(buf[:], "/data/")
	copy(buf[6:], name)
	buf[6+len(name)] = 0
	return cstring(raw_data(buf[:])), .NONE
}

open :: proc(name: string, mode: Mode = .Read) -> (file: File, error: Error) {
	buf: Path
	path := path_c(name, &buf) or_return
	flags: p.O_Flags
	switch mode {
	case .Read:      flags = {}
	case .Update:    flags = {.RDWR}
	case .Create:    flags = {.RDWR, .CREAT}
	case .Replace:   flags = {.WRONLY, .CREAT, .TRUNC}
	case .Append:    flags = {.WRONLY, .CREAT, .APPEND}
	case .Exclusive: flags = {.WRONLY, .CREAT, .EXCL}
	}
	fd := p.open(path, flags, {.IRUSR, .IWUSR})
	if fd < 0 {return {}, p.errno()}
	return {fd, true}, .NONE
}

close :: proc(f: ^File) -> Error {
	if f == nil || !f.valid {return .EBADF}
	fd := f.fd
	f^ = {}
	if p.close(fd) == .FAIL {return p.errno()}
	return .NONE
}

read :: proc(f: File, dst: []byte) -> (int, Error) {
	if !f.valid {return 0, .EBADF}
	return raw.read(f.fd, dst)
}

read_exact :: proc(f: File, dst: []byte) -> Error {
	if !f.valid {return .EBADF}
	return raw.read_exact(f.fd, dst)
}

write :: proc(f: File, src: []byte) -> Error {
	if !f.valid {return .EBADF}
	return raw.write_all(f.fd, src)
}

// Positional operations return partial counts and preserve the stream cursor.
read_at :: proc(f: File, dst: []byte, offset: i64) -> (int, Error) {
	if !f.valid {return 0, .EBADF}
	if offset < 0 {return 0, .EINVAL}
	for {
		n := p.pread(f.fd, raw_data(dst), uint(len(dst)), p.off_t(offset))
		if n >= 0 {return int(n), .NONE}
		if err := p.errno(); err != .EINTR {return 0, err}
	}
}

write_at :: proc(f: File, src: []byte, offset: i64) -> (int, Error) {
	if !f.valid {return 0, .EBADF}
	if offset < 0 {return 0, .EINVAL}
	for {
		n := p.pwrite(f.fd, raw_data(src), uint(len(src)), p.off_t(offset))
		if n >= 0 {return int(n), .NONE}
		if err := p.errno(); err != .EINTR {return 0, err}
	}
}

seek :: proc(f: File, offset: i64, origin: Origin = .Start) -> (i64, Error) {
	if !f.valid {return 0, .EBADF}
	whence: p.Whence
	switch origin {
	case .Start: whence = .SET
	case .Current: whence = .CUR
	case .End: whence = .END
	}
	pos := p.lseek(f.fd, p.off_t(offset), whence)
	if pos < 0 {return 0, p.errno()}
	return i64(pos), .NONE
}

truncate :: proc(f: File, size: i64) -> Error {
	if !f.valid {return .EBADF}
	if size < 0 {return .EINVAL}
	if p.ftruncate(f.fd, p.off_t(size)) == .FAIL {return p.errno()}
	return .NONE
}

flush :: proc(f: File) -> Error {
	if !f.valid {return .EBADF}
	if p.fsync(f.fd) == .FAIL {return p.errno()}
	return .NONE
}

file_info :: proc(f: File) -> (Info, Error) {
	if !f.valid {return {}, .EBADF}
	st: p.stat_t
	if p.fstat(f.fd, &st) == .FAIL {return {}, p.errno()}
	return {i64(st.st_size), p.S_ISDIR(st.st_mode)}, .NONE
}

stat :: proc(name: string) -> (info: Info, error: Error) {
	f := open(name) or_return
	defer close(&f)
	return file_info(f)
}

exists :: proc(name: string) -> (bool, Error) {
	_, err := stat(name)
	if err == .ENOENT {return false, .NONE}
	return err == .NONE, err
}

rename :: proc(from, to: string) -> Error {
	a, b: Path
	old := path_c(from, &a) or_return
	new_path := path_c(to, &b) or_return
	if from == to {
		_, err := stat(from)
		return err
	}
	if p.rename(old, new_path) != 0 {return p.errno()}
	return .NONE
}

remove :: proc(name: string) -> Error {
	buf: Path
	path := path_c(name, &buf) or_return
	if p.unlink(path) == .FAIL {return p.errno()}
	return .NONE
}

mkdir :: proc(name: string) -> Error {
	buf: Path
	path := path_c(name, &buf) or_return
	if p.mkdir(path, {.IRUSR, .IWUSR, .IXUSR}) == .FAIL {return p.errno()}
	return .NONE
}

mkdir_all :: proc(name: string) -> Error {
	buf: Path
	_ = path_c(name, &buf) or_return
	for i in 0 ..= len(name) {
		if i < len(name) && name[i] != '/' {continue}
		part := name[:i]
		if err := mkdir(part); err != .NONE {
			if err != .EEXIST {return err}
			info := stat(part) or_return
			if !info.is_dir {return .ENOTDIR}
		}
	}
	return .NONE
}

rmdir :: proc(name: string) -> Error {
	buf: Path
	path := path_c(name, &buf) or_return
	if p.rmdir(path) == .FAIL {return p.errno()}
	return .NONE
}

open_dir :: proc(name: string) -> (directory: Directory, error: Error) {
	buf: Path
	path := path_c(name, &buf) or_return
	d := p.opendir(path)
	if d == nil {return {}, p.errno()}
	return {d}, .NONE
}

// The name is borrowed until the next call or close_dir. Empty means end.
next :: proc(d: Directory) -> (string, Error) {
	if d.handle == nil {return "", .EBADF}
	for {
		p.set_errno(.NONE)
		ent := p.readdir(d.handle)
		if ent == nil {return "", p.errno()}
		name := string(cstring(&ent.d_name[0]))
		if name != "." && name != ".." {return name, .NONE}
	}
}

close_dir :: proc(d: ^Directory) -> Error {
	if d == nil || d.handle == nil {return .EBADF}
	handle := d.handle
	d.handle = nil
	if p.closedir(handle) == .FAIL {return p.errno()}
	return .NONE
}

// The caller owns the returned slice. A concurrent size change is an error.
read_file :: proc(name: string, limit := DEFAULT_LIMIT, allocator := context.allocator) -> (data: []byte, error: Error) {
	if limit < 0 {return nil, .EINVAL}
	f := open(name) or_return
	defer close(&f)
	info := file_info(f) or_return
	if info.is_dir {return nil, .EISDIR}
	if info.size < 0 || info.size > i64(limit) {return nil, .EFBIG}
	buf, ae := make([]byte, int(info.size), allocator)
	if ae != nil {return nil, .ENOMEM}
	err := read_exact(f, buf)
	if err == .NONE {
		extra: [1]byte
		count, re := read(f, extra[:])
		err = count != 0 ? .EFBIG : re
	}
	if err != .NONE {delete(buf, allocator); return nil, err}
	return buf, .NONE
}

append_file :: proc(name: string, data: []byte) -> Error {
	f := open(name, .Append) or_return
	err := write(f, data)
	closed := close(&f)
	return err == .NONE ? closed : err
}

// Replace via a synced sibling, never truncate the destination on a write error.
write_file :: proc(name: string, data: []byte) -> Error {
	return publish(name, data, {})
}

// Copy in bounded chunks. A read error leaves the original destination alone.
copy_file :: proc(from, to: string) -> Error {
	if from == to {return .EINVAL}
	source := open(from) or_return
	defer close(&source)
	info := file_info(source) or_return
	if info.is_dir {return .EISDIR}
	return publish(to, nil, source)
}

@(private)
publish :: proc(name: string, data: []byte, source: File) -> Error {
	buf: Path
	_ = path_c(name, &buf) or_return
	temp, alloc_err := strings.concatenate({name, ".tmp"}, context.allocator)
	if alloc_err != nil {return .ENOMEM}
	defer delete(temp)
	f := open(temp, .Exclusive) or_return
	success := false
	defer if !success {remove(temp)}
	err: Error
	if source.valid {
		chunk: [16384]byte
		for {
			n, re := read(source, chunk[:])
			if re != .NONE || n == 0 {err = re; break}
			err = write(f, chunk[:n])
			if err != .NONE {break}
		}
	} else {
		err = write(f, data)
	}
	if err == .NONE {err = flush(f)}
	closed := close(&f)
	if err != .NONE {return err}
	if closed != .NONE {return closed}
	rename(temp, name) or_return
	success = true
	published := open(name) or_return
	defer close(&published)
	return flush(published)
}
