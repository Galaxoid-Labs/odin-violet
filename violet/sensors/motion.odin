package sensors
import "core:math"
import "core:time"

Orientation :: enum {
	Unknown,
	Portrait,
	Inverted,
	Left_Edge_Down,
	Right_Edge_Down,
	Face_Up,
	Face_Down,
}

Settings :: struct {
	smoothing:              time.Duration,
	max_gap:                time.Duration,
	orientation_threshold:  f64,
	hysteresis:             f64,
	dead_zone:              f64,
	shake_g:                f64,
	shake_window, cooldown: time.Duration,
}

DEFAULT :: Settings {
	smoothing             = 120 * time.Millisecond,
	max_gap               = time.Second,
	orientation_threshold = 0.75,
	hysteresis            = 0.10,
	dead_zone             = 0.04,
	shake_g               = 1.2,
	shake_window          = 350 * time.Millisecond,
	cooldown              = 600 * time.Millisecond,
}

Motion :: struct {
	valid:                 bool,
	sequence:              u32,
	timestamp:             time.Duration,
	gravity, linear:       Vector, // g
	orientation:           Orientation,
	neutral:               [2]f64,
	armed:                 bool,
	peak:                  Vector,
	peak_time, next_shake: time.Duration,
}
Events :: struct {
	updated, orientation_changed, shake: bool,
}

length :: proc(v: Vector) -> f64 {
	return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z)
}

// Elevation of each phone axis from horizontal, in degrees.
tilt :: proc(g: Vector) -> (angles: [2]f64, ok: bool) {
	n := length(g)
	if !(n > 1e-9) {return}
	return {
			math.asin(clamp(g.x / n, -1, 1)) * 180 / math.PI,
			math.asin(clamp(g.y / n, -1, 1)) * 180 / math.PI,
		},
		true
}

orientation :: proc(
	g: Vector,
	previous: Orientation = .Unknown,
	settings := DEFAULT,
) -> Orientation {
	n := length(g)
	if !(n > 1e-9) {return .Unknown}
	d := g / n
	strengths := [Orientation]f64 {
		.Unknown         = 0,
		.Portrait        = d.y,
		.Inverted        = -d.y,
		.Left_Edge_Down  = d.x,
		.Right_Edge_Down = -d.x,
		.Face_Up         = d.z,
		.Face_Down       = -d.z,
	}
	best := Orientation.Unknown
	for value, i in strengths {
		if value > strengths[best] {best = i}
	}
	limit := clamp(settings.orientation_threshold, 0, 1)
	if previous != .Unknown &&
	   strengths[previous] >= max(0, limit - settings.hysteresis) &&
	   strengths[best] - strengths[previous] <= settings.hysteresis {return previous}
	if strengths[best] >= limit {return best}
	return .Unknown
}

reset :: proc(m: ^Motion, keep_neutral := false) {
	neutral := m.neutral
	m^ = {}
	if keep_neutral {m.neutral = neutral}
}

calibrate :: proc(m: ^Motion) -> bool {
	if !m.valid || length(m.gravity) < 0.1 {return false}
	m.neutral = {-m.gravity.x, m.gravity.y}
	return true
}

// Screen axes: right and down are positive. Radial dead zone, unit disk.
steering :: proc(m: ^Motion, settings := DEFAULT) -> [2]f64 {
	if !m.valid {return {}}
	p := [2]f64{-m.gravity.x, m.gravity.y} - m.neutral
	n := math.sqrt(p.x * p.x + p.y * p.y)
	dead := clamp(settings.dead_zone, 0, 1)
	if n <= dead || dead >= 1 {return {}}
	return p * (min(1, (n - dead) / (1 - dead)) / n)
}

stale :: proc(m: ^Motion, now: time.Duration, max_age := time.Second) -> bool {
	return !m.valid || now < m.timestamp || now - m.timestamp > max_age
}

// Supply monotonic time since app start. Invalid readings break the stream.
update :: proc(m: ^Motion, s: Sample, now: time.Duration, settings := DEFAULT) -> Events {
	if s.status != .Ready {reset(m, true); return {}}
	if m.valid && s.sequence == m.sequence {return {}}
	return feed(m, in_g(s), s.sequence, now, settings)
}

// For recorded or simulated data. Caller supplies acceleration in g.
feed :: proc(
	m: ^Motion,
	g: Vector,
	sequence: u32,
	now: time.Duration,
	settings := DEFAULT,
) -> (
	events: Events,
) {
	if now < 0 ||
	   !(length(g) <= 400) ||
	   (m.valid && (now < m.timestamp || sequence == m.sequence)) {return}
	prev := m.orientation
	if stale(m, now, settings.max_gap) {
		reset(m, true)
		m.gravity = g
	} else {
		dt := now - m.timestamp
		alpha := 1.0
		if settings.smoothing > 0 {alpha = 1 - math.exp(-f64(dt) / f64(settings.smoothing))}
		m.gravity += (g - m.gravity) * alpha
		m.linear = g - m.gravity
		if m.armed && now - m.peak_time > settings.shake_window {m.armed = false}
		if settings.shake_g > 0 && now >= m.next_shake && length(m.linear) >= settings.shake_g {
			a, b := m.peak, m.linear
			if m.armed && a.x * b.x + a.y * b.y + a.z * b.z < 0 {
				events.shake = true
				m.next_shake = now + settings.cooldown
				m.armed = false
			} else if !m.armed {
				m.peak = m.linear
				m.peak_time = now
				m.armed = true
			}
		}
	}
	m.timestamp = now
	m.sequence = sequence
	m.valid = true
	m.orientation = orientation(m.gravity, m.orientation, settings)
	events.updated = true
	events.orientation_changed = prev != m.orientation
	return
}
