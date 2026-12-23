package main
import ui "../../../adapters/studio"
import v "../../../violet"
import ai "../../../violet/agent"
import bt "../../../violet/bluetooth"
import cam "../../../violet/camera"
import fs "../../../violet/fs"
import hp "../../../violet/haptics"
import im "../../../violet/images"
import loc "../../../violet/location"
import perm "../../../violet/permissions"
import prefs "../../../violet/preferences"
import raw "../../../violet/raw"
import wifi "../../../violet/wifi"
import "core:encoding/json"
import "core:fmt"
import "core:strings"
import "core:time"

application_checks :: proc(c: v.Canvas) {
	expect(
		"apps.cap_list",
		perm.validate("caps: camera,location # note", {.Camera, .Location}).issue == .None,
	)
	expect("apps.temp_privileged", perm.validate("tmp: .reserved").issue == .Privileged)
	report := perm.validate("caps: net camera location\nwhy: Map pins\n", {.Camera, .Location})
	expect("apps.manifest", report.issue == .None && report.why == "Map pins")
	expect("apps.privileged", perm.validate("caps: system").issue == .Privileged)
	expect("apps.missing", perm.validate("caps: mic", {.Camera}).issue == .Missing)
	expect("apps.duplicate", perm.validate("caps: net net").issue == .Duplicate)
	expect("apps.unknown", perm.validate("caps: fake").issue == .Unknown)
	answer, denied := perm.request_declared(report, .LLM)
	expect("apps.request_guard", answer == .Denied && denied == .EACCES)
	cfg := struct {
		size: int,
		dark: bool,
	} {
		size = 18,
		dark = true,
	}
	path :: "sdkcpui.options"
	defer fs.remove(path + ".a")
	defer fs.remove(path + ".b")
	expect("apps.prefs_save", prefs.save(path, cfg) == .NONE)
	defaults := cfg; defaults.size = 12
	loaded, gen, err := prefs.load(path, defaults)
	expect("apps.prefs_read", err == .NONE && loaded == cfg && gen > 0)
	prefs.reset(path, defaults)
	restored, gen2, re := prefs.load(path, cfg)
	expect("apps.prefs_reset", re == .NONE && restored == defaults && gen2 == gen + 1)
	distance := loc.distance({0, 179.5}, {0, -179.5})
	expect("apps.distance", distance > 111000 && distance < 112000)
	degrees, ok := loc.bearing({0, 0}, {0, 1})
	expect("apps.bearing", ok && abs(degrees - 90) < 0.01)
	track: loc.Tracker
	loc.update(&track, {.Test_Fix, 0, 0}, 0)
	loc.update(&track, {.Test_Fix, 0, 1}, time.Second)
	expect("apps.tracker", track.simulated && track.metres > 111000)
	loc.update(&track, {.Fix, 10, 0}, 2 * time.Second)
	expect("apps.fix_boundary", !track.simulated && track.metres == 0)
	loc.update(&track, {state = .Denied}, 3 * time.Second)
	expect("apps.pause", !track.valid && track.state == .Denied)
	p: hp.Player
	hp.start(&p, hp.pattern(.Confirm), 0)
	k, ready, delay := hp.advance(&p, 0)
	expect("apps.haptic_first", ready && k == .Press && delay == 90 * time.Millisecond)
	_, early, _ := hp.advance(&p, time.Millisecond)
	last, due, end := hp.advance(&p, delay)
	expect("apps.haptic_end", !early && due && last == .Success && end < 0)
	n, network := wifi.parse_network("id=3 channel=6 ssid=43616665 security=wpa2-wpa3 rssi=-65")
	expect(
		"apps.ssid",
		network && wifi.name(&n) == "Cafe" && n.security == .Transition && wifi.bars(n.rssi) == 2,
	)
	_, bad := wifi.parse_network("ssid=0z")
	expect("apps.ssid_invalid", !bad)
	state, known := wifi.parse("link=up connected=3 auto=1 state=idle")
	expect("apps.wifi", known && state.network.id == 3 && state.automatic)
	buf: [4096]byte
	_, wifi_err := wifi.read(buf[:])
	fmt.println("ODCOMPAT INFO wifi.read", wifi_err)
	expect("apps.wifi_state", wifi_err == .NONE)
	adv, heard := bt.parse("adv c4:11:22:33:44:55/r -50 4 020106")
	expect("apps.ble_adv", heard && adv.kind == .Advertisement && adv.rssi == -50)
	ch, found := bt.parse("char 2 15 1a 2a19")
	expect("apps.ble_char", found && ch.handle == 15 && ch.properties == 26)
	ev, notified := bt.parse("notified 2 15 0aff")
	bytes, decoded := bt.decode(ev.hex, buf[:])
	expect("apps.ble_notify", notified && decoded && len(bytes) == 2 && bytes[1] == 255)
	_, invalid := bt.parse("value 1 2 0z")
	expect("apps.ble_invalid", !invalid && !bt.valid_address("bad"))
	client: bt.Client
	expect("apps.ble_guard", bt.connect(&client, "bad") == .EINVAL && bt.scan(&client) == .EBADF)
	data, ae := ai.encode(
		{prompt = "Hello", schema = `{"type":"object"}`, images = {{.RGB, 1, 1, {1, 2, 3}}}},
	)
	if ae ==
	   .NONE {defer delete(data); expect("apps.agent_encode", json.is_valid(data, .JSON) && strings.contains(string(data), "\"schema\"") && strings.contains(string(data), "rgb"))} else {expect("apps.agent_encode", false)}
	simple, simple_err := ai.encode({prompt = "hello"})
	expect(
		"apps.agent_text",
		simple_err == .NONE &&
		strings.contains(string(simple), "[]") &&
		!strings.contains(string(simple), "max_tokens"),
	)
	delete(simple)
	limited, limit_err := ai.encode({prompt = "Hello", max_tokens = 72})
	expect(
		"apps.agent_limit",
		limit_err == .NONE && strings.contains(string(limited), `"max_tokens":72`),
	)
	delete(limited)
	_, ie := ai.encode({prompt = "No", schema = "[]"})
	expect("apps.agent_schema", ie == .EINVAL)
	msg, me := ai.decode(transmute([]byte)string(`{"t":"done","text":"ok","json":{"a":1}}`))
	defer ai.destroy(&msg)
	_, structured := ai.structured(&msg)
	expect("apps.agent_done", me == .NONE && msg.kind == .Done && msg.text == "ok" && structured)
	frame := cam.Frame {
		info = {width = 2, height = 2, stride = 2, format = raw.CAMERA_RAW8},
		data = {240, 40, 60, 10},
	}
	pixels := [4]u32{}
	canvas := v.Canvas{pixels[:], 2, 2, 2}
	expect("apps.bayer", cam.convert(canvas, frame) && pixels[0] == 0xfff0320a)
	frame.info.stride = 5; frame.info.format = raw.CAMERA_RAW10 | (3 << 8); frame.data = {10, 40, 0, 0, 0, 60, 240, 0, 0, 0}
	expect("apps.raw10", cam.convert(canvas, frame) && pixels[3] == 0xfff0320a)
	pixels[0] = 0xff010203
	part, valid := im.crop(canvas, {1, 1, 1, 1})
	expect("apps.crop", valid && part.pixels[0] == 0xfff0320a)
	scaled, se := im.resize(canvas, 4, 4, .Clockwise)
	defer im.free(&scaled)
	expect("apps.rotate", se == .NONE && scaled.pixels[3] == pixels[0])
	expect("apps.png", roundtrip(canvas, .PNG))
	expect("apps.qoi", roundtrip(canvas, .QOI))
	expect(
		"apps.photo_save",
		im.save("sdkcpui.photo", canvas) == .NONE && fs.remove("sdkcpui.photo") == .NONE,
	)
	screen_checks(c)
}
roundtrip :: proc(canvas: v.Canvas, format: im.Format) -> bool {
	bytes, e := im.encode(canvas, format)
	if e != .NONE {return false}
	defer delete(bytes)
	cache: im.Cache
	if im.init(&cache) != .NONE {return false}
	defer im.destroy(&cache)
	h, err := im.acquire(&cache, im.embedded("round", bytes[:]))
	if err != .NONE {return false}
	defer im.release(&cache, h)
	image, ok := im.image(&cache, h)
	return ok && image.width == 2 && image.pixels[0] == canvas.pixels[0]
}
screen_checks :: proc(c: v.Canvas) {
	target := ui.Frame{1, 2, 30, 40}
	result, done := ui.animate_frame({}, target, 0, .Enter, true)
	expect("screen.reduced", done && result == target)
	moving, finished := ui.animate_frame({}, target, 125 * time.Millisecond)
	expect("screen.reorder", !finished && moving.w > 0 && moving.w < target.w)
	frames: [3]ui.Frame
	ok := ui.stack(
		{0, 0, 320, 44},
		.Horizontal,
		{{size = 100}, {weight = 1}, {weight = 1}},
		frames[:],
		10,
		true,
	)
	expect("screen.stack", ok && frames[0].x == 220 && frames[2].x == 0)
	cols, h := ui.adaptive_grid({0, 0, 320, 100}, frames[:], 150, 40, 8)
	expect("screen.grid", cols == 2 && h == 88)
	fh, fits := ui.flow({0, 0, 100, 0}, {{60, 30}, {50, 20}}, frames[:], 4)
	expect("screen.flow", fits && fh == 54)
	catalog := ui.Catalog {
		locale  = "fr-FR",
		entries = {{"fr", "item", "livre", "livres"}},
	}
	expect(
		"screen.locale",
		ui.translate(catalog, "item", 2) == "livres" &&
		ui.translate(catalog, "missing") == "missing",
	)
	issues: [2]ui.Problem
	first, good := ui.validate_form(
		{"a@b.com", "  "},
		{{kind = .Email}, {required = true}},
		issues[:],
	)
	expect("screen.validation", first == 1 && !good && issues[1] == .Required)
	expect(
		"screen.range",
		ui.validate("8", {kind = .Integer, bounded = true, minimum = 0, maximum = 5}) == .Range,
	)
	spans: [20]ui.Span
	runs: [24]ui.Run
	text, needed := ui.markdown("## Heading\n**Bold** [Link](help)", spans[:])
	layout := ui.rich_layout(text, {10, 80, 320, 200}, runs[:])
	ui.rich_draw(c, layout)
	expect("screen.markdown", needed <= len(spans) && !layout.truncated && len(layout.runs) == 3)
	if len(layout.runs) > 0 {
		b := layout.runs[len(layout.runs) - 1].bounds
		expect("screen.link", ui.rich_link(layout, b.x + 1, b.y + 1) == "help")
	}
	short := ui.rich_layout(text, {0, 0, 100, 2}, runs[:])
	expect("screen.overflow", short.truncated)
	access: ui.Access
	elements: [2]ui.Element
	ui.access_begin(&access, elements[:])
	ui.access_add(&access, "user", "field", "Name", {4, 120, 44, 44})
	ui.access_add(&access, "pin", "field", "PIN", {4, 180, 44, 44}, "secret", true)
	expect(
		"screen.focus",
		ui.focus_step(&access) == "user" && ui.focus_step(&access, true) == "pin",
	)
	ui.focus_ring(&access, c, ui.INK)
	buf: [2048]byte
	tree := ui.access_tree(&access, "sdkcpui")
	text_json, _ := ui.tree_json(buf[:], tree)
	expect("screen.redact", len(text_json) > 0 && !strings.contains(text_json, "secret"))
	expect(
		"screen.snapshot",
		ui.save_tree(tree, "sdkcpui.access", buf[:]) == .NONE &&
		fs.remove("sdkcpui.access") == .NONE,
	)
	expect("screen.wipe", transition_check(c, .Wipe))
	expect("screen.zoom", transition_check(c, .Zoom))
	expect("screen.drop", transition_check(c, .Drop))
}
transition_check :: proc(c: v.Canvas, style: ui.Transition) -> bool {
	n: ui.Navigation(Route)
	ui.nav_init(&n, .Home)
	defer ui.nav_destroy(&n)
	ui.push(&n, .Detail, style); ui.nav_finish(&n)
	ui.nav_event(&n, {kind = .Touch_Down, x = 10, y = 500, timestamp_us = 1000})
	ui.nav_event(&n, {kind = .Touch_Move, x = 370, y = 500, timestamp_us = 51000})
	ui.nav_draw(&n, c, nav_paint)
	return(
		n.dragging &&
		(style == .Zoom ? c.pixels[800 * 720 + 360] != c.pixels[0] : c.pixels[0] != c.pixels[len(c.pixels) - 1]) \
	)
}
