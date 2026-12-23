package studio
import anim "../../violet/animation"
import "core:time"

Motion_Preset :: enum {
	Enter,
	Exit,
	Press,
	Release,
	Reorder,
	Pulse,
}
motion_clip :: proc(effect: Motion_Preset, reduced := false) -> anim.Clip {
	if reduced {return {duration = 0}}
	ms :: time.Millisecond
	switch effect {
	case .Enter:
		return {duration = 240 * ms, curve = .Cubic_Out}
	case .Exit:
		return {duration = 180 * ms, curve = .Quadratic_In}
	case .Press:
		return {duration = 90 * ms, curve = .Quadratic_Out}
	case .Release:
		return {duration = 180 * ms, curve = .Cubic_Out}
	case .Reorder:
		return {duration = 250 * ms, curve = .Cubic_In_Out}
	case .Pulse:
		return {duration = 480 * ms, curve = .Sine_In_Out, repeat = 1, ping_pong = true}
	}
	return {}
}
animate_frame :: proc(
	from, to: Frame,
	elapsed: time.Duration,
	effect: Motion_Preset = .Reorder,
	reduced := false,
) -> (
	frame: Frame,
	done: bool,
) {
	t := anim.sample(motion_clip(effect, reduced), elapsed)
	f := t.value
	return {
			from.x + (to.x - from.x) * f,
			from.y + (to.y - from.y) * f,
			from.w + (to.w - from.w) * f,
			from.h + (to.h - from.h) * f,
		},
		t.done
}
