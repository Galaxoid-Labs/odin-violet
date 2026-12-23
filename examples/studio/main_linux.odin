package main
import v "../../violet"
main :: proc() {
	d, err := v.open_display()
	if err != .NONE {return}
	defer v.close_display(&d)
	fd, event_err := v.open_events()
	if event_err != .NONE {return}
	defer v.close(fd)
	for {
		draw(d.canvas)
		if v.show(&d) != .NONE {return}
		e, read_err := v.next_event(fd)
		if read_err != .NONE || v.lifecycle(e) == .Quit {return}
		input(e)
	}
}
