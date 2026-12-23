package violet_fs

import "core:strings"

Usage :: struct {
	bytes: i64,
	files, directories: int,
}

// Sum logical file lengths under one root. This is not free space or block usage.
// Bound recursion on the relatively small worker stack.
usage :: proc(name: string, depth := 32) -> (total: Usage, err: Error) {
	if depth < 0 || depth > 32 {return {}, .EINVAL}
	info := stat(name) or_return
	if !info.is_dir {return {bytes = info.size, files = 1}, .NONE}
	if depth == 0 {return {}, .ELOOP}
	dir := open_dir(name) or_return
	defer close_dir(&dir)
	total.directories = 1
	for {
		entry := next(dir) or_return
		if entry == "" {break}
		child, ae := strings.concatenate({name, "/", entry})
		if ae != nil {return {}, .ENOMEM}
		defer delete(child)
		part := usage(child, depth-1) or_return
		total.bytes += part.bytes
		total.files += part.files
		total.directories += part.directories
	}
	return
}
