package main
import s "../../../violet/sensors"
import "core:fmt"
import "core:time"

sensor_checks :: proc() {
	ms :: time.Millisecond
	device, err := s.read()
	fmt.println("ODCOMPAT INFO accelerometer", device.status, err)
	expect(
		"sensors.device",
		err == .NONE && (device.status == .Ready || device.status == .Offline),
	)
	sample := s.parse("accel state=1 chip=lis2doc id=0x03 seq=99 x=0 y=-9806650 z=12345\n")
	expect(
		"sensors.parse",
		sample.status == .Ready &&
		sample.chip == .LIS2DOC &&
		sample.sequence == 99 &&
		sample.id == 3,
	)
	expect("sensors.units", s.in_g(sample).y == -1 && s.acceleration(sample).z == 0.012345)
	expect("sensors.denied", s.parse("error not allowed").status == .Denied)
	expect(
		"sensors.invalid",
		s.parse("accel state=1 chip=ssc id=0x00 seq=2 x=0 y=0").status == .Malformed,
	)
	expect(
		"sensors.unknown_chip",
		s.parse("accel state=1 chip=new id=0x12 seq=2 x=0 y=0 z=1").chip == .Unknown,
	)
	m: s.Motion
	expect(
		"sensors.first",
		s.update(&m, sample, 0).updated && m.orientation == .Inverted && s.length(m.linear) == 0,
	)
	expect("sensors.duplicate", !s.update(&m, sample, 20 * ms).updated && m.timestamp == 0)
	expect("sensors.stale", s.stale(&m, 2 * time.Second))
	s.update(&m, s.parse("accel offline"), 40 * ms)
	expect("sensors.offline", !m.valid)
	expect(
		"sensors.edges",
		s.orientation({1, 0, 0}) == .Left_Edge_Down &&
		s.orientation({-1, 0, 0}) == .Right_Edge_Down,
	)
	expect(
		"sensors.faces",
		s.orientation({0, 0, 1}) == .Face_Up && s.orientation({0, 0, -1}) == .Face_Down,
	)
	expect(
		"sensors.hysteresis",
		s.orientation({0, 1, 1}) == .Unknown && s.orientation({0, 1, 1}, .Portrait) == .Portrait,
	)
	angles, ok := s.tilt({0, 1, 1})
	expect("sensors.tilt", ok && abs(angles.y - 45) < 0.0001)
	_, zero := s.tilt({})
	expect("sensors.free_fall", !zero && s.orientation({}) == .Unknown)
	s.feed(&m, {0, 0, 1}, max(u32), 0)
	e := s.feed(&m, {0, 1, 0}, 0, 120 * ms)
	expect("sensors.wrap", e.updated && m.sequence == 0)
	expect("sensors.smoothing", m.gravity.y > 0.63 && m.gravity.y < 0.64 && m.linear.y > 0)
	expect("sensors.calibration", s.calibrate(&m) && s.steering(&m) == [2]f64{})
	e = s.feed(&m, {0, 0, -1}, 1, 2 * time.Second)
	expect(
		"sensors.gap",
		e.orientation_changed && m.orientation == .Face_Down && s.length(m.linear) == 0,
	)
	s.reset(&m)
	expect("sensors.reset", !m.valid && m.neutral == [2]f64{})
	s.feed(&m, {0, 0, 1}, 1, 0)
	expect("sensors.impulse", !s.feed(&m, {3, 0, 1}, 2, 40 * ms).shake)
	expect("sensors.shake", s.feed(&m, {-3, 0, 1}, 3, 80 * ms).shake)
	s.feed(&m, {3, 0, 1}, 4, 120 * ms)
	expect("sensors.cooldown", !s.feed(&m, {-3, 0, 1}, 5, 160 * ms).shake)
	for i in 6 ..= 18 {s.feed(&m, {0, 0, 1}, u32(i), time.Duration(i - 1) * 40 * ms)}
	s.feed(&m, {3, 0, 1}, 19, 720 * ms)
	expect("sensors.rearm", s.feed(&m, {-3, 0, 1}, 20, 760 * ms).shake)
}
