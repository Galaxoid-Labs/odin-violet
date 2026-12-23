package main
import ui "../../adapters/studio"
import v "../../violet"
import "core:fmt"
import "core:os"

main :: proc() {
	rounds := 0
	ui.run_ui("Practice", view, &rounds)
}
view :: proc(frame: ui.UI, state: rawptr) {
	rounds := cast(^int)state
	buf: [32]byte
	ui.card_stat(frame, "Rounds", fmt.bprintf(buf[:], "%d / 5", rounds^))
	ui.canvas(frame, 140, progress, state)
	ui.status(frame, rounds^ == 5 ? "Practice complete" : "Five rounds today")
	ui.spacer(frame, 12)
	switch ui.button_row(frame, {{"Undo", false}, {"Next", true}}) {
	case 0:
		rounds^ = max(0, rounds^ - 1)
	case 1:
		rounds^ = min(5, rounds^ + 1)
	}
	if ui.button(frame, "Reset") {rounds^ = 0}
	if ui.primary_button(frame, "Done") {os.exit(0)}
}
progress :: proc(c: v.Canvas, r: v.Rect, state: rawptr) {
	n := (cast(^int)state)^
	w := (r.w - 60) / 5
	for i in 0 ..< 5 {
		ui.paper_slab(
			c,
			{r.x + 14 + i * (w + 8), r.y + 24, w, 92},
			16,
			i < n ? 0xff35785c : 0xffcccac6,
		)
	}
}
