package main
import "core:fmt"
import s "vendor:sdl3"
import img "vendor:sdl3/image"
import ttf "vendor:sdl3/ttf"

addons :: proc() -> bool {
	png := #load("../fixtures/pixel.png")
	image := img.Load_IO(s.IOFromConstMem(raw_data(png), uint(len(png))), true)
	if image == nil {return false}
	defer s.DestroySurface(image)
	if image.w != 8 || image.h != 8 {return false}
	fmt.println("ODCOMPAT PASS sdl3.image")
	if !ttf.Init() {return false}
	defer ttf.Quit()
	data := #load("../fixtures/v.ttf")
	font := ttf.OpenFontIO(s.IOFromConstMem(raw_data(data), uint(len(data))), true, 40)
	if font == nil {return false}
	defer ttf.CloseFont(font)
	msg := string("VV")
	w, h: i32
	if !ttf.GetStringSize(font, raw_data(msg), 2, &w, &h) || w < 40 || h < 20 {return false}
	fmt.println("ODCOMPAT PASS sdl3.ttf_metrics")
	result := ttf.RenderText_Blended(font, raw_data(msg), 2, {255, 255, 255, 255})
	if result == nil {return false}
	defer s.DestroySurface(result)
	bytes := cast([^]byte)result.pixels
	for y in 0 ..< result.h {
		for x in 0 ..< result.w {
			if bytes[y * result.pitch + x * 4 + 3] >
			   200 {fmt.println("ODCOMPAT PASS sdl3.ttf_pixels"); return true}
		}}
	return false
}
