package bluetooth
import v ".."
import "core:fmt"
import "core:strconv"
import "core:strings"
import p "core:sys/posix"

Client :: struct {
	fd:     p.FD,
	opened: bool,
}
Subscription :: enum {
	Off,
	Notify,
	Indicate,
}
Kind :: enum {
	Unknown,
	Status,
	Advertisement,
	Connected,
	Disconnected,
	Service,
	Characteristic,
	Descriptor,
	Discovered,
	Value,
	Written,
	Notified,
	Indicated,
	Encrypted,
	Paired,
	Pair_Failed,
	Error,
}
Event :: struct {
	kind:                           Kind,
	line, address, uuid, hex, role: string,
	link, handle, end:              u16,
	rssi, report:                   int,
	properties:                     u8,
}
valid_address :: proc(a: string) -> bool {
	if len(a) != 19 || a[17] != '/' || (a[18] != 'p' && a[18] != 'r') {return false}
	for i in 0 ..< 17 {
		if i % 3 == 2 {if a[i] != ':' {return false}} else if digit(a[i]) < 0 {return false}
	}
	return true
}
@(private)
digit :: proc(c: byte) -> int {
	switch c {
	case '0' ..= '9':
		return int(c - '0')
	case 'A' ..= 'F':
		return int(c - 'A') + 10
	case 'a' ..= 'f':
		return int(c - 'a') + 10
	}
	return -1
}
decode :: proc(hex: string, out: []byte) -> ([]byte, bool) {
	if len(hex) % 2 != 0 || len(hex) / 2 > len(out) {return nil, false}
	for i in 0 ..< len(hex) / 2 {
		a, b := digit(hex[2 * i]), digit(hex[2 * i + 1])
		if min(a, b) < 0 {return nil, false}
		out[i] = u8(a * 16 + b)
	}
	return out[:len(hex) / 2], true
}
@(private)
number :: proc(x: string) -> (u16, bool) {
	if len(x) == 0 || len(x) > 5 {return 0, false}
	n := 0
	for c in x {if c < '0' || c > '9' {return 0, false}; n = 10 * n + int(c - '0')}
	return u16(n), n <= 65535
}
// Text fields borrow the input line.
parse :: proc(line: string) -> (e: Event, ok: bool) {
	e.line = line
	rest := line
	w: [5]string
	for &x in w {x = strings.fields_iterator(&rest) or_else ""}
	switch w[0] {
	case "status":
		e.kind = .Status; e.role = w[1]; e.address = w[2]; return e, w[1] != ""
	case "error":
		e.kind = .Error; return e, true
	case "paired", "pair-failed":
		e.kind = w[0] == "paired" ? .Paired : .Pair_Failed; e.address = w[1]
		return e, valid_address(e.address)
	case "adv":
		e.kind = .Advertisement; e.address = w[1]
		e.rssi, ok = strconv.parse_int(w[2], 10)
		if !ok || e.rssi < -128 || e.rssi > 127 || !valid_address(e.address) {return {}, false}
		e.report, ok = strconv.parse_int(w[3], 10)
		if !ok {return {}, false}
		e.hex = w[4]
	case:
		e.link, ok = number(w[1])
		if !ok {return {}, false}
		switch w[0] {
		case "connected":
			e.kind = .Connected; e.address = w[2]; e.role = w[3]
			return e, valid_address(e.address)
		case "disconnected":
			e.kind = .Disconnected; return e, true
		case "encrypted":
			e.kind = .Encrypted; e.role = w[2]; return e, true
		case "discovered":
			e.kind = .Discovered; return e, true
		case:
			e.handle, ok = number(w[2])
			if !ok || e.handle == 0 {return {}, false}
			switch w[0] {
			case "service":
				e.kind = .Service; e.end, ok = number(w[3]); e.uuid = w[4]
				return e, ok && e.end >= e.handle && e.uuid != ""
			case "char":
				e.kind = .Characteristic; e.uuid = w[4]
				b: [1]byte
				_, ok = decode(w[3], b[:]); e.properties = b[0]
				return e, ok && len(w[3]) == 2 && e.uuid != ""
			case "desc":
				e.kind = .Descriptor; e.uuid = w[3]; return e, e.uuid != ""
			case "written":
				e.kind = .Written; return e, true
			case "value":
				e.kind = .Value; e.hex = w[3]
			case "notified":
				e.kind = .Notified; e.hex = w[3]
			case "indicated":
				e.kind = .Indicated; e.hex = w[3]
			case:
				return {}, false
			}
		}
	}
	if len(e.hex) % 2 != 0 {return {}, false}
	for c in transmute([]byte)e.hex {if digit(c) < 0 {return {}, false}}
	return e, true
}
open :: proc(c: ^Client) -> v.Error {
	if c.opened {return .EBUSY}
	fd := v.open_bluetooth() or_return
	c^ = {fd, true}
	return .NONE
}
close :: proc(c: ^Client) {if c.opened {v.close(c.fd); c^ = {}}}
next :: proc(c: ^Client, buf: []byte) -> (event: Event, err: v.Error) {
	if !c.opened {return {}, .EBADF}
	line := v.read_line(c.fd, buf) or_return
	e, ok := parse(line)
	if !ok {return {line = line}, .EINVAL}
	return e, .NONE
}
@(private)
send :: proc(c: ^Client, line: string) -> v.Error {
	if !c.opened {return .EBADF}
	return v.send_line(c.fd, line)
}
status :: proc(c: ^Client) -> v.Error {return send(c, "status")}
scan :: proc(c: ^Client, on := true) -> v.Error {return send(c, on ? "scan on" : "scan off")}
cancel :: proc(c: ^Client) -> v.Error {return send(c, "cancel")}
connect :: proc(c: ^Client, address: string) -> v.Error {
	if !valid_address(address) {return .EINVAL}
	buf: [48]byte
	return send(c, fmt.bprintf(buf[:], "connect %s", address))
}
disconnect :: proc(c: ^Client, link: u16) -> v.Error {buf: [40]byte; return send(
		c,
		fmt.bprintf(buf[:], "disconnect %d", link),
	)}
discover :: proc(c: ^Client, link: u16) -> v.Error {buf: [40]byte; return send(
		c,
		fmt.bprintf(buf[:], "discover %d", link),
	)}
read :: proc(c: ^Client, link, handle: u16) -> v.Error {
	if handle == 0 {return .EINVAL}
	buf: [40]byte; return send(c, fmt.bprintf(buf[:], "read %d %d", link, handle))
}
subscribe :: proc(c: ^Client, link, handle: u16, mode: Subscription) -> v.Error {
	if handle == 0 {return .EINVAL}
	names := [Subscription]string {
		.Off      = "off",
		.Notify   = "notify",
		.Indicate = "indicate",
	}
	buf: [64]byte; return send(c, fmt.bprintf(buf[:], "subscribe %d %d %s", link, handle, names[mode]))
}
write :: proc(c: ^Client, link, handle: u16, data: []byte, response := true) -> v.Error {
	if handle == 0 || len(data) == 0 || len(data) > 512 {return .EINVAL}
	buf: [1088]byte
	n := len(fmt.bprintf(buf[:], "%s %d %d ", response ? "write" : "send", link, handle))
	digits := "0123456789abcdef"
	for b, i in data {buf[n + 2 * i] = digits[b >> 4]; buf[n + 2 * i + 1] = digits[b & 15]}
	return send(c, string(buf[:n + 2 * len(data)]))
}
