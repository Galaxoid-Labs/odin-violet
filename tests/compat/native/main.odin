package main

import ui "../../../adapters/studio"
import v "../../../violet"
import "core:fmt"

main :: proc() {
	fmt.println("ODCOMPAT BEGIN")
	d, err := v.open_display()
	if err != .NONE {return}
	defer v.close_display(&d)
	fd, event_err := v.open_events()
	if event_err != .NONE {return}
	defer v.close(fd)
	_, vs := v.vsync(&d)
	if vs != .NONE {return}
	buf: [4096]byte
	reply, se := v.status(buf[:])
	if se != .NONE || len(reply) == 0 {return}
	fmt.println("ODCOMPAT PASS display.events_vsync_status")
	gpu, ge := v.open_gpu()
	fmt.println("ODCOMPAT INFO gpu.open", ge)
	if ge == .NONE {v.close(gpu)}
	c := d.canvas
	ui.page(c)
	ui.name(c, "Compatibility")
	ui.key(c, 12, 350, 336, "Studio")
	if c.pixels[750 * d.stride + 100] != ui.KEY || ui.width("Studio") <= 0 {return}
	if v.show(&d) != .NONE {return}
	fmt.println("ODCOMPAT PASS studio.key_text")
	faceplate_checks(c)
	navigation_checks(c)
	widgets_checks(c)
	detail_checks(c)
	sensor_checks()
	application_checks(c)
	resource_checks()
 utility_checks()
 refresh_checks(c)
	editor_checks(c)
	keyboard_checks(c)
	notebook_checks()
	fmt.println("ODCOMPAT END", total + 2 - failures, failures)
}
