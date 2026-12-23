// Read-only VBDL contents. The SDK defines the mount point at build time.
package resources

import v ".."
import fs "../fs"
import "core:encoding/json"
import "core:strings"
import p "core:sys/posix"
import "core:unicode/utf8"

ROOT :: #config(VIOLET_BUNDLE_ROOT, "")
Info :: struct {
	id, title, version, backend, author, description, icon: string,
	resources:                                              []string,
}
File :: fs.File
read :: fs.read
read_at :: fs.read_at
read_exact :: fs.read_exact
seek :: fs.seek
close :: fs.close
file_info :: fs.file_info

valid :: proc(name: string) -> bool {
	if len(name) < 1 ||
	   len(name) > 502 ||
	   name[len(name) - 1] == '/' ||
	   !utf8.valid_string(name) {return false}
	for c in name {if c < 32 || c == 127 || c == '\\' {return false}}
	rest := name
	for len(rest) > 0 {
		part := strings.split_iterator(&rest, "/") or_else ""
		if part == "" || part[0] == '.' || part[len(part) - 1] == '~' {return false}
	}
	return true
}
@(private)
open_path :: proc(name: string, metadata: bool) -> (file: File, err: v.Error) {
	if ROOT == "" {return {}, .ENOENT} else {
		buf: [576]byte
		n := copy(buf[:], ROOT)
		n += copy(buf[n:], metadata ? "/info.json" : "/resources/")
		n += copy(buf[n:], name)
		if n >= len(buf) {return {}, .ENAMETOOLONG}
		fd := p.open(cstring(raw_data(buf[:])), {})
		if fd < 0 {return {}, p.errno()}
		return {fd = fd, valid = true}, .NONE
	}
}
open :: proc(name: string) -> (File, v.Error) {
	if !valid(name) {return {}, .EINVAL}
	return open_path(name, false)
}
@(private)
contents :: proc(
	file: File,
	limit: int,
	allocator := context.allocator,
) -> (
	data: []byte,
	err: v.Error,
) {
	info := fs.file_info(file) or_return
	if info.is_dir {return nil, .EISDIR}
	if info.size < 0 || info.size > i64(limit) {return nil, .EFBIG}
	bytes, ae := make([]byte, int(info.size), allocator)
	if ae != nil {return nil, .ENOMEM}
	err = fs.read_exact(file, bytes)
	if err != .NONE {delete(bytes, allocator); return nil, err}
	return bytes, .NONE
}
// Caller owns the returned slice.
load :: proc(
	name: string,
	limit := fs.DEFAULT_LIMIT,
	allocator := context.allocator,
) -> (
	data: []byte,
	err: v.Error,
) {
	f := open(name) or_return
	defer close(&f)
	return contents(f, limit, allocator)
}
// Supply an arena for metadata strings and the resource catalog.
info :: proc(allocator := context.allocator) -> (result: Info, err: v.Error) {
	file := open_path("", true) or_return
	defer close(&file)
	data := contents(file, 16 * 1024 * 1024) or_return
	defer delete(data)
	if json.unmarshal(data, &result, .JSON, allocator = allocator) != nil {return {}, .EINVAL}
	return
}
