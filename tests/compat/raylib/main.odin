package main

import r "../../../adapters/raylib"
import v "../../../violet"
import "core:fmt"
import "core:time"
import rl "vendor:raylib"

main :: proc() {
	fmt.println("ODCOMPAT BEGIN")
	d, err := v.open_display()
	if err != .NONE {return}
	defer v.close_display(&d)
	im, ok := r.image(d.canvas)
	if !ok {return}
	v.clear_screen(d.canvas, 0xff000000)
	rl.ImageDrawRectangle(&im, 64, 256, 128, 128, r.ink(0xff33aa77))
	rl.ImageDrawCircle(&im, 360, 800, 90, r.ink(0xff4050a0))
	if d.pixels[300 * d.stride + 90] != 0xff33aa77 ||
	   d.pixels[800 * d.stride + 360] != 0xff4050a0 {return}
	if v.show(&d) != .NONE {return}
	fmt.println("ODCOMPAT PASS raylib.image_draw")
	if !drawing(&d) || !device_fallback(&d) {fmt.println("DRAW FAILED"); return}
	if !shader_test(&d) {fmt.println("DRAW SHADER FAILED"); return}
	if !font_test(&d) {fmt.println("DRAW FAILED font"); return}
	if !audio_test() {fmt.println("AUDIO FAILED"); return}
	fmt.println("ODCOMPAT END 17 0")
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
	rl.InitAudioDevice()
	if !rl.IsAudioDeviceReady() {return false}
	defer rl.CloseAudioDevice()
	rl.SetMasterVolume(0.4)
	if rl.GetMasterVolume() != 0.4 {return false}
	data := #load("../../audio/tone.wav")
	wave := rl.LoadWaveFromMemory(".wav", raw_data(data), i32(len(data)))
	if !rl.IsWaveValid(wave) {return false}
	defer rl.UnloadWave(wave)
	sound := rl.LoadSoundFromWave(wave)
	if !rl.IsSoundValid(sound) {return false}
	defer rl.UnloadSound(sound)
	before := ov_audio_frames()
	rl.PlaySound(sound)
	if !heard(before) {return false}
	rl.StopSound(sound)
	fmt.println("ODCOMPAT PASS raylib.sound")
	track := #load("../../audio/tone.ogg")
	music := rl.LoadMusicStreamFromMemory(".ogg", raw_data(track), i32(len(track)))
	if !rl.IsMusicValid(music) {fmt.println("INVALID MUSIC"); return false}
	defer rl.UnloadMusicStream(music)
	time.sleep(40 * time.Millisecond)
	before = ov_audio_frames()
	rl.PlayMusicStream(music)
	for _ in 0 ..< 40 {
		rl.UpdateMusicStream(music)
		time.sleep(10 * time.Millisecond)
		if ov_audio_frames() > before {break}
	}
	if !heard(before) {return false}
	rl.StopMusicStream(music)
	fmt.println("ODCOMPAT PASS raylib.music")
	time.sleep(40 * time.Millisecond)
	stream := rl.LoadAudioStream(48000, 16, 1)
	if !rl.IsAudioStreamValid(stream) {return false}
	defer rl.UnloadAudioStream(stream)
	pcm: [2048]i16
	for &x, i in pcm {x = i % 120 < 60 ? 800 : -800}
	before = ov_audio_frames()
	rl.PlayAudioStream(stream)
	rl.UpdateAudioStream(stream, &pcm, len(pcm))
	if !heard(before) {return false}
	rl.StopAudioStream(stream)
	fmt.println("ODCOMPAT PASS raylib.stream")
	return true
}
