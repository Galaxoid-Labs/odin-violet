package audio

import "core:sync"
import "core:time"
import p "core:sys/posix"
import v ".."
import jobs "../async"

@(private)
mix_voice :: proc(voice: ^Voice, out: [][2]f32, level: f32) -> p.Errno {
	o := voice.options
	left, right := min(1, 1-o.pan)*level, min(1, 1+o.pan)*level
	buf: [BLOCK*2]i16
	i := 0
	for i < len(out) {
		n := len(out)-i
		if voice.music != nil {
			d := voice.music.decoder
			n = int(ova_read(d, raw_data(buf[:]), i32(n)))
			if n == 0 && o.loop {
				if ova_seek(d, 0) == 0 {release(voice); return .EIO}
				voice.cursor = 0
				n = int(ova_read(d, raw_data(buf[:]), i32(len(out)-i)))
			}
			if n <= 0 {release(voice); return n < 0 ? .EIO : .NONE}
		}
		for j in 0 ..< n {
			l, r: f32
			if voice.music != nil {
				l, r = f32(buf[2*j]), f32(buf[2*j+1])
				voice.cursor += 1
			} else {
				pcm := voice.pcm
				k := int(voice.cursor)*2
				next := k+2
				if next == len(pcm) {next = o.loop ? 0 : k}
				t := f32(voice.cursor-f64(k/2))
				l = f32(pcm[k])*(1-t) + f32(pcm[next])*t
				r = f32(pcm[k+1])*(1-t) + f32(pcm[next+1])*t
				voice.cursor += f64(o.pitch)
			}
			if voice.remaining > 0 {
				voice.gain += (voice.target-voice.gain)/f32(voice.remaining)
				voice.remaining -= 1
			}
			out[i][0] += l*left*voice.gain
			out[i][1] += r*right*voice.gain
			i += 1
			if voice.remaining == 0 && voice.stop_after_fade {release(voice); return .NONE}
			if voice.music == nil {
				for voice.cursor >= f64(len(voice.pcm)/2) {
					if !o.loop {release(voice); return .NONE}
					voice.cursor -= f64(len(voice.pcm)/2)
				}
			}
		}
	}
	return .NONE
}

// Fill interleaved stereo samples. Called automatically by the device worker.
render :: proc(m: ^Mixer, dst: []i16) -> p.Errno {
	if len(dst)%2 != 0 {return .EINVAL}
	sync.lock(&m.mutex)
	defer sync.unlock(&m.mutex)
	configure(m)
	err: p.Errno
	for base := 0; base < len(dst); base += BLOCK*2 {
		buf: [BLOCK][2]f32
		out := buf[:min(BLOCK, (len(dst)-base)/2)]
		if !m.paused {
			for &voice in m.voices {
				if voice.id == 0 || voice.paused {continue}
				if e := mix_voice(&voice, out, m.levels[voice.options.bus]); e != .NONE {err = e}
			}
		}
		for frame, i in out {
			for x, c in frame {dst[base+2*i+c] = i16(clamp(x*m.master, -32768, 32767))}
		}
	}
	return err
}

stats :: proc(m: ^Mixer) -> Stats {
	sync.lock(&m.mutex)
	defer sync.unlock(&m.mutex)
	return m.stats
}

@(private)
pump :: proc(job: ^jobs.Job, data: rawptr) {
	m := cast(^Mixer)data
	pcm: [BLOCK*2]i16
	start := time.tick_now()
	deadline: time.Duration
	for !jobs.cancelled(job) {
		err := render(m, pcm[:])
		write_err := v.play(m.device, pcm[:])
		sync.lock(&m.mutex)
		if err != .NONE {m.stats.error = err}
		if write_err == .NONE {
			m.stats.blocks += 1
			for sample in pcm {if sample != 0 {m.stats.nonzero_blocks += 1; break}}
		} else {m.stats.error = write_err}
		sync.unlock(&m.mutex)
		if write_err != .NONE {return}
		deadline += time.Second*BLOCK/RATE
		now := time.tick_since(start)
		if now < deadline {time.sleep(deadline-now)}
		if now > deadline+20*time.Millisecond {deadline = now}
	}
}

init :: proc(m: ^Mixer) -> p.Errno {
	if jobs.active(&m.job) {return .EBUSY}
	m.device = v.open_audio() or_return
	m.stats = {}
	m.paused = false
	if err := jobs.start(&m.job, pump, m); err != .NONE {
		v.close(m.device.fd)
		m.device = {}
		return err
	}
	return .NONE
}

shutdown :: proc(m: ^Mixer) -> p.Errno {
	if jobs.active(&m.job) {
		jobs.cancel(&m.job)
		jobs.join(&m.job) or_return
		v.close(m.device.fd)
		m.device = {}
	}
	stop_all(m)
	return .NONE
}
