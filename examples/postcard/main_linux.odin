package main
import ui "../../adapters/studio"
import v "../../violet"
import app "../../violet/app"
import assets "../../violet/assets"
import camera "../../violet/camera"
import hp "../../violet/haptics"
import images "../../violet/images"
import permissions "../../violet/permissions"
import prefs "../../violet/preferences"
import res "../../violet/resources"
import "core:math"
import "core:strings"
import "core:time"

Settings :: struct {
	spanish: bool,
	mirror:  bool,
	turn:    int,
}
config: Settings
texts := [?]ui.Translation {
	{"es", "Postcard", "Postal", ""},
	{"es", "Done", "Listo", ""},
	{"es", "Language", "Idioma", ""},
	{"es", "Rotate", "Girar", ""},
	{"es", "Mirror", "Reflejar", ""},
	{"es", "Camera", "Cámara", ""},
	{"es", "Save PNG", "Guardar PNG", ""},
	{"es", "Sample", "Ejemplo", ""},
	{"es", "Saved on device", "Guardado", ""},
	{"es", "Photo", "Foto", ""},
	{"es", "Camera unavailable", "Cámara no disponible", ""},
	{"es", "Waiting for permission", "Esperando permiso", ""},
	{"es", "Could not save", "Error al guardar", ""},
}
captions: [2]string
tr :: proc(key: string) -> string {return ui.translate(
		{entries = texts[:], locale = config.spanish ? "es" : "en"},
		key,
	)}
