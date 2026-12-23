package main
import nb "../../examples/sqlnotes/library"
import fs "../../violet/fs"
import db "../../violet/sqlite"
import "core:fmt"

sql_file :: "sdkfsprobe.sql"
sql_tests :: proc() {
	if err := sql_run();
	   err !=
	   .OK {fmt.println("SQLINFO", err); check("sqlite.complete", false)} else {check("sqlite.complete", true)}
}
sql_run :: proc() -> db.Error {
	fs.remove(sql_file)
	defer fs.remove(sql_file)
	_, bad := db.open("../x")
	check("sqlite.path", bad == .Invalid_Path)
	d := db.open(sql_file) or_return
	defer {if d != nil {db.close(d)}}
	check("sqlite.version", db.version() == "3.54.1")
	_, dup := db.open(sql_file)
	check("sqlite.duplicate", dup == .Busy)
	steps := []string {
		"CREATE TABLE a(id INTEGER PRIMARY KEY,t TEXT UNIQUE,b BLOB,x REAL,y INTEGER,z);",
		"CREATE TABLE child(parent INTEGER REFERENCES a(id)); CREATE VIRTUAL TABLE words USING fts5(body);",
	}
	db.migrate(d, steps) or_return
	check(
		"sqlite.migrate",
		db.migrate(d, steps) == .OK && db.migrate(d, steps[:1]) == .Newer_Schema,
	)
	bad_steps := []string{"", "", "CREATE TABLE nope(x); BAD SQL;"}
	check(
		"sqlite.migration_rollback",
		db.migrate(d, bad_steps) != .OK &&
		(db.scalar_int(d, "SELECT count(*) FROM sqlite_master WHERE name='nope'") or_return) == 0,
	)
	data := [3]byte{1, 0, 255}
	db.exec(
		d,
		"INSERT INTO a(t,b,x,y,z) VALUES(?,?,?,?,?)",
		"O'Neil 日本",
		data[:],
		f64(1.5),
		true,
		nil,
	) or_return
	check("sqlite.changes", db.changes(d) == 1 && db.last_id(d) == 1)
	check(
		"sqlite.unique",
		db.exec(d, "INSERT INTO a(t) VALUES(?)", "O'Neil 日本") == .Constraint &&
		db.extended_error(d) == 2067,
	)
	check("sqlite.foreign", db.exec(d, "INSERT INTO child VALUES(90)") == .Constraint)
	{
		s := db.query(d, "SELECT t,b,x,y,z FROM a WHERE id=?", 1) or_return
		defer db.close(s)
		check("sqlite.busy", db.close(d) == .Busy)
		check(
			"sqlite.columns",
			db.column_count(s) == 5 && db.column_name(s, 0) == "t" && db.read_only(s),
		)
		check("sqlite.row", db.next(s) or_return)
		check("sqlite.text", db.text(s, 0) == "O'Neil 日本")
		check("sqlite.blob", string(db.blob(s, 1)) == string(data[:]))
		check("sqlite.real", db.real(s, 2) == 1.5 && db.integer(s, 3) == 1)
		check("sqlite.null", db.kind(s, 4) == .Null)
		check("sqlite.end", !(db.next(s) or_return))
	}
	{
		s := db.prepare(d, "SELECT :v, ?, ?") or_return
		defer db.close(s)
		check("sqlite.named", db.parameter_index(s, ":v") == 1)
		db.bind_all(s, "", []byte{}, i64(5000000000)) or_return
		_ = db.next(s) or_return
		check(
			"sqlite.empty",
			db.kind(s, 0) == .Text && db.kind(s, 1) == .Blob && db.integer(s, 2) == 5000000000,
		)
		db.reset(s) or_return
		db.clear(s) or_return
		db.bind_value(s, 1, "a\x00b") or_return
		_ = db.next(s) or_return
		check("sqlite.reuse", db.text(s, 0) == "a\x00b" && db.kind(s, 2) == .Null)
	}
	check("sqlite.multi", db.exec(d, "select 1; select 2") == .Invalid_SQL)
	check("sqlite.range", db.exec(d, "select ?") == .Range)
	_, missing := db.scalar_int(d, "SELECT 1 WHERE 0")
	check("sqlite.missing", missing == .No_Row)
	check(
		"sqlite.json",
		(db.scalar_int(d, `SELECT json_extract('{"n":42}','$.n')`) or_return) == 42,
	)
	db.begin(d) or_return
	db.exec(d, "DELETE FROM a") or_return
	db.rollback(d) or_return
	check("sqlite.rollback", (db.scalar_int(d, "SELECT count(*) FROM a") or_return) == 1)
	err := db.transaction(
		d,
		proc(c: db.Database) -> db.Error {db.exec(c, "DELETE FROM a") or_return; return .Abort},
	)
	check(
		"sqlite.abort",
		err == .Abort &&
		!db.in_transaction(d) &&
		(db.scalar_int(d, "SELECT count(*) FROM a") or_return) == 1,
	)
	db.begin(d) or_return
	db.exec(d, "INSERT INTO words VALUES(?)", "hello violet") or_return
	db.commit(d) or_return
	check(
		"sqlite.fts",
		(db.scalar_int(d, "SELECT count(*) FROM words WHERE words MATCH ?", "viol*") or_return) ==
		1,
	)
	sql_extra(d) or_return
	mem := db.open_memory() or_return
	defer db.close(mem)
	db.backup(mem, d) or_return
	check("sqlite.backup", (db.scalar_int(mem, "SELECT count(*) FROM a") or_return) == 1)
	db.exec(d, "DELETE FROM a") or_return
	db.backup(d, mem) or_return
	check("sqlite.restore", (db.scalar_int(d, "SELECT count(*) FROM a") or_return) == 1)
	db.close(d) or_return
	d = nil
	d = db.open(sql_file, .Read) or_return
	check("sqlite.readonly", db.exec(d, "DELETE FROM a") == .Read_Only)
	check("sqlite.reopen", (db.scalar_int(d, "SELECT count(*) FROM a") or_return) == 1)
	report := db.scalar_text(d, "PRAGMA integrity_check") or_return
	defer delete(report)
	check("sqlite.integrity", report == "ok")
	return .OK
}

