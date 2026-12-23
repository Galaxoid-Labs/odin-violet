package main

import vr "../../adapters/raylib"
import v "../../violet"
import rl "vendor:raylib"

screen: rl.Image
ink :: vr.ink
box :: proc(x, y, w, h: int, c: u32) {
	rl.ImageDrawRectangle(&screen, i32(x), i32(y), i32(w), i32(h), ink(c))
}
dot :: proc(x, y, r: int, c: u32) {
	rl.ImageDrawCircle(&screen, i32(x), i32(y), i32(r), ink(c))
}

// Five bits per row. Draw the lettering with raylib rectangles.
alphabet :: " ABCDEHILNOPRTVWY!,+"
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
}
#assert(len(alphabet) == len(glyphs))
label :: proc(text: string, y, size: int, c: u32) {
	x := (720 - (len(text) * 6 - 1) * size) / 2
	for ch in text {
		for letter, i in alphabet {
			if ch != letter {continue}
			for row, j in glyphs[i] {
				for k in 0 ..< 5 {
					if row & (16 >> uint(k)) != 0 {box(x + k * size, y + j * size, size, size, c)}
				}
			}
		}
		x += 6 * size
	}
}
draw :: proc(day: bool) {
	sky: u32 = 0x100e28
	light: u32 = day ? 0xffbd68 : 0x83f1db
	shade: u32 = day ? 0xf17464 : 0x30adbb
	ring: u32 = day ? 0x82f6ea : 0xffb176
	rl.ImageClearBackground(&screen, ink(sky))
	for i in 0 ..< 90 {
		x, y := (i * 317 + 23) % 720, 110 + (i * i * 19 + i * 113) % 1370
		if y > 855 && y < 1210 {continue}
		dot(x, y, 1 + i % 3, 0x73679e)
	}
	label("ODIN + RAYLIB", 180, 5, 0xc5afff)
	stars := [5][2]int{{103, 443}, {542, 338}, {609, 727}, {170, 811}, {281, 317}}
	for pos in stars {
		x, y := pos[0], pos[1]
		box(x - 3, y - 19, 6, 38, ring)
		box(x - 17, y - 3, 34, 6, ring)
		box(x - 7, y - 7, 14, 14, ring)
	}
	for front in 0 ..< 2 {
		if front == 1 {
			dot(360, 578, 177, shade)
			dot(345, 561, 155, light)
			dot(268, 482, 18, 0xfff2d8)
			dot(297, 459, 8, 0xfff2d8)
			box(286, 530, 18, 39, sky)
			if day {box(411, 549, 34, 12, sky)} else {box(416, 530, 18, 39, sky)}
			box(332, 594, 56, 11, sky)
			box(321, 582, 11, 12, sky)
			box(388, 582, 11, 12, sky)
		}
		for x in -268 ..= 268 {
			h := 0
			for (h + 1) * (h + 1) * 4 + x * x <= 268 * 268 {h += 1}
			y := 578 - x / 3 + (front * 2 - 1) * h * 3 / 4
			dot(360 + x, y, 12, ring)
		}
	}
	label("HELLO,", 900, 14, 0xfff2dc)
	label("WORLD!", 1030, 14, light)
	box(170, 1310, 380, 92, 0x312852)
	label("TAP PLANET", 1339, 5, 0xfff2dc)
}
main :: proc() {
	d, err := v.open_display()
	if err != .NONE {return}
	defer v.close_display(&d)
	events, event_err := v.open_events()
	if event_err != .NONE {return}
	defer v.close(events)
	img, ok := vr.image(d.canvas)
	if !ok {return}
	screen = img
	day := false
	for {
		draw(day)
		if v.show(&d) != .NONE {return}
		for {
			e, err := v.next_event(events)
			if err != .NONE {return}
			if v.lifecycle(e) == .Quit {return}
			if v.lifecycle(e) == .Focus_Gained {break}
			if v.pressed({85, 380, 550, 420}, e) || v.pressed({170, 1310, 380, 92}, e) {
				day = !day
				break
			}
		}
	}
}
