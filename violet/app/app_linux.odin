// Optional owner-thread loop for VioletOS. Keep App pointers inside run.
package app

import v ".."
import jobs "../async"
import "base:runtime"
import "core:fmt"
import "core:time"

@(private)
watch_id :: #config(VIOLET_WATCH, "")

@(private)
watch_changed :: proc() -> bool {
	when watch_id != "" {
		buf: [17]byte
		data, err := v.load(watch_id[:len(watch_id) - 18], buf[:])
		return(
			err == .NONE &&
			len(data) == len(buf) &&
			string(data) != watch_id[len(watch_id) - 17:] \
		)
	}
	return false
}

Mode :: enum {
	Continuous,
	On_Demand,
}
Hook :: #type proc(a: ^App)
Config :: struct {
	mode:                                      Mode,
	fps:                                       int,
	fixed_step, max_delta:                     time.Duration,
	max_steps:                                 int,
	vsync, multitouch:                         bool,
	init:                                      proc(a: ^App) -> v.Error,
	event:                                     proc(a: ^App, event: v.Event),
	update:                                    proc(a: ^App, dt: time.Duration),
	draw, pause, resume, low_memory, shutdown: Hook,
	present:                                   proc(a: ^App) -> v.Error,
}
Clock :: struct {
	frame, updates, dropped:   u64,
	delta, elapsed, remainder: time.Duration,
	alpha, fps:                f64,
}
App :: struct {
	display:                   v.Display,
	loop:                      jobs.Loop,
	clock:                     Clock,
	data:                      rawptr,
	paused, quitting:          bool,
	config:                    Config,
	error:                     v.Error,
	origin:                    time.Tick,
	last, due, period, sample: time.Duration,
	sample_frames:             int,
	fresh:                     bool,
}

quit :: proc(a: ^App, err: v.Error = .NONE) {
	a.quitting = true
	if a.error == .NONE {a.error = err}
}

// Earliest request wins. Schedule on the owner thread, or via jobs.post.
request_frame :: proc(a: ^App, delay: time.Duration = 0) {
	now := time.tick_since(a.origin)
	a.due = min(a.due, now + clamp(delay, 0, max(time.Duration) - now))
}

// Also useful for replaying captured events on the app thread.
dispatch :: proc(a: ^App, e: v.Event) {
	if a.quitting {return}
	#partial switch v.lifecycle(e) {
	case .Focus_Lost:
		if !a.paused {
			a.paused = true
			if a.config.pause != nil {a.config.pause(a)}
		}
	case .Focus_Gained:
		if a.paused {
			a.paused, a.fresh = false, true
			a.clock.remainder = 0
			if a.config.resume != nil {a.config.resume(a)}
		}
	case .Low_Memory:
		if a.config.low_memory != nil {a.config.low_memory(a)}
	case .Quit:
		quit(a)
	}
	if a.config.event != nil {a.config.event(a, e)}
	if a.config.mode == .On_Demand || v.lifecycle(e) == .Focus_Gained {request_frame(a)}
}

@(private)
read_events :: proc(loop: ^jobs.Loop, ev: jobs.Event, data: rawptr) {
	a := cast(^App)data
	if ev.failed || ev.hangup {quit(a, .EIO); return}
	// Bound bursts so a busy touch stream cannot starve timers or drawing.
	for _ in 0 ..< 64 {
		e, err := v.next_event(ev.fd)
		if err == .EAGAIN {break}
		if err == .EINTR {continue}
		if err != .NONE {quit(a, err); break}
		dispatch(a, e)
		if a.quitting {break}
	}
}

