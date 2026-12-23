package violet_datetime
import v ".."
import "core:fmt"
import "core:strconv"
import "core:strings"
import "core:time"

Rule :: enum {
	Fixed,
	US,
	Europe,
	Sydney,
	Cairo,
}
Zone :: struct {
	name:    string,
	minutes: int,
	rule:    Rule,
}
UTC :: Zone{"UTC", 0, .Fixed}
// Same order and recurring rules as VioletOS apps/lib/violet/src/time.rs.
CITIES :: [20]Zone {
	{"San Francisco", -480, .US},
	{"Oakland", -480, .US},
	{"Los Angeles", -480, .US},
	{"Seattle", -480, .US},
	{"New York", -300, .US},
	{"Chicago", -360, .US},
	{"Austin", -360, .US},
	{"Miami", -300, .US},
	{"Denver", -420, .US},
	{"Boston", -300, .US},
	{"Honolulu", -600, .Fixed},
	{"Anchorage", -540, .US},
	{"Mexico City", -360, .Fixed},
	{"London", 0, .Europe},
	{"Paris", 60, .Europe},
	{"Berlin", 60, .Europe},
	{"Tokyo", 540, .Fixed},
	{"Sydney", 600, .Sydney},
	{"Mumbai", 330, .Fixed},
	{"Cairo", 120, .Cairo},
}
fixed :: proc(minutes: int) -> (Zone, bool) {
	if minutes > 1439 || minutes < -1439 {return {}, false}
	return {"Fixed", minutes, .Fixed}, true
}
device_zone :: proc() -> (Zone, bool) #optional_ok {
	buf: [64]byte
	s, e := v.sys("get time.city", buf[:])
	i, ok := strconv.parse_int(strings.trim_space(s), 10)
	if e != .NONE || !ok || i < 0 || i >= len(CITIES) {return CITIES[0], false}
	cities := CITIES; return cities[i], true
}
network_age :: proc() -> (seconds: int, synced: bool) {
	buf: [256]byte
	s, e := v.clock(buf[:])
	flag, _ := v.field(s, "synced")
	if e != .NONE || flag != "1" {return 0, false}
	age, _ := v.field(s, "age")
	n, _ := strconv.parse_int(age, 10)
	return n, true
}
days_in_month :: proc(year, month: int) -> int {
	if month < 1 || month > 12 {return 0}
	if month == 2 && year % 4 == 0 && (year % 100 != 0 || year % 400 == 0) {return 29}
	months := [12]int{31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31}; return months[month - 1]
}
@(private)
transition :: proc(year, month, week, weekday, hour, offset: int) -> time.Time {
	first := time.components_to_time(year, month, 1, 0, 0, 0)
	day := 1 + (weekday + 7 - int(time.weekday(first))) % 7 + 7 * (week - 1)
	if day > days_in_month(year, month) {day -= 7}
	return time.time_add(first, time.Duration(((day - 1) * 24 + hour) * 60 - offset) * time.Minute)
}
offset_at :: proc(t: time.Time, z: Zone) -> (minutes: int, dst: bool) #optional_ok {
	y, _, _ := time.date(t)
	m := z.minutes
	start, end: time.Time
	switch z.rule {
	case .Fixed:
		return m, false
	case .US:
		start = transition(y, 3, 2, 0, 2, m); end = transition(y, 11, 1, 0, 2, m + 60)
	case .Europe:
		start = transition(y, 3, 5, 0, 1, 0); end = transition(y, 10, 5, 0, 1, 0)
	case .Sydney:
		start = transition(y, 10, 1, 0, 2, m); end = transition(y, 4, 1, 0, 3, m + 60)
	case .Cairo:
		start = transition(y, 4, 5, 5, 0, m); end = transition(y, 10, 5, 4, 24, m + 60)
	}
	after := time.time_to_unix(t) >= time.time_to_unix(start)
	before := time.time_to_unix(t) < time.time_to_unix(end)
	dst = z.rule == .Sydney ? (after || before) : (after && before)
	return m + (dst ? 60 : 0), dst
}
Components :: struct {
	year, month, day, hour, minute, second, weekday, offset_minutes: int,
	dst:                                                             bool,
}
local :: proc(t: time.Time, z: Zone) -> Components {
	m, dst := offset_at(t, z)
	wall := time.time_add(t, time.Duration(m) * time.Minute)
	year, month, day := time.date(wall)
	h, min, s := time.clock_from_time(wall)
	return {year, int(month), day, h, min, s, int(time.weekday(wall)), m, dst}
}
parse :: proc(s: string) -> (time.Time, bool) {
	if len(s) < 20 {return {}, false}
	t, n := time.rfc3339_to_time_utc(s)
	return t, n == len(s)
}
Style :: enum {
	Clock24,
	Clock12,
	Date,
	Weekday,
	Short,
	RFC3339,
}
format :: proc(buf: []byte, t: time.Time, z := UTC, style := Style.Clock24) -> string {
	c := local(t, z)
	days := [7]string{"Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"}
	switch style {
	case .Clock24:
		return fmt.bprintf(buf, "%02d:%02d", c.hour, c.minute)
	case .Clock12:
		return fmt.bprintf(
			buf,
			"%d:%02d %s",
			(c.hour + 11) % 12 + 1,
			c.minute,
			c.hour >= 12 ? "PM" : "AM",
		)
	case .Date:
		return fmt.bprintf(buf, "%04d-%02d-%02d", c.year, c.month, c.day)
	case .Weekday:
		return days[c.weekday]
	case .Short:
		return fmt.bprintf(buf, "%s %02d:%02d", days[c.weekday], c.hour, c.minute)
	case .RFC3339:
		m := abs(c.offset_minutes)
		return fmt.bprintf(
			buf,
			"%04d-%02d-%02dT%02d:%02d:%02d%s%02d:%02d",
			c.year,
			c.month,
			c.day,
			c.hour,
			c.minute,
			c.second,
			c.offset_minutes < 0 ? "-" : "+",
			m / 60,
			m % 60,
		)
	}
	return ""
}
