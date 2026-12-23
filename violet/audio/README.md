# Audio on VioletOS

Add `caps: audio-out` to manifest.txt. If there is already a caps line, append
`audio-out` to it. Run `./preview.sh audio` for [Sound Lab](../../examples/audio/main_linux.odin).
Tap the pads for overlapping notes, play the beat and tap the level bar.
The example generates stereo PCM in Odin and streams an original four-second
Vorbis loop from embedded bytes.

## Choose an interface

| App | Import | Build backend |
| --- | --- | --- |
| Odin mixer, game or Studio app | `import audio "../../violet/audio"` | core, native, raylib or sdl3 |
| raylib sounds, music and PCM streams | `import rl "vendor:raylib"` | raylib |
| SDL3 playback streams | `import s "vendor:sdl3"` | sdl3 |
| SDL3_mixer tracks and decoders | `import mix "vendor:sdl3/mixer"` | sdl3 |
| Direct blocking device I/O | `import v "../../violet"` | any |

Relative paths assume an app in examples/. The build selects codecs and
SDL3_mixer when referenced. The first such build needs network access for
missing pinned sources. Odin supplies the bindings. The SDK builds the native
ARM64 code using Violet Agent’s toolchain. No system codec packages or FFmpeg
installation are needed.

## Odin mixer

```odin
import audio "../../violet/audio"

// In the app's main procedure, before the event loop
m: audio.Mixer
hit, sound_err := audio.load_sound(#load("hit.wav"))
if sound_err != .NONE {return}
defer audio.unload_sound(&hit)
track, music_err := audio.load_music(#load("theme.ogg"))
if music_err != .NONE {return}
defer audio.unload_music(&m, &track)
if audio.init(&m) != .NONE {return}
defer audio.shutdown(&m)

theme, err := audio.play_music(&m, &track)
if err != .NONE {return}
audio.set_volume(&m, theme, 0.5)
options := audio.DEFAULT
options.pan = -0.4
_, play_err := audio.play(&m, hit, options)
if play_err != .NONE {return}
// Keep the app running to hear playback.
```

Keep the Mixer and Music at stable addresses. Initialize and shut down on the
owner thread. Controls lock the mixer and can run while its inherited-scheduling
worker renders 480-frame blocks. A block represents 10 ms of audio. The device
and host add latency. The renderer mixes in floating point and clamps the final
output to interleaved 48 kHz stereo signed 16-bit PCM. The block size does not
guarantee a real-time deadline.

- **Effects.** load_sound decodes WAV, FLAC, MP3 or Ogg Vorbis to owned stereo
  PCM with an optional allocator. The default max_frames allows 60 seconds,
  about 11.5 MB. A longer sound returns .EFBIG. For synthesized sound, pass
  `audio.Sound{pcm = samples[:]}` with complete stereo frames at 48 kHz.
  That slice is borrowed. Keep the samples immutable until all voices stop.
  Release owned sound storage once, after stopping all voices using it.
- **Music.** load_music borrows the encoded slice until unload_music. The
  decoder reads incrementally from memory. Keep the compressed file alive.
  This API does not stream from disk or a URL. Music.frames is the estimated
  length in output frames, or zero if unknown. One decoder can play once at a
  time. Load two decoders for a crossfade. Stop a track before unloading.
  A busy decoder returns .EBUSY. Release resources in the order above.
- **Voices.** Up to 32 simultaneous handles. At capacity play returns .EAGAIN.
  Start with audio.DEFAULT for one-shot effects or audio.MUSIC for looping
  music. Copy the preset before changing options. A zero-value Options has
  zero pitch and is invalid. The buses are .Effects, .Music, .UI and .Voice.
  Use set_bus_volume and set_master_volume for category and output levels.
