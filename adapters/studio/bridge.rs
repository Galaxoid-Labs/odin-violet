//! Private C ABI. Borrow Odin's buffers only for the duration of each call.
// Keyboard handles are opaque. Rust-layout records never cross the ABI.
mod keyboard;
mod detail;
mod tokens;
mod design;
mod system;
mod compositor;
mod navigation;
mod effects;
mod semantics;
mod paper;
mod immediate;
mod lists;
mod motion;
mod controls;
use violet::{
    faceplate::{self as fp, studio as s, Typography},
    Canvas,
};
thread_local! { static FONT: Typography = Typography::load(); }

#[repr(C)]
pub struct Text {
    data: *const u8,
    len: usize,
}
impl Text {
    unsafe fn text(&self) -> &str {
        if self.len == 0 {
            return "";
        }
        std::str::from_utf8(std::slice::from_raw_parts(self.data, self.len)).unwrap_or("")
    }
}
#[repr(C)]
pub struct Bounds {
    x: i32,
    y: i32,
    w: i32,
    h: i32,
}
#[repr(C)]
pub struct Pair {
    head: f32,
    foot: f32,
}
#[repr(C)]
pub struct Style {
    size: f32,
    line: f32,
    tracking_em: f32,
    weight: u16,
    mono: bool,
    uppercase: bool,
}

fn style(role: u32) -> fp::Style {
    let t = fp::t();
    match role {
        0 => t.display,
        1 => t.readout_xl,
        2 => t.readout_lg,
        3 => t.readout_md,
        4 => t.readout_sm,
        5 => t.title,
        6 => t.heading,
        7 => t.body,
        8 => t.label,
        9 => t.caption,
        10 => t.micro,
        11 => t.fine,
        12 => t.data,
        13 => t.data_lg,
        14 => t.stamp,
        _ => s::text_style(),
    }
}

// Fail the build if the upstream design tokens drift.
const _: () = {
    assert!(s::GROUND == 0xFFFFFFFF);
    assert!(s::TILE == 0xFFF0F0F0);
    assert!(s::PRESSED == 0xFFE8E8E8);
    assert!(s::CHOSEN == 0xFFE0E0E0);
    assert!(s::FIELD == 0xFFE8E8E8);
    assert!(s::INK == 0xFF000000);
    assert!(s::SOFT == 0x8F000000);
    assert!(s::FAINT == 0x70000000);
    assert!(s::TILE_INK == 0xFF5C5C5C);
    assert!(s::KEY == 0xFF000000);
    assert!(s::KEY_PRESSED == 0xFF262626);
    assert!(s::ON_KEY == 0xFFFFFFFF);
    assert!(s::PROBLEM == 0xFFB04A3C);
    assert!(s::GOAL == 0xFF3D7A4E);
    assert!(s::ROW_RADIUS == 23.0);
    assert!(s::KEY_RADIUS == 19.0);
    assert!(s::EDGE == 8.0);
    assert!(s::IN == 32.0);
    assert!(s::ROW_H == 86.0);
    assert!(s::KEY_H == 63.0);
    assert!(s::FOOT_SIDE == 12.0);
    assert!(s::FOOT_BOTTOM == 12.0);
    assert!(s::PLACES_H == 56.0);
    assert!(s::FIELD_H == 52.0);
    assert!(s::NAME_TOP == 48.0);
    assert!(s::FOOT_EDGE == 28.0);
    assert!(s::HEAD_EDGE == 52.0);
};

#[no_mangle]
pub unsafe extern "C" fn ovs_on() -> bool {
    s::on()
}

#[no_mangle]
pub unsafe extern "C" fn ovs_gap() -> f32 {
    s::gap()
}

#[no_mangle]
pub unsafe extern "C" fn ovs_rect(x: f32, y: f32, w: f32, h: f32) -> Bounds {
    let r = s::rect(x, y, w, h);
    Bounds {
        x: r.x0,
        y: r.y0,
        w: r.x1 - r.x0,
        h: r.y1 - r.y0,
    }
}

#[no_mangle]
pub unsafe extern "C" fn ovs_page(data: *mut u32) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    s::page(cv)
}

#[no_mangle]
pub unsafe extern "C" fn ovs_tile(data: *mut u32, x: f32, y: f32, w: f32, h: f32, fill: u32) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    s::tile(cv, x, y, w, h, fill)
}

#[no_mangle]
pub unsafe extern "C" fn ovs_name(data: *mut u32, text: Text, top: f32) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    let text = text.text();
    FONT.with(|font| s::name(cv, font, text, top))
}

