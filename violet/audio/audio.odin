// A zero-initialized Mixer also works offline with render.
package audio

import "core:sync"
import "core:time"
import p "core:sys/posix"
import v ".."
import jobs "../async"

RATE :: 48000
CHANNELS :: 2
BLOCK :: 480
MAX_VOICES :: 32

Handle :: distinct u64
Bus :: enum {Effects, Music, UI, Voice}
Options :: struct {
	volume: f32,
	pan: f32,
	pitch: f32,
	bus: Bus,
	loop: bool,
	fade_in: time.Duration,
}
DEFAULT :: Options{volume = 1, pitch = 1}
MUSIC :: Options{volume = 1, pitch = 1, bus = .Music, loop = true}

Sound :: struct {
	// Interleaved stereo PCM. A caller-provided slice is borrowed.
	pcm: []i16,
	storage: [dynamic]i16,
}
Music :: struct {
	decoder: rawptr,
	frames: u64,
	busy: bool,
}
Voice :: struct {
	id: Handle,
	options: Options,
	pcm: []i16,
	music: ^Music,
	paused, stop_after_fade: bool,
	cursor: f64,
	gain, target: f32,
	remaining: i64,
}
Stats :: struct {
	blocks, nonzero_blocks: u64,
	error: p.Errno,
}
Mixer :: struct {
	mutex: sync.Mutex,
	job: jobs.Job,
	device: v.Audio,
	voices: [MAX_VOICES]Voice,
	serial: u64,
	master: f32,
	levels: [Bus]f32,
	configured, paused: bool,
	stats: Stats,
}

foreign import codecs "system:codecs"
@(default_calling_convention="c")
foreign codecs {
	ova_open :: proc(data: rawptr, bytes: int) -> rawptr ---
	ova_close :: proc(d: rawptr) ---
	ova_read :: proc(d: rawptr, pcm: [^]i16, frames: i32) -> i32 ---
	ova_seek :: proc(d: rawptr, frame: u64) -> i32 ---
	ova_length :: proc(d: rawptr) -> u64 ---
}

// Keep encoded bytes alive until unload_music. A decoder supports one voice at a time.
load_music :: proc(data: []byte) -> (Music, p.Errno) {
	if len(data) == 0 {return {}, .EINVAL}
	d := ova_open(raw_data(data), len(data))
	if d == nil {return {}, .EINVAL}
	return {decoder = d, frames = ova_length(d)}, .NONE
}

unload_music :: proc(m: ^Mixer, music: ^Music) -> p.Errno {
	sync.lock(&m.mutex)
	defer sync.unlock(&m.mutex)
	if music.busy {return .EBUSY}
	if music.decoder != nil {ova_close(music.decoder)}
	music^ = {}
	return .NONE
}

// Decode once for low-latency, overlapping playback.
load_sound :: proc(data: []byte, allocator := context.allocator, max_frames := RATE*60) -> (Sound, p.Errno) {
	if len(data) == 0 || max_frames <= 0 {return {}, .EINVAL}
	d := ova_open(raw_data(data), len(data))
	if d == nil {return {}, .EINVAL}
	defer ova_close(d)
	samples: [dynamic]i16
	samples.allocator = allocator
	block: [BLOCK*2]i16
	for {
		n := int(ova_read(d, raw_data(block[:]), BLOCK))
		if n < 0 || (n == 0 && len(samples) == 0) {delete(samples); return {}, .EINVAL}
		if n == 0 {break}
		if len(samples)/2 + n > max_frames {delete(samples); return {}, .EFBIG}
		_, err := append(&samples, ..block[:2*n])
		if err != nil {delete(samples); return {}, .ENOMEM}
	}
	return {samples[:], samples}, .NONE
}

// Stop every voice borrowing this sound before unloading it.
unload_sound :: proc(sound: ^Sound) {
	if sound.storage != nil {delete(sound.storage)}
	sound^ = {}
}

@(private)
configure :: proc(m: ^Mixer) {
	if m.configured {return}
	m.master = 1
	for &level in m.levels {level = 1}
	m.configured = true
}

@(private)
release :: proc(v: ^Voice) {
	if v.music != nil {v.music.busy = false}
	v^ = {}
}

@(private)
lookup :: proc(m: ^Mixer, h: Handle) -> ^Voice {
	if h != 0 {
		for &voice in m.voices {if voice.id == h {return &voice}}
	}
	return nil
}

@(private)
insert :: proc(m: ^Mixer, pcm: []i16, music: ^Music, o: Options) -> (Handle, p.Errno) {
	sync.lock(&m.mutex)
	defer sync.unlock(&m.mutex)
	configure(m)
	if !(o.volume >= 0 && o.volume <= 4 && o.pan >= -1 && o.pan <= 1 &&
	     o.pitch >= 0.125 && o.pitch <= 8) || o.fade_in < 0 {return 0, .EINVAL}
	if music != nil {
		if music.decoder == nil || o.pitch != 1 {return 0, .EINVAL}
		if music.busy {return 0, .EBUSY}
	} else if len(pcm) == 0 || len(pcm)%2 != 0 {return 0, .EINVAL}
	for &voice in m.voices {
		if voice.id != 0 {continue}
		if music != nil {
			if ova_seek(music.decoder, 0) == 0 {return 0, .EIO}
			music.busy = true
		}
		m.serial += 1
		voice = {id = Handle(m.serial), pcm = pcm, music = music, options = o, gain = o.volume}
		if o.fade_in > 0 {
			voice.gain = 0
			voice.target = o.volume
			voice.remaining = frames(o.fade_in)
		}
		return voice.id, .NONE
	}
	return 0, .EAGAIN
}

