package violet
import "core:fmt"
import "core:strings"
import p "core:sys/posix"
import raw "raw"

// Send exactly one command, including its trailing newline, in one write.
send_line :: proc(fd: p.FD, line: string) -> Error {
	buf: [4096]byte
	if line == "" || len(line) >= len(buf) {return .EINVAL}
	for ch in line {if ch == '\n' || ch == '\r' || ch == 0 {return .EINVAL}}
	n := copy(buf[:], line)
	buf[n] = '\n'
	written := p.write(fd, raw_data(buf[:]), uint(n + 1))
	if written < 0 {return p.errno()}
	if int(written) != n + 1 {return .EIO}
	return .NONE
}

// Result borrows buf. Protocol failures are returned as text by the runtime.
sys :: proc(line: string, buf: []byte) -> (text: string, err: Error) {
	if len(buf) == 0 {return "", .EINVAL}
	fd := raw.open(.System, {.RDWR}) or_return
	defer close(fd)
	send_line(fd, line) or_return
	n := raw.read(fd, buf) or_return
	if n == len(buf) && buf[n - 1] != '\n' {return "", .ENOBUFS}
	return strings.trim_space(string(buf[:n])), .NONE
}
field :: proc(reply, key: string) -> (string, bool) {
	rest := reply
	for word in strings.fields_iterator(&rest) {
		i := strings.index_byte(word, 61)
		if i > 0 && word[:i] == key {return word[i + 1:], true}
	}
	return "", false
}
command :: proc(line: string) -> Error {
	buf: [4096]byte
	reply := sys(line, buf[:]) or_return
	if strings.has_prefix(reply, "error") {return .EIO}
	return .NONE
}
Haptic :: enum {
	Tick,
	Press,
	Commit,
	Success,
	Warning,
	Error,
}
haptic :: proc(kind: Haptic) -> Error {
	cmds := [Haptic]string {
		.Tick    = "haptic tick",
		.Press   = "haptic press",
		.Commit  = "haptic commit",
		.Success = "haptic success",
		.Warning = "haptic warning",
		.Error   = "haptic error",
	}
	return command(cmds[kind])
}
Capability :: enum {
	Net,
	Audio_Out,
	Mic,
	Camera,
	Bluetooth,
	LLM,
	Location,
	Jit,
	Install_Apps,
}
Consent :: enum {
	Unknown,
	Pending,
	Allowed,
	Denied,
}
consent :: proc(cap: Capability) -> (result: Consent, err: Error) {
	cmds := [Capability]string {
		.Net          = "consent net",
		.Audio_Out    = "consent audio-out",
		.Mic          = "consent mic",
		.Camera       = "consent camera",
		.Bluetooth    = "consent bluetooth",
		.LLM          = "consent llm",
		.Location     = "consent location",
		.Jit          = "consent jit",
		.Install_Apps = "consent install-apps",
	}
	buf: [128]byte
	reply := sys(cmds[cap], buf[:]) or_return
	switch reply {
	case "pending":
		return .Pending, .NONE
	case "allow":
		return .Allowed, .NONE
	case "deny":
		return .Denied, .NONE
	}
	return .Unknown, .EIO
}
home :: proc() -> Error {return command("home")}
multitouch :: proc(enable := true) -> Error {return command(
		enable ? "multitouch 1" : "multitouch 0",
	)}
wakelock :: proc(enable: bool) -> Error {return command(enable ? "wakelock 1" : "wakelock 0")}
set_volume :: proc(level: int) -> Error {
	if level < 0 || level > 15 {return .EINVAL}
	buf: [32]byte
	return command(fmt.bprintf(buf[:], "volume %d", level))
}
status :: proc(buf: []byte) -> (text: string, err: Error) {return sys("status", buf)}
wifi :: proc(buf: []byte) -> (text: string, err: Error) {return sys("wifi", buf)}
location :: proc(buf: []byte) -> (text: string, err: Error) {return sys("location", buf)}
clock :: proc(buf: []byte) -> (text: string, err: Error) {return sys("time", buf)}
