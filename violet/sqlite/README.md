# SQLite for VioletOS

Use this package for local relational data, transactional saves and offline
search. [SQL Notes](../../examples/sqlnotes) demonstrates a paged list, Studio
editing and an FTS5 index. Run `./preview.sh sqlnotes`. The database is
/data/sdksqlnotes.db. The original Notes app continues to use sdknotes.book.

## A small working app

Save this as main.odin in an examples subdirectory. Run
`./preview.sh examples/myapp myapp core`. Use an unused ID and adjust the
database prefix to match it. No manifest permission is needed for app files.

```odin
package main

import "core:fmt"
import db "../../violet/sqlite"

run :: proc() -> db.Error {
    d := db.open("myapp.db") or_return
    defer db.close(d)

    db.migrate(d, []string{
        "CREATE TABLE IF NOT EXISTS tasks(id INTEGER PRIMARY KEY, title TEXT UNIQUE, done INTEGER DEFAULT 0)",
    }) or_return
    db.exec(d, "INSERT OR IGNORE INTO tasks(title) VALUES(?)", "Draw a comet") or_return

    rows := db.query(d, "SELECT id, title FROM tasks WHERE done = ? ORDER BY id", false) or_return
    defer db.close(rows)
    for {
        row := db.next(rows) or_return
        if !row {break}
        fmt.println(db.integer(rows, 0), db.text(rows, 1))
    }
    return .OK
}

main :: proc() {
    if err := run(); err != .OK {fmt.println(db.description(err))}
}
```

## Connections and safety

- Use `open("myapp.db")` for create or update, `.Update` for an existing
  writable file, `.Read` for read-only and `open_memory()` for a private
  in-memory database. Paths are relative to /data. Create parent directories
  with violet/fs. Reserve SQLite's -journal suffix. Never edit an open file.
- Keep **all SQLite work on a single owner thread**. The engine is built
  with SQLITE_THREADSAFE=0. Violet's runtime grants advisory locks without
  arbitrating writers. This wrapper rejects duplicate file paths within a
  process and tracks up to 16 open file databases. Keep one process per
  file. Avoid aliases, concurrent access and alternate wrappers. ATTACH
  is disabled. Use the default DELETE rollback journal. WAL is omitted.
- Calls are synchronous. Keep transactions short, index queries, paginate
  lists, and avoid database work during drawing. Temporary tables use RAM.
  A backup can block until the whole database is copied.
- Defer close immediately after successful construction. Handles are
  borrowed by copies. Close each handle exactly once, statements and
  incremental blobs before the database. Database close returning .Busy
  leaves the connection open. Release its children and retry. Check close
  errors for writable blobs and statements with pending writes.
- The database is ordinary SQLite storage. It provides no encryption.
  Bind untrusted values and keep user input out of SQL identifiers and scripts.

## Statements and ownership

`exec` runs one statement to completion. `query` prepares and binds one
statement. Both check the number of parameters. `script` accepts multiple
trusted statements and has no automatic transaction. A semicolon may end
a single statement. Trailing comments or extra statements are rejected.
Use question marks or named parameters. Bind indices start at 1 and result
columns start at 0.

| Operation | API |
| --- | --- |
| Prepare and reuse | prepare, bind_value, bind_named, bind_all, execute, reset, clear |
| Inspect | parameter_count, parameter_index, read_only, column_count, column_name, column_index |
| Read current row | kind, column, integer, real, text, blob |
| Retain values | copy_text, copy_blob, scalar_text, scalar_int |
| Inspect writes | changes, total_changes, last_id, in_transaction |
| Diagnostics | version, description, message, extended_error |

Value accepts int, i64, f64, bool, string, []byte and nil. Booleans are
stored as integers. A nil union binds SQL NULL. An empty byte slice binds
a zero-length BLOB. Text and bytes are copied on bind. reset rewinds the
statement and reports its previous error. clear removes bindings.
After next returns false or an error, stop stepping. Reset before reusing.
For INSERT RETURNING, finish stepping to observe deferred write errors.

Check kind before conversion to distinguish NULL. text, blob and column
borrow storage from the active row. Treat byte views as read-only. Copy
before another conversion, step, reset or close. copy_text, copy_blob and
scalar_text accept an Odin allocator and return owned data. Use delete
with the same allocator. SQLite manages its own internal heap. Scalar
helpers read the first column of the first row, returning .No_Row if absent.
Read the borrowed connection message and extended error immediately after
failure. Wrapper validation errors are described by description instead.

## Atomic changes and backups

- `transaction(d, callback)` begins an immediate transaction. The callback
  takes a Database and returns Error. An error triggers rollback. Use
  savepoint for nested work, or begin, commit and rollback for manual control.
  Check errors and avoid transaction control inside callbacks.
- `migrate(d, steps)` applies pending trusted SQL strings in one transaction
  and sets PRAGMA user_version to the number of steps. Append to the list.
  Keep transaction control out of the scripts. A newer file returns
  .Newer_Schema. Foreign key checks are enabled by default.
- `backup(destination, source)` **replaces destination contents**. Pass two
  open, idle connections outside transactions. To restore, reverse the
  arguments. Verify the result with PRAGMA integrity_check before discarding
  the original. Use SQLite's backup API instead of copying live files.
- For fixed-size binary data, insert zeroblob(?) and open_blob by table,
  column and integer rowid with writable = true. Use blob_size, read_at,
  write_at and reopen_blob. Close the handle before commit.

## Build and verification

The build detects sqlite3 symbols and links SQLite 3.54.1 only when used.
[scripts/sqlite.py](../../scripts/sqlite.py) verifies SHA-256 for the pinned
libsqlite3-sys 0.40.0 archive and its SQLite amalgamation. It uses a matching
local Cargo cache or downloads the archive from static.crates.io. It compiles
only sqlite3.c with Violet's ARM64 compiler. No Cargo, Rust or system SQLite
installation is needed for the core backend. FTS5 and JSON are available.
Extension loading and double-quoted string literals are disabled.

Run `./compat.sh` for [the regular checks](../../tests/fs/sqlite.odin).
For the separate interruption drill run
`./preview.sh tests/sql-recovery sdkfsprobe core` twice, waiting for exit
between runs. This uses only sdkfsprobe.hot and its journal. The first run
abandons a transaction with a small page cache. The second expects
`SQLRECOVERY reopened 24 ok` and removes the successful scratch database.
Rerun the regular suite to restore the filesystem probe. This exercises
process exit in Preview. It cannot establish power-loss safety on hardware.
