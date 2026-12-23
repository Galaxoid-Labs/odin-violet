package main

import ui "../../adapters/studio"
import v "../../violet"
import anim "../../violet/animation"
import app "../../violet/app"
import assets "../../violet/assets"
import dbg "../../violet/debug"
import g "../../violet/gesture"
import "core:fmt"
import "core:mem"

tracker: mem.Tracking_Allocator
frames: dbg.Frames
render: dbg.Scope
messages: dbg.Log
show_stats: bool
import "core:math"
import "core:time"

sky :: 0xff101026
ice :: 0xfff5f4ff
mint :: 0xff91eadb
dim :: 0xffaaa8cd
store: assets.Store
sprites: [4]v.Canvas
touch := g.Recognizer {
	mode = .Slots,
}
center := g.Point{360, 714}
world: int
names := [?]string{"Iris", "Ember", "Tide"}
angle: f32
zoom: f32 = 1
tilt: f32 = -0.35
start_zoom, start_tilt: f32
frozen: bool
began: time.Tick
backgrounds := [?]u32{sky, 0xff281321, 0xff09242b}
accents := [?]u32{0xffb7adff, 0xffffb080, mint}
previous: int
indicator: anim.Spring
pulse := anim.Spring {
	value = 1,
}
transition := anim.Player {
	clip = {duration = 420 * time.Millisecond, curve = .Sine_In_Out},
}
spark := anim.Player {
	clip = {
		duration = 1400 * time.Millisecond,
		curve = .Sine_In_Out,
		repeat = anim.FOREVER,
		ping_pong = true,
	},
}
blend: f32 = 1
glow: f32

switch_world :: proc(next: int) {
	dbg.log(&messages, .Info, names[next])
	previous, world = world, next
	anim.restart(&transition)
	blend = 0
	pulse.velocity = -5
}

