package haptics
import v ".."
import "core:time"
Kind :: v.Haptic
play :: v.haptic
Step :: struct {
	kind:  Kind,
	delay: time.Duration,
}
Pattern :: enum {
	Select,
	Confirm,
	Reject,
	Impact,
	Countdown,
}
pattern :: proc(p: Pattern) -> []Step {

	switch p {
	case .Select:
		return select_steps[:]
	case .Confirm:
		return confirm_steps[:]
	case .Reject:
		return reject_steps[:]
	case .Impact:
		return impact_steps[:]
	case .Countdown:
		return countdown_steps[:]
	}
	return nil
}
@(private)
select_steps := [?]Step{{.Tick, 0}}
@(private)
confirm_steps := [?]Step{{.Press, 0}, {.Success, 90 * time.Millisecond}}
@(private)
reject_steps := [?]Step{{.Warning, 0}, {.Error, 130 * time.Millisecond}}
@(private)
impact_steps := [?]Step{{.Commit, 0}, {.Tick, 70 * time.Millisecond}}
@(private)
countdown_steps := [?]Step {
	{.Tick, 0},
	{.Tick, time.Second},
	{.Tick, time.Second},
	{.Commit, time.Second},
}
Player :: struct {
	steps: []Step,
	index: int,
	due:   time.Duration,
}
start :: proc(p: ^Player, steps: []Step, now: time.Duration) {
	p^ = {
		steps = steps,
	}
	if len(steps) > 0 {p.due = now + max(0, steps[0].delay)}
}
cancel :: proc(p: ^Player) {p^ = {}}
advance :: proc(
	p: ^Player,
	now: time.Duration,
) -> (
	kind: Kind,
	ready: bool,
	delay: time.Duration,
) {
	if p.index >= len(p.steps) {return .Tick, false, -1}
	if now < p.due {return .Tick, false, p.due - now}
	kind = p.steps[p.index].kind; p.index += 1
	if p.index >= len(p.steps) {return kind, true, -1}
	delay = max(0, p.steps[p.index].delay); p.due = now + delay
	return kind, true, delay
}
tick :: proc(p: ^Player, now: time.Duration) -> (time.Duration, v.Error) {
	k, ready, delay := advance(p, now)
	if ready {return delay, play(k)}
	return delay, .NONE
}
