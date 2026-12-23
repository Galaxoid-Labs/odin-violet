package main
import v "../../../violet"
import ca "../../../violet/cache"
import ch "../../../violet/charts"
import dt "../../../violet/datetime"
import "core:math"
import "core:time"

utility_checks :: proc() {
	pixels: [400]u32
	c := v.Canvas{pixels[:], 20, 20, 20}
	r := v.Rect{2, 2, 16, 16}
	values := [3]f64{-1, 0, 1}
	d := ch.Domain{-1, 1}
	st := ch.DEFAULT
	st.divisions = 0
	st.radius = 1
	st.stroke = 1
	expect(
		"charts.line",
		ch.draw(c, r, values[:], d, st) &&
		pixels[17 * 20 + 2] == st.color &&
		pixels[2 * 20 + 17] == st.color,
	)
	expect("charts.clip", pixels[17 * 20 + 1] == 0 && !ch.draw(c, {-1, 0, 4, 4}, values[:], d, st))
	pixels = {}
	st.kind = .Area
	expect("charts.area", ch.draw(c, r, values[:], d, st) && pixels[6 * 20 + 16] == st.fill)
	st.kind = .Bar
	pixels = {}
	expect(
		"charts.bar",
		ch.draw(c, r, values[:], d, st, 2) &&
		pixels[6 * 20 + 15] == st.marker &&
		pixels[13 * 20 + 4] == st.color,
	)
	expect(
		"charts.hit",
		ch.index_at(r, 3, 17) == 2 &&
		ch.index_at(r, 3, 1) == -1 &&
		ch.index_at(r, 3, 9, .Bar) == 1,
	)
	roundtrip := true
	for i in 0 ..< 3 {
		x, _, hit := ch.point(r, d, 3, i, values[i], .Bar)
		if !hit || ch.index_at(r, 3, x, .Bar) != i {roundtrip = false}
	}
	expect("charts.bar_roundtrip", roundtrip)
	values[1] = math.nan_f64()
	pixels = {}
	st.kind = .Line
	expect("charts.gap", ch.draw(c, r, values[:], d, st) && pixels[9 * 20 + 10] == 0)
	stats := ch.stats(values[:])
	expect("charts.stats", stats.count == 2 && stats.mean == 0 && stats.max_index == 2)
	flat, ok := ch.domain(values[:1])
	expect(
		"charts.single",
		ok && flat.low < -1 && flat.high > -1 && ch.draw(c, r, values[:1], flat),
	)
	_, valid := ch.domain(values[1:2])
	expect("charts.empty", !valid && !ch.draw(c, r, nil, d))
	key := "sdkcpui.demo"
	ca.remove(key)
	defer ca.remove(key)
	now := time.unix(1700000000, 123)
	p := ca.Policy{time.Minute, time.Hour}
	buf: [96]byte
	record, err := ca.load(key, buf[:], p, now)
	expect("cache.missing", err == .NONE && record.state == .Missing)
	expect(
		"cache.write",
		ca.store(key, []byte{111, 108, 100}, now) == .NONE &&
		ca.store(key, []byte{110, 101, 119}, now) == .NONE,
	)
	record, err = ca.load(key, buf[:], p, now)
	expect(
		"cache.fresh",
		err == .NONE &&
		record.state == .Fresh &&
		record.generation == 2 &&
		string(record.data) == "new",
	)
	record, err = ca.load(key, buf[:], p, time.time_add(now, time.Minute))
	expect(
		"cache.stale",
		err == .NONE &&
		record.state == .Stale &&
		record.age == time.Minute &&
		string(record.data) == "new",
	)
	record, err = ca.load(key, buf[:], p, time.time_add(now, 61 * time.Minute))
	expect("cache.expired", err == .NONE && record.state == .Expired && record.data == nil)
	record, err = ca.load(key, buf[:], p, time.time_add(now, -time.Second))
	expect("cache.rollback", err == .NONE && record.state == .Expired)
	_, err = ca.load(key, buf[:2], p, now)
	expect("cache.limit", err == .ENOBUFS && ca.store(key, buf[:], now, 2) == .EFBIG)
	expect("cache.clear", ca.remove(key) == .NONE && ca.remove(key) == .NONE)
	timer := ca.Refresh {
		interval = time.Minute,
		retry    = time.Second,
	}
	expect("cache.single_flight", ca.begin(&timer, 0) && !ca.begin(&timer, 1, true))
	ca.finish(&timer, 0, false)
	expect("cache.retry", !ca.due(timer, 1) && ca.begin(&timer, time.Second))
	ca.finish(&timer, time.Second, true)
	expect("cache.schedule", timer.next == 61 * time.Second && !ca.due(timer, time.Minute))
	t, parsed := dt.parse("2026-03-08T02:00:00-05:00")
	expect(
		"datetime.parse",
		parsed && dt.format(buf[:], t, dt.UTC, .RFC3339) == "2026-03-08T07:00:00+00:00",
	)
	_, bad := dt.parse("2026-03-08T07:00:00Z!")
	expect(
		"datetime.invalid",
		!bad && dt.days_in_month(2000, 2) == 29 && dt.days_in_month(2100, 2) == 28,
	)
	expect(
		"datetime.local",
		dt.format(buf[:], t, dt.CITIES[18], .Clock12) == "12:30 PM" &&
		dt.format(buf[:], t, dt.UTC, .Weekday) == "Sun",
	)
	zones := dt.CITIES
	cases := []struct {
		name, date:          string,
		city, before, after: int,
	} {
		{"datetime.us", "2026-03-08T07:00:00Z", 4, -300, -240},
		{"datetime.fall", "2026-11-01T06:00:00Z", 4, -240, -300},
		{"datetime.eu", "2026-03-29T01:00:00Z", 14, 60, 120},
		{"datetime.sydney", "2026-04-04T16:00:00Z", 17, 660, 600},
		{"datetime.cairo", "2026-04-23T22:00:00Z", 19, 120, 180},
	}
	for test in cases {
		at, good := dt.parse(test.date)
		z := zones[test.city]
		expect(
			test.name,
			good &&
			dt.offset_at(time.time_add(at, -time.Second), z) == test.before &&
			dt.offset_at(at, z) == test.after,
		)
	}
	z := dt.device_zone()
	age, _ := dt.network_age()
	expect("datetime.device", len(z.name) > 0 && age >= 0)
}
