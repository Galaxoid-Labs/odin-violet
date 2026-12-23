package sensors
import v ".."
import "core:strings"

STANDARD_GRAVITY :: 9.80665
Vector :: [3]f64
Status :: enum {
	Unavailable,
	Ready,
	Offline,
	Denied,
	Malformed,
	Unprobed,
	Fault,
	No_Firmware,
	Absent,
	Read_Error,
	Unknown_State,
}
Chip :: enum {
	Unknown,
	None,
	STK83XX,
	LIS2DOC,
	BMA2X2,
	SSC,
}
Sample :: struct {
	status:          Status,
	chip:            Chip,
	id:              u8,
	state, sequence: u32,
	raw:             [3]i32, // micrometres per second squared, phone frame
}

// Protocol errors are represented by status. Only transport failures return errno.
read :: proc() -> (sample: Sample, err: v.Error) {
	buf: [256]byte
	reply := v.sys("power accel", buf[:]) or_return
	return parse(reply), .NONE
}

acceleration :: proc(sample: Sample) -> Vector {
	return Vector{f64(sample.raw.x), f64(sample.raw.y), f64(sample.raw.z)} / 1e6
}
in_g :: proc(sample: Sample) -> Vector {
	return acceleration(sample) / STANDARD_GRAVITY
}

@(private)
decimal :: proc(word: string, signed: bool) -> (i64, bool) {
	if len(word) == 0 {return 0, false}
	negative := signed && word[0] == '-'
	digits := negative ? word[1:] : word
	if len(digits) == 0 || len(digits) > 10 {return 0, false}
	value: i64
	for c in digits {
		if c < '0' || c > '9' {return 0, false}
		value = value * 10 + i64(c - '0')
	}
	if negative {value = -value}
	if signed {return value, value >= i64(min(i32)) && value <= i64(max(i32))}
	return value, value <= i64(max(u32))
}

@(private)
device_id :: proc(word: string) -> (u8, bool) {
	if len(word) != 4 || word[:2] != "0x" {return 0, false}
	n: u8
	for c in word[2:] {
		n <<= 4
		switch c {
		case '0' ..= '9':
			n |= u8(c - '0')
		case 'a' ..= 'f':
			n |= u8(c - 'a' + 10)
		case 'A' ..= 'F':
			n |= u8(c - 'A' + 10)
		case:
			return 0, false
		}
	}
	return n, true
}

// Accept reordered fields and additional metadata. Reject duplicate known fields.
parse :: proc(reply: string) -> Sample {
	bad := Sample {
		status = .Malformed,
	}
	rest := strings.trim_space(reply)
	if rest == "accel offline" {return {status = .Offline}}
	header := strings.fields_iterator(&rest) or_else ""
	if header == "error" {return {status = .Denied}}
	if header != "accel" {return bad}
	s: Sample
	seen: u32
	keys := [?]string{"state", "chip", "id", "seq", "x", "y", "z"}
	for {
		word, more := strings.fields_iterator(&rest)
		if !more {break}
		i := strings.index_byte(word, '=')
		if i <= 0 || i == len(word) - 1 {return bad}
		key, value := word[:i], word[i + 1:]
		for k, j in keys {
			if k != key {continue}
			bit := u32(1) << uint(j)
			if seen & bit != 0 {return bad}
			seen |= bit
			switch j {
			case 1:
				switch value {
				case "none":
					s.chip = .None
				case "stk83xx":
					s.chip = .STK83XX
				case "lis2doc":
					s.chip = .LIS2DOC
				case "bma2x2":
					s.chip = .BMA2X2
				case "ssc":
					s.chip = .SSC
				}
			case 2:
				id, ok := device_id(value)
				if !ok {return bad}
				s.id = id
			case:
				n, ok := decimal(value, j >= 4)
				if !ok {return bad}
				if j ==
				   0 {s.state = u32(n)} else if j == 3 {s.sequence = u32(n)} else {s.raw[j - 4] = i32(n)}
			}
			break
		}
	}
	if seen != 127 {return bad}
	switch s.state {
	case 0:
		s.status = .Unprobed
	case 1:
		s.status = .Ready
	case 2:
		s.status = .Fault
	case 3:
		s.status = .No_Firmware
	case 4:
		s.status = .Absent
	case 5:
		s.status = .Read_Error
	case:
		s.status = .Unknown_State
	}
	return s
}
