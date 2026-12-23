// Stateless samples and caller-owned playback. Times are relative to a shared origin.
package animation

import "core:math"
import easing "core:math/ease"
import "core:time"

Ease :: easing.Ease
FOREVER :: -1
Clip :: struct {
	duration, delay:    time.Duration,
	curve:              Ease,
	repeat:             int, // Additional legs. FOREVER repeats indefinitely.
	reverse, ping_pong: bool,
}
Player :: struct {
	clip:    Clip,
	elapsed: time.Duration,
	paused:  bool,
}
Sample :: struct {
	progress, value: f32, // Directed linear progress and eased value.
	leg:             int,
	started, done:   bool,
}

@(private)
add :: proc(x, y: time.Duration) -> time.Duration {
	return x + clamp(y, 0, max(time.Duration) - x)
}

length :: proc(c: Clip) -> time.Duration {
	delay := max(c.delay, 0)
	if c.duration <= 0 {return delay}
	if c.repeat == FOREVER ||
	   time.Duration(max(0, c.repeat)) >= (max(time.Duration) - delay) / c.duration {
		return max(time.Duration)
	}
	return delay + c.duration * time.Duration(max(0, c.repeat) + 1)
}

sample :: proc(c: Clip, at: time.Duration) -> (s: Sample) {
	delay := max(0, c.delay)
	s.started = at >= delay
	if s.started {
		t := at - delay
		s.done = c.duration <= 0 || (c.repeat != FOREVER && at >= length(c))
		if s.done {
			s.leg = max(0, c.repeat)
			s.progress = 1
		} else {
			s.leg = int(t / c.duration)
			s.progress = f32(f64(t % c.duration) / f64(c.duration))
		}
	}
	if c.reverse != (c.ping_pong && s.leg % 2 == 1) {s.progress = 1 - s.progress}
	s.value = s.progress
	if s.progress > 0 && s.progress < 1 {s.value = easing.ease(c.curve, s.progress)}
	return
}

seek :: proc(p: ^Player, at: time.Duration) -> Sample {
	p.elapsed = clamp(at, 0, length(p.clip))
	return sample(p.clip, p.elapsed)
}
advance :: proc(p: ^Player, dt: time.Duration) -> Sample {
	if !p.paused && dt > 0 {return seek(p, add(p.elapsed, dt))}
	return sample(p.clip, p.elapsed)
}
restart :: proc(p: ^Player) {p.elapsed = 0; p.paused = false}

// Timeline is a layout cursor. Returned tracks can all sample the same clock.
Timeline :: struct {
	duration, group_start: time.Duration,
}
Track :: struct {
	start: time.Duration,
	clip:  Clip,
}

sequence :: proc(t: ^Timeline, c: Clip) -> Track {
	t.group_start = t.duration
	return parallel(t, c)
}
parallel :: proc(t: ^Timeline, c: Clip) -> Track {
	t.duration = max(t.duration, add(t.group_start, length(c)))
	return {t.group_start, c}
}
evaluate :: proc(track: Track, at: time.Duration) -> Sample {
	if at < track.start {return sample(track.clip, -1)}
	return sample(track.clip, at - track.start)
}

// Scalar or fixed-size vector interpolation. Overshoot is intentional.
mix :: proc(from, to: $T, progress: f32) -> T {
	return from + (to - from) * progress
}

// Straight channel interpolation for 0xAARRGGBB display colors.
color :: proc(from, to: u32, progress: f32) -> u32 {
	result: u32
	for i in 0 ..< 4 {
		k := uint(i * 8)
		x := mix(f32((from >> k) & 255), f32((to >> k) & 255), clamp(progress, 0, 1))
		result |= u32(x + 0.5) << k
	}
	return result
}

// Use linear progress so easing overshoot cannot index beyond a sprite sheet.
sprite_frame :: proc(s: Sample, count: int) -> int {
	if count <= 0 {return -1}
	return min(count - 1, int(f64(clamp(s.progress, 0, 1)) * f64(count)))
}

Spring :: struct {
	value, velocity: f32,
}

// Closed-form damped oscillator with a constant target over dt.
// Frequency is in cycles per second. Ratio 1 gives critical damping.
spring :: proc(
	s: ^Spring,
	target: f32,
	dt: time.Duration,
	frequency: f32 = 3,
	ratio: f32 = 0.75,
) -> f32 {
	if dt <= 0 || frequency <= 0 || ratio < 0 {return s.value}
	t := f64(dt) / f64(time.Second)
	w := 2 * math.PI * f64(frequency)
	z := f64(ratio)
	x, v := f64(s.value) - f64(target), f64(s.velocity)
	a, b: f64
	if z == 1 {
		a = math.exp(-w * t)
		b = t * a
	} else if z < 1 {
		h := w * math.sqrt(1 - z * z)
		d := math.exp(-z * w * t)
		a, b = d * math.cos(h * t), d * math.sin(h * t) / h
	} else {
		h := math.sqrt(z * z - 1)
		slow := math.exp(-w * t / (z + h))
		fast := math.exp(-w * t * (z + h))
		a, b = (slow + fast) * 0.5, (slow - fast) / (2 * w * h)
	}
	s.value = target + f32(a * x + b * (v + z * w * x))
	s.velocity = f32(a * v - b * (w * w * x + z * w * v))
	return s.value
}
