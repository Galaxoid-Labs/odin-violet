package notebook

import ui "../../../adapters/studio"
import fs "../../../violet/fs"
import "core:encoding/endian"

LIMIT :: 6
TITLE :: 100
BODY :: 4096

Note :: struct {
	title:               [TITLE]byte,
	body:                [BODY]byte,
	title_len, body_len: int,
}

Book :: struct {
	notes: [LIMIT]Note,
	count: int,
}

MAX_BYTES :: 5 + LIMIT * (4 + TITLE + BODY)

// A versioned, length-prefixed notebook inside the SDK's two-slot journal.
load :: proc(book: ^Book, name: string) -> bool {
	file: [MAX_BYTES]byte
	temp: Book
	b, _, err := fs.load_snapshot(name, file[:], MAX_BYTES)
	if err == .ENOENT {book^ = {}; return true}
	if err != .NONE || len(b) < 5 || string(b[:4]) != "NOTE" || b[4] > LIMIT {return false}
	pos := 5
	for &n in temp.notes[:int(b[4])] {
		if len(b) - pos < 4 {return false}
		t := int(endian.unchecked_get_u16le(b[pos:]))
		l := int(endian.unchecked_get_u16le(b[pos + 2:]))
		pos += 4
		if t > TITLE || l > BODY || t + l > len(b) - pos {return false}
		a := ui.Editor {
			buffer = n.title[:],
		}
		d := ui.Editor {
			buffer = n.body[:],
			mode   = .Multiline,
		}
		if !ui.set_text(&a, string(b[pos:pos + t])) ||
		   !ui.set_text(&d, string(b[pos + t:pos + t + l])) {return false}
		n.title_len, n.body_len = t, l
		pos += t + l
	}
	if pos != len(b) {return false}
	temp.count = int(b[4])
	book^ = temp
	return true
}

save :: proc(book: ^Book, name: string) -> bool {
	file: [MAX_BYTES]byte
	if book.count < 0 || book.count > LIMIT {return false}
	copy(file[:4], transmute([]byte)string("NOTE"))
	file[4] = byte(book.count)
	pos := 5
	for &n in book.notes[:book.count] {
		if n.title_len < 0 ||
		   n.title_len > TITLE ||
		   n.body_len < 0 ||
		   n.body_len > BODY {return false}
		_ = endian.put_u16(file[pos:], .Little, u16(n.title_len))
		_ = endian.put_u16(file[pos + 2:], .Little, u16(n.body_len))
		pos += 4
		pos += copy(file[pos:], n.title[:n.title_len])
		pos += copy(file[pos:], n.body[:n.body_len])
	}
	return fs.save_snapshot(name, file[:pos], MAX_BYTES) == .NONE
}
