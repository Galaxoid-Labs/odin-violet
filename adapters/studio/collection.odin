package studio
import v "../../violet"
import "base:runtime"
import "core:time"

// Fixed-height rows, with a single visible range regardless of the data size.
Collection :: struct {
	viewport:              Frame,
	count, columns:        int,
	maximum:               f32,
	row_height, gap:       f32,
	scroll:                Scroller,
	refresh_distance:      f32,
	refreshing:            bool,
	active, dragged, held: bool,
	start_y, start_x:      f32,
	pressed:               int,
	started:               time.Tick,
	buffer:                []u32,
	allocator:             runtime.Allocator,
}
Collection_Event :: struct {
	kind:  enum {
		None,
		Select,
		Context,
		Refresh,
	},
	index: int,
}
collection_init :: proc(
	s: ^Collection,
	viewport: Frame,
	count: int,
	row_height: f32,
	columns := 1,
	gap: f32 = 0,
	allocator := context.allocator,
) {
	assert(s.scroll == nil)
	s.allocator = allocator
	s.pressed = -1
	s.scroll = scroll_create(viewport.h, 0, false)
	collection_layout(s, viewport, count, row_height, columns, gap)
}
collection_layout :: proc(
	s: ^Collection,
	viewport: Frame,
	count: int,
	row_height: f32,
	columns := 1,
	gap: f32 = 0,
) {
	assert(
		viewport.w > 0 &&
		viewport.h > 0 &&
		row_height >= 1 &&
		count >= 0 &&
		columns > 0 &&
		gap >= 0 &&
		f32(columns - 1) * gap < viewport.w,
	)
	s.viewport, s.count, s.row_height, s.columns, s.gap = viewport, count, row_height, columns, gap
	rows := count / columns + (count % columns != 0 ? 1 : 0)
	s.maximum = max(0, f32(rows) * (row_height + gap) - gap - viewport.h)
	scroll_resize(s.scroll, viewport.h, s.maximum)
	if !s.active {scroll_set(s.scroll, clamp(scroll_offset(s.scroll), 0, s.maximum))}
}
collection_destroy :: proc(s: ^Collection) {
	if s.scroll != nil {scroll_destroy(s.scroll)}
	if len(s.buffer) > 0 {delete(s.buffer, s.allocator)}
	s^ = {}
}
collection_range :: proc(s: ^Collection) -> (first, limit: int) {
	top := scroll_shown(s.scroll)
	pitch := s.row_height + s.gap
	first = clamp(int(max(0, top) / pitch) * s.columns, 0, s.count)
	limit = clamp((int(max(0, top + s.viewport.h) / pitch) + 1) * s.columns, first, s.count)
	return
}
collection_cell :: proc(s: ^Collection, index: int) -> Frame {
	r := s.viewport
	width := (r.w - s.gap * f32(s.columns - 1)) / f32(s.columns)
	return {
		r.x + f32(index % s.columns) * (width + s.gap),
		r.y + f32(index / s.columns) * (s.row_height + s.gap) - scroll_shown(s.scroll),
		width,
		s.row_height,
	}
}
collection_index :: proc(s: ^Collection, x, y: f32) -> int {
	r := s.viewport
	if x < r.x || x >= r.x + r.w || y < r.y || y >= r.y + r.h {return -1}
	offset := y - r.y + scroll_shown(s.scroll)
	if offset < 0 {return -1}
	col := int((x - r.x) * f32(s.columns) / (r.w + s.gap))
	index := int(offset / (s.row_height + s.gap)) * s.columns + col
	if index >= s.count {return -1}
	cell := collection_cell(s, index)
	return x < cell.x + cell.w && y < cell.y + cell.h ? index : -1
}
collection_jump :: proc(s: ^Collection, index: int) {
	if index < 0 || index >= s.count {return}
	scroll_set(s.scroll, min(s.maximum, f32(index / s.columns) * (s.row_height + s.gap)))
}
collection_cancel :: proc(s: ^Collection) {
	s.active, s.dragged, s.held = false, false, false
	s.pressed = -1
	scroll_cancel(s.scroll)
}
collection_event :: proc(s: ^Collection, e: v.Event) -> (result: Collection_Event) {
	if v.lifecycle(e) == .Focus_Lost {collection_cancel(s); return}
	x, y := f32(e.x) / SCALE, f32(e.y) / SCALE
	t := scroll_stamp(e.timestamp_us)
	#partial switch e.kind {
	case .Touch_Down:
		if !v.contains(frame_rect(s.viewport), int(e.x), int(e.y)) {return}
		s.active, s.held = true, false
		s.start_x, s.start_y, s.started = x, y, time.tick_now()
		s.dragged = scroll_down(s.scroll, y, t)
		s.pressed = s.dragged ? -1 : collection_index(s, x, y)
	case .Touch_Move, .Touch_Up:
		if !s.active {return}
		if abs(y - s.start_y) > 10 || s.dragged {
			s.dragged = true
			s.pressed = -1
			scroll_moved(s.scroll, y, t)
		} else if abs(x - s.start_x) > 10 {s.pressed = -1}
		if e.kind == .Touch_Up {
			if s.dragged &&
			   !s.refreshing &&
			   s.refresh_distance > 0 &&
			   -scroll_shown(s.scroll) >= s.refresh_distance {
				s.refreshing = true
				result = {.Refresh, -1}
			} else if !s.held &&
			   s.pressed >= 0 &&
			   s.pressed == collection_index(s, x, y) {result = {.Select, s.pressed}}
			scroll_up(s.scroll, t)
			s.active = false
			s.pressed = -1
		}
	}
	return
}
collection_tick :: proc(s: ^Collection) -> (result: Collection_Event, delay: time.Duration) {
	delay = -1
	if scroll_moving(s.scroll) {scroll_step(s.scroll); delay = 16 * time.Millisecond}
	if s.active && s.pressed >= 0 && !s.held {
		left := 500 * time.Millisecond - time.tick_since(s.started)
		if left <=
		   0 {s.held = true; result = {.Context, s.pressed}} else if delay < 0 || left < delay {delay = left}
	}
	return
}
Cell_Draw :: #type proc(c: v.Canvas, index: int, frame: Frame, pressed: bool, data: rawptr)
collection_draw :: proc(s: ^Collection, c: v.Canvas, draw: Cell_Draw, data: rawptr = nil) {
	assert(valid(c) && draw != nil)
	if len(s.buffer) == 0 {s.buffer = make([]u32, 720 * 1600, s.allocator)}
	area := frame_rect(s.viewport)
	x0, x1 := clamp(area.x, 0, 720), clamp(area.x + area.w, 0, 720)
	y0, y1 := clamp(area.y, 0, 1600), clamp(area.y + area.h, 0, 1600)
	if x0 >= x1 || y0 >= y1 {return}
	canvas := v.Canvas{s.buffer, 720, 1600, 720}
	for y in y0 ..< y1 {copy(s.buffer[y * 720 + x0:y * 720 + x1], c.pixels[y * 720 + x0:y * 720 + x1])}
	first, limit := collection_range(s)
	for i in first ..< limit {
		r := collection_cell(s, i)
		if r.y + r.h > s.viewport.y &&
		   r.y < s.viewport.y + s.viewport.h {draw(canvas, i, r, i == s.pressed, data)}
	}
	for y in y0 ..< y1 {copy(c.pixels[y * 720 + x0:y * 720 + x1], s.buffer[y * 720 + x0:y * 720 + x1])}
}
