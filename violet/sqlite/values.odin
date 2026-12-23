package sqlite

import "core:strings"

bind_named :: proc(s: Statement, name: cstring, value: Value) -> Error {
	return bind_value(s, parameter_index(s, name), value)
}

column_index :: proc(s: Statement, name: string) -> (index: int, found: bool) {
	for i in 0 ..< column_count(s) {if column_name(s, i) == name {return i, true}}
	return -1, false
}

column :: proc(s: Statement, i: int) -> Value {
	switch kind(s, i) {
	case .Integer:
		return integer(s, i)
	case .Real:
		return real(s, i)
	case .Text:
		return text(s, i)
	case .Blob:
		return blob(s, i)
	case .Null:
		return nil
	}
	return nil
}

// These copies outlive the row. Release with delete using the same allocator.
copy_text :: proc(s: Statement, i: int, allocator := context.allocator) -> (string, Error) {
	if i < 0 || i >= int(sqlite3_data_count(s)) {return "", .Range}
	out, err := strings.clone(text(s, i), allocator)
	if err != nil {return "", .No_Memory}
	return out, .OK
}
copy_blob :: proc(s: Statement, i: int, allocator := context.allocator) -> ([]byte, Error) {
	if i < 0 || i >= int(sqlite3_data_count(s)) {return nil, .Range}
	b := blob(s, i)
	out, err := make([]byte, len(b), allocator)
	if err != nil {return nil, .No_Memory}
	copy(out, b)
	return out, .OK
}

Blob :: distinct rawptr
open_blob :: proc(
	d: Database,
	table, column_name: cstring,
	rowid: i64,
	writable := false,
) -> (
	Blob,
	Error,
) {
	b: Blob
	rc := sqlite3_blob_open(d, "main", table, column_name, rowid, writable ? 1 : 0, &b)
	return b, result(rc)
}
blob_size :: proc(b: Blob) -> int {return int(sqlite3_blob_bytes(b))}
reopen_blob :: proc(b: Blob, id: i64) -> Error {return result(sqlite3_blob_reopen(b, id))}
close_blob :: proc(b: Blob) -> Error {return result(sqlite3_blob_close(b))}
read_at :: proc(b: Blob, dst: []byte, offset: int) -> Error {
	if offset < 0 || len(dst) > blob_size(b) - offset {return .Range}
	return result(sqlite3_blob_read(b, raw_data(dst), i32(len(dst)), i32(offset)))
}
write_at :: proc(b: Blob, src: []byte, offset: int) -> Error {
	if offset < 0 || len(src) > blob_size(b) - offset {return .Range}
	return result(sqlite3_blob_write(b, raw_data(src), i32(len(src)), i32(offset)))
}

// Nest inside a transaction. The callback may return an error to undo just its own work.
savepoint :: proc(d: Database, body: proc(_: Database) -> Error) -> Error {
	exec(d, "SAVEPOINT violet_nested") or_return
	err := body(d)
	if err != .OK {
		exec(d, "ROLLBACK TO violet_nested") or_return
	}
	exec(d, "RELEASE violet_nested") or_return
	return err
}
