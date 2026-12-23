package main

import "core:image"
import _ "core:image/png"
import _ "core:image/jpeg"
import _ "core:image/bmp"
import _ "core:image/qoi"
import _ "core:image/netpbm"
import _ "core:image/tga"

decode :: proc(data: []byte) -> bool {
	img, err := image.load_from_bytes(data)
	if err != nil || img == nil {return false}
	defer image.destroy(img)
	return img.width == 8 && img.height == 8 && len(img.pixels) >= 64*3
}

images :: proc() {
	check("image.png", decode(#load("fixtures/pixel.png")))
	check("image.jpg", decode(#load("fixtures/pixel.jpg")))
	check("image.bmp", decode(#load("fixtures/pixel.bmp")))
	check("image.qoi", decode(#load("fixtures/pixel.qoi")))
	check("image.ppm", decode(#load("fixtures/pixel.ppm")))
	check("image.tga", decode(#load("fixtures/pixel.tga")))
}
