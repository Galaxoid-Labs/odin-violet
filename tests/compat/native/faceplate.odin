package main
import ui "../../../adapters/studio"
import v "../../../violet"
import fs "../../../violet/fs"
import "core:fmt"
import "core:strings"

faceplate_checks :: proc(c: v.Canvas) {
	ui.refresh_look()
	ui.key_down(.Strong, false)
	ui.ground(c)
	g, b := ui.palette(false), ui.palette(true)
	expect(
		"faceplate.palette",
		g.ink_1 != g.chassis &&
		b.key != b.ink_1 &&
		ui.haptic_rank("press") == 2 &&
		ui.px(5) == 10 &&
		ui.snap(4) == 4,
	)
	expect(
		"faceplate.contrast",
		ui.contrast(ui.INK, ui.GROUND) > 20 &&
		ui.luminance(ui.INK) == 0 &&
		ui.print_on(ui.INK, ui.GROUND, 4.5) == ui.GROUND,
	)
	ui.title(c, "Tools", false)
	ui.back(c, false)
	ui.back_moving(c, true, 0.5)
	ui.square_key(c, 270, 70, "plus", false)
	ui.square_key_moving(c, 270, 70, "plus", 1, 0.5)
	expect(
		"faceplate.header",
		ui.title_top(false) >= 0 &&
		ui.page_top() > 0 &&
		ui.head_foot(false, ui.head_follows(false)) > 0 &&
		!ui.back_hit(-100, -100),
	)
	ui.head_search(c, "Tools", true, "Search", "", false)
	ui.search_field(c, 12, 100, 336, "Find", "Violet", true)
	expect(
		"faceplate.search",
		ui.search_clear_hit(330, 12, 336) && !ui.search_clear_hit(16, 12, 336),
	)
	rows := [3]ui.Row {
		{label = "Tools", caption = "More", icon = "settings", trail = .Chevron},
		{label = "Sync", trail = .Switch, progress = 1},
		{
			label = "Daily",
			value = "5",
			small = true,
			trail = .Check,
			progress = 1,
			disabled = true,
		},
	}
	edges: [4]f32
	h := ui.list(c, 12, 160, 336, rows[:], 1, edges[:])
	expect(
		"faceplate.rows",
		abs(h - ui.list_height(rows[:], 336)) < 0.01 &&
		edges[0] == 160 &&
		edges[3] == 160 + h &&
		ui.list_row_at(edges[:], edges[1]) == 1 &&
		ui.list_row_at(edges[:], edges[3]) == -1,
	)
	expect(
		"faceplate.empty",
		ui.list(c, 12, 100, 300, nil) == 0 && ui.segment_at(0, 0, 20, 0) == -1,
	)
	ui.segmented(c, 12, 370, 336, {"One", "Two"}, 1)
	expect("faceplate.segments", ui.segment_at(260, 12, 336, 2) == 1)
	ui.toggle(c, 12, 455, true, false)
	ui.toggle_moving(c, 96, 455, 0.5, 1, true)
	size := ui.switch_size()
	expect("faceplate.switch", size.w > 0 && size.h > 0 && ui.knob_stretch(0, 1) >= 0)
	ui.level(c, 12, 510, 336, 0.5, "50", "%", "music")
	ui.lamp(c, 300, 530, 8, b.accent)
	ui.note(c, "Read this", 12, 595, 336)
	ui.group_label(c, "Section", 12, 645, 336)
	expect(
		"faceplate.measure",
		ui.note_height("Read this", 336) > 0 && ui.group_label_height("Section", 336) > 0,
	)
	buf: [512]byte
	s, n := ui.fit_text(buf[:], "Café", .Body, 336)
	expect("faceplate.fit", s == "Café" && n == 5)
	short, needed := ui.fit_text(buf[:1], "Café", .Body, 336)
	expect("faceplate.short_buffer", len(short) == 0 && needed == 5)
	lines, _ := ui.fit_text(buf[:], "one two three", .Body, 10, true)
	expect("faceplate.wrap", strings.contains(lines, "\n"))
	ui.one_line(c, .Body, "Text", 12, 660, 180, g.ink_1)
	ui.one_line_end(c, .Body, "End", 340, 660, 180, g.ink_1)
	ui.one_line_mid(c, .Body, "Mid", 12, 340, 660, g.ink_1)
	ui.clip(c, .Label, "Clip", 12, 710, 40, g.ink_1)
	frame, key := ui.notice_frames("Saved", "Changes applied", 80, "Undo")
	actual, button := ui.notice(c, "Saved", "Changes applied", 80, "Undo")
	expect(
		"faceplate.notice",
		frame == actual && key == button && key.w > 0 && ui.frame_rect(key).w > 0,
	)
	r := ui.rect(12, 300, 336, 64)
	ui.plate(c, r, b.key)
	ui.panel(c, r, b.key)
	ui.inner(c, r, b.key)
	ui.key_plate(c, r, .Key, 0)
	ui.action_key(c, 12, 300, 336, 64, "Go", "plus", .Strong, false)
	ui.action_key_moving(c, 12, 300, 336, 64, "Go", "", .Well, 1, 1)
	ui.large_key(c, 12, 390, 336, 82, "Go", "plus", .Key, false)
	ui.large_key_moving(c, 12, 390, 336, 82, "Go", "plus", .Accent, 1, 0.5)
	ui.hairline(c, 12, 490, 336, false)
	ui.round_window(c, 12, 300, 336, 64)
	ui.scroll_window(c, 12, 300, 336, 64, 1)
	expect(
		"faceplate.tones",
		ui.toned(b.key, b.key_pressed, 0) == b.key &&
		ui.raised() != 0 &&
		ui.well(false) != 0 &&
		ui.well_key() != 0 &&
		ui.sunk() != 0 &&
		ui.field_tone() != 0,
	)
	ui.grained()
	ui.grain_live()
	ui.grain_wait_ms()
	ui.accent_surface(c, r, 16, ui.grain_step())
	ui.grain_surface(c, r, 16, g.accent, 0)
	clock := ui.offer_clock_create()
	defer ui.offer_clock_destroy(clock)
	ui.offer_clock_track(clock, "Try it")
	ui.offer(c, 12, 500, 336, "Open", "Try it", ui.offer_clock_frame(clock), false, false)
	ui.offer_clock_next_ms(clock)
	ui.offer_clock_changed(clock)
	ui.offer_clock_playing(clock)
	expect(
		"faceplate.offer",
		ui.offer_height() > 0 && ui.offer_frame(0) >= 0 && !ui.offer_hit(-30, -30, 12, 500, 336),
	)
	ui.numerals(c, "123", 16, 60, 36, g.ink_1)
	ui.application_picture(
		c,
		"settings",
		ui.film_frame("settings", 0, false),
		200,
		65,
		36,
		g.ink_1,
	)
	ui.mark(c, "plus", 0, 12, 40, 24, g.ink_1)
	ui.mark_strokes(c, "plus", 0, 56, 40, 24, g.ink_1)
	dots := [3]u32{2, 7, 2}
	area := ui.dot_matrix(c, dots[:], 3, 20, 140, 24, g.ink_1)
	expect(
		"faceplate.matrix",
		area == ui.matrix_place(dots[:], 3, 20, 140, 24) &&
		area.w > 0 &&
		ui.numerals_width("123", 36) > 0,
	)
	tree := ui.Tree {
		app      = "sdkcpui",
		elements = {{id = "save", role = "button", label = "Save", bounds = r}},
	}
	json, length := ui.tree_json(buf[:], tree)
	path_buffer: [80]byte
	tree_file, _ := ui.tree_path("sdkcpui", path_buffer[:])
	expect(
		"faceplate.semantics",
		tree_file == "/tmp/.ui-tree-sdkcpui.json" &&
		len(json) == length &&
		strings.contains(json, "Save"),
	)
	err := ui.publish_tree(tree)
	fmt.println("ODCOMPAT INFO ui.publish_tree", err)
	expect("faceplate.publish", err == 0)
	path :: "sdkcpui.tree-check"
	if fs.write_file(path, transmute([]byte)json) == .NONE {
		data, read_err := fs.read_file(path)
		defer delete(data)
		removed := fs.remove(path)
		expect(
			"faceplate.private_snapshot",
			read_err == .NONE && string(data) == json && removed == .NONE,
		)
	} else {expect("faceplate.private_snapshot", false)}
	ui.home_indicator(c)
	motion_checks(c)
	paper_checks(c)
}
motion_checks :: proc(c: v.Canvas) {
	ui.haptic(.Tick)
	fade := ui.fading_create()
	defer ui.fading_destroy(fade)
	ui.fading_see(fade, 2)
	full := ui.fading_tone(fade, 2)
	ui.fading_see(fade, -1)
	ui.fading_moving(fade)
	ui.fading_clear(fade)
	tones := ui.key_tones(.Strong, 0)
	expect(
		"faceplate.fade",
		full == 1 && ui.released(0) > 0 && tones.has_fill && tones.ink != tones.fill,
	)
	ui.label_end(c, .Body, "End", 300, 230, ui.INK)
	ui.label_mid(c, .Label, "Mid", 10, 320, 255, ui.INK)
	ui.dot_figure(c, "plus", 180, 165, 2, ui.INK)
	live := ui.live_create()
	defer ui.live_destroy(live)
	ui.live_push(live, 0.6, 0.016)
	frame := ui.film_frame_with("music", 0, true, ui.home_rest_ms())
	ui.picture(c, "music", frame, 130, 310, 48, .Grid, .Centre, ui.INK, live)
	expect("faceplate.live", ui.live_active(live) && ui.caption_style().size > 0)
	ui.live_stop(live)
	bounce := ui.bounce(0, 0, 0.01)
	ui.crossing(1, -250, 0.1)
	ui.glide_tau(30, 50, 0.1)
	expect(
		"faceplate.bounce",
		ui.bounced(bounce.offset, bounce.speed) &&
		ui.scroll_stamp(123) == 123 &&
		ui.bezier(0, 0, 1, 1, 1) > 0.99,
	)
	s := ui.scroll_create(320, 640, true)
	defer ui.scroll_destroy(s)
	ui.scroll_set(s, 100)
	ui.scroll_resize(s, 300, 600)
	expect(
		"faceplate.scroll",
		ui.scroll_offset(s) == 100 && ui.scroll_shown(s) == 100 && ui.scroll_at(s) == 100,
	)
	ui.scroll_down(s, 200, 10000)
	ui.scroll_sample(s, 185, 20000)
	ui.scroll_moved(s, 130, 30000)
	ui.scroll_up(s, 40000)
	ui.scroll_step(s)
	ui.scroll_moving(s)
	ui.scroll_edge(s)
	ui.scroll_past_start(s)
	ui.scroll_grab(s, 120, 100, 50000)
	expect("faceplate.grab", ui.scroll_tracking(s))
	ui.scroll_cancel(s)
	sw := ui.swipe_create()
	defer ui.swipe_destroy(sw)
	ui.swipe_begin(sw, 1, ui.rect(12, 130, 336, 65), 500, 300, 10000)
	ui.swipe_follow(sw, 460, 300, 25000)
	ui.swipe_release(sw, 460, 300, 40000)
	ui.swipe_advance(sw)
	ui.swipe_draw(sw, c)
	ui.swipe_close(sw)
	ui.swipe_clear(sw)
	expect(
		"faceplate.swipe",
		!ui.swipe_engaged(sw) && !ui.swipe_animating(sw) && ui.swipe_committed(sw) == -1,
	)
	held := ui.held_create()
	defer ui.held_destroy(held)
	ui.held_down(held, 4, false)
	ui.held_step(held)
	ui.held_shown(held)
	lift := ui.held_lift(held)
	ui.held_wait_ms(held)
	ui.held_due(held, true)
	ui.held_cancel(held)
	expect("faceplate.held", lift.id == 4 && !ui.held_pending(held))
	presses := ui.presses_create()
	defer ui.presses_destroy(presses)
	ui.presses_travel(presses, 1, true)
	ui.presses_tone(presses, 1, true)
	ui.presses_let_go(presses)
	ui.presses_clear(presses)
	expect("faceplate.press", !ui.presses_moving(presses))
	drop := ui.dropping_create(1000)
	defer ui.dropping_destroy(drop)
	ui.dropping_step(drop, false)
	ui.dropping_top(drop)
	ui.dropping_due_ms(drop)
	ui.dropping_moving(drop)
	expect("faceplate.dropping", !ui.dropping_gone(drop))
	ui.dropping_leave(drop)
	m := ui.motion_create(0)
	defer ui.motion_destroy(m)
	ui.motion_set(m, 0)
	ui.motion_to(m, 1, 0)
	ui.motion_aim(m, 1)
	ui.motion_step(m, 0.016, 0.4, 0.9, 0.001)
	expect(
		"faceplate.motion",
		ui.motion_value(m) > 0 &&
		ui.motion_velocity(m) > 0 &&
		ui.motion_moving(m) &&
		ui.motion_target(m) == 1,
	)
	ui.motion_advance(m, 0.4, 0.9, 0.001)
	gl := ui.glide_create(0)
	defer ui.glide_destroy(gl)
	ui.glide_to(gl, 1, true, 0)
	ui.glide_advance(gl)
	ui.glide_release(gl, 0, false, 0)
	ui.glide_speed(gl)
	ui.glide_set(gl, 0)
	expect("faceplate.glide", !ui.glide_moving(gl) && ui.glide_velocity(gl) == 0)
	tr := ui.tracker_create()
	defer ui.tracker_destroy(tr)
	ui.tracker_start(tr, 1000, 1, 2)
	ui.tracker_add(tr, 12000, 20, 2)
	ui.tracker_velocity(tr)
	ui.tracker_slowest(tr)
	ui.tracker_back_release(tr, 0.5, 360)
	expect("faceplate.tracker", ui.tracker_last(tr) == 12000 && ui.back_edge() > 0)
	ui.tracker_clear(tr)
	expect(
		"faceplate.curves",
		ui.ease(1) > 0.99 &&
		ui.rubberband(0, 300) == 0 &&
		ui.smoothstep(0, 1, 1) == 1 &&
		ui.project(0, 0.99) == 0,
	)
	ui.ring(c, 70, 100, 48, .Listen, 1, ui.INK)
	o := ui.orb_create(.Orb)
	defer ui.orb_destroy(o)
	ui.orb_push(o, 0.8)
	ui.orb_advance(o, 0.016)
	ui.orb_draw(o, c, 120, 100, 60, 60, ui.INK)
	ui.orb_lively(o)
	t := ui.tape_create(240, 60)
	defer ui.tape_destroy(t)
	ui.tape_start(t)
	ui.tape_push(t, 0.5, 0.2)
	ui.tape_step(t, 0.016)
	ui.tape_draw(t, c, 10, 200, ui.INK, ui.GOAL)
	ui.tape_lively(t)
	voice := ui.voice_create()
	defer ui.voice_destroy(voice)
	ui.voice_push(voice, 0.5)
	ui.voice_advance(voice, 0.016)
	ui.voice_draw(voice, c, 80, 240, ui.INK, false, false)
	ui.voice_wave(voice, c, 80, 300, 200, ui.INK, false)
	ui.voice_bars(voice, c, 80, 340, ui.INK, false)
	ui.voice_lively(voice)
	ui.voice_clear(voice)
	edge := ui.edge_create(360)
	defer ui.edge_destroy(edge)
	ui.edge_start(edge)
	ui.edge_push(edge, 0.3, 0.5)
	ui.edge_step(edge, 0.016)
	ui.edge_draw(edge, c, 400, ui.GOAL, ui.INK)
	ui.edge_shown(edge)
	expect("faceplate.voice", ui.edge_count(edge) > 0 && ui.ring_moving(.Listen))
	glass := ui.glass_create()
	defer ui.glass_destroy(glass)
	ui.glass_radius()
	ui.glass_frost(0.5)
	ui.window_amount(12)
	expect("faceplate.glass", ui.glass_height(10) > 0 && ui.glass_draw(glass, c, 10, 0) > 0)
}
paper_checks :: proc(c: v.Canvas) {
	ui.paper_wallpaper(c)
	r := v.Rect{100, 200, 120, 120}
	ui.paper_slab(c, r, 24, ui.TILE)
	ui.paper_well(c, r, 24)
	ui.paper_switch(c, 150, 260, true)
	ui.gradient(c, r, ui.TILE, ui.INK)
	ui.round_rect(c, r, 24, ui.INK, 0.5)
	ui.triangle(c, 100, 200, 130, 260, 160, 200, ui.INK)
	ui.line(c, 100, 200, 200, 300, 3, ui.INK)
	ui.arc(c, 160, 260, 40, 3, 0, 1, ui.GOAL)
	ui.circle(c, 160, 260, 20, ui.PROBLEM)
	expect("paper.canvas", c.pixels[260 * 720 + 160] == ui.PROBLEM)
	mask := ui.mask_create(96, 96)
	defer ui.mask_destroy(mask)
	ui.mask_circle(mask, 48, 48, 38, false)
	ui.mask_box(mask, 48, 48, 20, 20, 6, true)
	ui.mask_ellipse(mask, 48, 48, 14, 10, 0, false)
	ui.mask_segment(mask, 12, 18, 64, 72, 5, false)
	ui.mask_text(mask, "A", 20, 48, 16, true, true)
	sprite := ui.mask_emboss(mask, ui.GOAL, 4)
	defer ui.sprite_destroy(sprite)
	before := c.pixels[448 * 720 + 178]
	ui.sprite_draw(sprite, c, 100, 400, false)
	expect("paper.emboss", c.pixels[448 * 720 + 178] != before)
	icon := ui.mask_icon(.Settings, "")
	defer ui.mask_destroy(icon)
}