#[no_mangle]
pub unsafe extern "C" fn ovs_words(data: *mut u32, text: Text, x: f32, top: f32, w: f32, ink: u32) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    let text = text.text();
    FONT.with(|font| s::words(cv, font, text, x, top, w, ink))
}

#[no_mangle]
pub unsafe extern "C" fn ovs_words_centred(
    data: *mut u32,
    text: Text,
    cx: f32,
    top: f32,
    ink: u32,
) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    let text = text.text();
    FONT.with(|font| s::words_centred(cv, font, text, cx, top, ink))
}

#[no_mangle]
pub unsafe extern "C" fn ovs_figure(data: *mut u32, value: Text, unit: Text, top: f32) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    let value = value.text();
    let unit = unit.text();
    FONT.with(|font| s::figure(cv, font, value, unit, top))
}

#[no_mangle]
pub unsafe extern "C" fn ovs_group(data: *mut u32, text: Text, top: f32, see_all: bool) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    let text = text.text();
    FONT.with(|font| s::group(cv, font, text, see_all, top))
}

#[no_mangle]
pub unsafe extern "C" fn ovs_row(
    data: *mut u32,
    y: f32,
    first: Text,
    second: Text,
    h: f32,
    second_ink: u32,
    trail: f32,
    pressed: f32,
) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    let first = first.text();
    let second = second.text();
    FONT.with(|font| s::row(cv, font, y, h, first, second, second_ink, trail, pressed))
}

#[no_mangle]
pub unsafe extern "C" fn ovs_key(
    data: *mut u32,
    x: f32,
    y: f32,
    w: f32,
    word: Text,
    h: f32,
    dark: bool,
    pressed: f32,
    glyph: Text,
    mark: f32,
) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    let word = word.text();
    let glyph = glyph.text();
    FONT.with(|font| {
        s::key(
            cv,
            font,
            x,
            y,
            w,
            h,
            word,
            dark,
            pressed,
            if glyph.is_empty() { 0. } else { mark },
            |canvas, x, y, size, ink| fp::icon(canvas, glyph, x, y, size, ink),
        )
    })
}

#[no_mangle]
pub unsafe extern "C" fn ovs_places(
    data: *mut u32,
    y: f32,
    names: *const Text,
    n: usize,
    chosen: usize,
    at: f32,
) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    let names = std::slice::from_raw_parts(names, n);
    FONT.with(|font| {
        let labels: Vec<_> = names.iter().map(|v| v.text()).collect();
        s::places(
            cv,
            font,
            y,
            &labels,
            if at < 0. { chosen as f32 } else { at },
            chosen,
        )
    })
}

#[no_mangle]
pub unsafe extern "C" fn ovs_place_at(tx: f32, count: usize) -> usize {
    s::place_at(tx, count)
}

#[no_mangle]
pub unsafe extern "C" fn ovs_search(
    data: *mut u32,
    x: f32,
    y: f32,
    w: f32,
    placeholder: Text,
    text: Text,
) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    let placeholder = placeholder.text();
    let text = text.text();
    FONT.with(|font| s::search(cv, font, x, y, w, placeholder, text))
}

#[no_mangle]
pub unsafe extern "C" fn ovs_foot_edge(data: *mut u32, top: f32, k: f32) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    s::foot_edge(cv, top, k)
}

#[no_mangle]
pub unsafe extern "C" fn ovs_foot_edge_between(data: *mut u32, from_y: f32, to_y: f32, k: f32) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    s::foot_edge_between(cv, from_y, to_y, k)
}

#[no_mangle]
pub unsafe extern "C" fn ovs_head_edge(data: *mut u32, top: f32, height: f32, k: f32) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    s::head_edge(cv, top, height, k)
}

#[no_mangle]
pub unsafe extern "C" fn ovs_head_edge_at(data: *mut u32, reach: f32, k: f32) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    s::head_edge_at(cv, reach, k)
}

#[no_mangle]
pub unsafe extern "C" fn ovs_edges(offset: f32, maximum: f32) -> Pair {
    let (head, foot) = s::edges(offset, maximum);
    Pair { head, foot }
}

#[no_mangle]
pub unsafe extern "C" fn ovs_edge_share(curve: *const [f32; 2], n: usize, u: f32) -> f32 {
    let curve = std::slice::from_raw_parts(curve, n);
    let points: Vec<_> = curve.iter().map(|p| (p[0], p[1])).collect();
    s::edge_share(&points, u)
}

#[no_mangle]
pub unsafe extern "C" fn ovs_fade_above(data: *mut u32, y: f32, h: f32) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    s::fade_above(cv, y, h)
}

#[no_mangle]
pub unsafe extern "C" fn ovs_check(data: *mut u32, cx: f32, cy: f32) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    s::check(cv, cx, cy)
}

