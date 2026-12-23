package preferences
import v ".."
import fs "../fs"
import "core:encoding/json"
LIMIT :: 65536
// Use a typed settings struct. Snapshot slots retain the last valid generation.
save :: proc(name: string, settings: any) -> v.Error {
	data, err := json.marshal(settings)
	if err != nil {return .EINVAL}
	defer delete(data)
	return fs.save_snapshot(name, data, LIMIT)
}
load :: proc(
	name: string,
	defaults: $T,
	allocator := context.allocator,
) -> (
	value: T,
	generation: u64,
	err: v.Error,
) {
	buf, ae := make([]byte, LIMIT)
	if ae != nil {return defaults, 0, .ENOMEM}
	defer delete(buf)
	data, gen, e := fs.load_snapshot(name, buf, LIMIT)
	if e == .ENOENT {return defaults, 0, .NONE}
	if e != .NONE {return defaults, 0, e}
	tmp := defaults
	if json.unmarshal(data, &tmp, allocator = allocator) != nil {return defaults, gen, .EINVAL}
	return tmp, gen, .NONE
}
reset :: proc(name: string, defaults: $T) -> v.Error {return save(name, defaults)}
