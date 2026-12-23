package wifi
import v ".."
import "core:strconv"
import "core:strings"
Security :: enum {
	Other,
	Open,
	WPA2,
	WPA3,
	Transition,
	Enterprise,
}
Network :: struct {
	id, channel, rssi: int,
	security:          Security,
	ssid:              [32]byte,
	size:              int,
}
State :: struct {
	network:              Network,
	link, activity, last: string,
	hosting, automatic:   bool,
	target, reason:       int,
}
@(private)
field :: proc(line, k: string) -> string {return v.field(line, k) or_else ""}
@(private)
number :: proc(line, k: string) -> int {return strconv.parse_int(field(line, k), 10) or_else 0}
bars :: proc(rssi: int) -> int {
	if rssi == 0 {return 2}
	if rssi >= -55 {return 3}
	if rssi >= -67 {return 2}
	if rssi >= -79 {return 1}
	return 0
}
name :: proc(n: ^Network) -> string {return string(n.ssid[:n.size])}
parse_network :: proc(line: string) -> (n: Network, ok: bool) {
	n.id = number(line, "id"); n.channel = number(line, "channel"); n.rssi = number(line, "rssi")
	switch field(line, "security") {
	case "wpa2":
		n.security = .WPA2
	case "wpa3":
		n.security = .WPA3
	case "open":
		n.security = .Open
	case "wpa2-wpa3":
		n.security = .Transition
	case "enterprise":
		n.security = .Enterprise
	}
	hex := field(line, "ssid")
	if hex == "-" {hex = ""}
	if len(hex) > 64 || len(hex) % 2 != 0 {return {}, false}
	for c in hex {if !(c >= '0' && c <= '9' ||
			   c >= 'A' && c <= 'F' ||
			   c >= 'a' && c <= 'f') {return {}, false}}
	n.size = len(hex) / 2
	for i in 0 ..< n.size {
		b, good := strconv.parse_uint(hex[2 * i:2 * i + 2], 16)
		if !good {return {}, false}
		n.ssid[i] = u8(b)
	}
	return n, true
}
parse :: proc(line: string) -> (s: State, ok: bool) {
	s.link = field(line, "link")
	if s.link == "" {return}
	s.network, ok = parse_network(line)
	s.network.id = number(line, "connected")
	s.target = number(line, "target"); s.reason = number(line, "reason")
	s.hosting = field(line, "hosting") == "1"; s.automatic = field(line, "auto") == "1"
	s.activity = field(line, "state"); s.last = field(line, "last")
	return
}
read :: proc(buf: []byte) -> (s: State, err: v.Error) {
	line := v.wifi(buf) or_return
	value, ok := parse(line)
	if !ok {return {}, .EIO}
	return value, .NONE
}
scan :: proc() -> v.Error {return v.command("wifi scan")}
list :: proc(buf: []byte, out: []Network) -> (count: int, err: v.Error) {
	rest := v.sys("wifi list", buf) or_return
	if strings.has_prefix(rest, "error") {return 0, .EIO}
	for len(rest) > 0 {
		line := strings.split_iterator(&rest, "\n") or_else ""
		n, ok := parse_network(line)
		if !ok || n.id == 0 {continue}
		if count >= len(out) {return count, .ENOBUFS}
		out[count] = n; count += 1
	}
	return
}
