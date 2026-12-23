package main
import "core:fmt"
import "core:mem"
import v "../../violet"

main :: proc() {
	d, err := v.open_display()
	if err != .NONE {fmt.println("SDK display", err); return}
	defer v.close_display(&d)
	fd, event_err := v.open_events()
	if event_err != .NONE {return}
	defer v.close(fd)
	fmt.println("SDK display", d.info)
	info, vs := v.vsync(&d)
	fmt.println("SDK vsync", info, vs)
	buf: [4096]byte
	reply, status_err := v.status(buf[:])
	fmt.println("SDK status", len(reply), status_err)
	gpu, gerr := v.open_gpu()
	fmt.println("SDK gpu", gerr)
	if gerr == .NONE {v.close(gpu)}
	value := u32le(12345)
	write_err := v.save("sdkprobe.check", mem.ptr_to_bytes(&value))
	loaded, read_err := v.load("sdkprobe.check", buf[:])
	fmt.println(
		"SDK storage",
		write_err,
		read_err,
		len(loaded) == 4 && loaded[0] == 57 && loaded[1] == 48,
	)
	ready, poll_err := v.wait_readable(fd)
	fmt.println("SDK poll", ready, poll_err)
	x, y := d.width / 2, d.height / 2
	for {
		v.clear_screen(d.canvas, 0xff14122a)
		for i in 0 ..< 5 {
			v.circle(d.canvas, x, y, 170 - i * 34, i % 2 == 0 ? 0xff98f7da : 0xff14122a)
		}
		if v.show(&d) != .NONE {return}
		for {
			e, err := v.next_event(fd)
			if err != .NONE {return}
			if v.lifecycle(e) == .Quit {return}
			if v.lifecycle(e) == .Focus_Gained {break}
			if e.kind == .Touch_Down {x, y = int(e.x), int(e.y); break}
		}
	}
}
