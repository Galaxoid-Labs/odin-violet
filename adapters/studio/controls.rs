use super::*;
use fp::parts as p;
pub(super) fn as_tone(n: u32) -> p::Tone {
    match n {
        0 => p::Tone::Key,
        1 => p::Tone::Well,
        2 => p::Tone::Strong,
        3 => p::Tone::Accent,
        4 => p::Tone::Fault,
        _ => p::Tone::Quiet,
    }
}
pub(super) fn as_ring_mode(n: u32) -> fp::ring::Mode {
    match n {
        0 => fp::ring::Mode::Idle,
        1 => fp::ring::Mode::Listen,
        2 => fp::ring::Mode::Think,
        3 => fp::ring::Mode::Speak,
        4 => fp::ring::Mode::Build,
        5 => fp::ring::Mode::Load,
        _ => fp::ring::Mode::Hand,
    }
}

#[repr(C)]
pub struct Size {
    w: f32,
    h: f32,
}
#[repr(C)]
pub struct Palette {
    chassis: u32,
    recess: u32,
    key: u32,
    key_pressed: u32,
    key_well: u32,
    key_quiet: u32,
    key_field: u32,
    strong: u32,
    strong_pressed: u32,
    on_strong: u32,
    on_strong_2: u32,
    strong_well: u32,
    strong_line: u32,
    ink_1: u32,
    ink_2: u32,
    ink_3: u32,
    ink_4: u32,
    line: u32,
    line_strong: u32,
    scrim: u32,
    focus: u32,
    lamp_off: u32,
    accent: u32,
    on_accent: u32,
    accent_soft: u32,
    accent_pressed: u32,
    active: u32,
    on_active: u32,
    active_soft: u32,
    active_pressed: u32,
    level: u32,
    on_level: u32,
    level_soft: u32,
    caution: u32,
    on_caution: u32,
    fault: u32,
    on_fault: u32,
    fault_soft: u32,
    fault_pressed: u32,
    fault_level: u32,
    link: u32,
    on_link: u32,
    link_soft: u32,
    system: u32,
    on_system: u32,
    system_soft: u32,
}
pub(super) fn roles(boxed: bool) -> &'static fp::themes::Roles {
    if boxed {
        fp::b()
    } else {
        fp::g()
    }
}
pub(super) fn area(r: Bounds) -> violet::Rect {
    violet::Rect::new(r.x, r.y, r.x.saturating_add(r.w), r.y.saturating_add(r.h))
}
pub(super) unsafe fn optional(s: &Text) -> Option<&str> {
    let v = s.text();
    (!v.is_empty()).then_some(v)
}
pub(super) fn duration_ms(d: std::time::Duration) -> isize {
    d.as_millis() as isize
}
#[no_mangle]
pub unsafe extern "C" fn ovf_ground(c: *mut u32) {
    p::ground(&mut Canvas::from_raw(c, 720, 1600))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_back(c: *mut u32, pressed: bool) {
    p::back(&mut Canvas::from_raw(c, 720, 1600), pressed)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_back_moving(c: *mut u32, pressed: bool, travel: f32) {
    p::back_moving(&mut Canvas::from_raw(c, 720, 1600), pressed, travel)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_back_hit(x: f32, y: f32) -> bool {
    p::back_hit(x, y)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_square_key(c: *mut u32, x: f32, y: f32, name: Text, pressed: bool) {
    p::square_key(
        &mut Canvas::from_raw(c, 720, 1600),
        x,
        y,
        name.text(),
        pressed,
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovf_square_key_moving(
    c: *mut u32,
    x: f32,
    y: f32,
    name: Text,
    pressed: f32,
    travel: f32,
) {
    p::square_key_moving(
        &mut Canvas::from_raw(c, 720, 1600),
        x,
        y,
        name.text(),
        pressed,
        travel,
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovf_title_top(page_mode: bool) -> f32 {
    p::title_top(page_mode)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_page_top() -> f32 {
    p::page_top()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_title(c: *mut u32, text: Text, page_mode: bool) -> f32 {
    FONT.with(|font| {
        p::title(
            &mut Canvas::from_raw(c, 720, 1600),
            font,
            text.text(),
            page_mode,
        )
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_head_follows(page_mode: bool) -> f32 {
    p::head_follows(page_mode)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_head_foot(page_mode: bool, follows: f32) -> f32 {
    p::head_foot(page_mode, follows)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_head_search(
    c: *mut u32,
    name: Text,
    page_mode: bool,
    placeholder: Text,
    text: Text,
    caret: bool,
) -> f32 {
    FONT.with(|font| {
        p::head_search(
            &mut Canvas::from_raw(c, 720, 1600),
            font,
            name.text(),
            page_mode,
            placeholder.text(),
            text.text(),
            caret,
        )
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_window(
    c: *mut u32,
    x: f32,
    y: f32,
    w: f32,
    h: f32,
    scroll: f32,
) {
    p::scroll_window(&mut Canvas::from_raw(c, 720, 1600), x, y, w, h, scroll)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_round_window(c: *mut u32, x: f32, y: f32, w: f32, h: f32) {
    p::round_window(&mut Canvas::from_raw(c, 720, 1600), x, y, w, h)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_hairline(c: *mut u32, x: f32, y: f32, w: f32, boxed: bool) {
    p::hairline(&mut Canvas::from_raw(c, 720, 1600), x, y, w, roles(boxed))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_note(c: *mut u32, text: Text, x: f32, y: f32, w: f32) -> f32 {
    FONT.with(|font| {
        p::note(
            &mut Canvas::from_raw(c, 720, 1600),
            font,
            text.text(),
            x,
            y,
            w,
        )
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_note_height(text: Text, w: f32) -> f32 {
    FONT.with(|font| p::note_height(font, text.text(), w))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_group_label(c: *mut u32, text: Text, x: f32, y: f32, w: f32) -> f32 {
    FONT.with(|font| {
        p::group_label(
            &mut Canvas::from_raw(c, 720, 1600),
            font,
            text.text(),
            x,
            y,
            w,
        )
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_group_label_height(text: Text, w: f32) -> f32 {
    FONT.with(|font| p::group_label_height(font, text.text(), w))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_one_line(
    c: *mut u32,
    role: u32,
    text: Text,
    x: f32,
    top: f32,
    w: f32,
    ink: u32,
) -> f32 {
    FONT.with(|font| {
        p::one_line(
            &mut Canvas::from_raw(c, 720, 1600),
            font,
            style(role),
            text.text(),
            x,
            top,
            w,
            ink,
        )
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_one_line_end(
    c: *mut u32,
    role: u32,
    text: Text,
    right: f32,
    top: f32,
    w: f32,
    ink: u32,
) -> f32 {
    FONT.with(|font| {
        p::one_line_end(
            &mut Canvas::from_raw(c, 720, 1600),
            font,
            style(role),
            text.text(),
            right,
            top,
            w,
            ink,
        )
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_one_line_mid(
    c: *mut u32,
    role: u32,
    text: Text,
    left: f32,
    right: f32,
    top: f32,
    ink: u32,
) -> f32 {
    FONT.with(|font| {
        p::one_line_mid(
            &mut Canvas::from_raw(c, 720, 1600),
            font,
            style(role),
            text.text(),
            left,
            right,
            top,
            ink,
        )
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_clip(
    c: *mut u32,
    role: u32,
    text: Text,
    x: f32,
    top: f32,
    w: f32,
    ink: u32,
) {
    FONT.with(|font| {
        p::clip(
            &mut Canvas::from_raw(c, 720, 1600),
            font,
            style(role),
            text.text(),
            x,
            top,
            w,
            ink,
        )
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_switch_size() -> Size {
    {
        let (w, h) = p::switch_size();
        Size { w, h }
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_toggle(c: *mut u32, x: f32, y: f32, on: bool, boxed: bool) {
    p::switch(
        &mut Canvas::from_raw(c, 720, 1600),
        x,
        y,
        on as u8 as f32,
        0.,
        boxed,
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovf_toggle_moving(
    c: *mut u32,
    x: f32,
    y: f32,
    progress: f32,
    held: f32,
    boxed: bool,
) {
    p::switch(
        &mut Canvas::from_raw(c, 720, 1600),
        x,
        y,
        progress,
        held,
        boxed,
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovf_knob_stretch(held: f32, travel: f32) -> f32 {
    p::knob_stretch(held, travel)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_search_field(
    c: *mut u32,
    x: f32,
    y: f32,
    w: f32,
    placeholder: Text,
    text: Text,
    caret: bool,
) {
    FONT.with(|font| {
        p::search(
            &mut Canvas::from_raw(c, 720, 1600),
            font,
            x,
            y,
            w,
            placeholder.text(),
            text.text(),
            caret,
        )
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_search_clear_hit(x: f32, field_x: f32, w: f32) -> bool {
    p::search_clear_hit(x, field_x, w)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_segment_at(x: f32, left: f32, w: f32, count: usize) -> isize {
    if count == 0 || w <= 0. {
        -1
    } else {
        p::segment_at(x, left, w, count) as isize
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_well(boxed: bool) -> u32 {
    p::well(boxed)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_well_key() -> u32 {
    p::well_key()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_sunk() -> u32 {
    p::sunk()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_raised() -> u32 {
    p::raised()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_field_tone() -> u32 {
    p::field_tone()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_toned(rest: u32, pressed: u32, tone: f32) -> u32 {
    p::toned(rest, pressed, tone)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_grained() -> bool {
    p::grained()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_grain_live() -> bool {
    p::grain_live()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_grain_step() -> isize {
    p::grain_step() as isize
}
#[no_mangle]
pub unsafe extern "C" fn ovf_grain_wait_ms() -> isize {
    p::grain_wait().map_or(-1, duration_ms)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_accent_surface(c: *mut u32, frame: Bounds, radius: f32, step: usize) {
    p::accent_surface(
        &mut Canvas::from_raw(c, 720, 1600),
        area(frame),
        radius,
        step,
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovf_grain_surface(
    c: *mut u32,
    frame: Bounds,
    radius: f32,
    accent: u32,
    step: usize,
) {
    p::grain_surface(
        &mut Canvas::from_raw(c, 720, 1600),
        area(frame),
        radius,
        accent,
        step,
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovf_key_plate(c: *mut u32, frame: Bounds, tone: u32, pressed: f32) {
    p::key_plate(
        &mut Canvas::from_raw(c, 720, 1600),
        area(frame),
        as_tone(tone),
        pressed,
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovf_action_key(
    c: *mut u32,
    x: f32,
    y: f32,
    w: f32,
    h: f32,
    word: Text,
    glyph: Text,
    tone: u32,
    pressed: bool,
) {
    FONT.with(|font| {
        p::key(
            &mut Canvas::from_raw(c, 720, 1600),
            font,
            x,
            y,
            w,
            h,
            word.text(),
            optional(&glyph),
            as_tone(tone),
            pressed,
        )
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_action_key_moving(
    c: *mut u32,
    x: f32,
    y: f32,
    w: f32,
    h: f32,
    word: Text,
    glyph: Text,
    tone: u32,
    pressed: f32,
    travel: f32,
) {
    FONT.with(|font| {
        p::key_moving(
            &mut Canvas::from_raw(c, 720, 1600),
            font,
            x,
            y,
            w,
            h,
            word.text(),
            optional(&glyph),
            as_tone(tone),
            pressed,
            travel,
        )
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_large_key(
    c: *mut u32,
    x: f32,
    y: f32,
    w: f32,
    h: f32,
    word: Text,
    glyph: Text,
    tone: u32,
    pressed: bool,
) {
    FONT.with(|font| {
        p::large_key(
            &mut Canvas::from_raw(c, 720, 1600),
            font,
            (x, y, w, h),
            word.text(),
            glyph.text(),
            as_tone(tone),
            pressed,
        )
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_large_key_moving(
    c: *mut u32,
    x: f32,
    y: f32,
    w: f32,
    h: f32,
    word: Text,
    glyph: Text,
    tone: u32,
    pressed: f32,
    travel: f32,
) {
    FONT.with(|font| {
        p::large_key_moving(
            &mut Canvas::from_raw(c, 720, 1600),
            font,
            (x, y, w, h),
            word.text(),
            glyph.text(),
            as_tone(tone),
            pressed,
            travel,
        )
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_offer_height() -> f32 {
    p::offer_height()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_offer_frame(elapsed_ms: f64) -> isize {
    p::offer_frame(elapsed_ms) as isize
}
#[no_mangle]
pub unsafe extern "C" fn ovf_offer(
    c: *mut u32,
    x: f32,
    y: f32,
    w: f32,
    verb: Text,
    words: Text,
    frame: usize,
    in_tray: bool,
    pressed: bool,
) {
    FONT.with(|font| {
        p::offer(
            &mut Canvas::from_raw(c, 720, 1600),
            font,
            x,
            y,
            w,
            verb.text(),
            words.text(),
            frame,
            in_tray,
            pressed,
        )
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_offer_hit(x: f32, y: f32, bar_x: f32, bar_y: f32, w: f32) -> bool {
    p::offer_hit(x, y, bar_x, bar_y, w)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_lamp(c: *mut u32, cx: f32, cy: f32, side: f32, tone: u32) {
    p::lamp(&mut Canvas::from_raw(c, 720, 1600), cx, cy, side, tone)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_palette(boxed: bool) -> Palette {
    {
        palette_of(roles(boxed))
    }
}
pub(super) fn palette_of(r: &fp::themes::Roles) -> Palette {
    {
        Palette {
            chassis: r.chassis,
            recess: r.recess,
            key: r.key,
            key_pressed: r.key_pressed,
            key_well: r.key_well,
            key_quiet: r.key_quiet,
            key_field: r.key_field,
            strong: r.strong,
            strong_pressed: r.strong_pressed,
            on_strong: r.on_strong,
            on_strong_2: r.on_strong_2,
            strong_well: r.strong_well,
            strong_line: r.strong_line,
            ink_1: r.ink_1,
            ink_2: r.ink_2,
            ink_3: r.ink_3,
            ink_4: r.ink_4,
            line: r.line,
            line_strong: r.line_strong,
            scrim: r.scrim,
            focus: r.focus,
            lamp_off: r.lamp_off,
            accent: r.accent,
            on_accent: r.on_accent,
            accent_soft: r.accent_soft,
            accent_pressed: r.accent_pressed,
            active: r.active,
            on_active: r.on_active,
            active_soft: r.active_soft,
            active_pressed: r.active_pressed,
            level: r.level,
            on_level: r.on_level,
            level_soft: r.level_soft,
            caution: r.caution,
            on_caution: r.on_caution,
            fault: r.fault,
            on_fault: r.on_fault,
            fault_soft: r.fault_soft,
            fault_pressed: r.fault_pressed,
            fault_level: r.fault_level,
            link: r.link,
            on_link: r.on_link,
            link_soft: r.link_soft,
            system: r.system,
            on_system: r.on_system,
            system_soft: r.system_soft,
        }
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_refresh_look() -> bool {
    fp::look::refresh()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_snap(logical: f32) -> f32 {
    fp::snap(logical)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_px(logical: f32) -> i32 {
    fp::px(logical)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_plate(c: *mut u32, frame: Bounds, fill: u32) {
    fp::plate(&mut Canvas::from_raw(c, 720, 1600), area(frame), fill)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_panel(c: *mut u32, frame: Bounds, fill: u32) {
    fp::tile(&mut Canvas::from_raw(c, 720, 1600), area(frame), fill)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_inner(c: *mut u32, frame: Bounds, fill: u32) {
    fp::inner(&mut Canvas::from_raw(c, 720, 1600), area(frame), fill)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_home_indicator(c: *mut u32) {
    fp::home_indicator(&mut Canvas::from_raw(c, 720, 1600))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_numerals(
    c: *mut u32,
    value: Text,
    x: f32,
    y: f32,
    height: f32,
    color: u32,
) {
    fp::numerals(
        &mut Canvas::from_raw(c, 720, 1600),
        value.text(),
        x,
        y,
        height,
        color,
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovf_numerals_width(value: Text, height: f32) -> f32 {
    fp::numerals_width(value.text(), height)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_application_picture(
    c: *mut u32,
    name: Text,
    frame: usize,
    x: f32,
    y: f32,
    side: f32,
    color: u32,
) {
    fp::application_picture(
        &mut Canvas::from_raw(c, 720, 1600),
        name.text(),
        frame,
        x,
        y,
        side,
        color,
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovf_film_frame(name: Text, elapsed_ms: f64, running: bool) -> isize {
    fp::film_frame(name.text(), elapsed_ms, running) as isize
}
#[no_mangle]
pub unsafe extern "C" fn ovf_mark(
    c: *mut u32,
    name: Text,
    frame: usize,
    x: f32,
    y: f32,
    side: f32,
    color: u32,
) -> bool {
    fp::marks::draw(
        &mut Canvas::from_raw(c, 720, 1600),
        name.text(),
        frame,
        x,
        y,
        side,
        color,
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovf_mark_strokes(
    c: *mut u32,
    name: Text,
    frame: usize,
    x: f32,
    y: f32,
    side: f32,
    color: u32,
) -> bool {
    fp::marks::strokes(
        &mut Canvas::from_raw(c, 720, 1600),
        name.text(),
        frame,
        x,
        y,
        side,
        color,
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovf_ring(
    c: *mut u32,
    cx: f32,
    cy: f32,
    size: f32,
    mode: u32,
    seconds: f64,
    ink: u32,
) {
    fp::ring::draw(
        &mut Canvas::from_raw(c, 720, 1600),
        cx,
        cy,
        size,
        as_ring_mode(mode),
        seconds,
        ink,
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovf_ring_moving(mode: u32) -> bool {
    fp::ring::moving(as_ring_mode(mode))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_paper_slab(c: *mut u32, frame: Bounds, radius: f32, tone: u32) {
    violet::paper::slab(
        &mut Canvas::from_raw(c, 720, 1600),
        area(frame),
        radius,
        tone,
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovf_paper_well(c: *mut u32, frame: Bounds, radius: f32) {
    violet::paper::well(&mut Canvas::from_raw(c, 720, 1600), area(frame), radius)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_paper_switch(c: *mut u32, x: i32, y: i32, on: bool) {
    violet::paper::switch(&mut Canvas::from_raw(c, 720, 1600), x, y, on)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_paper_wallpaper(c: *mut u32) {
    {
        let cv = &mut Canvas::from_raw(c, 720, 1600);
        cv.px
            .copy_from_slice(&violet::paper::wallpaper(720, 1600).px)
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glass_height(scroll: f32) -> f32 {
    fp::soft::height(scroll)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glass_radius() -> f32 {
    fp::edge::glass_radius()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glass_frost(t: f32) -> f32 {
    fp::soft::frost(t)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_back_edge() -> f32 {
    fp::back::edge()
}
