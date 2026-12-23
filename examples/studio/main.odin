package main
import v "../../violet"

button := v.Button {
	bounds = {140, 962, 440, 172},
}
light := false
draw :: proc(c: v.Canvas) {
	sky: u32 = light ? 0xfffcf1dc : 0xff14152e
	ink: u32 = light ? 0xff342640 : 0xfffaf0db
	accent: u32 = light ? 0xffea6643 : 0xff8fe1d4
	v.clear_screen(c, sky)
	v.center_text(c, "ODIN / VIOLET", 210, 4, ink)
	v.circle(c, 360, 556, 168, accent)
	if !light {
		v.circle(c, 430, 500, 145, sky)
		for i in 0 ..< 5 {
			x, y := 400 + i * 40, 510 + (i * 73) % 131
			v.fill_rect(c, {x - 10, y - 2, 21, 5}, ink)
			v.fill_rect(c, {x - 2, y - 10, 5, 21}, ink)
		}
	}
	v.center_text(c, light ? "DAY" : "NIGHT", 795, 10, ink)
	track: u32 = button.held ? 0xff7466be : 0xff484567
	v.fill_rect(c, {226, 962, 268, 172}, track)
	v.circle(c, 226, 1048, 86, track)
	v.circle(c, 494, 1048, 86, track)
	v.circle(c, light ? 494 : 226, 1048, 68, accent)
	v.center_text(c, "TAP TO SWITCH", 1250, 5, ink)
}
input :: proc(e: v.Event) {
	if v.button_event(&button, e) {light = !light}
}
