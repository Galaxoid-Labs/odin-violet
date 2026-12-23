package main
import app "../../violet/app"

import v "../../violet"
import a "../../violet/audio"
import "core:fmt"
import "core:math"

PAD_FRAMES :: a.RATE / 2
samples: [6][PAD_FRAMES * 2]i16
notes := [?]string{"C4", "D4", "E4", "G4", "A4", "C5"}
colors := [?]u32{0xffab9bff, 0xff98d8ff, 0xff6be6cc, 0xffc6ed82, 0xffffc685, 0xffff998f}
ink :: 0xff171629
white :: 0xfff4f2ff
beat :: v.Rect{48, 1190, 624, 130}
volume :: v.Rect{48, 1410, 624, 84}

synthesize :: proc() {
	freq := [?]f64{261.63, 293.66, 329.63, 392, 440, 523.25}
	for hz, i in freq {
		for j in 0 ..< PAD_FRAMES {
			t := f64(j) / a.RATE
			phase := 2 * math.PI * hz * t
			level := min(1.0, t * 200) * math.exp(-9 * t) * (1 - 2 * t)
			s := i16(6000 * level * (math.sin(phase) + 0.25 * math.sin(phase * 2)))
			samples[i][2 * j], samples[i][2 * j + 1] = s, s
		}
	}
}

pad :: proc(i: int) -> v.Rect {return {48 + i % 2 * 322, 350 + i / 2 * 270, 302, 250}}

draw :: proc(c: v.Canvas, selected: int, playing: bool, gain: int) {
	v.clear_screen(c, ink)
	v.draw_text(c, "SOUND LAB", 48, 114, 10, white)
	v.draw_text(c, "TAP A NOTE / ADD A BEAT", 50, 239, 4, 0xffbab5d9)
	for label, i in notes {
		r := pad(i)
		v.fill_rect(c, r, i == selected ? white : colors[i])
		v.draw_text(c, label, r.x + 30, r.y + 32, 7, ink)
		for k in 0 ..< 11 {
			h := 10 + int(34 * math.abs(math.sin(f64(k + i) * 0.55)))
			v.fill_rect(c, {r.x + 32 + 23 * k, r.y + 164 - h, 9, 2 * h}, ink)
		}
	}
	v.fill_rect(c, beat, playing ? 0xff6be6cc : 0xff373351)
	v.center_text(c, playing ? "PAUSE BEAT" : "PLAY BEAT", beat.y + 44, 6, playing ? ink : white)
	v.draw_text(c, "VOLUME", 48, 1360, 4, white)
	for i in 0 ..< 12 {
		v.fill_rect(c, {48 + 52 * i, 1410, 43, 76}, i < gain ? 0xffab9bff : 0xff373351)
	}
}

m: a.Mixer
loop: a.Music
selected, gain := -1, 7
playing: bool
track: a.Handle

main :: proc() {
	synthesize()
	music, le := a.load_music(#load("beat.ogg"))
	if le != .NONE {fmt.println("Sound Lab decoder", le); return}
	loop = music
	defer a.unload_music(&m, &loop)
	if err := a.init(&m); err != .NONE {fmt.println("Sound Lab device", err); return}
	defer a.shutdown(&m)
	app.run({
		mode = .On_Demand,
		pause = proc(ctx: ^app.App) {a.pause_all(&m); selected = -1},
		resume = proc(ctx: ^app.App) {a.pause_all(&m, false)},
		draw = proc(ctx: ^app.App) {
			a.set_master_volume(&m, f32(gain) / 12)
			draw(ctx.display.canvas, selected, playing, gain)
		},
		event = on_event,
	})
}

on_event :: proc(ctx: ^app.App, e: v.Event) {
	err: v.Error
	if e.kind == .Touch_Up {selected = -1}
	if e.kind != .Touch_Down {return}
	if v.pressed(beat, e) {
		if track == 0 {
			track, err = a.play_music(&m, &loop)
			playing = err == .NONE
		} else if a.pause(&m, track, playing) {playing = !playing}
	} else if v.pressed(volume, e) {
		gain = 1 + (int(e.x) - 48) / 52
	} else {
		for i in 0 ..< len(notes) {
			if !v.pressed(pad(i), e) {continue}
			selected = i
			o := a.DEFAULT
			o.pan = i % 2 == 0 ? -0.35 : 0.35
			a.play(&m, {pcm = samples[i][:]}, o)
		}
	}
}