- **Controls.** set_volume accepts 0–4, set_pan accepts -1 (left) through
  +1 (right). set_pitch uses linear interpolation from 0.125× to 8× on
  effects only. set_looping changes repeat behavior. pause takes an optional
  bool, false resumes. Use pause_all on focus loss and resume on focus gain.
  is_playing excludes paused voices. position returns a time.Duration and a
  valid flag even while paused. seek accepts a nonnegative duration. Compressed
  seeking can be approximate or unavailable. A handle expires on stop or
  completion. Control calls on expired handles return false.
- **Fades.** Set options.fade_in before playback. Use
  `audio.fade(&m, theme, 0.7, 250*time.Millisecond)` or
  `audio.stop(&m, theme, 250*time.Millisecond)`. Fades advance only while
  rendering an unpaused voice. stop without a duration and stop_all release
  immediately. shutdown joins the worker and stops all voices.
- **Diagnostics.** stats returns accepted blocks, blocks containing nonzero
  samples and the most recent playback error. A device write error ends the
  worker. Shut down before reopening. For deterministic offline tests use a
  zero-initialized Mixer and call render with an even-length i16 slice instead
  of calling init. Rendering advances playback.

## raylib 6.2

Call rl.InitAudioDevice, check rl.IsAudioDeviceReady and defer rl.CloseAudioDevice.
Use rl.LoadWaveFromMemory followed by rl.LoadSoundFromWave, then rl.PlaySound.
Unload the wave after conversion. Unload sounds before closing the device.
For music, keep encoded bytes alive and update the stream every frame.

```odin
data := #load("theme.ogg")
music := rl.LoadMusicStreamFromMemory(".ogg", raw_data(data), i32(len(data)))
if !rl.IsMusicValid(music) {return}
defer rl.UnloadMusicStream(music)
rl.PlayMusicStream(music)
// In each frame
rl.UpdateMusicStream(music)
```

The [adapter](../../adapters/raylib/audio.c) uses raylib's raudio mixer and
codecs with a Violet PCM output thread. Ogg here means Vorbis. For procedural
audio, use LoadAudioStream, PlayAudioStream, IsAudioStreamProcessed and
UpdateAudioStream. Submit frame counts. The default half-buffer is 2048 frames.
See the [raylib probe](../../tests/compat/raylib/main.odin).

## SDL3 and SDL3_mixer

The [SDL driver](../../adapters/sdl3/audio.c) registers as violet in the static
build. SDL handles conversion to the physical device format. Use playback
streams for queued PCM. The device starts paused.

```odin
if !s.Init({.AUDIO}) {return}
defer s.Quit()
spec := s.AudioSpec{.S16, 1, 24000}
stream := s.OpenAudioDeviceStream(s.AUDIO_DEVICE_DEFAULT_PLAYBACK, &spec, nil, nil)
if stream == nil {return}
defer s.DestroyAudioStream(stream)
if !s.PutAudioStreamData(stream, raw_data(samples), i32(len(samples)*size_of(i16))) {return}
if !s.ResumeAudioStreamDevice(stream) {return}
```

Submit byte counts and limit queued data using GetAudioStreamQueued. Flush
the final partial buffer for finite clips. Keep the stream alive through
playback. For SDL3_mixer, initialize SDL audio first, then mix.Init,
mix.CreateMixerDevice, mix.LoadRawAudio and mix.PlayAudio. Destroy audio and
mixer objects before mix.Quit and s.Quit. The [SDL probe](../../tests/compat/sdl3/main.odin)
shows both paths. The build uses bundled decoders and disables external
libraries such as Opus, MIDI, MOD and WavPack. Only raw SDL3_mixer playback
was exercised here. The SDL driver is output-only. For microphone capture use
v.open_microphone and v.record with the separate mic permission.

## Verification

Run `./compat.sh` for the [Odin audio checks](../../tests/audio/main_linux.odin)
and both vendor probes. These play brief synthetic tones. The checks compare
sample values, exercise decoding and looping, and require successful device
writes containing nonzero samples. They cannot verify speaker output, dropouts
at the hardware level, Bluetooth routing or end-to-end latency.
