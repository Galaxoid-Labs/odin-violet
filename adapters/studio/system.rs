use super::*;

use super::controls::as_ring_mode;
use fp::look;
use violet::paper::sdf;
fn result(r: std::io::Result<()>) -> i32 {
    r.err().map_or(0, |e| e.raw_os_error().unwrap_or(5))
}
#[repr(C)]
pub struct Metrics {
    key: f32,
    row: f32,
    control: f32,
    key_radius: f32,
    tile_radius: f32,
    plate_radius: f32,
    inner_radius: f32,
    dark: bool,
    studio: bool,
    dressed: bool,
}
#[repr(C)]
#[derive(Default)]
pub struct Film {
    fps: f64,
    count: usize,
    from: usize,
    turns: bool,
}
#[no_mangle]
pub unsafe extern "C" fn ovf_ring_create(
    points: usize,
    mode: u32,
    seconds: f64,
) -> *mut fp::ring::Ring {
    Box::into_raw(Box::new(fp::ring::Ring::settled(
        points,
        as_ring_mode(mode),
        seconds,
    )))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_ring_destroy(state: *mut fp::ring::Ring) {
    drop(Box::from_raw(state))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_ring_points(state: *mut fp::ring::Ring) -> isize {
    (&mut *state).points() as isize
}
#[no_mangle]
pub unsafe extern "C" fn ovf_ring_mode(state: *mut fp::ring::Ring) -> u32 {
    (&mut *state).mode() as u32
}
#[no_mangle]
pub unsafe extern "C" fn ovf_ring_set(state: *mut fp::ring::Ring, mode: u32) {
    (&mut *state).set(as_ring_mode(mode))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_ring_push(state: *mut fp::ring::Ring, level: f32) {
    (&mut *state).push(level)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_ring_rest(state: *mut fp::ring::Ring) {
    (&mut *state).rest()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_ring_step(state: *mut fp::ring::Ring, dt: f32) {
    (&mut *state).step(dt)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_ring_advance(state: *mut fp::ring::Ring, seconds: f64) {
    (&mut *state).advance_to(seconds)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_ring_lively(state: *mut fp::ring::Ring) -> bool {
    (&mut *state).lively()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_ring_draw(
    state: *mut fp::ring::Ring,
    c: *mut u32,
    cx: f32,
    cy: f32,
    size: f32,
    ink: u32,
    alpha: f32,
    grain: f32,
    fine: f32,
) {
    (&mut *state).draw_with(
        &mut Canvas::from_raw(c, 720, 1600),
        cx,
        cy,
        size,
        ink,
        alpha,
        grain,
        fine,
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glass_rows(scroll: f32) -> isize {
    fp::soft::rows_at(scroll) as isize
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glass_max_rows() -> isize {
    fp::soft::rows() as isize
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glass_grown(scroll: f32) -> f32 {
    fp::soft::grown(scroll)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glass_radius_at(distance: f32) -> f32 {
    fp::soft::radius_at(distance)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glass_row_radius(y: f32, height: f32) -> f32 {
    fp::soft::row_radius(y, height)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glass_share(radius: f32) -> f32 {
    fp::soft::share(radius)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glass_level_radius(level: usize) -> f32 {
    fp::soft::level_radius(level)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_edge_with_radius(width: f32, radius: f32) -> *mut fp::edge::Edge {
    Box::into_raw(Box::new(fp::edge::Edge::with(width, radius)))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_edge_smooth(x: f32) -> f32 {
    fp::edge::smooth(x)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_edge_memory_create(up: f32, down: f32) -> *mut fp::edge::Memory {
    Box::into_raw(Box::new(fp::edge::Memory::new(up, down)))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_edge_memory_destroy(state: *mut fp::edge::Memory) {
    drop(Box::from_raw(state))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_edge_memory_step(state: *mut fp::edge::Memory, dt: f32) {
    (&mut *state).step(dt)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_edge_memory_ago(state: *mut fp::edge::Memory, seconds: f32) -> f32 {
    (&mut *state).ago(seconds)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_edge_memory_now(state: *mut fp::edge::Memory) -> f32 {
    (&mut *state).now()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_edge_memory_clear(state: *mut fp::edge::Memory) {
    (&mut *state).clear()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_look_metrics() -> Metrics {
    {
        let l = look::look();
        Metrics {
            key: l.key,
            row: l.row,
            control: l.control_lg,
            key_radius: l.corner.key,
            tile_radius: l.corner.tile,
            plate_radius: l.corner.plate,
            inner_radius: l.corner.inner,
            dark: l.dark,
            studio: l.settings.studio(),
            dressed: l.settings.dressed(),
        }
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_look_spacing(key: Text) -> f32 {
    if !look::OPTIONS.iter().any(|(k, _)| *k == key.text()) {
        return 0.;
    }
    look::look().settings.spacing(key.text())
}
#[no_mangle]
pub unsafe extern "C" fn ovf_look_matches(key: Text, value: Text) -> bool {
    if !look::OPTIONS.iter().any(|(k, _)| *k == key.text()) {
        return false;
    }
    look::look().settings.is(key.text(), value.text())
}
#[no_mangle]
pub unsafe extern "C" fn ovf_look_count() -> isize {
    look::Settings::looks().count() as isize
}
#[no_mangle]
pub unsafe extern "C" fn ovf_preset_count() -> isize {
    look::look().settings.presets().len() as isize
}
#[no_mangle]
pub unsafe extern "C" fn ovf_set_look(key: Text, value: Text) {
    look::set(key.text(), value.text())
}
#[no_mangle]
pub unsafe extern "C" fn ovf_apply_preset(index: usize) -> bool {
    if let Some(p) = look::look().settings.presets().get(index) {
        look::use_preset(p);
        true
    } else {
        false
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_save_preset() -> bool {
    look::save_preset()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_drop_preset(name: Text) {
    look::drop_preset(name.text())
}
#[no_mangle]
pub unsafe extern "C" fn ovf_own_icon(id: Text, rows: *mut [u16; 16]) -> bool {
    if let Some(icon) = look::look().own_icon(id.text()) {
        *rows = *icon;
        true
    } else {
        false
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_set_own_icon(id: Text, rows: *mut [u16; 16]) -> bool {
    valid_app(id.text()) && look::set_own_icon(id.text(), rows.as_ref().copied())
}
#[no_mangle]
pub unsafe extern "C" fn ovf_icon_frame(rows: *mut [u16; 16], step: usize, out: *mut [u16; 16]) {
    *out = fp::own_frame(&*rows, step)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_icon_small(rows: *mut [u16; 16], out: *mut [u32; 9]) {
    *out = fp::own_small(&*rows)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_art_symbol(name: Text, out: *mut [u16; 9]) -> bool {
    if let Some(rows) = fp::art::symbol(name.text()) {
        *out = *rows;
        true
    } else {
        false
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_art_small(name: Text, out: *mut [u16; 9]) -> bool {
    if let Some(rows) = fp::art::small(name.text()) {
        *out = *rows;
        true
    } else {
        false
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_art_frame(name: Text, frame: usize, out: *mut [u16; 16]) -> bool {
    if let Some((_, rows)) = fp::art::film(name.text()) {
        if let Some(row) = rows.get(frame) {
            *out = *row;
            return true;
        }
    }
    false
}
#[no_mangle]
pub unsafe extern "C" fn ovf_mark_info(name: Text) -> Film {
    if let Some((fps, count, from, turns)) = fp::marks::film(name.text()) {
        Film {
            fps,
            count,
            from,
            turns,
        }
    } else {
        Film::default()
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_mark_next_ms(
    name: Text,
    elapsed_ms: f64,
    running: bool,
    rest_ms: f64,
) -> f64 {
    fp::mark_next(name.text(), elapsed_ms, running, rest_ms)
        .flatten()
        .unwrap_or(-1.)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_request_open(name: Text) -> i32 {
    result(fp::request_open(name.text()))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_write_agent_draft(request: Text) -> i32 {
    result(fp::write_agent_draft(request.text()))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_ask_agent(request: Text) -> i32 {
    result(fp::ask_agent(request.text()))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_write_agent_send(request: Text) -> i32 {
    result(fp::write_agent_send(request.text()))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_send_to_agent(request: Text) -> i32 {
    result(fp::send_to_agent(request.text()))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_tell_sound(app: Text, level: f32) {
    if !valid_app(app.text()) {
        return;
    }
    fp::tell_sound(app.text(), (level >= 0.).then_some(level))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_sound_of(app: Text) -> f32 {
    fp::sound_of(app.text()).unwrap_or(-1.)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_mask_outline(
    mask: *mut violet::paper::Mask,
    x: f32,
    y: f32,
    radius: f32,
    width: f32,
    cut: bool,
) {
    {
        let d = |a, b| sdf::outline(sdf::circle(a, b, x, y, radius), width);
        if cut {
            (&mut *mask).cut(d);
        } else {
            (&mut *mask).add(d);
        }
    }
}

fn valid_app(id: &str) -> bool {
    !id.is_empty()
        && id.len() <= 64
        && id
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'-' | b'_' | b'.'))
}
