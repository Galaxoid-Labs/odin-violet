package main
import sdl "vendor:sdl3"

target, score: int

tap :: proc(x, y, seed: int) {
	dx, dy := x - 48 - target % 3 * 212, y - 490 - target / 3 * 212
	if dx >= 0 && dy >= 0 && dx < 200 && dy < 200 {
		score = score % 10 + 1
		target = (target + 1 + seed % 8) % 9
	}
}

draw :: proc() {
	sdl.SetRenderDrawColor(renderer, 16, 16, 37, 255)
	sdl.RenderClear(renderer)
	for i in 0 ..< 9 {
		x, y := 48 + i % 3 * 212, 490 + i / 3 * 212
		color: u32 = i == target ? 0xff71f5cd : 0xff302b52
		rect(x + 24, y, 152, 200, color)
		rect(x, y + 24, 200, 152, color)
		for j in 0 ..< 4 {
			circle(x + 24 + j % 2 * 152, y + 24 + j / 2 * 152, 24, color)
		}
	}
	x, y := 148 + target % 3 * 212, 590 + target / 3 * 212
	circle(x, y, 54, 0xff101025)
	circle(x, y, 32, 0xff71f5cd)
	rect(298, 330, 124, 14, 0xff71f5cd)
	for i in 0 ..< 10 {
		rect(54 + i * 62, 1220, 54, 16, i < score ? 0xff71f5cd : 0xff63559c)
	}
}