sql_extra :: proc(d: db.Database) -> db.Error {
	db.begin(d) or_return
	err := db.savepoint(
		d,
		proc(c: db.Database) -> db.Error {db.exec(c, "DELETE FROM a") or_return; return .Abort},
	)
	check(
		"sqlite.nested",
		err == .Abort &&
		db.in_transaction(d) &&
		(db.scalar_int(d, "SELECT count(*) FROM a") or_return) == 1,
	)
	db.commit(d) or_return
	{
		b := db.open_blob(d, "a", "b", 1, true) or_return
		defer db.close(b)
		src := [2]byte{4, 5}
		db.write_at(b, src[:], 1) or_return
		db.reopen_blob(b, 1) or_return
		dst: [2]byte
		db.read_at(b, dst[:], 1) or_return
		check(
			"sqlite.stream",
			dst == src && db.blob_size(b) == 3 && db.read_at(b, dst[:], 2) == .Range,
		)
	}
	{
		s := db.prepare(d, "SELECT b,t FROM a WHERE id=$id") or_return
		defer db.close(s)
		db.bind_named(s, "$id", 1) or_return
		_ = db.next(s) or_return
		idx, found := db.column_index(s, "t")
		check("sqlite.lookup", found && idx == 1 && db.column(s, idx).(string) == "O'Neil 日本")
		b := db.copy_blob(s, 0) or_return
		defer delete(b)
		t := db.copy_text(s, 1) or_return
		defer delete(t)
		db.reset(s) or_return
		check("sqlite.owned", t == "O'Neil 日本" && len(b) == 3 && b[1] == 4)
	}
	c := db.open_memory() or_return
	defer db.close(c)
	nb.setup(c) or_return
	n: nb.Note
	n.title_len = copy(n.title[:], "Orbit")
	n.body_len = copy(n.body[:], "stars in space")
	nb.save(c, &n) or_return
	page: nb.Page
	nb.load(c, &page, "sta", 0) or_return
	check(
		"sqlnotes.insert",
		page.count == 1 && page.notes[0].id == n.id && page.notes[0].modified[0] != 0,
	)
	n.body_len = copy(n.body[:], "blue ocean")
	nb.save(c, &n) or_return
	nb.load(c, &page, "sta", 0) or_return
	check("sqlnotes.reindex", page.count == 0)
	nb.load(c, &page, "blue oc", 0) or_return
	check("sqlnotes.phrase", page.count == 1)
	nb.load(c, &page, "blue OR ocean", 0) or_return
	check("sqlnotes.literal", page.count == 0)
	nb.remove(c, n.id) or_return
	nb.load(c, &page, "orbit", 0) or_return
	check(
		"sqlnotes.delete",
		page.count == 0 && (db.scalar_int(c, "SELECT count(*) FROM search") or_return) == 0,
	)
	for _ in 0 ..< nb.LIMIT + 1 {n.id = 0; nb.save(c, &n) or_return}
	nb.load(c, &page, "", 0) or_return
	check("sqlnotes.first", page.more && page.count == nb.LIMIT)
	nb.load(c, &page, "", nb.LIMIT) or_return
	check("sqlnotes.last", !page.more && page.count == 1)
	return .OK
}
