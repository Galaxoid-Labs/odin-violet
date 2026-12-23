package sqlite

Database :: distinct rawptr
Statement :: distinct rawptr

foreign import lib "system:sqlite3"
@(default_calling_convention = "c")
foreign lib {
	sqlite3_blob_open :: proc(db: Database, schema, table, column: cstring, id: i64, write: i32, blob: ^Blob) -> i32 ---
	sqlite3_blob_bytes :: proc(blob: Blob) -> i32 ---
	sqlite3_blob_read :: proc(blob: Blob, data: rawptr, n, offset: i32) -> i32 ---
	sqlite3_blob_write :: proc(blob: Blob, data: rawptr, n, offset: i32) -> i32 ---
	sqlite3_blob_reopen :: proc(blob: Blob, id: i64) -> i32 ---
	sqlite3_blob_close :: proc(blob: Blob) -> i32 ---
	sqlite3_open_v2 :: proc(p0: cstring, p1: ^Database, p2: i32, p3: rawptr) -> i32 ---
	sqlite3_close :: proc(p0: Database) -> i32 ---
	sqlite3_errmsg :: proc(p0: Database) -> cstring ---
	sqlite3_extended_errcode :: proc(p0: Database) -> i32 ---
	sqlite3_libversion :: proc() -> cstring ---
	sqlite3_changes64 :: proc(p0: Database) -> i64 ---
	sqlite3_last_insert_rowid :: proc(p0: Database) -> i64 ---
	sqlite3_get_autocommit :: proc(p0: Database) -> i32 ---
	sqlite3_limit :: proc(p0: Database, p1: i32, p2: i32) -> i32 ---
	sqlite3_exec :: proc(p0: Database, p1: cstring, p2: rawptr, p3: rawptr, p4: rawptr) -> i32 ---
	sqlite3_prepare_v2 :: proc(p0: Database, p1: rawptr, p2: i32, p3: ^Statement, p4: ^[^]byte) -> i32 ---
	sqlite3_step :: proc(p0: Statement) -> i32 ---
	sqlite3_reset :: proc(p0: Statement) -> i32 ---
	sqlite3_clear_bindings :: proc(p0: Statement) -> i32 ---
	sqlite3_finalize :: proc(p0: Statement) -> i32 ---
	sqlite3_bind_parameter_count :: proc(p0: Statement) -> i32 ---
	sqlite3_bind_parameter_index :: proc(p0: Statement, p1: cstring) -> i32 ---
	sqlite3_bind_null :: proc(p0: Statement, p1: i32) -> i32 ---
	sqlite3_bind_int64 :: proc(p0: Statement, p1: i32, p2: i64) -> i32 ---
	sqlite3_bind_double :: proc(p0: Statement, p1: i32, p2: f64) -> i32 ---
	sqlite3_bind_text :: proc(p0: Statement, p1: i32, p2: rawptr, p3: i32, p4: rawptr) -> i32 ---
	sqlite3_bind_blob :: proc(p0: Statement, p1: i32, p2: rawptr, p3: i32, p4: rawptr) -> i32 ---
	sqlite3_bind_zeroblob :: proc(p0: Statement, p1: i32, p2: i32) -> i32 ---
	sqlite3_column_count :: proc(p0: Statement) -> i32 ---
	sqlite3_column_type :: proc(p0: Statement, p1: i32) -> i32 ---
	sqlite3_column_bytes :: proc(p0: Statement, p1: i32) -> i32 ---
	sqlite3_column_int64 :: proc(p0: Statement, p1: i32) -> i64 ---
	sqlite3_column_double :: proc(p0: Statement, p1: i32) -> f64 ---
	sqlite3_column_text :: proc(p0: Statement, p1: i32) -> [^]byte ---
	sqlite3_column_blob :: proc(p0: Statement, p1: i32) -> [^]byte ---
	sqlite3_column_name :: proc(p0: Statement, p1: i32) -> cstring ---
	sqlite3_backup_init :: proc(p0: Database, p1: cstring, p2: Database, p3: cstring) -> rawptr ---
	sqlite3_backup_step :: proc(p0: rawptr, p1: i32) -> i32 ---
	sqlite3_backup_finish :: proc(p0: rawptr) -> i32 ---
	sqlite3_errcode :: proc(p0: Database) -> i32 ---
	sqlite3_db_handle :: proc(p0: Statement) -> Database ---
	sqlite3_stmt_readonly :: proc(p0: Statement) -> i32 ---
	sqlite3_data_count :: proc(p0: Statement) -> i32 ---
	sqlite3_errstr :: proc(p0: i32) -> cstring ---
	sqlite3_total_changes64 :: proc(p0: Database) -> i64 ---
}
