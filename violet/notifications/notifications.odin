// Immediate VioletOS notices. No delivery queue is maintained by this package.
package notifications
import v ".."
import "core:fmt"
import "core:strings"
import "core:unicode/utf8"

MAX_CHARS :: 80
MAX_BYTES :: 4 * MAX_CHARS
HISTORY_SIZE :: 8
Overflow :: enum {
	Reject,
	Truncate,
}

// Trim surrounding space, flatten controls and preserve whole UTF-8 code points.
prepare :: proc(buf: []byte, text: string, overflow := Overflow.Reject) -> (string, v.Error) {
	if !utf8.valid_string(text) {return "", .EINVAL}
	s := strings.trim_space(text)
	if len(s) == 0 {return "", .EINVAL}
	used, count := 0, 0
	for ch, i in s {
		if count == MAX_CHARS {
			if overflow == .Reject {return "", .EMSGSIZE}
			break
		}
		_, width := utf8.encode_rune(ch)
		if ch < 32 || (ch >= 127 && ch <= 159) {
			if used >= len(buf) {return "", .ENOBUFS}
			buf[used] = ' '
			used += 1
		} else {
			if used + width > len(buf) {return "", .ENOBUFS}
			used += copy(buf[used:], s[i:i + width])
		}
		count += 1
	}
	return string(buf[:used]), .NONE
}
post :: proc(text: string, overflow := Overflow.Reject) -> v.Error {
	storage: [MAX_BYTES]byte
	clean := prepare(storage[:], text, overflow) or_return
	line: [MAX_BYTES + 7]byte
	return v.command(fmt.bprintf(line[:], "notify %s", clean))
}
