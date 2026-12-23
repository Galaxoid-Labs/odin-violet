// Single owner thread. Release each successful open and prepare exactly once.
package sqlite
import "core:fmt"
import "core:strings"

Error :: enum i32 {
	OK,
	Error,
	Internal,
	Permission,
	Abort,
	Busy,
	Locked,
	No_Memory,
	Read_Only,
	Interrupt,
	IO,
	Corrupt,
	Not_Found,
	Full,
	Cannot_Open,
	Protocol,
	Empty,
	Schema,
	Too_Large,
	Constraint,
	Mismatch,
	Misuse,
	No_LFS,
	Auth,
	Format,
	Range,
	Not_Database,
	Notice,
	Warning,
	No_Row = 101,
	Invalid_Path,
	Invalid_SQL,
	Newer_Schema,
}
Mode :: enum {
	Create,
	Update,
	Read,
}
Kind :: enum i32 {
	Integer = 1,
	Real,
	Text,
	Blob,
	Null,
}
Value :: union {
	int,
	i64,
	f64,
	bool,
	string,
	[]byte,
}
Transaction :: enum {
	Deferred,
	Immediate,
	Exclusive,
}

@(private)
files: [16]struct {
	db:   Database,
	path: [1024]byte,
}
@(private)
result :: proc(rc: i32) -> Error {return Error(rc & 255)}
version :: proc() -> string {return string(sqlite3_libversion())}
message :: proc(d: Database) -> string {return string(sqlite3_errmsg(d))}
extended_error :: proc(d: Database) -> i32 {return sqlite3_extended_errcode(d)}
description :: proc(err: Error) -> string {
	#partial switch err {
	case .Invalid_Path:
		return "Invalid database path"
	case .Invalid_SQL:
		return "Expected one SQL statement"
	case .Newer_Schema:
		return "Database schema is newer than this application"
	case .No_Row:
		return "No row"
	case:
		return string(sqlite3_errstr(i32(err)))
	}
}
changes :: proc(d: Database) -> i64 {return sqlite3_changes64(d)}
total_changes :: proc(d: Database) -> i64 {return sqlite3_total_changes64(d)}
last_id :: proc(d: Database) -> i64 {return sqlite3_last_insert_rowid(d)}
in_transaction :: proc(d: Database) -> bool {return sqlite3_get_autocommit(d) == 0}

@(private)
connect :: proc(path: cstring, flags: i32) -> (database: Database, status: Error) {
	d: Database
	err := result(sqlite3_open_v2(path, &d, flags, nil))
	if err != .OK {sqlite3_close(d); return nil, err}
	sqlite3_limit(d, 7, 0) // SQLITE_LIMIT_ATTACHED
	return d, .OK
}
open_memory :: proc() -> (database: Database, status: Error) {return connect(":memory:", 6)}
open :: proc(name: string, mode: Mode = .Create) -> (database: Database, status: Error) {
	if len(name) == 0 || len(name) > 1009 || name[0] == '.' {return nil, .Invalid_Path}
	start := 0
	for i in 0 ..= len(name) {
		if i < len(name) {
			if name[i] == 0 {return nil, .Invalid_Path}
			if name[i] != '/' {continue}
		}
		part := name[start:i]
		if part == "" || part == "." || part == ".." || len(part) > 247 {return nil, .Invalid_Path}
		start = i + 1
	}
	slot := -1
	for &f, i in files {
		if f.db == nil {slot = i; continue}
		if string(cstring(&f.path[6])) == name {return nil, .Busy}
	}
	if slot < 0 {return nil, .Full}
	f := &files[slot]
	copy(f.path[:], "/data/")
	copy(f.path[6:], name)
	f.path[6 + len(name)] = 0
	flags := [Mode]i32 {
		.Create = 6,
		.Update = 2,
		.Read   = 1,
	}
	d := connect(cstring(&f.path[0]), flags[mode]) or_return
	f.db = d
	return d, .OK
}
close_db :: proc(d: Database) -> Error {
	if d == nil {return .OK}
	err := result(sqlite3_close(d))
	if err == .OK {for &f in files {if f.db == d {f.db = nil; break}}}
	return err
}
finalize :: proc(s: Statement) -> Error {return result(sqlite3_finalize(s))}
close :: proc {
	close_db,
	finalize,
	close_blob,
}
reset :: proc(s: Statement) -> Error {return result(sqlite3_reset(s))}
clear :: proc(s: Statement) -> Error {return result(sqlite3_clear_bindings(s))}
parameter_count :: proc(s: Statement) -> int {return int(sqlite3_bind_parameter_count(s))}
parameter_index :: proc(s: Statement, name: cstring) -> int {return int(
		sqlite3_bind_parameter_index(s, name),
	)}
