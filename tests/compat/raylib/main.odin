package main

import "core:fmt"
import rl "vendor:raylib"
import r "../../../adapters/raylib"
import v "../../../violet"

main :: proc() {
	fmt.println("ODCOMPAT BEGIN")
	d, err := v.open_display()
	if err != .NONE {return}
	defer v.close_display(&d)
	im, ok := r.image(d.canvas)
	if !ok {return}
	v.clear_screen(d.canvas, 0xff000000)
	rl.ImageDrawRectangle(&im, 64, 256, 128, 128, r.ink(0xff33aa77))
	rl.ImageDrawCircle(&im, 360, 800, 90, r.ink(0xff4050a0))
	if d.pixels[300*d.stride+90] != 0xff33aa77 || d.pixels[800*d.stride+360] != 0xff4050a0 {return}
	if v.show(&d) != .NONE {return}
	fmt.println("ODCOMPAT PASS raylib.image_draw")
	fmt.println("ODCOMPAT END 1 0")
}
