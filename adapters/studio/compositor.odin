package studio
import v "../../violet"
Compositor :: distinct rawptr
View_ID :: distinct int
Layer :: struct {
	handle:        rawptr,
	data:          [^]u32,
	width, height: int,
}
Receive :: enum i32 {
	Closed = -1,
	Timeout,
	Event,
}
// Violet reuses raw pointer and slot-down codes on the compositor event channel.
SCROLL :: v.Event_Kind(9)
BAND :: v.Event_Kind(10)
SCROLLING :: u16(1)
compositor_start :: proc() -> (comp: Compositor, err: v.Error) {
	err = v.Error(ovc_start(&comp))
	return
}
compositor_stop :: proc(comp: ^Compositor) {
	if comp^ != nil {ovc_stop(comp^); comp^ = nil}
}
compositor_next :: proc(
	comp: Compositor,
	timeout_ms: i32 = -1,
) -> (
	event: v.Event,
	status: Receive,
) {
	assert(comp != nil)
	status = ovc_next(comp, &event, timeout_ms)
	return
}
add_view :: proc(comp: Compositor, viewport: v.Rect) -> View_ID {
	assert(comp != nil)
	return ovc_view(comp, -1, bounds_of(viewport))
}
set_viewport :: proc(comp: Compositor, id: View_ID, viewport: v.Rect) -> bool {
	assert(comp != nil)
	return id >= 0 && ovc_view(comp, id, bounds_of(viewport)) == id
}
view_scroll :: proc(comp: Compositor, id: View_ID) -> i32 {assert(comp != nil); return ovc_scroll(
		comp,
		id,
		false,
		0,
	)}
set_scroll :: proc(comp: Compositor, id: View_ID, y: i32) -> i32 {assert(comp != nil)
	return ovc_scroll(comp, id, true, y)}
view_style :: proc(comp: Compositor, id: View_ID, indicator: u32 = 0, edge := false) -> bool {
	assert(comp != nil)
	return ovc_style(comp, id, indicator, edge)
}
layer_create :: proc(width, height: int) -> (layer: Layer, ok: bool) {
	ok = ovc_new(&layer, width, height)
	return
}
layer_destroy :: proc(layer: ^Layer) {ovc_free(layer)}
layer_canvas :: proc(layer: ^Layer) -> v.Canvas {
	assert(layer.handle != nil)
	return {layer.data[:layer.width * layer.height], layer.width, layer.height, layer.width}
}
take_layer :: proc(comp: Compositor, id: View_ID) -> (layer: Layer, ok: bool) {
	assert(comp != nil)
	ok = ovc_take(comp, id, &layer)
	return
}
// Moves ownership into the compositor. Discard borrowed canvases before transfer.
set_layer :: proc(comp: Compositor, id: View_ID, layer: ^Layer, origin, max_scroll: i32) -> bool {
	assert(comp != nil)
	return ovc_set(comp, id, layer, origin, max_scroll)
}
chrome :: proc(comp: Compositor, c: v.Canvas, damage: v.Rect) {
	assert(comp != nil)
	ovc_chrome(comp, pixels(c), bounds_of(damage))
}
foreign import compositor_bridge "system:studio_bridge"
@(default_calling_convention = "c")
foreign compositor_bridge {
	@(private)
	ovc_start :: proc(out: ^Compositor) -> i32 ---
	@(private)
	ovc_stop :: proc(s: Compositor) ---
	@(private)
	ovc_next :: proc(s: Compositor, out: ^v.Event, ms: i32) -> Receive ---
	@(private)
	ovc_view :: proc(s: Compositor, id: View_ID, r: Bounds) -> View_ID ---
	@(private)
	ovc_scroll :: proc(s: Compositor, id: View_ID, write: bool, y: i32) -> i32 ---
	@(private)
	ovc_style :: proc(s: Compositor, id: View_ID, color: u32, edge: bool) -> bool ---
	@(private)
	ovc_new :: proc(out: ^Layer, w, h: int) -> bool ---
	@(private)
	ovc_free :: proc(layer: ^Layer) ---
	@(private)
	ovc_take :: proc(s: Compositor, id: View_ID, out: ^Layer) -> bool ---
	@(private)
	ovc_set :: proc(s: Compositor, id: View_ID, layer: ^Layer, origin, max_scroll: i32) -> bool ---
	@(private)
	ovc_chrome :: proc(s: Compositor, pixels: [^]u32, r: Bounds) ---
}