#[no_mangle]
pub unsafe extern "C" fn ovs_round_key(data: *mut u32, x: f32, y: f32, pressed: f32) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    s::round_key(cv, x, y, pressed)
}

#[no_mangle]
pub unsafe extern "C" fn ovs_round_key_over(
    data: *mut u32,
    x: f32,
    y: f32,
    pressed: f32,
    over: f32,
) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    s::round_key_over(cv, x, y, pressed, over)
}

#[no_mangle]
pub unsafe extern "C" fn ovs_pressed_fill(rest: u32, pressed: u32, tone: f32) -> u32 {
    s::pressed_fill(rest, pressed, tone)
}

#[no_mangle]
pub unsafe extern "C" fn ovs_picture_ink() -> u32 {
    s::picture_ink()
}

#[no_mangle]
pub unsafe extern "C" fn ovs_at(value: f32) -> f32 {
    s::at(value)
}

#[no_mangle]
pub unsafe extern "C" fn ovs_slider(
    data: *mut u32,
    x: f32,
    y: f32,
    w: f32,
    share: f32,
    value: Text,
    glyph: Text,
    held: f32,
    stretch: f32,
) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    let value = value.text();
    let glyph = glyph.text();
    FONT.with(|font| {
        s::slider(
            cv,
            font,
            x,
            y,
            w,
            share,
            value,
            if glyph.is_empty() { None } else { Some(glyph) },
            held,
            stretch,
        )
    })
}

#[no_mangle]
pub unsafe extern "C" fn ovs_slider_stretch(over: f32) -> f32 {
    s::slider_stretch(over)
}

#[no_mangle]
pub unsafe extern "C" fn ovs_icon(
    data: *mut u32,
    glyph: Text,
    x: f32,
    y: f32,
    side: f32,
    ink: u32,
) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    let glyph = glyph.text();
    fp::icon(cv, glyph, x, y, side, ink)
}

#[no_mangle]
pub unsafe extern "C" fn ovs_width(text: Text, role: u32) -> f32 {
    let text = text.text();
    FONT.with(|font| font.width(style(role), text))
}

#[no_mangle]
pub unsafe extern "C" fn ovs_label(
    data: *mut u32,
    text: Text,
    x: f32,
    top: f32,
    role: u32,
    ink: u32,
) {
    let cv = &mut Canvas::from_raw(data, 720, 1600);
    let text = text.text();
    FONT.with(|font| {
        font.label(cv, style(role), text, x, top, ink);
    })
}

#[no_mangle]
pub unsafe extern "C" fn ovs_text_style(role: u32) -> Style {
    let st = style(role);
    Style {
        size: st.size,
        line: st.line,
        tracking_em: st.tracking_em,
        weight: st.weight,
        mono: st.mono,
        uppercase: st.uppercase,
    }
}

// Measure visible ink independently of the display, app clip, theme contrast
// and previously drawn pixels. Use the same face and baseline as ovs_label.
#[no_mangle]
pub unsafe extern "C" fn ovs_ink_bounds(text: Text, role: u32) -> Bounds {
    let empty = Bounds { x: 0, y: 0, w: 0, h: 0 };
    let text = text.text();
    if text.is_empty() || text.len() > 4096 || text.contains(['\n', '\r']) {
        return empty;
    }
    FONT.with(|font| {
        let st = style(role);
        let advance = font.width(st, text);
        if !(0.0..=360.0).contains(&advance) {
            return empty;
        }
        // Pad for bearings, accents and descenders. Use integral point origins.
        let pad = st.size.ceil() as usize + 4;
        let w = 2 * (advance.ceil() as usize + 2 * pad);
        let h = 2 * (st.line.ceil() as usize + 2 * pad);
        let mut cv = Canvas::new(w, h);
        font.label(&mut cv, st, text, pad as f32, pad as f32, 0xffffffff);
        let (mut x0, mut y0, mut x1, mut y1) = (w, h, 0, 0);
        for (y, row) in cv.px.chunks_exact(w).enumerate() {
            if let Some(left) = row.iter().position(|c| c & 255 > 32) {
                x0 = x0.min(left);
                x1 = x1.max(row.iter().rposition(|c| c & 255 > 32).unwrap() + 1);
                y0 = y0.min(y);
                y1 = y + 1;
            }
        }
        if y1 == 0 { return empty; }
        Bounds {
            x: x0 as i32 - (2 * pad) as i32,
            y: y0 as i32 - (2 * pad) as i32,
            w: (x1 - x0) as i32,
            h: (y1 - y0) as i32,
        }
    })
}
