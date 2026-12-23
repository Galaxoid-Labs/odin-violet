use super::*;

use super::controls::area;
use violet::paper::{icons, sdf, Mask, Sprite};
thread_local! {static FONTS:violet::Fonts=violet::Fonts::load();}
fn shape(m: &mut Mask, cut: bool, d: impl Fn(f32, f32) -> f32) {
    if cut {
        m.cut(d);
    } else {
        m.add(d);
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_mask_create(width: usize, height: usize) -> *mut Mask {
    Box::into_raw(Box::new(Mask::new(width, height)))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_mask_destroy(mask: *mut Mask) {
    drop(Box::from_raw(mask))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_mask_icon(icon: u32, title: Text) -> *mut Mask {
    Box::into_raw(Box::new(match icon {
        0 => icons::ladybird(),
        1 => icons::agent(),
        2 => icons::music(),
        3 => icons::settings(),
        4 => FONTS.with(|f| icons::bitchat(f)),
        _ => FONTS.with(|f| icons::initial(f, title.text())),
    }))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_mask_circle(
    mask: *mut Mask,
    cx: f32,
    cy: f32,
    radius: f32,
    cut: bool,
) {
    shape(&mut *mask, cut, |x, y| sdf::circle(x, y, cx, cy, radius))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_mask_box(
    mask: *mut Mask,
    cx: f32,
    cy: f32,
    half_w: f32,
    half_h: f32,
    radius: f32,
    cut: bool,
) {
    shape(&mut *mask, cut, |x, y| {
        sdf::rbox(x, y, cx, cy, half_w, half_h, radius)
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_mask_segment(
    mask: *mut Mask,
    x0: f32,
    y0: f32,
    x1: f32,
    y1: f32,
    width: f32,
    cut: bool,
) {
    shape(&mut *mask, cut, |x, y| {
        sdf::segment(x, y, (x0, y0), (x1, y1), width)
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_mask_ellipse(
    mask: *mut Mask,
    cx: f32,
    cy: f32,
    rx: f32,
    ry: f32,
    angle: f32,
    cut: bool,
) {
    shape(&mut *mask, cut, |x, y| {
        sdf::ellipse(x, y, cx, cy, rx, ry, angle)
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_mask_text(
    mask: *mut Mask,
    text: Text,
    x: i32,
    y: i32,
    size: f32,
    bold: bool,
    cut: bool,
) {
    FONTS.with(|f| {
        let face = if bold { f.bold(size) } else { f.regular(size) };
        (&mut *mask).text(&face, text.text(), x, y, cut);
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_mask_emboss(mask: *mut Mask, tone: u32, depth: f32) -> *mut Sprite {
    Box::into_raw(Box::new((&mut *mask).emboss(tone, depth)))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_sprite_destroy(sprite: *mut Sprite) {
    drop(Box::from_raw(sprite))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_sprite_draw(
    sprite: *mut Sprite,
    c: *mut u32,
    x: i32,
    y: i32,
    centered: bool,
) {
    if centered {
        (&mut *sprite).draw_centered(&mut Canvas::from_raw(c, 720, 1600), x, y)
    } else {
        (&mut *sprite).draw(&mut Canvas::from_raw(c, 720, 1600), x, y)
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_gradient(c: *mut u32, frame: Bounds, top: u32, bottom: u32) {
    (&mut Canvas::from_raw(c, 720, 1600)).gradient(area(frame), top, bottom)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_round_rect(
    c: *mut u32,
    frame: Bounds,
    radius: f32,
    color: u32,
    alpha: f32,
) {
    (&mut Canvas::from_raw(c, 720, 1600)).round_rect_alpha(area(frame), radius, color, alpha)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_circle(c: *mut u32, cx: f32, cy: f32, radius: f32, color: u32) {
    (&mut Canvas::from_raw(c, 720, 1600)).circle(cx, cy, radius, color)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_arc(
    c: *mut u32,
    cx: f32,
    cy: f32,
    radius: f32,
    width: f32,
    start: f32,
    end: f32,
    color: u32,
) {
    (&mut Canvas::from_raw(c, 720, 1600)).arc(cx, cy, radius, width, start, end, color)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_line(
    c: *mut u32,
    x0: f32,
    y0: f32,
    x1: f32,
    y1: f32,
    width: f32,
    color: u32,
) {
    (&mut Canvas::from_raw(c, 720, 1600)).line(x0, y0, x1, y1, width, color)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_triangle(
    c: *mut u32,
    x0: f32,
    y0: f32,
    x1: f32,
    y1: f32,
    x2: f32,
    y2: f32,
    color: u32,
) {
    (&mut Canvas::from_raw(c, 720, 1600)).triangle([[x0, y0], [x1, y1], [x2, y2]], color)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_luminance(color: u32) -> f64 {
    fp::colours::luminance(color)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_contrast(a: u32, b: u32) -> f64 {
    fp::colours::contrast(a, b)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_print_on(bg: u32, wish: u32, need: f64) -> u32 {
    fp::colours::print_on(bg, wish, need)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_window_amount(scroll: f32) -> f32 {
    fp::window::amount(scroll)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_key_down(tone: u32, square: bool) {
    fp::feel::key_down(super::controls::as_tone(tone), square)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_haptic_rank(kind: Text) -> u8 {
    fp::feel::rank(kind.text())
}
