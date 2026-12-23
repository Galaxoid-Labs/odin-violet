use super::*;
use fp::parts as p;
fn hold(h: u32) -> fp::Hold {
    match h {
        1 => fp::Hold::Start,
        2 => fp::Hold::Centre,
        3 => fp::Hold::End,
        _ => fp::Hold::Grid,
    }
}
#[repr(C)]
pub struct KeyTones {
    fill: u32,
    ink: u32,
    has_fill: bool,
}
#[repr(C)]
pub struct Bounce {
    offset: f32,
    speed: f32,
}
#[no_mangle]
pub unsafe extern "C" fn ovf_fading_create() -> *mut p::Fading<isize> {
    Box::into_raw(Box::new(p::Fading::default()))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_fading_destroy(state: *mut p::Fading<isize>) {
    drop(Box::from_raw(state))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_fading_see(state: *mut p::Fading<isize>, id: isize) {
    (&mut *state).see((id >= 0).then_some(id))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_fading_tone(state: *mut p::Fading<isize>, id: isize) -> f32 {
    (&mut *state).tone(id)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_fading_moving(state: *mut p::Fading<isize>) -> bool {
    (&mut *state).moving()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_fading_clear(state: *mut p::Fading<isize>) {
    (&mut *state).clear()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_released(elapsed_ms: u64) -> f32 {
    p::released(std::time::Duration::from_millis(elapsed_ms))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_key_tones(tone: u32, pressed: f32) -> KeyTones {
    {
        let (fill, ink) = p::key_tones(super::controls::as_tone(tone), pressed);
        KeyTones {
            fill: fill.unwrap_or_default(),
            ink,
            has_fill: fill.is_some(),
        }
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_caption_style() -> Style {
    {
        let st = p::caption_style();
        Style {
            size: st.size,
            line: st.line,
            tracking_em: st.tracking_em,
            weight: st.weight,
            mono: st.mono,
            uppercase: st.uppercase,
        }
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_label_end(
    c: *mut u32,
    role: u32,
    value: Text,
    right: f32,
    top: f32,
    color: u32,
) {
    FONT.with(|font| {
        font.label_end(
            &mut Canvas::from_raw(c, 720, 1600),
            style(role),
            value.text(),
            right,
            top,
            color,
        )
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_label_mid(
    c: *mut u32,
    role: u32,
    value: Text,
    left: f32,
    right: f32,
    top: f32,
    color: u32,
) {
    FONT.with(|font| {
        font.label_mid(
            &mut Canvas::from_raw(c, 720, 1600),
            style(role),
            value.text(),
            left,
            right,
            top,
            color,
        )
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_dot_figure(
    c: *mut u32,
    name: Text,
    cx: f32,
    cy: f32,
    pitch: f32,
    color: u32,
) {
    fp::figure(
        &mut Canvas::from_raw(c, 720, 1600),
        name.text(),
        cx,
        cy,
        pitch,
        color,
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovf_live_create() -> *mut fp::Live {
    Box::into_raw(Box::new(fp::Live::default()))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_live_destroy(state: *mut fp::Live) {
    drop(Box::from_raw(state))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_live_push(state: *mut fp::Live, level: f32, dt: f32) {
    (&mut *state).push(level, dt)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_live_stop(state: *mut fp::Live) {
    (&mut *state).stop()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_live_active(state: *mut fp::Live) -> bool {
    (&mut *state).active()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_picture(
    c: *mut u32,
    name: Text,
    frame: usize,
    x: f32,
    y: f32,
    side: f32,
    horizontal: u32,
    vertical: u32,
    color: u32,
    live: *const fp::Live,
) {
    fp::picture(
        &mut Canvas::from_raw(c, 720, 1600),
        name.text(),
        frame,
        x,
        y,
        side,
        (hold(horizontal), hold(vertical)),
        color,
        live.as_ref(),
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovf_film_frame_with(
    name: Text,
    elapsed_ms: f64,
    running: bool,
    rest_ms: f64,
) -> isize {
    fp::film_frame_with(name.text(), elapsed_ms, running, rest_ms) as isize
}
#[no_mangle]
pub unsafe extern "C" fn ovf_home_rest_ms() -> f64 {
    fp::home_rest_ms()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_stamp(time_us: u64) -> u64 {
    fp::scroll::stamp(time_us, std::time::Instant::now())
}
#[no_mangle]
pub unsafe extern "C" fn ovf_bounce(offset: f32, speed: f32, seconds: f32) -> Bounce {
    {
        let (offset, speed) = fp::scroll::bounce(offset, speed, seconds);
        Bounce { offset, speed }
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_bounced(offset: f32, speed: f32) -> bool {
    fp::scroll::bounced(offset, speed)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_crossing(offset: f32, speed: f32, seconds: f32) -> f32 {
    fp::scroll::crossing(offset, speed, seconds)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_bezier(x1: f32, y1: f32, x2: f32, y2: f32, t: f32) -> f32 {
    fp::spring::bezier([x1, y1, x2, y2], t)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glide_tau(distance: f32, speed: f32, tau: f32) -> f32 {
    fp::spring::glide_tau(distance, speed, tau)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_haptic(signal: u32) -> bool {
    fp::feel::haptic(match signal {
        0 => "tick",
        1 => "press",
        2 => "commit",
        3 => "success",
        4 => "warning",
        _ => "error",
    })
}
