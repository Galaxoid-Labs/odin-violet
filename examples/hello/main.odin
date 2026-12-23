package main
import app "../../violet/app"
import "core:fmt"
import "core:math"

import vr "../../adapters/raylib"
import v "../../violet"
import rl "vendor:raylib"

ink :: proc(rgb: u32) -> rl.Color {return {u8(rgb >> 16), u8(rgb >> 8), u8(rgb), 255}}
box :: proc(x, y, w, h: int, c: u32) {
	rl.DrawRectangle(i32(x), i32(y), i32(w), i32(h), ink(c))
}
dot :: proc(x, y, r: int, c: u32) {
	rl.DrawCircle(i32(x), i32(y), f32(r), ink(c))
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
prism: rl.Shader
scene: rl.RenderTexture2D
draw :: proc(awake: bool) {
	sky: u32 = 0x100e28
	light: u32 = awake ? 0xffbd68 : 0x83f1db
	shade: u32 = awake ? 0xf17464 : 0x30adbb
	ring: u32 = awake ? 0x82f6ea : 0xffb176
	rl.BeginDrawing()
	defer rl.EndDrawing()
	if awake {rl.BeginTextureMode(scene)}
	rl.ClearBackground(ink(sky))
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
			if awake {box(411, 549, 34, 12, sky)} else {box(416, 530, 18, 39, sky)}
			box(332, 594, 56, 11, sky)
			box(321, 582, 11, 12, sky)
			box(388, 582, 11, 12, sky)
		}
		previous: rl.Vector2
		for i in 0 ..= 96 {
			phase := math.PI * f32(i) / 96
			x := 268 * math.cos(phase)
			y := 578 - x / 3 + f32(front * 2 - 1) * 100 * math.sin(phase)
			point := rl.Vector2{360 + x, y}
			if i > 0 {rl.DrawLineEx(previous, point, 24, ink(ring))}
			dot(int(point.x), int(point.y), 12, ring)
			previous = point
		}
	}
	label("HELLO,", 900, 14, 0xfff2dc)
	label("WORLD!", 1030, 14, light)
	box(170, 1310, 380, 92, 0x312852)
	label("TAP PLANET", 1339, 5, 0xfff2dc)
	if awake {
		rl.EndTextureMode()
		rl.BeginShaderMode(prism)
		rl.DrawTextureRec(scene.texture, {0, 0, 720, -1600}, {0, 0}, rl.WHITE)
		rl.EndShaderMode()
	}
}
release :: proc() {
	rl.UnloadRenderTexture(scene)
	rl.UnloadShader(prism)
	vr.shutdown()
}
day: bool
main :: proc() {
	app.run({
		mode = .On_Demand,
		init = proc(a: ^app.App) -> v.Error {
			if !vr.init(a.display.canvas, .Validate) {return .EIO}
			prism = rl.LoadShader(nil, "prism.frag")
			scene = rl.LoadRenderTexture(720, 1600)
			if !rl.IsShaderValid(prism) || !rl.IsRenderTextureValid(scene) {
				release()
				return .EIO
			}
			amount: f32 = 0.85
			tint := [3]f32{1.0, 0.95, 1.0}
			rl.SetShaderValue(prism, rl.GetShaderLocation(prism, "amount"), &amount, .FLOAT)
			rl.SetShaderValue(prism, rl.GetShaderLocation(prism, "tint"), &tint, .VEC3)
			return .NONE
		},
		shutdown = proc(a: ^app.App) {release()},
		present = proc(a: ^app.App) -> v.Error {err := vr.present(&a.display)
			fmt.println("Hello renderer", vr.path(), vr.vertices())
			return err},
		draw = proc(a: ^app.App) {draw(day)},
		event = proc(a: ^app.App, e: v.Event) {
			if v.pressed({85, 380, 550, 420}, e) || v.pressed({170, 1310, 380, 92}, e) {day = !day}
		},
	})
}
