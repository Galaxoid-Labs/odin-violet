package studio
import v "../../violet"
import "core:strings"

Span :: struct {
	text:      string,
	role:      Role,
	color:     u32,
	link:      string,
	underline: bool,
}
Run :: struct {
	span:   Span,
	bounds: Frame,
}
Rich_Layout :: struct {
	runs:      []Run,
	height:    f32,
	truncated: bool,
}
@(private)
append_span :: proc(out: []Span, n: ^int, item: Span) {
	if n^ < len(out) {out[n^] = item}
	n^ += 1
}
// Small Markdown subset. Spans borrow the source string. No link is opened automatically.
markdown :: proc(
	text: string,
	out: []Span,
	ink: u32 = INK,
	accent: u32 = GOAL,
) -> (
	spans: []Span,
	required: int,
) {
	rest := text
	for len(rest) > 0 {
		end := strings.index_byte(rest, '\n')
		if end < 0 {end = len(rest)}
		row := rest[:end]
		role := Role.Body
		if strings.has_prefix(
			row,
			"# ",
		) {role = .Title; row = row[2:]} else if strings.has_prefix(row, "## ") {role = .Heading; row = row[3:]} else if strings.has_prefix(row, "- ") {append_span(out, &required, {text = "• ", role = .Body, color = ink}); row = row[2:]}
		for len(row) > 0 {
			n := 0
			for n < len(row) && row[n] != '*' && row[n] != 96 && row[n] != '[' {n += 1}
			if n >
			   0 {append_span(out, &required, {text = row[:n], role = role, color = ink}); row = row[n:]; continue}
			if row[0] == '[' {
				sep := strings.index(row, "](")
				if sep > 1 {
					close := strings.index_byte(row[sep + 2:], ')')
					if close > 0 {
						append_span(
							out,
							&required,
							{
								text = row[1:sep],
								role = role,
								color = accent,
								link = row[sep + 2:sep + 2 + close],
								underline = true,
							},
						)
						row = row[sep + 3 + close:]; continue
					}
				}
			} else {
				delim := strings.has_prefix(row, "**") ? "**" : row[:1]
				close := strings.index(row[len(delim):], delim)
				if close > 0 {
					style := delim == "**" ? Role.Heading : Role.Label
					append_span(
						out,
						&required,
						{
							text = row[len(delim):len(delim) + close],
							role = style,
							color = row[0] == 96 ? accent : ink,
						},
					)
					row = row[2 * len(delim) + close:]; continue
				}
			}
			append_span(out, &required, {text = row[:1], role = role, color = ink}); row = row[1:]
		}
		if end == len(rest) {break}
		append_span(out, &required, {text = "\n", role = role, color = ink})
		rest = rest[end + 1:]
	}
	return out[:min(required, len(out))], required
}
rich_layout :: proc(spans: []Span, r: Frame, out: []Run, rtl := false) -> (result: Rich_Layout) {
	if r.w <= 0 {result.truncated = len(spans) > 0; return}
	n := 0
	x, y, h: f32
	for sp in spans {
		text := sp.text
		line_h := text_style(sp.role).line
		for len(text) > 0 {
			if text[0] == '\n' {y += max(h, line_h); x, h = 0, 0; text = text[1:]; continue}
			space := text[0] == ' '
			end := 0
			for end < len(text) && text[end] != '\n' && (text[end] == ' ') == space {end += 1}
			token := text[:end]; text = text[end:]
			if space && x == 0 {continue}
			w := width(token, sp.role)
			if x > 0 && x + w > r.w {x = 0; y += h; h = 0; if space {continue}}
			if space {x += w; continue}
			for len(token) > 0 {
				take := len(token)
				if w > r.w {
					take = 0
					for take < len(token) {
						next := next_cluster(token, take)
						if width(token[:next], sp.role) > r.w {break}
						take = next
					}
					if take > 0 {w = width(token[:take], sp.role)}
				}
				if take == 0 ||
				   n == len(out) ||
				   (r.h > 0 && y + line_h > r.h) {return {out[:n], y + h, true}}
				part := sp; part.text = token[:take]
				out[n] = {part, {r.x + (rtl ? r.w - x - w : x), r.y + y, w, line_h}}
				n += 1; x += w; h = max(h, line_h)
				token = token[take:]
				if len(token) > 0 {x = 0; y += h; h = 0; w = width(token, sp.role)}
			}
		}
	}
	return {out[:n], y + h, false}
}
rich_draw :: proc(c: v.Canvas, layout: Rich_Layout) {
	for run in layout.runs {
		b, s := run.bounds, run.span
		label(c, s.text, b.x, b.y, s.role, s.color)
		if s.underline {line(c, b.x * SCALE, (b.y + b.h - 1) * SCALE, (b.x + b.w) * SCALE, (b.y + b.h - 1) * SCALE, 2, s.color)}
	}
}
rich_link :: proc(layout: Rich_Layout, x, y: f32) -> string {
	for run in layout.runs {
		b := run.bounds
		if x >= b.x && x < b.x + b.w && y >= b.y && y < b.y + b.h {return run.span.link}
	}
	return ""
}
