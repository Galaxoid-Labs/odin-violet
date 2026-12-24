package main
import bg "../../violet/background"
import n "../../violet/notifications"
import tm "../../violet/timers"
import "core:time"

checks :: proc() {
	buf: [320]byte
	text, err := n.prepare(buf[:], " A\tB\nC ")
	assert(err == .NONE && text == "A B C")
	_, err = n.prepare(buf[:], " ")
	assert(err == .EINVAL)
	_, err = n.prepare(buf[:], "\xff")
	assert(err == .EINVAL)
	_, err = n.prepare(buf[:2], "☀")
	assert(err == .ENOBUFS)
	many := "🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂🙂x"
	_, err = n.prepare(buf[:], many)
	assert(err == .EMSGSIZE)
	text, err = n.prepare(buf[:], many, .Truncate)
	assert(err == .NONE && text == many[:320])
	assert(bg.classify("ok\n") == .OK && bg.classify("error screen-off") == .Screen_Off)
	assert(bg.classify("error busy") == .Busy && bg.classify("bad") == .Refused)
	assert(bg.remaining({}) == 0)
	t: tm.Timer
	assert(!tm.start(&t, 0, 0) && !tm.start(&t, 2, max(time.Duration) - 1))
	assert(tm.start(&t, 10, 0) && tm.progress(t, 5) == 0.5)
	assert(tm.pause(&t, 3) && tm.remaining(t, 100) == 7 && tm.poll(&t, 100) == 0)
	wall := time.unix(100, 0)
	r := tm.snapshot(t, 3, wall)
	count, ok := tm.restore(&t, r, 30, time.unix(400, 0))
	assert(ok && count == 0 && t.state == .Paused && t.left == 7)
	assert(
		tm.resume(&t, 30) && tm.poll(&t, 36) == 0 && tm.poll(&t, 37) == 1 && tm.poll(&t, 38) == 0,
	)
	assert(tm.restart(&t, 40) && t.deadline == 50)
	r = tm.snapshot(t, 41, wall)
	count, ok = tm.restore(&t, r, 0, time.unix(101, 0))
	assert(ok && count == 1 && t.state == .Finished)
	assert(tm.start(&t, 10, 0, true) && tm.poll(&t, 31) == 3 && t.deadline == 40)
	r = tm.snapshot(t, 36, wall)
	count, ok = tm.restore(&t, r, 100, time.unix(100, 27))
	assert(ok && count == 3 && t.deadline == 107)
	count, ok = tm.restore(&t, r, 100, time.unix(99, 0))
	assert(ok && count == 0 && t.deadline == 104)
	r[2] = -1
	_, ok = tm.restore(&t, r, 0, wall)
	assert(!ok && t.deadline == 104)
	tm.cancel(&t)
	assert(t.state == .Idle && !tm.restart(&t, 0))
	w: tm.Stopwatch
	tm.run(&w, 3)
	a, b := tm.lap(&w, 10)
	assert(a == 7 && b == 7)
	assert(tm.stop(&w, 11) == 8 && tm.elapsed(w, 44) == 8)
	tm.run(&w, 100)
	a, b = tm.lap(&w, 101)
	assert(a == 2 && b == 9 && w.laps == 2)
	tm.reset(&w)
	assert(w.laps == 0 && !w.running)
	assert(tm.format(buf[:], 25 * time.Hour + 123 * time.Millisecond, true) == "25:00:00.12")
}