read_only :: proc(s: Statement) -> bool {return sqlite3_stmt_readonly(s) != 0}

prepare :: proc(d: Database, sql: string) -> (statement: Statement, status: Error) {
	if len(sql) == 0 ||
	   len(sql) > int(max(i32)) ||
	   strings.contains(sql, "\x00") {return nil, .Invalid_SQL}
	s: Statement
	tail: [^]byte
	rc := sqlite3_prepare_v2(d, raw_data(sql), i32(len(sql)), &s, &tail)
	if rc != 0 {return nil, result(rc)}
	used := int(uintptr(tail) - uintptr(raw_data(sql)))
	if s == nil ||
	   strings.trim_space(sql[used:]) != "" {sqlite3_finalize(s); return nil, .Invalid_SQL}
	return s, .OK
}

bind_value :: proc(s: Statement, index: int, value: Value) -> Error {
	if index < 1 || index > parameter_count(s) {return .Range}
	i := i32(index)
	transient := rawptr(max(uintptr))
	switch v in value {
	case nil:
		return result(sqlite3_bind_null(s, i))
	case int:
		return result(sqlite3_bind_int64(s, i, i64(v)))
	case i64:
		return result(sqlite3_bind_int64(s, i, v))
	case bool:
		return result(sqlite3_bind_int64(s, i, v ? 1 : 0))
	case f64:
		return result(sqlite3_bind_double(s, i, v))
	case string:
		if len(v) > int(max(i32)) {return .Too_Large}
		if len(v) ==
		   0 {return result(sqlite3_bind_text(s, i, raw_data(string(" ")), 0, transient))}
		return result(sqlite3_bind_text(s, i, raw_data(v), i32(len(v)), transient))
	case []byte:
		if len(v) > int(max(i32)) {return .Too_Large}
		if len(v) == 0 {return result(sqlite3_bind_zeroblob(s, i, 0))}
		return result(sqlite3_bind_blob(s, i, raw_data(v), i32(len(v)), transient))
	}
	return .Mismatch
}
bind_all :: proc(s: Statement, args: ..Value) -> Error {
	if len(args) != parameter_count(s) {return .Range}
	for value, i in args {bind_value(s, i + 1, value) or_return}
	return .OK
}
query :: proc(d: Database, sql: string, args: ..Value) -> (statement: Statement, status: Error) {
	s := prepare(d, sql) or_return
	if err := bind_all(s, ..args); err != .OK {close(s); return nil, err}
	return s, .OK
}
next :: proc(s: Statement) -> (has_row: bool, status: Error) {
	rc := sqlite3_step(s)
	if rc == 100 {return true, .OK}
	if rc == 101 {return false, .OK}
	return false, result(rc)
}
execute :: proc(s: Statement) -> Error {
	for {row := next(s) or_return; if !row {return .OK}}
}
exec :: proc(d: Database, sql: string, args: ..Value) -> Error {
	s := query(d, sql, ..args) or_return
	defer close(s)
	return execute(s)
}
script :: proc(d: Database, sql: string) -> Error {
	if strings.contains(sql, "\x00") {return .Invalid_SQL}
	c, err := strings.clone_to_cstring(sql)
	if err != nil {return .No_Memory}
	defer delete(c)
	return result(sqlite3_exec(d, c, nil, nil, nil))
}
column_count :: proc(s: Statement) -> int {return int(sqlite3_column_count(s))}
column_name :: proc(s: Statement, i: int) -> string {if i < 0 || i >= column_count(s) {return ""}
	return string(sqlite3_column_name(s, i32(i)))}
