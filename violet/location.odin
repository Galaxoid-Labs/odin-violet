package violet

import "core:strconv"
import "core:strings"

Location_State :: enum {
	Unavailable,
	Acquiring,
	Denied,
	Fix,
	Test_Fix,
}
Location :: struct {
	state:               Location_State,
	latitude, longitude: f64,
}

parse_location :: proc(reply: string) -> Location {
	rest := reply
	kind := strings.fields_iterator(&rest) or_else ""
	result: Location
	switch kind {
	case "acquiring":
		return {state = .Acquiring}
	case "error":
		return {state = .Denied}
	case "fix", "test-fix":
		result.state = kind == "fix" ? .Fix : .Test_Fix
	case:
		return {}
	}
	for i in 0 ..< 2 {
		word := strings.fields_iterator(&rest) or_else ""
		if len(word) != 16 {return {}}
		for ch in word {
			if !(ch >= '0' && ch <= '9' ||
				   ch >= 'a' && ch <= 'f' ||
				   ch >= 'A' && ch <= 'F') {return {}}
		}
		bits, ok := strconv.parse_u64(word, 16)
		if !ok {return {}}
		x := transmute(f64)bits
		limit: f64 = i == 0 ? 90 : 180
		if !(x >= -limit && x <= limit) {return {}}
		if i == 0 {result.latitude = x} else {result.longitude = x}
	}
	if strings.trim_space(rest) != "" {return {}}
	return result
}
get_location :: proc() -> (point: Location, err: Error) {
	buf: [512]byte
	text := location(buf[:]) or_return
	return parse_location(text), .NONE
}
