package debug

import v ".."
import "core:fmt"
import "core:mem"
import "core:time"

WINDOW :: 120
Frames :: struct {
	samples:     [WINDOW]time.Duration,
	count, next: int,
}
Stats :: struct {
	count, over_budget:          int,
	minimum, mean, p95, maximum: time.Duration,
	fps:                         f64,
}

record :: proc(f: ^Frames, dt: time.Duration) {
	if dt <= 0 {return}
	f.samples[f.next] = dt
	f.next = (f.next + 1) % WINDOW
	f.count = min(WINDOW, f.count + 1)
}

// Nearest-rank percentile. Sort a copy to preserve graph order.
stats :: proc(f: ^Frames, budget: time.Duration = 0) -> (s: Stats) {
	if f.count == 0 {return}
	s.count = f.count
	sorted: [WINDOW]time.Duration
	total: f64
	for dt, i in f.samples[:f.count] {
		if budget > 0 && dt > budget {s.over_budget += 1}
		total += f64(dt)
		j := i
		for j > 0 && sorted[j - 1] > dt {
			sorted[j] = sorted[j - 1]
			j -= 1
		}
		sorted[j] = dt
	}
	s.minimum, s.maximum = sorted[0], sorted[s.count - 1]
	s.p95 = sorted[(95 * s.count - 1) / 100]
	s.mean = time.Duration(total / f64(s.count))
	s.fps = f64(time.Second) * f64(s.count) / total
	return
}

Scope :: struct {
	calls:             u64,
	last, total, peak: time.Duration,
}

// Use defer finish(&scope, time.tick_now()) at scope entry.
finish :: proc(scope: ^Scope, start: time.Tick) {
	dt := time.tick_since(start)
	scope.calls += 1
	scope.last = dt
	scope.total += dt
	scope.peak = max(scope.peak, dt)
}

Memory :: struct {
	current, peak, allocations: i64,
}
memory :: proc(t: ^mem.Tracking_Allocator) -> Memory {
	return {t.current_memory_allocated, t.peak_memory_allocated, t.total_allocation_count}
}

Level :: enum {
	Trace,
	Info,
	Warn,
	Error,
}
Entry :: struct {
	level: Level,
	data:  [192]byte,
	size:  int,
}
Log :: struct {
	entries:     [32]Entry,
	count, next: int,
	minimum:     Level,
	echo:        bool,
}

log :: proc(l: ^Log, level: Level, message: string) {
	if level < l.minimum {return}
	e := &l.entries[l.next]
	e.level = level
	n := min(len(message), len(e.data))
	for n < len(message) && n > 0 && message[n] & 0xc0 == 0x80 {n -= 1}
	e.size = copy(e.data[:], message[:n])
	l.next = (l.next + 1) % len(l.entries)
	l.count = min(l.count + 1, len(l.entries))
	if l.echo {fmt.println(level, message[:n])}
}

recent :: proc(l: ^Log, age := 0) -> (string, Level, bool) {
	if age < 0 || age >= l.count {return "", .Trace, false}
	e := &l.entries[(l.next + len(l.entries) - 1 - age) % len(l.entries)]
	return string(e.data[:e.size]), e.level, true
}

overlay :: proc(
	c: v.Canvas,
	f: ^Frames,
	budget: time.Duration,
	x, y: int,
	scope: ^Scope = nil,
	heap: ^Memory = nil,
	messages: ^Log = nil,
) {
	s := stats(f, budget)
	buf: [128]byte
	ms :: time.Millisecond
	v.fill_rect(c, {x, y, 620, 210}, 0xff121525)
	label := fmt.bprintf(
		buf[:],
		"%.1f FPS   MEAN %.1f MS   P95 %.1f MS",
		s.fps,
		f64(s.mean) / f64(ms),
		f64(s.p95) / f64(ms),
	)
	v.draw_text(c, label, x + 10, y + 10, 2, 0xffeaeaff)
	for i in 0 ..< f.count {
		dt := f.samples[(f.next + WINDOW - f.count + i) % WINDOW]
		h := clamp(int(35 * f64(dt) / f64(max(ms, budget))), 1, 68)
		color: u32 = budget > 0 && dt > budget ? 0xffff9175 : 0xff81ead1
		v.fill_rect(c, {x + 10 + 5 * (WINDOW - f.count + i), y + 100 - h, 4, h}, color)
	}
	label = fmt.bprintf(buf[:], "%d/%d OVER BUDGET", s.over_budget, s.count)
	v.draw_text(c, label, x + 10, y + 112, 2, 0xffeaeaff)
	if scope != nil {
		label = fmt.bprintf(buf[:], "SCOPE %.2f MS", f64(scope.last) / f64(ms))
		v.draw_text(c, label, x + 322, y + 112, 2, 0xffeaeaff)
	}
	if heap != nil {
		label = fmt.bprintf(
			buf[:],
			"LIVE %d KIB   PEAK %d KIB",
			heap.current / 1024,
			heap.peak / 1024,
		)
		v.draw_text(c, label, x + 10, y + 142, 2, 0xffeaeaff)
	}
	if messages != nil {
		if msg, _, ok := recent(messages); ok {
			v.draw_text(c, msg[:min(len(msg), 42)], x + 10, y + 172, 2, 0xfffcca89)
		}
	}
}
