// A window for testing the same Canvas draw and Event functions on a Mac.
package violet_desktop

import v "../../violet"
import s "vendor:sdl3"

run :: proc(
	title: cstring,
	draw: proc(c: v.Canvas),
	input: proc(e: v.Event),
	smoke := false,
) -> bool {
	if s.GetVersion() != s.VERSION {return false}
	if !s.Init({.VIDEO}) {return false}
	defer s.Quit()
	w := s.CreateWindow(title, 324, 720, {.RESIZABLE})
	if w == nil {return false}
	defer s.DestroyWindow(w)
	r := s.CreateRenderer(w, nil)
	if r == nil {return false}
	defer s.DestroyRenderer(r)
	if !s.SetRenderLogicalPresentation(r, 720, 1600, .LETTERBOX) {return false}
	tex := s.CreateTexture(r, .ARGB8888, .STREAMING, 720, 1600)
	if tex == nil {return false}
	defer s.DestroyTexture(tex)
	pixels := make([]u32, 720 * 1600)
	defer delete(pixels)
	canvas := v.Canvas{pixels, 720, 1600, 720}
	down := false
	for {
		draw(canvas)
		if !s.UpdateTexture(tex, nil, raw_data(pixels), 2880) ||
		   !s.RenderClear(r) ||
		   !s.RenderTexture(r, tex, nil, nil) ||
		   !s.RenderPresent(r) {return false}
		if smoke {return true}
		e: s.Event
		if !s.WaitEvent(&e) {return false}
		s.ConvertEventToRenderCoordinates(r, &e)
		ev := v.Event {
			timestamp_us = s.GetTicksNS() / 1000,
		}
		#partial switch e.type {
		case .QUIT, .WINDOW_CLOSE_REQUESTED:
			return true
		case .WINDOW_FOCUS_LOST, .WINDOW_FOCUS_GAINED:
			down = false
			ev.kind = .Lifecycle
			ev.value = e.type == .WINDOW_FOCUS_GAINED ? 1 : 2
		case .MOUSE_BUTTON_UP, .MOUSE_BUTTON_DOWN:
			down = e.type == .MOUSE_BUTTON_DOWN
			ev.kind = down ? .Touch_Down : .Touch_Up
			ev.x, ev.y = i32(e.button.x), i32(e.button.y)
		case .MOUSE_MOTION:
			if !down {continue}
			ev.kind = .Touch_Move
			ev.x, ev.y = i32(e.motion.x), i32(e.motion.y)
		case:
			continue
		}
		input(ev)
	}
}