@(private)
frame :: proc(a: ^App, now: time.Duration) -> v.Error {
	c := &a.clock
	cfg := a.config
	if a.fresh {
		a.last, a.sample, a.sample_frames = now, now, 0
		a.fresh, c.fps = false, 0
	}
	c.delta = min(now - a.last, cfg.max_delta)
	a.last = now
	c.elapsed += c.delta
	if cfg.mode ==
	   .On_Demand {a.due = max(time.Duration)} else {a.due = now + a.period - (now - a.due) % a.period}
	if cfg.fixed_step > 0 {
		c.remainder += c.delta
		due := int(c.remainder / cfg.fixed_step)
		c.remainder %= cfg.fixed_step
		c.dropped += u64(max(0, due - cfg.max_steps))
		c.alpha = f64(c.remainder) / f64(cfg.fixed_step)
		for _ in 0 ..< min(due, cfg.max_steps) {
			if cfg.update != nil {cfg.update(a, cfg.fixed_step)}
			c.updates += 1
			if a.quitting {return a.error}
		}
	} else if cfg.update != nil {
		cfg.update(a, c.delta)
		c.updates += 1
	}
	if a.quitting {return a.error}
	cfg.draw(a)
	if a.quitting {return a.error}
	if cfg.present != nil {cfg.present(a) or_return} else {v.show(&a.display, cfg.vsync) or_return}
	c.frame += 1
	a.sample_frames += 1
	if now - a.sample >= time.Second {
		c.fps = f64(a.sample_frames) * f64(time.Second) / f64(now - a.sample)
		a.sample_frames, a.sample = 0, now
	}
	return .NONE
}

@(private)
turn :: proc(a: ^App, next_poll: ^time.Duration) -> v.Error {
	temp := runtime.default_temp_allocator_temp_begin()
	defer runtime.default_temp_allocator_temp_end(temp)
	timeout: i32 = -1
	if !a.paused && a.due != max(time.Duration) {
		left := a.due - time.tick_since(a.origin)
		timeout =
			left <= 0 ? 0 : i32(min(time.Duration(max(i32)), 1 + (left - 1) / time.Millisecond))
	}
	when watch_id != "" {
		if timeout < 0 || timeout > 200 {timeout = 200}
	}
	_, err := jobs.run_once(&a.loop, timeout)
	if err != .NONE && err != .EINTR {return err}
	now := time.tick_since(a.origin)
	when watch_id != "" {
		if now >= next_poll^ {
			next_poll^ = now + 200 * time.Millisecond
			if watch_changed() {quit(a); return .NONE}
		}
	}
	if !a.quitting && !a.paused && now >= a.due {return frame(a, now)}
	return a.error
}

run :: proc(config: Config, data: rawptr = nil) -> v.Error {
	if config.draw == nil ||
	   config.fps < 0 ||
	   config.fps > 1000 ||
	   config.fixed_step < 0 ||
	   config.max_steps < 0 ||
	   config.max_delta < 0 ||
	   config.max_delta > time.Hour ||
	   config.fixed_step > time.Hour {return .EINVAL}
	a := App {
		config = config,
		data   = data,
		fresh  = true,
		origin = time.tick_now(),
	}
	if config.max_delta == 0 {a.config.max_delta = 250 * time.Millisecond}
	if config.max_steps == 0 {a.config.max_steps = 5}
	a.period = time.Second / time.Duration(config.fps == 0 ? 60 : config.fps)
	a.display = v.open_display() or_return
	defer v.close_display(&a.display)
	fd := v.open_events(true) or_return
	defer v.close(fd)
	jobs.loop_init(&a.loop) or_return
	defer jobs.loop_destroy(&a.loop)
	_, watch_err := jobs.watch(&a.loop, fd, {.Read}, read_events, rawptr(&a))
	if watch_err != .NONE {return watch_err}
	if config.multitouch {v.multitouch() or_return}
	defer {if config.multitouch {v.multitouch(false)}}
	if config.init != nil {config.init(&a) or_return}
	defer {if config.shutdown != nil {config.shutdown(&a)}}
	if watch_id != "" {fmt.println("ODWATCH", watch_id)}
	next_poll: time.Duration
	for !a.quitting {turn(&a, &next_poll) or_return}
	return a.error
}
