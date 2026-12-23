package main
import r "../../../adapters/raylib"
import v "../../../violet"
import "core:fmt"
import rl "vendor:raylib"

shader_test :: proc(d: ^v.Display) -> bool {
	if !r.init(d.canvas) {return false}
	defer r.shutdown()
	if !rl.CheckCollisionCircleRec({1, 1}, 2, {0, 0, 20, 20}) ||
	   rl.CheckCollisionCircleRec({40, 40}, 2, {0, 0, 20, 20}) {return false}
	fmt.println("ODCOMPAT PASS raylib.collision")
	src :: #load("../../../adapters/graphics/shaders/prism.frag", string)
	sh := rl.LoadShaderFromMemory(nil, cstring(src))
	if !rl.IsShaderValid(sh) || rl.IsShaderValid(rl.LoadShader(nil, "missing.frag")) {return false}
	defer rl.UnloadShader(sh)
	loc := rl.GetShaderLocation(sh, "amount")
	if loc < 0 || rl.GetShaderLocation(sh, "missing") != -1 {return false}
	fmt.println("ODCOMPAT PASS raylib.shader_load")
	target := rl.LoadRenderTexture(32, 32)
	fmt.println("DRAW target", target.id, rl.IsRenderTextureValid(target))
	if !rl.IsRenderTextureValid(target) {return false}
	defer rl.UnloadRenderTexture(target)
	rl.BeginTextureMode(target)
	rl.ClearBackground({0, 0, 255, 255})
	rl.DrawRectangle(0, 0, 32, 16, {255, 0, 0, 255})
	rl.EndTextureMode()
	tint := [3]f32{1, 1, 1}
	strength: f32 = 1
	rl.SetShaderValue(sh, rl.GetShaderLocation(sh, "tint"), &tint, .VEC3)
	rl.BeginDrawing()
	rl.ClearBackground({0, 0, 0, 255})
	rl.DrawTextureRec(target.texture, {0, 0, 32, -32}, {0, 0}, {255, 255, 255, 255})
	rl.BeginShaderMode(sh)
	rl.SetShaderValue(sh, loc, &strength, .FLOAT)
	rl.DrawTextureRec(target.texture, {0, 0, 32, -32}, {64, 0}, {255, 255, 255, 255})
	strength = 0
	rl.SetShaderValue(sh, loc, &strength, .FLOAT)
	rl.DrawTextureRec(target.texture, {0, 0, 32, -32}, {128, 0}, {255, 255, 255, 255})
	rl.EndShaderMode()
	rl.EndDrawing()
	if err := r.present(d); err != .NONE {fmt.println("DRAW present", err); return false}
	row := 8 * d.stride + 8
	c := d.pixels[row + 64]
	fmt.println(
		"DRAW shader",
		d.pixels[row],
		d.pixels[row + 16 * d.stride],
		c,
		d.pixels[row + 128],
	)
	if d.pixels[row] != 0xffff0000 || d.pixels[row + 16 * d.stride] != 0xff0000ff {return false}
	fmt.println("ODCOMPAT PASS raylib.target")
	if c >> 16 != 0xff00 || ((c >> 8) & 255) + (c & 255) < 254 {return false}
	fmt.println("ODCOMPAT PASS raylib.fragment")
	if d.pixels[row + 128] != 0xffff0000 {return false}
	fmt.println("ODCOMPAT PASS raylib.uniform_change")
	return true
}

font_test :: proc(d: ^v.Display) -> bool {
	if !r.init(d.canvas) {return false}
	defer r.shutdown()
	data := #load("../fixtures/v.ttf")
	points := [2]rune{' ', 'V'}
	font := rl.LoadFontFromMemory(
		".ttf",
		raw_data(data),
		i32(len(data)),
		40,
		raw_data(points[:]),
		2,
	)
	if font.texture.id == rl.GetFontDefault().texture.id || font.texture.id == 0 {return false}
	defer rl.UnloadFont(font)
	if rl.MeasureTextEx(font, "VV", 40, 0).x < 40 {return false}
	rl.BeginDrawing()
	rl.ClearBackground({0, 0, 0, 255})
	rl.DrawTextEx(font, "VV", {0, 0}, 40, 0, {255, 255, 255, 255})
	rl.EndDrawing()
	if r.present(d) != .NONE {return false}
	for p in d.pixels[:64 * d.stride] {if p == 0xffffffff {fmt.println("ODCOMPAT PASS raylib.ttf"); return true}}
	return false
}
