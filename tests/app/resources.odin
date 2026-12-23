package main

import v "../../violet"
import assets "../../violet/assets"
import fs "../../violet/fs"
import g "../../violet/gesture"
import "core:time"

gesture_tests :: proc() {
	r: g.Recognizer
	down := v.Event {
		kind = .Touch_Down,
		x    = 10,
		y    = 20,
	}
	up := v.Event {
		kind = .Touch_Up,
		x    = 10,
		y    = 20,
	}
	ms :: time.Millisecond
	g.feed(&r, down, 0)
	tap := g.feed(&r, up, 90 * ms)
	check("gesture.tap", tap.count == 1 && tap.events[0].kind == .Tap)
	g.feed(&r, down, 120 * ms)
	check("gesture.double", g.feed(&r, up, 160 * ms).events[0].kind == .Double_Tap)
	g.feed(&r, down, 200 * ms)
	check(
		"gesture.hold",
		g.tick(&r, 750 * ms).events[0].kind == .Long_Press &&
		g.tick(&r, 800 * ms).count == 0 &&
		g.feed(&r, up, 850 * ms).count == 0,
	)
	g.feed(&r, down, 900 * ms)
	move := g.feed(&r, {kind = .Touch_Move, x = 84, y = 20}, 960 * ms)
	check(
		"gesture.drag",
		move.count == 2 && move.events[0].kind == .Drag_Start && move.events[1].delta.x == 74,
	)
	sw := g.feed(&r, {kind = .Touch_Up, x = 154, y = 20}, 1100 * ms)
	check(
		"gesture.swipe",
		sw.count == 2 && sw.events[0].kind == .Drag_End && sw.events[1].direction == .Right,
	)
	r = {
		mode = .Slots,
	}
	check("gesture.filter", g.feed(&r, down, 0).count == 0 && r.active == 0)
	g.feed(&r, {kind = .Slot_Down, code = 3, x = 100}, 0)
	start := g.feed(&r, {kind = .Slot_Down, code = 8, x = 200}, ms)
	check(
		"gesture.pair",
		start.events[0].kind == .Transform_Start && start.events[0].position.x == 150,
	)
	pinch := g.feed(&r, {kind = .Slot_Move, code = 8, x = 100, y = 200}, 2 * ms)
	check(
		"gesture.pinch_rotate",
		pinch.events[0].scale == 2 && abs(pinch.events[0].rotation - 1.5708) < 0.001,
	)
	end := g.feed(&r, {kind = .Slot_Up, code = 8, x = 100, y = 200}, 3 * ms)
	check(
		"gesture.release",
		end.events[0].kind == .Transform_End &&
		g.feed(&r, {kind = .Slot_Up, code = 3}, 4 * ms).count == 0 &&
		r.active == 0,
	)
	g.feed(&r, {kind = .Slot_Down, code = 2}, ms)
	lost := v.Event {
		kind  = .Lifecycle,
		value = 2,
	}
	check("gesture.cancel", g.feed(&r, lost, ms).events[0].kind == .Cancel && r.active == 0)
	stick := g.Stick {
		center    = {10, 20},
		radius    = 50,
		dead_zone = 0.1,
	}
	check("gesture.dead_zone", g.stick_event(&stick, down) && stick.axis == g.Point{})
	g.stick_event(&stick, {kind = .Touch_Move, x = 200, y = 20})
	check(
		"gesture.stick",
		abs(stick.axis.x - 1) < 0.001 &&
		g.stick_event(&stick, up) &&
		!stick.active &&
		stick.axis.x == 0,
	)
	r = {
		mode = .Slots,
	}
	g.feed(&r, {kind = .Slot_Down, code = 0, x = 1}, 0)
	g.feed(&r, {kind = .Slot_Down, code = 1, x = 1}, ms)
	third := g.feed(&r, {kind = .Slot_Down, code = 2}, ms * 2)
	check(
		"gesture.extra_contact",
		third.count == 1 && third.events[0].kind == .Cancel && !r.paired,
	)
	g.reset(&r)
	check(
		"gesture.bad_slot",
		g.feed(&r, {kind = .Slot_Down, code = 16}, 0).count == 0 && r.active == 0,
	)
	button := g.Button {
		bounds = {0, 0, 70, 70},
	}
	press, _ := g.button_event(&button, down)
	_, release := g.button_event(&button, lost)
	check("gesture.button", press && release && !button.held)
}

