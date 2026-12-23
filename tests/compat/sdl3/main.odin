package main

import a "../../../adapters/sdl3"
import v "../../../violet"
import "core:fmt"
import "core:time"
import s "vendor:sdl3"
import mix "vendor:sdl3/mixer"

main :: proc() {
	fmt.println("ODCOMPAT BEGIN")
	d, err := v.open_display()
	if err != .NONE {return}
	defer v.close_display(&d)
	surface, ok := a.create(d.canvas)
	if !ok {return}
	defer a.destroy(&surface)
	v.clear_screen(d.canvas, 0xff000000)
	rect := s.FRect{40, 200, 250, 240}
	if !s.SetRenderDrawColor(surface.renderer, 10, 20, 30, 255) {return}
	if !s.RenderFillRect(surface.renderer, &rect) {return}
	if a.present(surface, &d) != .NONE {return}
	if d.pixels[300 * d.stride + 90] != 0xff0a141e {return}
	fmt.println("ODCOMPAT PASS sdl3.software")
	if !drawing(&d) || !device_fallback(&d) {fmt.println("DRAW FAILED"); return}
	if !shader_test(&d) {fmt.println("DRAW SHADER FAILED"); return}
	if !addons() {fmt.println("DRAW FAILED addons", s.GetError()); return}
	if !audio_test() {fmt.println("AUDIO FAILED", s.GetError()); return}
	fmt.println("ODCOMPAT END 18 0")
}

foreign import output "system:output"
foreign output {
	ov_audio_frames :: proc "c" () -> u64 ---
}

heard :: proc(before: u64) -> bool {
	for _ in 0 ..< 100 {
		if ov_audio_frames() > before {return true}
		time.sleep(10 * time.Millisecond)
	}
	return false
}

audio_test :: proc() -> bool {
	if !s.Init({.AUDIO}) {return false}
	defer s.Quit()
	spec := s.AudioSpec{.S16, 1, 24000}
	pcm: [4800]i16
	for &x, i in pcm {x = i % 60 < 30 ? 800 : -800}
	{
		stream := s.OpenAudioDeviceStream(s.AUDIO_DEVICE_DEFAULT_PLAYBACK, &spec, nil, nil)
		if stream == nil {return false}
		defer s.DestroyAudioStream(stream)
		before := ov_audio_frames()
		if !s.PutAudioStreamData(stream, &pcm, size_of(pcm)) ||
		   !s.ResumeAudioStreamDevice(stream) {return false}
		if !heard(before) || s.GetAudioStreamQueued(stream) >= size_of(pcm) {return false}
		fmt.println("ODCOMPAT PASS sdl3.stream")
	}
	if !mix.Init() {return false}
	defer mix.Quit()
	m := mix.CreateMixerDevice(s.AUDIO_DEVICE_DEFAULT_PLAYBACK, nil)
	if m == nil {return false}
	defer mix.DestroyMixer(m)
	sound := mix.LoadRawAudio(m, &pcm, size_of(pcm), spec)
	if sound == nil {return false}
	defer mix.DestroyAudio(sound)
	before := ov_audio_frames()
	if !mix.PlayAudio(m, sound) || !heard(before) {return false}
	fmt.println("ODCOMPAT PASS sdl3.mixer")
	return true
}
