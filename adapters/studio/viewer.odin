package studio
import v "../../violet"
import assets "../../violet/assets"
import gesture "../../violet/gesture"
import "core:time"

Image_Viewer :: struct {
	viewport:       Frame,
	source:         v.Canvas,
	zoom:           f32,
	offset:         gesture.Point,
	gestures:       gesture.Recognizer,
	initial_zoom:   f32,
	initial_offset: gesture.Point,
}
viewer_init :: proc(view: ^Image_Viewer, viewport: Frame, source: v.Canvas, multitouch := true) {
	assert(viewport.w > 0 && viewport.h > 0 && source.width > 0 && source.height > 0)
	view^ = {
		viewport = viewport,
		source   = source,
		zoom     = 1,
	}
	view.gestures.mode = multitouch ? .Slots : .Touch
}
viewer_reset :: proc(view: ^Image_Viewer) {
	view.zoom = 1
	view.offset = {}
	gesture.reset(&view.gestures)
}
@(private)
image_size :: proc(view: ^Image_Viewer) -> gesture.Point {
	size := gesture.Point{f32(view.source.width), f32(view.source.height)}
	return size * (min(view.viewport.w / size.x, view.viewport.h / size.y) * view.zoom)
}
@(private)
clamp_pan :: proc(view: ^Image_Viewer) {
	r := view.viewport
	limit := (image_size(view) - gesture.Point{r.w, r.h}) * 0.5
	for i in 0 ..< 2 {d := max(0, limit[i]); view.offset[i] = clamp(view.offset[i], -d, d)}
}
viewer_zoom :: proc(view: ^Image_Viewer, zoom, x, y: f32) {
	r := view.viewport
	focus := gesture.Point{x - r.x - r.w / 2, y - r.y - r.h / 2}
	next := clamp(zoom, 1, 8)
	view.offset = focus - (focus - view.offset) * (next / view.zoom)
	view.zoom = next
	clamp_pan(view)
}
viewer_event :: proc(view: ^Image_Viewer, e: v.Event, now: time.Duration) -> bool {
	if (e.kind == .Slot_Down || e.kind == .Touch_Down) &&
	   !frame_at(view.viewport, e) {return false}
	batch := gesture.feed(&view.gestures, e, now)
	for ev in batch.events[:batch.count] {
		#partial switch ev.kind {
		case .Drag, .Drag_End:
			view.offset += ev.delta / SCALE
			clamp_pan(view)
		case .Transform_Start:
			view.initial_zoom = view.zoom
			view.initial_offset = view.offset
		case .Transform, .Transform_End:
			view.zoom = view.initial_zoom
			view.offset = view.initial_offset
			viewer_zoom(
				view,
				view.initial_zoom * ev.scale,
				ev.origin.x / SCALE,
				ev.origin.y / SCALE,
			)
			view.offset += (ev.position - ev.origin) / SCALE
			clamp_pan(view)
		case .Double_Tap:
			viewer_zoom(
				view,
				view.zoom > 1 ? 1 : 2.5,
				ev.position.x / SCALE,
				ev.position.y / SCALE,
			)
		}
	}
	return batch.count > 0
}
viewer_draw :: proc(view: ^Image_Viewer, c: v.Canvas) {
	r := frame_rect(view.viewport)
	dest, ok := assets.region(c, r)
	if !ok {return}
	size := image_size(view) * SCALE
	assets.blit(
		dest,
		view.source,
		{
			(r.w - int(size.x)) / 2 + int(view.offset.x * SCALE),
			(r.h - int(size.y)) / 2 + int(view.offset.y * SCALE),
			max(1, int(size.x)),
			max(1, int(size.y)),
		},
	)
}