kind :: proc(s: Statement, i: int) -> Kind {if i < 0 || i >= int(sqlite3_data_count(s)) {return(
			.Null \
		)}
	return Kind(sqlite3_column_type(s, i32(i)))}
integer :: proc(s: Statement, i: int) -> i64 {return sqlite3_column_int64(s, i32(i))}
real :: proc(s: Statement, i: int) -> f64 {return sqlite3_column_double(s, i32(i))}
text :: proc(s: Statement, i: int) -> string {
	p := sqlite3_column_text(s, i32(i))
	return string(p[:sqlite3_column_bytes(s, i32(i))])
}
blob :: proc(s: Statement, i: int) -> []byte {
	p := sqlite3_column_blob(s, i32(i))
	return p[:sqlite3_column_bytes(s, i32(i))]
}
scalar_int :: proc(d: Database, sql: string, args: ..Value) -> (value_out: i64, status: Error) {
	s := query(d, sql, ..args) or_return
	defer close(s)
	row := next(s) or_return
	if !row {return 0, .No_Row}
	return integer(s, 0), .OK
}
scalar_text :: proc(
	d: Database,
	sql: string,
	args: ..Value,
	allocator := context.allocator,
) -> (
	value_out: string,
	status: Error,
) {
	s := query(d, sql, ..args) or_return
	defer close(s)
	row := next(s) or_return
	if !row {return "", .No_Row}
	out, err := strings.clone(text(s, 0), allocator)
	if err != nil {return "", .No_Memory}
	return out, .OK
}
begin :: proc(d: Database, mode: Transaction = .Immediate) -> Error {
	sql := [Transaction]string {
		.Deferred  = "BEGIN",
		.Immediate = "BEGIN IMMEDIATE",
		.Exclusive = "BEGIN EXCLUSIVE",
	}
	return exec(d, sql[mode])
}
commit :: proc(d: Database) -> Error {return exec(d, "COMMIT")}
rollback :: proc(d: Database) -> Error {return exec(d, "ROLLBACK")}
transaction :: proc(
	d: Database,
	body: proc(_: Database) -> Error,
	mode: Transaction = .Immediate,
) -> Error {
	begin(d, mode) or_return
	defer {if in_transaction(d) {rollback(d)}}
	body(d) or_return
	return commit(d)
}
migrate :: proc(d: Database, steps: []string) -> Error {
	version_number := scalar_int(d, "PRAGMA user_version") or_return
	if version_number < 0 || version_number > i64(len(steps)) {return .Newer_Schema}
	if int(version_number) == len(steps) {return .OK}
	begin(d) or_return
	defer {if in_transaction(d) {rollback(d)}}
	for sql in steps[version_number:] {script(d, sql) or_return}
	buf: [48]byte
	exec(d, fmt.bprintf(buf[:], "PRAGMA user_version = %d", len(steps))) or_return
	return commit(d)
}
// Replace destination with a consistent copy of source.
backup :: proc(destination, source: Database) -> Error {
	if destination == source ||
	   in_transaction(destination) ||
	   in_transaction(source) {return .Misuse}
	b := sqlite3_backup_init(destination, "main", source, "main")
	if b == nil {return result(sqlite3_errcode(destination))}
	rc := sqlite3_backup_step(b, -1)
	err := result(sqlite3_backup_finish(b))
	return rc == 101 ? err : result(rc)
}
