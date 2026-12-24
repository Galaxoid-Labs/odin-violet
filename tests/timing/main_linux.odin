package main
import v "../../violet"
import jobs "../../violet/async"
import bg "../../violet/background"
import n "../../violet/notifications"
import tm "../../violet/timers"
import "core:fmt"
import "core:time"

main :: proc() {
	checks()
	fmt.println("OVTIMING logic passed")
	l: jobs.Loop
	assert(jobs.loop_init(&l) == .NONE)
	defer jobs.loop_destroy(&l)
	g: bg.Guard
	assert(bg.begin(&g, &l) == .NONE)
	defer bg.end(&g)
	assert(bg.begin(&g, &l) == .EBUSY)
	assert(bg.renew(&g.lease) == .OK && bg.maintain(&g.lease) == .OK)
	buf: [4096]byte
	report, err := bg.report(buf[:])
	fmt.println("OVTIMING locks", err, len(report))
	assert(err == .NONE && len(report) > 0)
	p: n.Pending
	assert(n.after(&p, &l, time.Second, "cancel me") == .NONE)
	assert(n.after(&p, &l, 0, "busy") == .EBUSY)
	assert(n.cancel(&p) == .NONE && n.cancel(&p) == .NONE)
	assert(n.at(&p, &l, time.unix(10, 0), "Odin schedule check") == .NONE)
	_, e := jobs.run_once(&l, 1000)
	assert(e == .NONE && p.attempts == 1 && p.last_error == .NONE && p.handle == 0)
	t: tm.Timer
	assert(tm.start(&t, 3 * time.Second, 0, true))
	assert(tm.save("ovtiming.test", t, 0, time.unix(50, 0)) == .NONE)
	count, status := tm.load("ovtiming.test", &t, 0, time.unix(60, 0))
	assert(status == .NONE && count == 3 && t.deadline == 2 * time.Second)
	assert(n.after(&p, &l, 17 * time.Second, "Odin background check") == .NONE)
	assert(v.home() == .NONE)
	for p.handle != 0 {
		_, e = jobs.run_once(&l, 20000)
		assert(e == .NONE)
	}
	assert(p.attempts == 2 && p.last_error == .NONE)
	assert(bg.end(&g) == .OK && bg.renew(&g.lease) == .Inactive)
	fmt.println("OVTIMING PASS")
}
