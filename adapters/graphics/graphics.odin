package graphics
Mode :: enum i32 {
	Software,
	Validate,
	Adreno,
}
foreign import bridge "system:violet_graphics"
@(default_calling_convention = "c")
foreign bridge {
	ov_renderer_new :: proc(renderer: rawptr, w, h: i32, mode: Mode) -> rawptr ---
	ov_renderer_free :: proc(ctx: rawptr) ---
	ov_renderer_flush :: proc(ctx: rawptr) -> i32 ---
	ov_renderer_path :: proc(ctx: rawptr) -> Mode ---
	ov_renderer_vertices :: proc(ctx: rawptr) -> i32 ---
}
