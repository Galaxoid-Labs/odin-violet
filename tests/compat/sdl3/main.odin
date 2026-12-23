package main

import "core:fmt"
import s "vendor:sdl3"
import a "../../../adapters/sdl3"
import v "../../../violet"

main :: proc() {
	fmt.println("ODCOMPAT BEGIN")
	d, err := v.open_display()
	if err != .NONE {return}
	defer v.close_display(&d)
	surface, ok := a.create(d.canvas)
	if !ok {return}
	defer a.destroy(&surface)
	v.clear_screen(d.canvas, 0xff000000)
	rect := s.FRect{40, 200, 250, 240}
	if !s.SetRenderDrawColor(surface.renderer, 10, 20, 30, 255) {return}
	if !s.RenderFillRect(surface.renderer, &rect) {return}
	if a.present(surface, &d) != .NONE {return}
	if d.pixels[300*d.stride+90] != 0xff0a141e {return}
	fmt.println("ODCOMPAT PASS sdl3.software")
	fmt.println("ODCOMPAT END 1 0")
}
