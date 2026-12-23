package studio
import v "../../violet"
import fs "../../violet/fs"
import "core:strconv"
import "core:strings"
import "core:unicode/utf8"

Translation :: struct {
	locale, key, text, plural: string,
}
Catalog :: struct {
	entries:          []Translation,
	locale, fallback: string,
	rtl:              bool,
}
translate :: proc(c: Catalog, key: string, count := 1) -> string {
	lang := c.locale
	for ch, i in c.locale {if ch == '-' || ch == '_' {lang = c.locale[:i]; break}}
	locales := [3]string{c.locale, lang, c.fallback}
	for locale in locales {
		for e in c.entries {
			if e.key == key && strings.equal_fold(e.locale, locale) {
				return count != 1 && e.plural != "" ? e.plural : e.text
			}
		}
	}
	return key
}
Rule :: struct {
	required:             bool,
	min_chars, max_chars: int,
	kind:                 enum {
		Text,
		Email,
		Integer,
		Decimal,
	},
	bounded:              bool,
	minimum, maximum:     f64,
	custom:               proc(_: string) -> bool,
}
Problem :: enum {
	None,
	Invalid_UTF8,
	Required,
	Too_Short,
	Too_Long,
	Email,
	Number,
	Range,
	Custom,
}
validate :: proc(value: string, rule: Rule) -> Problem {
	if !utf8.valid_string(value) {return .Invalid_UTF8}
	s := strings.trim_space(value)
	if s == "" {return rule.required ? .Required : .None}
	n := 0
	for i := 0; i < len(s); i = next_cluster(s, i) {n += 1}
	if n < rule.min_chars {return .Too_Short}
	if rule.max_chars > 0 && n > rule.max_chars {return .Too_Long}
	switch rule.kind {
	case .Text:
	case .Email:
		at := strings.index_byte(s, '@')
		if at <= 0 || at >= len(s) - 1 || strings.index_byte(s[at + 1:], '@') >= 0 {return .Email}
		host := s[at + 1:]
		if strings.index_byte(host, '.') <= 0 || host[len(host) - 1] == '.' {return .Email}
		for ch in s {if ch <= 32 {return .Email}}
	case .Integer, .Decimal:
		x: f64
		if rule.kind == .Integer {
			i, ok := strconv.parse_int(s, 10)
			if !ok {return .Number}
			x = f64(i)
		} else {
			f, ok := strconv.parse_f64(s)
			if !ok || !(abs(f) <= max(f64)) {return .Number}
			x = f
		}
		if rule.bounded && (x < rule.minimum || x > rule.maximum) {return .Range}
	}
	if rule.custom != nil && !rule.custom(s) {return .Custom}
	return .None
}
validate_form :: proc(
	values: []string,
	rules: []Rule,
	issues: []Problem,
) -> (
	first: int,
	valid: bool,
) {
	if len(values) != len(rules) || len(issues) < len(values) {return -1, false}
	first = -1
	for s, i in values {issues[i] = validate(s, rules[i])
		if issues[i] != .None && first < 0 {first = i}}
	return first, first < 0
}
Access :: struct {
	elements: []Element,
	count:    int,
	focus_id: string,
}
access_begin :: proc(a: ^Access, storage: []Element) {a.elements = storage; a.count = 0}
access_add :: proc(
	a: ^Access,
	id, role, label: string,
	bounds: Frame,
	value := "",
	sensitive := false,
) -> bool {
	if a.count >= len(a.elements) ||
	   id == "" ||
	   role == "" ||
	   bounds.w <= 0 ||
	   bounds.h <= 0 {return false}
	for el in a.elements[:a.count] {if el.id == id {return false}}
	a.elements[a.count] = {
		id     = id,
		role   = role,
		label  = label,
		bounds = frame_rect(bounds),
		value  = sensitive ? "" : value,
	}
	a.count += 1
	return true
}
access_tree :: proc(a: ^Access, app: string) -> Tree {return{
		app = app,
		elements = a.elements[:a.count],
	}}
focus_step :: proc(a: ^Access, backwards := false) -> string {
	if a.count == 0 {a.focus_id = ""; return ""}
	current := backwards ? 0 : -1
	for el, i in a.elements[:a.count] {if el.id == a.focus_id {current = i; break}}
	for _ in 0 ..< a.count {
		current = (current + a.count + (backwards ? -1 : 1)) % a.count
		if !a.elements[current].hidden {a.focus_id = a.elements[current].id; return a.focus_id}
	}
	a.focus_id = ""
	return ""
}
focus_ring :: proc(a: ^Access, c: v.Canvas, color: u32) {
	for el in a.elements[:a.count] {
		if el.hidden || el.id != a.focus_id {continue}
		r := el.bounds
		x, y, w, h := f32(r.x), f32(r.y), f32(r.w), f32(r.h)
		line(c, x, y, x + w, y, 3, color); line(c, x, y + h, x + w, y + h, 3, color)
		line(c, x, y, x, y + h, 3, color); line(c, x + w, y, x + w, y + h, 3, color)
	}
}
save_tree :: proc(tree: Tree, name: string, buf: []byte) -> v.Error {
	text, needed := tree_json(buf, tree)
	if needed <= 0 || needed > len(buf) {return .ENOBUFS}
	return fs.write_file(name, transmute([]byte)text)
}
