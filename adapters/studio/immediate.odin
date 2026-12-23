package studio
import v "../../violet"
import "base:runtime"

// Borrowed for the current invocation of View only.
UI :: distinct rawptr
View :: #type proc(ui: UI, state: rawptr)
Draw_Card :: #type proc(c: v.Canvas, area: v.Rect, state: rawptr)
Button :: struct {
	label:   string,
	primary: bool,
}
@(private)
Callback :: struct {
	ctx:   runtime.Context,
	state: rawptr,
	view:  View,
	draw:  Draw_Card,
}
@(private)
invoke_view :: proc "c" (cb: ^Callback, ui: UI) {
	context = cb.ctx
	cb.view(ui, cb.state)
}
@(private)
invoke_draw :: proc "c" (cb: ^Callback, data: [^]u32, w, h: int, b: Bounds) {
	context = cb.ctx
	cb.draw({data[:w * h], w, h, w}, {int(b.x), int(b.y), int(b.w), int(b.h)}, cb.state)
}
// Owns display and input until the native loop returns. Zero disables timed redraw.
run_ui :: proc(title: string, view: View, state: rawptr = nil, tick_ms: u64 = 0) {
	assert(view != nil)
	cb := Callback {
		ctx   = context,
		state = state,
		view  = view,
	}
	ovu_run(borrow(title), &cb, tick_ms, invoke_view)
}
card_stat :: proc(ui: UI, label, value: string) {ovu_card(ui, borrow(label), borrow(value))}
status :: proc(ui: UI, text: string) {ovu_status(ui, borrow(text))}
spacer :: proc(ui: UI, height: i32) {ovu_spacer(ui, height)}
button :: proc(ui: UI, label: string, primary := false) -> bool {return ovu_button(
		ui,
		borrow(label),
		primary,
	)}
primary_button :: proc(ui: UI, label: string) -> bool {return button(ui, label, true)}
button_row :: proc(ui: UI, buttons: []Button) -> int {
	if len(buttons) == 0 {return -1}
	return ovu_row(ui, raw_data(buttons), len(buttons))
}
// The callback borrows the full canvas. Draw within area and do not reenter UI.
canvas :: proc(ui: UI, height: i32, draw: Draw_Card, state: rawptr = nil) {
	assert(draw != nil)
	cb := Callback {
		ctx   = context,
		state = state,
		draw  = draw,
	}
	ovu_canvas(ui, height, &cb, invoke_draw)
}
foreign import immediate_bridge "system:studio_bridge"
@(default_calling_convention = "c")
foreign immediate_bridge {
	@(private)
	ovu_run :: proc(title: Text, cb: ^Callback, tick: u64, view: proc "c" (_: ^Callback, _: UI)) ---
	@(private)
	ovu_card :: proc(ui: UI, label, value: Text) ---
	@(private)
	ovu_status :: proc(ui: UI, text: Text) ---
	@(private)
	ovu_spacer :: proc(ui: UI, height: i32) ---
	@(private)
	ovu_button :: proc(ui: UI, text: Text, primary: bool) -> bool ---
	@(private)
	ovu_row :: proc(ui: UI, b: [^]Button, n: int) -> int ---
	@(private)
	ovu_canvas :: proc(ui: UI, h: i32, cb: ^Callback, draw: proc "c" (_: ^Callback, _: [^]u32, _: int, _: int, _: Bounds)) ---
}
