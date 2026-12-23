package main
import vs "../../adapters/sdl3"
import v "../../violet"
main :: proc() {
	d, err := v.open_display()
	if err != .NONE {return}
	defer v.close_display(&d)
	events, event_err := v.open_events()
	if event_err != .NONE {return}
	defer v.close(events)
	surface, ok := vs.create(d.canvas)
	if !ok {return}
	defer vs.destroy(&surface)
	renderer = surface.renderer
	target = 4
	for {
		draw()
		if vs.present(surface, &d) != .NONE {return}
		for {
			e, err := v.next_event(events)
			if err != .NONE {return}
			if v.lifecycle(e) == .Quit {return}
			if v.lifecycle(e) == .Focus_Gained {break}
			if e.kind == .Touch_Down {
				tap(int(e.x), int(e.y), int(e.timestamp_us))
				break
			}
		}
	}
}
