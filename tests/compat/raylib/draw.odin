package main
import r "../../../adapters/raylib"
import v "../../../violet"
import "core:fmt"
import rl "vendor:raylib"

drawing :: proc(d: ^v.Display) -> bool {
	if !r.init(d.canvas, .Validate) {return false}
	defer r.shutdown()
	rl.BeginDrawing()
	rl.ClearBackground({8, 16, 24, 255})
	rl.DrawRectangle(32, 80, 60, 60, {255, 30, 10, 255})
	rl.DrawCircle(360, 800, 96, {25, 200, 40, 255})
	rl.DrawTriangle({200, 300}, {200, 400}, {300, 400}, {0, 0, 255, 255})
	rl.EndDrawing()
	if r.present(d) != .NONE {return false}
	fmt.println(
		"DRAW ray",
		r.path(),
		r.vertices(),
		d.pixels[100 * d.stride + 50],
		d.pixels[800 * d.stride + 360],
	)
	if r.path() != .Validate || r.vertices() < 12 {return false}
	fmt.println("ODCOMPAT PASS raylib.encode")
	if d.pixels[100 * d.stride + 50] != 0xffff1e0a ||
	   d.pixels[800 * d.stride + 360] != 0xff19c828 ||
	   d.pixels[380 * d.stride + 225] != 0xff0000ff {return false}
	fmt.println("ODCOMPAT PASS raylib.shapes")
	rl.BeginDrawing()
	rl.ClearBackground({0, 0, 0, 255})
	rl.BeginMode2D({offset = {120, 200}, zoom = 2})
	rl.DrawRectangle(5, 5, 20, 20, {255, 255, 0, 255})
	rl.EndMode2D()
	rl.BeginScissorMode(10, 10, 15, 15)
	rl.DrawRectangle(0, 0, 60, 60, {0, 255, 0, 255})
	rl.EndScissorMode()
	rl.EndDrawing()
	if r.present(d) != .NONE || r.path() != .Software {return false}
	if d.pixels[220 * d.stride + 140] != 0xffffff00 ||
	   d.pixels[15 * d.stride + 12] != 0xff00ff00 ||
	   d.pixels[30 * d.stride + 30] != 0xff000000 {return false}
	fmt.println("ODCOMPAT PASS raylib.camera_clip")
	pixels := [4]u32{0xff0000ff, 0xff0000ff, 0xff0000ff, 0xff0000ff}
	tex := rl.LoadTextureFromImage(
		{data = &pixels, width = 2, height = 2, mipmaps = 1, format = .UNCOMPRESSED_R8G8B8A8},
	)
	if tex.id == 0 {return false}
	defer rl.UnloadTexture(tex)
	rl.BeginDrawing()
	rl.ClearBackground({0, 0, 0, 255})
	rl.DrawTexturePro(tex, {0, 0, 2, 2}, {30, 60, 80, 80}, {}, 0, {255, 255, 255, 255})
	rl.EndDrawing()
	if r.present(d) != .NONE ||
	   r.path() != .Software ||
	   d.pixels[90 * d.stride + 60] != 0xffff0000 {return false}
	fmt.println("ODCOMPAT PASS raylib.texture")
	for &p in pixels {p = 0xff00ff00}
	rl.UpdateTexture(tex, &pixels)
	rl.BeginDrawing()
	rl.ClearBackground({0, 0, 0, 255})
	rl.DrawTexture(tex, 64, 64, {255, 255, 255, 255})
	rl.DrawRectangle(200, 200, 40, 40, {255, 0, 0, 128})
	rl.EndDrawing()
	if r.present(d) != .NONE || d.pixels[64 * d.stride + 64] != 0xff00ff00 {return false}
	red := (d.pixels[220 * d.stride + 220] >> 16) & 255
	if red < 126 || red > 129 {return false}
	fmt.println("ODCOMPAT PASS raylib.update_alpha")
	rl.BeginDrawing()
	rl.ClearBackground({0, 0, 0, 255})
	rl.DrawText("Test", 10, 20, 30, {255, 255, 255, 255})
	rl.EndDrawing()
	if r.present(d) != .NONE || rl.MeasureText("Test", 30) <= 0 {return false}
	lit := 0
	for pixel in d.pixels[20 * d.stride:55 * d.stride] {if pixel == 0xffffffff {lit += 1}}
	if lit < 10 {return false}
	fmt.println("ODCOMPAT PASS raylib.font")
	return true
}

device_fallback :: proc(d: ^v.Display) -> bool {
	if !r.init(d.canvas, .Adreno) {return false}
	defer r.shutdown()
	rl.BeginDrawing()
	rl.ClearBackground({0, 0, 0, 255})
	rl.DrawRectangle(0, 0, 44, 44, {10, 20, 30, 255})
	rl.EndDrawing()
	if r.present(d) != .NONE ||
	   r.path() != .Software ||
	   d.pixels[20 * d.stride + 20] != 0xff0a141e {return false}
	fmt.println("ODCOMPAT PASS raylib.no_device")
	return true
}
