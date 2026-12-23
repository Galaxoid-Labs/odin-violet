package violet
import "core:strings"
@(private)
alphabet :: " ABCDEHILNOPRTVWY!,+FGJKMQSUXZ0123456789.-:/?"
@(private)
glyphs := [?][7]u8 {
	{},
	{14, 17, 17, 31, 17, 17, 17},
	{30, 17, 17, 30, 17, 17, 30},
	{15, 16, 16, 16, 16, 16, 15},
	{30, 17, 17, 17, 17, 17, 30},
	{31, 16, 16, 30, 16, 16, 31},
	{17, 17, 17, 31, 17, 17, 17},
	{31, 4, 4, 4, 4, 4, 31},
	{16, 16, 16, 16, 16, 16, 31},
	{17, 25, 25, 21, 19, 19, 17},
	{14, 17, 17, 17, 17, 17, 14},
	{30, 17, 17, 30, 16, 16, 16},
	{30, 17, 17, 30, 20, 18, 17},
	{31, 4, 4, 4, 4, 4, 4},
	{17, 17, 17, 17, 17, 10, 4},
	{17, 17, 17, 21, 21, 21, 10},
	{17, 17, 10, 4, 4, 4, 4},
	{4, 4, 4, 4, 4, 0, 4},
	{0, 0, 0, 0, 0, 4, 8},
	{0, 4, 4, 31, 4, 4, 0},
	{31, 16, 16, 30, 16, 16, 16},
	{14, 17, 16, 23, 17, 17, 14},
	{7, 2, 2, 2, 2, 18, 12},
	{17, 18, 20, 24, 20, 18, 17},
	{17, 27, 21, 21, 17, 17, 17},
	{14, 17, 17, 17, 21, 18, 13},
	{15, 16, 16, 14, 1, 1, 30},
	{17, 17, 17, 17, 17, 17, 14},
	{17, 17, 10, 4, 10, 17, 17},
	{31, 1, 2, 4, 8, 16, 31},
	{14, 17, 19, 21, 25, 17, 14},
	{4, 12, 4, 4, 4, 4, 14},
	{14, 17, 1, 2, 4, 8, 31},
	{30, 1, 1, 14, 1, 1, 30},
	{2, 6, 10, 18, 31, 2, 2},
	{31, 16, 16, 30, 1, 1, 30},
	{14, 16, 16, 30, 17, 17, 14},
	{31, 1, 2, 4, 8, 8, 8},
	{14, 17, 17, 14, 17, 17, 14},
	{14, 17, 17, 15, 1, 1, 14},
	{0, 0, 0, 0, 0, 0, 4},
	{0, 0, 0, 31, 0, 0, 0},
	{0, 4, 0, 0, 0, 4, 0},
	{1, 1, 2, 4, 8, 16, 16},
	{14, 17, 1, 2, 4, 0, 4},
}
#assert(len(alphabet) == len(glyphs))

// Compact single-line 5x7 font. Lowercase folds to uppercase.
text_width :: proc(text: string, scale: int) -> int {
	if scale <= 0 {return 0}
	n := 0
	for _ in text {n += 1}
	return max(0, 6 * n - 1) * scale
}
draw_text :: proc(c: Canvas, text: string, x, y, scale: int, color: u32) {
	if scale <= 0 {return}
	start := x
	for ch in text {
		letter := ch
		if ch >= 'a' && ch <= 'z' {letter -= 32}
		i := strings.index_rune(alphabet, letter)
		if i < 0 {i = len(glyphs) - 1}
		for row, j in glyphs[i] {
			for k in 0 ..< 5 {
				if row & (16 >> uint(k)) != 0 {
					fill_rect(c, {start + k * scale, y + j * scale, scale, scale}, color)
				}
			}
		}
		start += scale * 6
	}
}
center_text :: proc(c: Canvas, text: string, y, scale: int, color: u32) {
	draw_text(c, text, (c.width - text_width(text, scale)) / 2, y, scale, color)
}
