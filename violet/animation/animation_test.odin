package animation

import "core:time"
import t "core:testing"

@(test)
curves :: proc(test: ^t.T) {
	for curve in Ease {
		c := Clip{duration = time.Second, curve = curve}
		t.expect(test, sample(c, 0).value == 0)
		t.expect(test, sample(c, time.Second).value == 1)
		for i in 1 ..< 100 {
			s := sample(c, time.Duration(i)*10*time.Millisecond)
			t.expect(test, s.value > -2 && s.value < 3)
		}
	}
}

@(test)
large_intervals :: proc(test: ^t.T) {
	c := Clip{duration = time.Hour, repeat = max(int)}
	t.expect(test, length(c) == max(time.Duration))
	p := Player{clip = {duration = time.Millisecond, repeat = FOREVER}}
	seek(&p, max(time.Duration)-1)
	s := advance(&p, time.Hour)
	t.expect(test, p.elapsed == max(time.Duration) && !s.done)
}

@(test)
leg_boundaries :: proc(test: ^t.T) {
	for n in 0 ..< 8 {
		c := Clip{duration = 10, ping_pong = true, repeat = n}
		final := sample(c, length(c))
		t.expect(test, final.done && final.leg == n && final.value == f32((n+1)%2))
		c.reverse = true
		t.expect(test, sample(c, length(c)).value == 1-final.value)
	}
}