source, output: v.Canvas
camera_buffer: []byte
cam: camera.Camera
buttons: [6]v.Button
frames: [6]ui.Frame
access: ui.Access
elements: [6]ui.Element
runs: [16]ui.Run
caption: ui.Rich_Layout
message := "Sample"
pending: bool
deadline: time.Duration
clock: time.Tick
photo: bool
// Generate an RGGB frame so the sample exercises the same conversion as a photo.
sample :: proc() {
	w :: 400
	pixels := camera_buffer[:4 * w * w]
	for y in 0 ..< w {
		for x in 0 ..< w {
			color := u32(0xffbd91)
			if y < 105 {color = 0x9892df}
			if (x - 278) * (x - 278) + (y - 116) * (y - 116) < 62 * 62 {color = 0xffefbd}
			if y > 192 - abs(x - 270) / 4 {color = 0x956da1}
			if y > 100 + abs(x - 104) * 3 / 4 {color = 0x584680}
			if y > 205 + abs(x - 320) / 3 {color = 0x302d57}
			if y > 253 {color = 0x416f90
				if y % 17 < 4 {color = 0x789fba}
				if abs(x - 278) < int(18 + 13 * math.sin(f64(y))) && y % 12 < 6 {color = 0xffcc92}
			}
			i := 4 * y * w + 2 * x
			pixels[i] = u8(color >> 16); pixels[i + 1] = u8(color >> 8)
			pixels[i + 2 * w] = u8(color >> 8); pixels[i + 2 * w + 1] = u8(color)
		}
	}
	camera.convert(
		source,
		{info = {width = 800, height = 800, stride = 800, format = 1}, data = pixels},
	)
	photo = false; message = "Sample"
}
main :: proc() {
	clock = time.tick_now()
	en, en_err := res.load("captions/en.md", 4096)
	defer delete(en)
	es, es_err := res.load("captions/es.md", 4096)
	defer delete(es)
	if en_err != .NONE || es_err != .NONE {return}
	captions = {strings.trim_space(string(en)), strings.trim_space(string(es))}
	source_err, output_err: v.Error
	source, source_err = images.create(400, 400)
	defer images.free(&source)
	output, output_err = images.create(400, 400)
	defer images.free(&output)
	if source_err != .NONE || output_err != .NONE {return}
	camera_buffer = make([]byte, camera.BUFFER_SIZE)
	defer delete(camera_buffer)
	defer camera.close(&cam)
	settings, _, err := prefs.load("sdkpost.prefs", Settings{})
	if err == .NONE {config = settings; config.turn = clamp(config.turn, 0, 3)}
	sample()
	frames[0] = {12, 96, 336, 46}
	ui.stack({12, 436, 336, 58}, .Horizontal, {{weight = 1}, {weight = 1}}, frames[1:3], 8)
	frames[3] = {12, 508, 336, 58}; frames[4] = {12, 580, 336, 58}
	frames[5] = {254, 37, 94, 48}
	for &b, i in buttons {b.bounds = ui.frame_rect(frames[i])}
	app.run({
		mode = .On_Demand,
		event = input,
		draw = draw,
		pause = proc(a: ^app.App) {camera.close(&cam)},
	})
}
action :: proc(a: ^app.App, i: int) {
	if i == 5 {app.quit(a); return}
	if pending {return}
	message = photo ? "Photo" : "Sample"
	switch i {
	case 0:
		config.spanish = !config.spanish
	case 1:
		config.turn = (config.turn + 1) % 4
	case 2:
		config.mirror = !config.mirror
	case 3:
		pending = true; deadline = time.tick_since(clock) + 30 * time.Second
		message = "Waiting for permission"
		return
	case 4:
		if images.save("sdkpost.png", output) ==
		   .NONE {message = "Saved on device"; hp.play(.Success)} else {message = "Could not save"}
		return
	}
	if prefs.save("sdkpost.prefs", config) != .NONE {message = "Could not save"}
}
input :: proc(a: ^app.App, e: v.Event) {
	if e.kind == .Key_Down {
		if e.code == 0x12b {ui.focus_step(&access)}
		if e.code ==
		   0x128 {for el, i in access.elements[:access.count] {if el.id == access.focus_id {action(a, i); return}}}
	}
	for &b, i in buttons {
		if v.button_event(&b, e) {
			if i == 0 && config.spanish == (e.x >= 360) {return}
			action(a, i)
		}
	}
	if !pending &&
	   e.kind == .Touch_Up &&
	   ui.rich_link(caption, f32(e.x) / 2, f32(e.y) / 2) ==
		   "reset" {sample(); config.mirror = false; config.turn = 0; if prefs.save("sdkpost.prefs", config) != .NONE {message = "Could not save"}}
}
capture :: proc(a: ^app.App) {
	if time.tick_since(clock) >
	   deadline {pending = false; message = "Camera unavailable"; camera.close(&cam); return}
	if !cam.opened {
		state, err := permissions.request(.Camera)
		if err == .NONE && state == .Pending {app.request_frame(a, 200 * time.Millisecond); return}
		if err != .NONE ||
		   state != .Allowed ||
		   camera.open(&cam, camera_buffer) !=
			   .NONE {message = "Camera unavailable"; pending = false; return}
	}
	result := camera.preview(&cam, source)
	if result == .EAGAIN {app.request_frame(a, 50 * time.Millisecond); return}
	camera.close(&cam); pending = false
	if result == .NONE {photo = true; message = "Photo"} else {message = "Camera unavailable"}
}
draw :: proc(a: ^app.App) {
	if pending {capture(a)}
	c := a.display.canvas
	p := ui.palette(false)
	ui.ground(c)
	ui.title(c, tr("Postcard"), false)
	ui.segmented(c, 12, 96, 336, {"English", "Español"}, config.spanish ? 1 : 0)
	images.transform(output, source, images.Rotation(config.turn), config.mirror)
	assets.blit(c, output, ui.rect(60, 158, 240, 240))
	ui.one_line(c, .Label, tr(message), 60, 402, 260, p.ink_1)
	ui.access_begin(&access, elements[:])
	names := [6]string{"Language", "Rotate", "Mirror", "Camera", "Save PNG", "Done"}
	for name, i in names {
		r := frames[i]
		ui.access_add(&access, name, "button", tr(name), r)
		if i >
		   0 {ui.action_key(c, r.x, r.y, r.w, r.h, tr(name), "", i == 4 ? .Strong : .Key, buttons[i].held)}
	}
	ui.focus_ring(&access, c, p.ink_1)
	spans: [12]ui.Span
	content, _ := ui.markdown(captions[config.spanish ? 1 : 0], spans[:], p.ink_1, p.ink_2)
	caption = ui.rich_layout(content, {18, 663, 328, 68}, runs[:])
	ui.rich_draw(c, caption)
	ui.home_indicator(c)
}
