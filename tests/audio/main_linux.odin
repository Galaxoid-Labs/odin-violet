package main

import "core:fmt"
import "core:time"
import a "../../violet/audio"

passed, failed: int
check :: proc(name: string, ok: bool) {
	if ok {passed += 1} else {failed += 1}
	fmt.println("ODCOMPAT", ok ? "PASS" : "FAIL", name)
}

codec :: proc(data: []byte) -> bool {
	local: a.Mixer
	m := &local
	s, err := a.load_sound(data)
	if err != .NONE {fmt.println("decode", err); return false}
	defer a.unload_sound(&s)
	if len(s.pcm) < 1000 {return false}
	stream, e := a.load_music(data)
	if e != .NONE {return false}
	defer a.unload_music(m, &stream)
	h, pe := a.play_music(m, &stream)
	if pe != .NONE {fmt.println("play", pe); return false}
	defer a.stop(m, h)
	_, busy := a.play_music(m, &stream)
	if busy != .EBUSY || a.unload_music(m, &stream) != .EBUSY {return false}
	dst: [960]i16
	if a.render(m, dst[:]) != .NONE || dst == ([960]i16{}) {return false}
	if !a.seek(m, h, 40*time.Millisecond) {return false}
	for _ in 0 ..< 70 {
		if a.render(m, dst[:]) != .NONE {return false}
	}
	_, active := a.position(m, h)
	return active && dst != ([960]i16{})
}

main :: proc() {
	fmt.println("ODCOMPAT BEGIN")
	m: a.Mixer
	pcm := [4]i16{20000, -20000, 4000, 2000}
	s := a.Sound{pcm = pcm[:]}
	dst: [6]i16
	h, _ := a.play(&m, s)
	a.play(&m, s)
	check("audio.clip", a.render(&m, dst[:]) == .NONE && dst == [6]i16{32767,-32768,8000,4000,0,0})
	check("audio.finished", !a.stop(&m, h))
	o := a.DEFAULT
	o.loop = true
	h, _ = a.play(&m, s, o)
	a.set_bus_volume(&m, .Effects, 0.5)
	a.set_master_volume(&m, 0.5)
	a.set_pan(&m, h, -1)
	a.set_volume(&m, h, 0.5)
	a.render(&m, dst[:])
	check("audio.pan_loop_gain", dst == [6]i16{2500,0,500,0,2500,0})
	a.pause(&m, h)
	a.render(&m, dst[:])
	check("audio.pause", dst == ([6]i16{}))
	a.pause(&m, h, false)
	a.seek(&m, h, 0)
	a.set_pitch(&m, h, 0.5)
	a.render(&m, dst[:])
	check("audio.pitch", dst[2] == 1500)
	a.pause_all(&m)
	a.render(&m, dst[:])
	check("audio.pause_all", dst == ([6]i16{}))
	a.pause_all(&m, false)
	a.stop(&m, h, time.Millisecond)
	buf: [96]i16
	a.render(&m, buf[:])
	check("audio.fade", buf[0] > 0 && buf[94] == 0 && !a.stop(&m, h))
	for _ in 0 ..< a.MAX_VOICES {a.play(&m, s)}
	_, full := a.play(&m, s)
	check("audio.capacity", full == .EAGAIN)
	a.stop_all(&m)
	o.fade_in = time.Millisecond
	h, _ = a.play(&m, s, o)
	a.render(&m, buf[:])
	check("audio.fade_in", buf[0] > 0 && buf[0] < buf[92] && a.is_playing(&m,h))
	a.set_looping(&m, h, false)
	a.render(&m, buf[:])
	check("audio.stop_loop", !a.is_playing(&m,h) && !a.pause(&m,h))
	check("audio.invalid", a.render(&m, buf[:1]) == .EINVAL)
	_, bad := a.load_sound([]byte{1,2,3})
	check("audio.invalid_file", bad == .EINVAL)
	wav := #load("tone.wav")
	_, limit := a.load_sound(wav, max_frames = 30)
	check("audio.limit", limit == .EFBIG)
	check("audio.wav", codec(wav))
	check("audio.flac", codec(#load("tone.flac")))
	check("audio.mp3", codec(#load("tone.mp3")))
	check("audio.vorbis", codec(#load("tone.ogg")))
	tracks := [?][]byte{wav, #load("tone.flac"), #load("tone.mp3"), #load("tone.ogg")}
	for data, i in tracks {
		music, e := a.load_music(data)
		if e != .NONE {return}
		if a.init(&m) != .NONE {return}
		if i == 0 {check("audio.init_busy", a.init(&m) == .EBUSY)}
		_, err := a.play_music(&m, &music)
		for _ in 0 ..< 100 {
			if a.stats(&m).nonzero_blocks >= 4 {break}
			time.sleep(10*time.Millisecond)
		}
		state := a.stats(&m)
		ok := a.shutdown(&m) == .NONE && a.unload_music(&m, &music) == .NONE
		names := [?]string{"audio.device_wav","audio.device_flac","audio.device_mp3","audio.device_vorbis"}
		check(names[i], ok && err == .NONE && state.nonzero_blocks >= 4 && state.error == .NONE)
	}
	fmt.println("ODCOMPAT END", passed, failed)
}