asset_tests :: proc() {
	s: assets.Store
	check("assets.init", assets.init(&s) == .NONE && assets.init(&s) == .EBUSY)
	defer assets.destroy(&s)
	data := [?][]byte {
		#load("../compat/fixtures/pixel.png"),
		#load("../compat/fixtures/pixel.jpg"),
		#load("../compat/fixtures/pixel.bmp"),
		#load("../compat/fixtures/pixel.qoi"),
		#load("../compat/fixtures/pixel.ppm"),
		#load("../compat/fixtures/pixel.tga"),
	}
	keys := [?]string {
		"assets.png",
		"assets.jpeg",
		"assets.bmp",
		"assets.qoi",
		"assets.ppm",
		"assets.tga",
	}
	for src, i in data {
		h, err := assets.load_image(&s, assets.embedded(keys[i], src))
		im, ok := assets.image(&s, h)
		check(keys[i], err == .NONE && ok && im.width == 8 && im.height == 8)
		if i == 0 {
			cell, yes := assets.tile(im, 4, 4, 3)
			_, bad := assets.tile(im, 4, 4, 4)
			check(
				"assets.atlas",
				yes && !bad && cell.stride == 8 && cell.pixels[0] == im.pixels[36],
			)
		}
		assets.release(&s, h)
	}
	tmp := [4]u32{0xff000000, 0xff000000, 0xff000000, 0xff000000}
	red := [1]u32{0x80ff0000}
	assets.blit({tmp[:], 2, 2, 2}, {red[:], 1, 1, 1}, {-1, 0, 2, 2})
	check("assets.alpha_clip", tmp[0] == 0xff800000 && tmp[1] == 0xff000000 && tmp[2] == tmp[0])
	_, err := assets.load_image(&s, assets.embedded("bad", []byte{4, 2}))
	check("assets.invalid", err == .EINVAL)
	h, se := assets.load_sound(&s, assets.embedded("chime", #load("../audio/tone.wav")))
	sound, ok := assets.sound(&s, h)
	check("assets.sound", ok && se == .NONE && len(sound.pcm) > 960 && assets.release(&s, h))
	blob := [3]byte{65, 66, 67}
	source := assets.embedded("abc", blob[:])
	t, _ := assets.load_text(&s, source)
	blob[0] = 90
	t2, _ := assets.load_text(&s, source)
	value, found := assets.text(&s, t)
	check(
		"assets.cache",
		t == t2 && found && value == "ABC" && assets.unload(&s, "abc", .Text) == .EBUSY,
	)
	assets.release(&s, t)
	check("assets.trim", assets.trim(&s) > 0 && s.used == 3 && assets.stats(&s).pinned == 1)
	assets.release(&s, t2)
	t3, _ := assets.load_text(&s, source)
	check("assets.stale", t3 != t && !assets.release(&s, t) && assets.release(&s, t3))
	path :: "sdkapptest.bin"
	write := fs.write_file(path, blob[:])
	defer fs.remove(path)
	f, fe := assets.load_bytes(&s, assets.file(path))
	bytes, read := assets.bytes(&s, f)
	check("assets.file", write == .NONE && fe == .NONE && read && string(bytes) == "ZBC")
	check(
		"assets.retain",
		assets.retain(&s, f) &&
		assets.release(&s, f) &&
		assets.release(&s, f) &&
		assets.unload(&s, path, .Bytes) == .NONE,
	)
	_, invalid := assets.load_text(&s, assets.embedded("invalid", []byte{0xff, 0x81}))
	check("assets.utf8", invalid == .EINVAL)
	small: assets.Store
	assets.init(&small, 3)
	defer assets.destroy(&small)
	pinned, _ := assets.load_bytes(&small, source)
	_, busy := assets.load_bytes(&small, assets.embedded("second", blob[:]))
	assets.release(&small, pinned)
	_, loaded := assets.load_bytes(&small, assets.embedded("second", blob[:]))
	check(
		"assets.eviction",
		busy == .ENOSPC && loaded == .NONE && assets.stats(&small).resident == 1,
	)
}
