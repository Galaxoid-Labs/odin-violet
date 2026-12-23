package sensors
import "core:fmt"
import "core:math"
import t "core:testing"
import "core:time"

@(test)
board_states :: proc(test: ^t.T) {
	buf: [160]byte
	statuses := [?]Status {
		.Unprobed,
		.Ready,
		.Fault,
		.No_Firmware,
		.Absent,
		.Read_Error,
		.Unknown_State,
	}
	for status, i in statuses {
		sample := parse(
			fmt.bprintf(
				buf[:],
				"accel state=%d chip=stk83xx id=0x23 seq=42 x=-123456 y=45678 z=9806650\n",
				i,
			),
		)
		t.expect(test, sample.status == status && sample.state == u32(i))
		t.expect(
			test,
			sample.raw == [3]i32{-123456, 45678, 9806650} &&
			sample.sequence == 42 &&
			sample.chip == .STK83XX &&
			sample.id == 35,
		)
	}
}
@(test)
wire_limits :: proc(test: ^t.T) {
	sample := parse(
		"accel x=-2147483648 y=2147483647 z=0 extra=ok state=1 seq=4294967295 chip=ssc id=0xFF",
	)
	t.expect(
		test,
		sample.status == .Ready &&
		sample.chip == .SSC &&
		sample.id == 255 &&
		sample.sequence == max(u32),
	)
	t.expect(test, sample.raw.x == min(i32) && sample.raw.y == max(i32))
	prefix :: "accel state=1 chip=bma2x2 id=0x17 seq=42 x=1 y=2 "
	for bad in ([]string {
			"",
			"abc",
			"accel",
			"accel offline x",
			"accel state=1",
			prefix,
			prefix + "z=-",
			prefix + "z=+1",
			prefix + "z=1_2",
			prefix + "z=2147483648",
			prefix + "z=-2147483649",
			prefix + "z=99999999999999999999999",
			prefix + "z=1 x=2",
			prefix + "z=1 unknown",
			"accel state=1 chip=a id=0xgg seq=1 x=0 y=0 z=0",
			"accel state=1 chip=a id=0x00 seq=4294967296 x=0 y=0 z=0",
		}) {
		t.expect(test, parse(bad).status == .Malformed, bad)
	}
}
@(test)
cadence :: proc(test: ^t.T) {
	a, b: Motion
	for m in ([]^Motion{&a, &b}) {feed(m, {0, 0, 1}, 1, 0)}
	feed(&a, {1, 0, 0}, 2, 120 * time.Millisecond)
	for i in 1 ..= 4 {feed(&b, {1, 0, 0}, u32(i + 1), time.Duration(i) * 30 * time.Millisecond)}
	t.expect(test, length(a.gravity - b.gravity) < 1e-10)
	t.expect(test, abs(a.gravity.z - math.exp(-1.0)) < 1e-10)
	t.expect(test, !feed(&b, {0, 0, 1}, 7, time.Millisecond).updated)
	t.expect(
		test,
		!feed(&b, {transmute(f64)u64(0x7ff8000000000000), 0, 1}, 7, time.Second).updated,
	)
	t.expect(test, !feed(&b, {0, 0, 1}, 6, -time.Second).updated)
}
@(test)
custom_settings :: proc(test: ^t.T) {
	m: Motion
	cfg := DEFAULT
	cfg.smoothing = 0
	cfg.dead_zone = 0.2
	feed(&m, {0, 0, 1}, 1, 0, cfg)
	feed(&m, {0.1, 0, 1}, 2, time.Second, cfg)
	t.expect(test, steering(&m, cfg) == [2]f64{} && m.gravity.x == 0.1)
	feed(&m, {-4, 3, 0}, 3, 2 * time.Second, cfg)
	xy := steering(&m, cfg)
	t.expect(test, abs(xy.x - 0.8) < 1e-9 && abs(xy.y - 0.6) < 1e-9)
	reset(&m)
	t.expect(test, !calibrate(&m))
}
