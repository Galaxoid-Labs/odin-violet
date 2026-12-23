package violet_fs

import "core:encoding/endian"
import "core:encoding/json"
import "core:hash"
import "core:strings"

// Map malformed JSON to EINVAL. File errors retain their POSIX values.
save_json :: proc(name: string, value: any) -> Error {
	data, err := json.marshal(value)
	if err != nil {return .EINVAL}
	defer delete(data)
	return write_file(name, data)
}

load_json :: proc(
	name: string,
	dst: ^$T,
	limit := DEFAULT_LIMIT,
	allocator := context.allocator,
) -> Error {
	if dst == nil {return .EINVAL}
	data := read_file(name, limit) or_return
	defer delete(data)
	if json.unmarshal(data, dst, allocator = allocator) != nil {return .EINVAL}
	return .NONE
}

// Two alternating files. Each starts with CRC32, "OVJ1", and a u64 generation.
// The checksum covers everything after the first four bytes, including the generation.
// Keep one writer per journal. CRC32 detects damage, not deliberate modification.
@(private)
HEADER :: 16

@(private)
Latest :: struct {
	data:     []byte,
	sequence: u64,
	index:    int,
}

@(private)
slot_name :: proc(name: string, index: int) -> (string, Error) {
	buf: Path
	_, err := path_c(name, &buf)
	if err != .NONE {return "", err}
	path, ae := strings.concatenate({name, index == 0 ? ".a" : ".b"})
	if ae != nil {return "", .ENOMEM}
	return path, .NONE
}

@(private)
latest :: proc(name: string, limit: int) -> (best: Latest, err: Error) {
	if limit < 0 || limit > max(int) - HEADER {return {}, .EINVAL}
	found := false
	for i in 0 ..< 2 {
		path, pe := slot_name(name, i)
		if pe != .NONE {delete(best.data); return {}, pe}
		defer delete(path)
		data, re := read_file(path, limit + HEADER)
		if re == .ENOENT {continue}
		if re != .NONE {delete(best.data); return {}, re}
		found = true
		if len(data) >= HEADER &&
		   string(data[4:8]) == "OVJ1" &&
		   endian.unchecked_get_u32le(data) == hash.crc32(data[4:]) {
			seq := endian.unchecked_get_u64le(data[8:])
			if seq > best.sequence {
				delete(best.data)
				best = {data, seq, i}
				continue
			}
		}
		delete(data)
	}
	if best.sequence == 0 && found {return {}, .EIO}
	return best, .NONE
}

// Returns a borrowed slice of dst. ENOENT means no save, EIO means no intact copy.
load_snapshot :: proc(
	name: string,
	dst: []byte,
	limit := DEFAULT_LIMIT,
) -> (
	data: []byte,
	generation: u64,
	err: Error,
) {
	best := latest(name, limit) or_return
	if best.sequence == 0 {return nil, 0, .ENOENT}
	defer delete(best.data)
	if len(best.data) - HEADER > len(dst) {return nil, best.sequence, .ENOBUFS}
	n := copy(dst, best.data[HEADER:])
	return dst[:n], best.sequence, .NONE
}

// Sync the older slot directly. Even an interrupted write leaves the latest slot intact.
save_snapshot :: proc(name: string, src: []byte, limit := DEFAULT_LIMIT) -> Error {
	if limit < 0 {return .EINVAL}
	if len(src) > limit {return .EFBIG}
	best := latest(name, limit) or_return
	delete(best.data)
	if best.sequence == max(u64) {return .EOVERFLOW}
	index := best.sequence == 0 ? 0 : 1 - best.index
	path := slot_name(name, index) or_return
	defer delete(path)
	data, ae := make([]byte, HEADER + len(src))
	if ae != nil {return .ENOMEM}
	defer delete(data)
	copy(data[4:8], "OVJ1")
	_ = endian.put_u64(data[8:], .Little, best.sequence + 1)
	copy(data[HEADER:], src)
	_ = endian.put_u32(data, .Little, hash.crc32(data[4:]))
	f := open(path, .Replace) or_return
	err := write(f, data)
	if err == .NONE {err = flush(f)}
	closed := close(&f)
	return err == .NONE ? closed : err
}

// Remove both journal slots. Missing files are harmless.
remove_snapshot :: proc(name: string) -> Error {
	for i in 0 ..< 2 {
		path := slot_name(name, i) or_return
		defer delete(path)
		e := remove(path)
		if e != .NONE && e != .ENOENT {return e}
	}
	return .NONE
}
