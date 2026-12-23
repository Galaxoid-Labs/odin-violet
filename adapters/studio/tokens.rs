use super::*;
use fp::parts as p;
#[repr(C)]
pub struct SpringSettings {
    response: f32,
    damping: f32,
    stiffness: f32,
    friction: f32,
}
#[no_mangle]
pub unsafe extern "C" fn ovf_module_size(width: f32, columns: f32) -> f32 {
    fp::tokens::module(width, columns)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_press_scale(side: f32) -> f32 {
    fp::tokens::press_scale(side)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_spring_preset(preset: u32) -> SpringSettings {
    {
        use fp::tokens::spring::*;
        let s = match preset {
            0 => PRESS,
            1 => SNAP,
            2 => MOVE,
            3 => SHEET,
            4 => PUSH,
            5 => THROW,
            _ => SETTLE,
        };
        SpringSettings {
            response: s.response,
            damping: s.damping_ratio,
            stiffness: s.stiffness,
            friction: s.damping,
        }
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_keyboard_foot(up: f32) -> f32 {
    violet::keyboard::foot(up)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_keyboard_key_height(unit: f32, up: f32) -> f32 {
    violet::keyboard::key_height(unit, up)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_notches_create(share: f32) -> *mut fp::feel::Notches {
    {
        let mut n = Box::new(fp::feel::Notches::default());
        n.start(share);
        Box::into_raw(n)
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_notches_destroy(state: *mut fp::feel::Notches) {
    drop(Box::from_raw(state))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_notches_start(state: *mut fp::feel::Notches, share: f32) {
    (&mut *state).start(share)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_notches_moved(state: *mut fp::feel::Notches, share: f32) -> u32 {
    match (&mut *state).moved(share) {
        Some("tick") => 1,
        Some("commit") => 2,
        _ => 0,
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_feedback_passes(ms: f32, rank: u8, last: u8) -> bool {
    fp::feel::passes(ms, rank, (last != 0).then_some(last))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_edge_rows_create(
    width: f32,
    radius: f32,
    rows: u32,
) -> *mut fp::edge::Edge {
    {
        use fp::edge::Rows;
        Box::into_raw(Box::new(fp::edge::Edge::with_rows(
            width,
            radius,
            match rows {
                1 => Rows::TWO,
                2 => Rows::RAMP,
                _ => Rows::chosen(),
            },
        )))
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_edge_row_count(state: *mut fp::edge::Edge) -> isize {
    (&mut *state).rows().rows as isize
}
#[no_mangle]
pub unsafe extern "C" fn ovf_orb_chosen() -> isize {
    fp::orb::Form::chosen().map_or(-1, |form| form as isize)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_marks_on(theme: Text) -> bool {
    fp::marks::on(theme.text())
}
#[no_mangle]
pub unsafe extern "C" fn ovf_mark_pixels(name: Text, side: f32) -> bool {
    fp::marks::pixels::has(name.text(), side)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_mark_scaled(
    c: *mut u32,
    name: Text,
    frame: usize,
    x: f32,
    y: f32,
    side: f32,
    from: u16,
    color: u32,
) -> bool {
    fp::marks::pixels::draw_scaled(
        &mut Canvas::from_raw(c, 720, 1600),
        name.text(),
        frame,
        x,
        y,
        side,
        from,
        color,
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovf_art_pixel_small(name: Text, out: *mut [u32; 17]) -> bool {
    if let Some(rows) = fp::art::pixel_small(name.text()) {
        *out = *rows;
        true
    } else {
        false
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_art_pixel_frame(
    name: Text,
    frame: usize,
    out: *mut [u32; 31],
) -> bool {
    if let Some(row) = fp::art::pixel_film(name.text()).and_then(|f| f.get(frame)) {
        *out = *row;
        true
    } else {
        false
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_art_small_frame(name: Text, frame: usize, out: *mut [u16; 9]) -> bool {
    if let Some(row) = fp::art::small_film(name.text()).and_then(|(_, f)| f.get(frame)) {
        *out = *row;
        true
    } else {
        false
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_art_numeral(character: i32, out: *mut [u16; 7]) -> isize {
    if let Some((width, row)) = char::from_u32(character as u32).and_then(fp::art::numeral) {
        *out = *row;
        width as isize
    } else {
        -1
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_ramp_dark(ramp: *const [u32; 13], step: usize) -> bool {
    fp::colours::Ramp::of(&*ramp).is_dark(step)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_ramp_beside(
    ramp: *const [u32; 13],
    step: usize,
    distance: i32,
    guard: f64,
    both: bool,
) -> isize {
    fp::colours::Ramp::of(&*ramp)
        .beside(step, distance.clamp(-12, 12), guard, both)
        .map_or(-1, |i| i as isize)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_ramp_inks(ramp: *const [u32; 13], step: usize, out: *mut [u32; 4]) {
    {
        let r = fp::colours::Ramp::of(&*ramp);
        *out = r.inks(step, &[step], &[]).map(|i| r.colour(i))
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_offer_bounds(x: f32, y: f32) -> Bounds {
    {
        let r = p::offer_film(x, y);
        Bounds {
            x: r.x0,
            y: r.y0,
            w: r.x1 - r.x0,
            h: r.y1 - r.y0,
        }
    }
}

#[no_mangle]
pub extern "C" fn ovf_band_distance(x: f32, d: f32) -> f32 {
    fp::tokens::rubber_band(x, d)
}
#[no_mangle]
pub extern "C" fn ovf_on_phone() -> bool {
    fp::look::on_phone()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_fine_grid(rows: *const u32, n: usize, cols: usize, out: *mut u32) {
    let grid = fp::fine_grid(std::slice::from_raw_parts(rows, n), cols);
    std::ptr::copy_nonoverlapping(grid.as_ptr(), out, grid.len());
}
#[no_mangle]
pub unsafe extern "C" fn ovf_tree_path(app: Text, out: *mut u8, n: usize) -> usize {
    let path = fp::semantics::path_for(app.text());
    if n >= path.len() {
        std::ptr::copy_nonoverlapping(path.as_ptr(), out, path.len());
    }
    path.len()
}
