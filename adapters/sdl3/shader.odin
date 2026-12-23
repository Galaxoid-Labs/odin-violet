package violet_sdl
import s "vendor:sdl3"

// CPU fragment programs compiled with the app. Not SDL_GPUShader handles.
Shader :: distinct u32
foreign import shaders "system:violet_graphics"
@(default_calling_convention = "c")
foreign shaders {
	ov_shader_load :: proc(name, source: cstring) -> Shader ---
	ov_shader_free :: proc(id: Shader) ---
	ov_shader_location :: proc(id: Shader, name: cstring) -> i32 ---
	ov_shader_set :: proc(id: Shader, location: i32, data: ^f32, width: i32) -> bool ---
	ov_shader_rect :: proc(id: Shader, r: ^s.Renderer, screen: ^s.Surface, texture: ^s.Texture, dest: ^s.FRect) -> bool ---
}
load_shader :: proc(name: cstring) -> Shader {return ov_shader_load(name, nil)}
load_shader_source :: proc(source: cstring) -> Shader {return ov_shader_load(nil, source)}
unload_shader :: proc(shader: Shader) {ov_shader_free(shader)}
uniform :: proc(shader: Shader, name: cstring, values: ..f32) -> bool {
	if len(values) < 1 || len(values) > 4 {return false}
	return ov_shader_set(shader, ov_shader_location(shader, name), &values[0], i32(len(values)))
}
draw_shader :: proc(
	ctx: Surface,
	shader: Shader,
	dest: s.FRect,
	texture: ^s.Texture = nil,
) -> bool {
	rect := dest
	return ov_shader_rect(shader, ctx.renderer, ctx.surface, texture, &rect)
}
