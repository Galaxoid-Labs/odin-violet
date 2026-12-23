package library
import db "../../../violet/sqlite"
import "core:strings"

TITLE :: 100
BODY :: 4096
LIMIT :: 4
Note :: struct {
	id:                  i64,
	title:               [TITLE]byte,
	body:                [BODY]byte,
	modified:            [16]byte,
	title_len, body_len: int,
}
Page :: struct {
	notes: [LIMIT + 1]Note,
	count: int,
	more:  bool,
}

setup :: proc(d: db.Database) -> db.Error {
	return db.migrate(
		d,
		[]string {
			`
 CREATE TABLE notes(
 id INTEGER PRIMARY KEY,
 title TEXT NOT NULL, body TEXT NOT NULL,
 created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
 updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
 );
 CREATE INDEX recent ON notes(updated_at DESC,id DESC);
 CREATE VIRTUAL TABLE search USING fts5(title,body);
 CREATE TRIGGER added AFTER INSERT ON notes BEGIN
 INSERT INTO search(rowid,title,body) VALUES(new.id,new.title,new.body); END;
 CREATE TRIGGER edited AFTER UPDATE ON notes BEGIN
 UPDATE search SET title=new.title,body=new.body WHERE rowid=new.id; END;
 CREATE TRIGGER removed AFTER DELETE ON notes BEGIN DELETE FROM search WHERE rowid=old.id; END;
 `,
		},
	)
}

save :: proc(d: db.Database, n: ^Note) -> db.Error {
	t, b := string(n.title[:n.title_len]), string(n.body[:n.body_len])
	if n.id == 0 {
		db.exec(d, "INSERT INTO notes(title,body) VALUES(?,?)", t, b) or_return
		n.id = db.last_id(d)
	} else {
		db.exec(
			d,
			"UPDATE notes SET title=?,body=?,updated_at=CURRENT_TIMESTAMP WHERE id=?",
			t,
			b,
			n.id,
		) or_return
		if db.changes(d) != 1 {return .No_Row}
	}
	return .OK
}
remove :: proc(d: db.Database, id: i64) -> db.Error {
	if id == 0 {return .OK}
	return db.exec(d, "DELETE FROM notes WHERE id=?", id)
}

load :: proc(d: db.Database, page: ^Page, filter: string, offset: int) -> db.Error {
	page^ = {}
	sql :: "SELECT id,title,body,updated_at FROM notes "
	order :: " ORDER BY updated_at DESC,id DESC LIMIT ? OFFSET ?"
	s: db.Statement
	q := strings.trim_space(filter)
	if q == "" {
		s = db.query(d, sql + order, LIMIT + 1, offset) or_return
	} else {
		// Quote user input as a literal FTS phrase with a final prefix match.
		pattern: [260]byte
		pattern[0] = '"'
		used := 1
		for i in 0 ..< len(q) {
			if used > len(pattern) - 4 {return .Too_Large}
			if q[i] == '"' {pattern[used] = '"'; used += 1}
			pattern[used] = q[i]; used += 1
		}
		pattern[used], pattern[used + 1] = '"', '*'
		s = db.query(
			d,
			sql + "WHERE id IN (SELECT rowid FROM search WHERE search MATCH ?)" + order,
			string(pattern[:used + 2]),
			LIMIT + 1,
			offset,
		) or_return
	}
	defer db.close(s)
	for {
		row := db.next(s) or_return
		if !row {break}
		if page.count == LIMIT {page.more = true; break}
		n := &page.notes[page.count]
		n.id = db.integer(s, 0)
		t, b := db.text(s, 1), db.text(s, 2)
		if len(t) > TITLE || len(b) > BODY {return .Too_Large}
		n.title_len = copy(n.title[:], t)
		n.body_len = copy(n.body[:], b)
		copy(n.modified[:], db.text(s, 3))
		page.count += 1
	}
	return .OK
}
