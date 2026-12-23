// Launch twice with ID sdkfsprobe. First process deliberately abandons a write.
package main
import fs "../../violet/fs"
import db "../../violet/sqlite"
import "core:fmt"
name :: "sdkfsprobe.hot"

test :: proc() -> db.Error {
	exists := false
	exists, _ = fs.exists(name)
	d := db.open(name) or_return
	if !exists {
		db.script(
			d,
			`CREATE TABLE records(id INTEGER PRIMARY KEY, value BLOB);
 WITH RECURSIVE n(i) AS (VALUES(1) UNION ALL SELECT i+1 FROM n WHERE i<24)
 INSERT INTO records SELECT i,zeroblob(3900) FROM n;
 PRAGMA cache_size=3;
 BEGIN IMMEDIATE;
 UPDATE records SET value=randomblob(3900);`,
		) or_return
		journal, _ := fs.exists(name + "-journal")
		fmt.println("SQLRECOVERY abandoned", journal, db.changes(d))
		return .OK
	}
	count := db.scalar_int(d, "SELECT count(*) FROM records WHERE value=zeroblob(3900)") or_return
	report := db.scalar_text(d, "PRAGMA integrity_check") or_return
	defer delete(report)
	db.close(d) or_return
	fmt.println("SQLRECOVERY reopened", count, report)
	if count != 24 || report != "ok" {return .Corrupt}
	fs.remove(name)
	return .OK
}
main :: proc() {fmt.println("SQLRECOVERY result", test())}
