package main

import ui "../../adapters/studio"
import v "../../violet"
import app "../../violet/app"
import jobs "../../violet/async"
import bg "../../violet/background"
import dt "../../violet/datetime"
import notes "../../violet/notifications"
import tm "../../violet/timers"
import "core:fmt"
import "core:time"

tabs := [?]string{"Timer", "Stopwatch", "World"}
choices := [?]string{"20 sec", "1 min", "5 min", "25 min"}
lengths := [?]time.Duration{20 * time.Second, time.Minute, 5 * time.Minute, 25 * time.Minute}
page, choice: int
tab, options, left, right, minus, plus: v.Button
timer: tm.Timer
watch: tm.Stopwatch
splits: [4]time.Duration
guard: bg.Guard
handle: jobs.Handle
duration := 20 * time.Second
message := "Choose a duration"
saved := true
theme_at: time.Duration
FILE :: "sdkclock.timer"

main :: proc() {
	tab.bounds = ui.rect(12, 94, 336, 46)
	options.bounds = ui.rect(12, 338, 336, 46)
	minus.bounds = ui.rect(12, 402, 162, 50)
	plus.bounds = ui.rect(186, 402, 162, 50)
	left.bounds = ui.rect(12, 560, 162, 56)
	right.bounds = ui.rect(186, 560, 162, 56)
	app.run({
		mode = .On_Demand,
		init = init_clock,
		draw = draw,
		event = event,
		shutdown = shutdown,
		resume = proc(a: ^app.App) {theme_at = 0; check_timer(a)},
	})
}
persist :: proc(a: ^app.App) {
	saved = tm.save(FILE, timer, time.tick_since(a.origin), time.now()) == .NONE
}
finish_work :: proc(a: ^app.App) {
	if handle != 0 {jobs.remove(&a.loop, handle); handle = 0}
	if bg.end(&guard) != .OK {message = "Could not release wake lock"}
}
shutdown :: proc(a: ^app.App) {finish_work(a)}
check_timer :: proc(a: ^app.App) {
	if timer.state != .Running {return}
	now := time.tick_since(a.origin)
	if tm.poll(&timer, now) > 0 {
		late := now - timer.deadline > time.Second
		message = late ? "Finished while away" : "Time’s up"
		persist(a)
		err := notes.post(late ? "Timer finished while away" : "Time’s up")
		fmt.println("Clock completed", late, err)
		if err != .NONE {message = "Finished • notice unavailable"}
		finish_work(a)
	} else if guard.result != .OK && handle != 0 {message = "Background timing limited"}
}
pulse :: proc(loop: ^jobs.Loop, e: jobs.Event, data: rawptr) {
	handle = 0
	a := cast(^app.App)data
	check_timer(a)
	if !a.paused {app.request_frame(a)}
}
begin_work :: proc(a: ^app.App) {
	result := bg.begin(&guard, &a.loop)
	message = result == .NONE ? "Timer running" : "Background timing limited"
	err: v.Error
	handle, err = jobs.after(
		&a.loop,
		tm.remaining(timer, time.tick_since(a.origin)),
		pulse,
		rawptr(a),
	)
	if err != .NONE {finish_work(a); message = "Keep Clock open"}
	fmt.println("Clock started", result, err)
}
init_clock :: proc(a: ^app.App) -> v.Error {
	missed, err := tm.load(FILE, &timer, time.tick_since(a.origin), time.now())
	if err == .NONE {
		if timer.duration > 0 {duration = timer.duration}
		if missed > 0 {
			message = "Finished while away"
			persist(a)
		} else {
			#partial switch timer.state {
			case .Running:
				begin_work(a)
			case .Paused:
				message = "Paused"
			case .Finished:
				message = "Finished"
			}
		}
	}
	return .NONE
}
event :: proc(a: ^app.App, e: v.Event) {
	check_timer(a)
	now := time.tick_since(a.origin)
	if v.button_event(&tab, e) {page = ui.segment_at(f32(e.x) / ui.SCALE, 12, 336, 3); return}
	if page == 2 {return}
	secondary := v.button_event(&left, e)
	primary := v.button_event(&right, e)
	if page == 1 {
		if primary {if watch.running {tm.stop(&watch, now)} else {tm.run(&watch, now)}}
		if secondary {
			if watch.running {split, _ := tm.lap(&watch, now); splits[(watch.laps - 1) % 4] = split} else {tm.reset(&watch)}
		}
		return
	}
	if timer.state != .Running && timer.state != .Paused {
		changed := true
		if v.button_event(&options, e) {
			duration = lengths[ui.segment_at(f32(e.x) / ui.SCALE, 12, 336, 4)]
		} else if v.button_event(&minus, e) {
			duration = max(time.Second, duration - 10 * time.Second)
		} else if v.button_event(&plus, e) {
			duration = min(time.Hour, duration + 10 * time.Second)
		} else {
			changed = false
		}
		if changed {tm.cancel(&timer); message = "Ready"; persist(a)}
	}
	if secondary {
		tm.cancel(&timer); message = "Ready"; finish_work(a); persist(a)
	} else if primary {
		switch timer.state {
		case .Running:
			if tm.pause(&timer, now) {message = "Paused"; finish_work(a)}
		case .Paused:
			if tm.resume(&timer, now) {begin_work(a)}
		case .Idle, .Finished:
			if tm.start(&timer, duration, now) {begin_work(a)}
		}
		persist(a)
	}
}
draw :: proc(a: ^app.App) {
	check_timer(a)
	now := time.tick_since(a.origin)
	if now >= theme_at {ui.refresh_look(); theme_at = now + time.Second}
	c := a.display.canvas
	ui.ground(c)
	p := ui.palette(false)
	ui.title(c, "Clock", false)
	ui.segmented(c, 12, 94, 336, tabs[:], page)
	app.request_frame(a, time.Second)
	buf: [48]byte
	l, r := "Reset", "Start"
	if page == 0 {
		d := timer.state == .Idle ? duration : tm.remaining(timer, now)
		if d % time.Second != 0 {
			app.request_frame(a, d % time.Second)
			d = min(max(time.Duration) - time.Second, d) / time.Second * time.Second + time.Second
		}
		ui.one_line_mid(c, .Readout_LG, tm.format(buf[:], d), 8, 352, 184, p.ink_1)
		ui.one_line_mid(c, .Body, saved ? message : "Could not save timer", 12, 348, 264, p.ink_2)
		if timer.state == .Running || timer.state == .Paused {
			r = timer.state == .Paused ? "Resume" : "Pause"
			progress := f32(tm.progress(timer, now))
			ui.level(
				c,
				12,
				356,
				336,
				progress,
				fmt.bprintf(buf[:], "%d", int(progress * 100)),
				"%",
				"clock",
			)
		} else {
			choice = -1
			for d0, i in lengths {if duration == d0 {choice = i}}
			ui.segmented(c, 12, 338, 336, choices[:], choice)
			ui.action_key(c, 12, 402, 162, 50, "10 sec", "minus", .Key, minus.held)
			ui.action_key(c, 186, 402, 162, 50, "10 sec", "plus", .Key, plus.held)
		}
		ui.one_line_mid(c, .Caption, "Background alerts may be delayed.", 12, 348, 504, p.ink_2)
	} else if page == 1 {
		ui.one_line_mid(
			c,
			.Readout_MD,
			tm.format(buf[:], tm.elapsed(watch, now), true),
			8,
			352,
			188,
			p.ink_1,
		)
		if watch.running {l = "Lap"; r = "Stop"; app.request_frame(a, 33 * time.Millisecond)}
		for i in 0 ..< min(watch.laps, 4) {
			n := watch.laps - i
			y := f32(300 + i * 50)
			ui.one_line(c, .Body, fmt.bprintf(buf[:], "Lap %d", n), 24, y, 108, p.ink_2)
			ui.one_line(
				c,
				.Heading,
				tm.format(buf[:], splits[(n - 1) % 4], true),
				160,
				y,
				190,
				p.ink_1,
			)
		}
		if watch.laps ==
		   0 {ui.one_line_mid(c, .Body, "Your last four laps appear here", 12, 348, 324, p.ink_2)}
	} else {
		zone, ok := dt.device_zone()
		if !ok {zone = dt.UTC}
		wall := time.now()
		ui.one_line_mid(
			c,
			.Readout_LG,
			dt.format(buf[:], wall, zone, .Clock12),
			8,
			352,
			176,
			p.ink_1,
		)
		ui.one_line_mid(c, .Body, zone.name, 12, 348, 256, p.ink_2)
		rows: [5]ui.Row
		storage: [5][2][40]byte
		cities := dt.CITIES
		for idx, i in ([?]int{0, 4, 13, 16, 17}) {
			z := cities[idx]
			rows[i] = {
				label   = z.name,
				caption = dt.format(storage[i][0][:], wall, z, .Weekday),
				value   = dt.format(storage[i][1][:], wall, z, .Clock12),
			}
		}
		ui.list(c, 12, 308, 336, rows[:], -1)
	}
	if page != 2 {
		ui.action_key(c, 12, 560, 162, 56, l, "", .Key, left.held)
		ui.action_key(c, 186, 560, 162, 56, r, "", .Strong, right.held)
	}
	ui.home_indicator(c)
}
