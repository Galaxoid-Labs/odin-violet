package main

import anim "../../violet/animation"
import "core:time"

animation_tests :: proc() {
	ms :: time.Millisecond
	c := anim.Clip {
		duration = 100 * ms,
		delay    = 20 * ms,
		curve    = .Cubic_In,
	}
	mid := anim.sample(c, 70 * ms)
	check("animation.delay", !anim.sample(c, 19 * ms).started && anim.sample(c, 20 * ms).started)
	check("animation.curve", mid.progress == 0.5 && mid.value == 0.125)
	check("animation.end", anim.sample(c, 120 * ms).done && anim.sample(c, time.Hour).value == 1)
	check("animation.instant", anim.sample({}, 0).done && anim.sample({}, 0).value == 1)
	c.repeat = 2
	check(
		"animation.repeat",
		anim.length(c) == 320 * ms &&
		anim.sample(c, 120 * ms).leg == 1 &&
		anim.sample(c, 120 * ms).progress == 0,
	)
	c.ping_pong = true
	check(
		"animation.ping_pong",
		anim.sample(c, 120 * ms).progress == 1 && anim.sample(c, 220 * ms).progress == 0,
	)
	c.reverse = true
	check(
		"animation.reverse",
		anim.sample(c, 0).progress == 1 && anim.sample(c, 320 * ms).progress == 0,
	)
	c.repeat = anim.FOREVER
	far := anim.sample(c, time.Hour + 45 * ms)
	check("animation.skip", far.leg == 36000 && far.progress == 0.75 && !far.done)
	p := anim.Player {
		clip = c,
	}
	anim.advance(&p, 75 * ms)
	p.paused = true
	anim.advance(&p, 2 * time.Second)
	check("animation.pause", p.elapsed == 75 * ms)
	check("animation.seek", anim.seek(&p, 70 * ms).value == 0.125)
	anim.restart(&p)
	check("animation.restart", p.elapsed == 0 && !p.paused)
	t: anim.Timeline
	one := anim.sequence(&t, {duration = 40 * ms})
	two := anim.parallel(&t, {duration = 80 * ms})
	three := anim.sequence(&t, {duration = 10 * ms})
	check(
		"animation.parallel",
		anim.evaluate(one, 40 * ms).done && anim.evaluate(two, 40 * ms).value == 0.5,
	)
	check(
		"animation.sequence",
		!anim.evaluate(three, 79 * ms).started &&
		anim.evaluate(three, 85 * ms).value == 0.5 &&
		t.duration == 90 * ms,
	)
	point := anim.mix([2]f32{1, 2}, [2]f32{5, 6}, 0.25)
	check("animation.vector", point == [2]f32{2, 3})
	check(
		"animation.color",
		anim.color(0xff000000, 0xffffffff, 0.5) == 0xff808080 &&
		anim.color(0, 0xffffffff, 1.2) == 0xffffffff,
	)
	check(
		"animation.sprite",
		anim.sprite_frame(mid, 6) == 3 &&
		anim.sprite_frame({progress = 1}, 6) == 5 &&
		anim.sprite_frame(mid, 0) == -1,
	)
	ratios := [?]f32{0.5, 1, 2}
	stable := true
	for ratio in ratios {
		a, b: anim.Spring
		anim.spring(&a, 1, 100 * ms, ratio = ratio)
		for _ in 0 ..< 10 {anim.spring(&b, 1, 10 * ms, ratio = ratio)}
		stable =
			stable && abs(a.value - b.value) < 0.00001 && abs(a.velocity - b.velocity) < 0.0001
		anim.spring(&a, 2, 10 * time.Second, ratio = ratio)
		stable = stable && abs(a.value - 2) < 0.0001
	}
	check("animation.spring", stable)
}