play :: proc(m: ^Mixer, sound: Sound, options := DEFAULT) -> (Handle, p.Errno) {
	return insert(m, sound.pcm, nil, options)
}
play_music :: proc(m: ^Mixer, music: ^Music, options := MUSIC) -> (Handle, p.Errno) {
	if music == nil {return 0, .EINVAL}
	return insert(m, nil, music, options)
}

@(private)
frames :: proc(d: time.Duration) -> i64 {
	return max(i64(1), i64(f64(d)*RATE/f64(time.Second)))
}

fade :: proc(m: ^Mixer, h: Handle, volume: f32, duration: time.Duration, stop_at_end := false) -> bool {
	sync.lock(&m.mutex)
	defer sync.unlock(&m.mutex)
	v := lookup(m, h)
	if v == nil || !(volume >= 0 && volume <= 4) || duration < 0 {return false}
	v.remaining = frames(duration)
	v.target, v.stop_after_fade = volume, stop_at_end
	if duration == 0 {
		v.gain, v.remaining = volume, 0
		if stop_at_end {release(v)}
	}
	return true
}
stop :: proc(m: ^Mixer, h: Handle, duration: time.Duration = 0) -> bool {
	return fade(m, h, 0, duration, true)
}
set_volume :: proc(m: ^Mixer, h: Handle, volume: f32) -> bool {
	return fade(m, h, volume, 0)
}
set_pan :: proc(m: ^Mixer, h: Handle, pan: f32) -> bool {
	sync.lock(&m.mutex)
	defer sync.unlock(&m.mutex)
	v := lookup(m, h)
	if v == nil || !(pan >= -1 && pan <= 1) {return false}
	v.options.pan = pan
	return true
}
set_pitch :: proc(m: ^Mixer, h: Handle, pitch: f32) -> bool {
	sync.lock(&m.mutex)
	defer sync.unlock(&m.mutex)
	v := lookup(m, h)
	if v == nil || v.music != nil || !(pitch >= 0.125 && pitch <= 8) {return false}
	v.options.pitch = pitch
	return true
}
pause :: proc(m: ^Mixer, h: Handle, paused := true) -> bool {
	sync.lock(&m.mutex)
	defer sync.unlock(&m.mutex)
	v := lookup(m, h)
	if v == nil {return false}
	v.paused = paused
	return true
}
pause_all :: proc(m: ^Mixer, paused := true) {
	sync.lock(&m.mutex)
	defer sync.unlock(&m.mutex)
	m.paused = paused
}
stop_all :: proc(m: ^Mixer) {
	sync.lock(&m.mutex)
	defer sync.unlock(&m.mutex)
	for &v in m.voices {release(&v)}
}
set_master_volume :: proc(m: ^Mixer, volume: f32) {
	sync.lock(&m.mutex)
	defer sync.unlock(&m.mutex)
	configure(m)
	m.master = clamp(volume, 0, 4)
}
set_bus_volume :: proc(m: ^Mixer, bus: Bus, volume: f32) {
	sync.lock(&m.mutex)
	defer sync.unlock(&m.mutex)
	configure(m)
	m.levels[bus] = clamp(volume, 0, 4)
}
position :: proc(m: ^Mixer, h: Handle) -> (time.Duration, bool) {
	sync.lock(&m.mutex)
	defer sync.unlock(&m.mutex)
	v := lookup(m, h)
	if v == nil {return 0, false}
	return time.Duration(v.cursor*f64(time.Second)/RATE), true
}
seek :: proc(m: ^Mixer, h: Handle, at: time.Duration) -> bool {
	sync.lock(&m.mutex)
	defer sync.unlock(&m.mutex)
	v := lookup(m, h)
	if v == nil || at < 0 {return false}
	frame := u64(f64(at)*RATE/f64(time.Second))
	if v.music != nil {
		if v.music.frames > 0 && frame >= v.music.frames {return false}
		if ova_seek(v.music.decoder, frame) == 0 {return false}
	} else if frame >= u64(len(v.pcm)/2) {return false}
	v.cursor = f64(frame)
	return true
}

is_playing :: proc(m: ^Mixer, h: Handle) -> bool {
	sync.lock(&m.mutex)
	defer sync.unlock(&m.mutex)
	v := lookup(m, h)
	return v != nil && !v.paused && !m.paused
}

set_looping :: proc(m: ^Mixer, h: Handle, loop: bool) -> bool {
	sync.lock(&m.mutex)
	defer sync.unlock(&m.mutex)
	v := lookup(m, h)
	if v == nil {return false}
	v.options.loop = loop
	return true
}