load :: proc(a: ^app.App) -> v.Error {
	began = time.tick_now()
	h := assets.load_image(&store, assets.embedded("worlds", #load("worlds.png"))) or_return
	atlas, _ := assets.image(&store, h)
	for &sprite, i in sprites {
		cell, ok := assets.tile(atlas, 64, 64, i)
		if !ok {return .EINVAL}
		sprite = cell
	}
	return .NONE
}

handle :: proc(batch: g.Batch) {
	for i in 0 ..< batch.count {
		e := batch.events[i]
		switch e.kind {
		case .Tap:
			if e.position.x >= 480 && e.position.y < 224 {
				show_stats = !show_stats
				dbg.log(&messages, .Info, "Orbit / asset memory")
				continue
			}
			switch_world((world + 1) % 3)
		case .Double_Tap:
			zoom, tilt, center, frozen = 1, -0.35, {360, 714}, false
			switch_world(0)
		case .Long_Press:
			frozen = !frozen
		case .Drag, .Drag_End:
			center += e.delta
			center.x = clamp(center.x, 166, 554)
			center.y = clamp(center.y, 424, 972)
		case .Transform_Start:
			start_zoom, start_tilt = zoom, tilt
		case .Transform, .Transform_End:
			zoom = clamp(start_zoom * e.scale, 0.55, 1.45)
			tilt = start_tilt + e.rotation
		case .Swipe, .Drag_Start, .Cancel:
		}
	}
}

input :: proc(a: ^app.App, e: v.Event) {
	handle(g.feed(&touch, e, time.tick_since(began)))
}

update :: proc(a: ^app.App, dt: time.Duration) {
	handle(g.tick(&touch, time.tick_since(began)))
	blend = anim.advance(&transition, dt).value
	anim.spring(&indicator, f32(world), dt, 2.6, 0.72)
	anim.spring(&pulse, 1, dt, 2.3, 0.58)
	if !frozen {
		glow = anim.advance(&spark, dt).value
		angle += f32(dt) / f32(time.Second) * 0.85
		if angle >= 2 * math.PI {angle -= 2 * math.PI}
	}
}

point :: proc(t: f32, cs, sn: f32) -> g.Point {
	d := g.Point{math.cos(t) * 300, math.sin(t) * 116} * zoom
	return center + g.Point{cs * d.x - sn * d.y, sn * d.x + cs * d.y}
}
body :: proc(c: v.Canvas, which: int, p: g.Point, size: f32, opacity: u8 = 255) {
	w := int(size * zoom)
	assets.blit(c, sprites[which], {int(p.x) - w / 2, int(p.y) - w / 2, w, w}, opacity)
}
draw :: proc(a: ^app.App) {
	start := time.tick_now()
	dbg.record(&frames, a.clock.delta)
	c := a.display.canvas
	v.clear_screen(c, anim.color(backgrounds[previous], backgrounds[world], blend))
	accent := anim.color(accents[previous], accents[world], blend)
	star := anim.color(dim, ice, glow)
	for i in 0 ..< 160 {
		x, y := (i * 197 + 53) % 720, 265 + (i * i * 211 + 359 * i) % 860
		v.circle(c, x, y, i % 3 + 1, i % 6 == 0 ? dim : 0xff494976)
		if i % 21 == 0 {
			v.fill_rect(c, {x - 8, y - 1, 17, 3}, star)
			v.fill_rect(c, {x - 1, y - 8, 3, 17}, star)
		}
	}
	cs, sn := math.cos(tilt), math.sin(tilt)
	moon := point(angle, cs, sn)
	for layer in 0 ..< 2 {
		if layer == 1 {
			size := 345 * pulse.value
			if blend < 1 {body(c, previous, center, size)}
			body(c, world, center, size, u8(255 * blend))
		}
		for i in 0 ..< 340 {
			t := f32(i) * math.PI / 340 + f32(1 - layer) * math.PI
			p := point(t, cs, sn)
			v.circle(c, int(p.x), int(p.y), 2, layer == 0 ? 0xff63678c : 0xffd0cffa)
		}
		if (math.sin(angle) > 0) == (layer == 1) {body(c, 3, moon, 61)}
	}
	ui.label(c, "ORBIT", 20, 55, .Title, ice)
	buf: [32]byte
	fps := fmt.bprintf(buf[:], "%d FPS", int(a.clock.fps + 0.5))
	ui.label(c, frozen ? "PAUSED" : fps, 268, 62, .Label, mint)
	v.fill_rect(c, ui.rect(20, 112, 320, 1), 0xff373753)
	ui.label(c, names[world], 20, 570, .Title, ice)
	for i in 0 ..< 3 {v.circle(c, 595 + i * 34, 1178, 7, 0xff474765)}
	v.circle(c, 595 + int(indicator.value * 34), 1178, 10, accent)
	ui.label(c, "Tap to switch · Drag to move", 20, 637, .Body, ice)
	ui.label(c, "Pinch to zoom · Twist to rotate", 20, 672, .Body, dim)
	ui.label(c, "Hold to pause · Double tap to reset", 20, 707, .Body, dim)
	dbg.finish(&render, start)
	if show_stats {
		usage := dbg.memory(&tracker)
		dbg.overlay(c, &frames, 35 * time.Millisecond, 50, 250, &render, &usage, &messages)
	}
}
main :: proc() {
	mem.tracking_allocator_init(&tracker, context.allocator)
	defer mem.tracking_allocator_destroy(&tracker)
	if assets.init(&store, allocator = mem.tracking_allocator(&tracker)) != .NONE {return}
	defer assets.destroy(&store)
	err := app.run({
		init = load,
		draw = draw,
		event = input,
		update = update,
		multitouch = true,
		fps = 30,
		fixed_step = time.Second / 60,
		pause = proc(a: ^app.App) {fmt.println("Orbit paused")},
		resume = proc(a: ^app.App) {fmt.println("Orbit resumed")},
		low_memory = proc(a: ^app.App) {assets.trim(&store)},
	})
	if err != .NONE {fmt.println("Orbit", err)}
}
