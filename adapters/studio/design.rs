use super::controls::{palette_of, Palette};
use super::{fp, Canvas, Text};
use fp::{art, look, soft};
#[no_mangle]
pub unsafe extern "C" fn ovd_text(
    out: *mut u8,
    cap: usize,
    kind: u32,
    key: Text,
    index: usize,
) -> usize {
    let settings = &look::look().settings;
    let text = match kind {
        0 => {
            let k = key.text();
            if matches!(k, "theme" | "look" | "ground" | "box")
                || look::OPTIONS.iter().any(|(name, _)| *name == k)
            {
                settings.text(k)
            } else {
                String::new()
            }
        }
        7 => look::OPTIONS
            .get(index)
            .map_or(String::new(), |(k, _)| k.to_string()),
        8 => look::OPTIONS
            .iter()
            .find(|(k, _)| *k == key.text())
            .and_then(|(_, values)| values.get(index))
            .unwrap_or(&"")
            .to_string(),
        1 => look::Settings::looks()
            .nth(index)
            .unwrap_or_default()
            .into(),
        2 => settings
            .presets()
            .get(index)
            .map_or(String::new(), |p| p.name.clone()),
        3 => fp::picture_name(key.text()),
        4 => art::join_chosen(key.text()).into(),
        5 => art::figure(key.text()).unwrap_or_default().into(),
        _ => art::layer_figure(key.text()).unwrap_or_default().into(),
    };
    if !text.is_empty() && cap >= text.len() {
        std::ptr::copy_nonoverlapping(text.as_ptr(), out, text.len())
    }
    text.len()
}
#[repr(C)]
pub struct OptionPair {
    key: Text,
    value: Text,
}
#[no_mangle]
pub unsafe extern "C" fn ovd_palette(values: *const OptionPair, n: usize, part: u32) -> Palette {
    let custom;
    let l = if n > 0 {
        let pairs: Vec<_> = std::slice::from_raw_parts(values, n)
            .iter()
            .map(|p| (p.key.text(), p.value.text()))
            .collect();
        custom = look::Look::of(look::settings_from(&pairs));
        &custom
    } else {
        look::look()
    };
    palette_of(match part {
        1 => &l.boxes,
        2 => &l.opposite,
        3 => &l.opposite_part,
        _ => &l.ground,
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovd_poly(
    m: &mut violet::paper::Mask,
    p: *const [f32; 2],
    len: usize,
    cut: bool,
) {
    if len < 3 {
        return;
    }
    let points: Vec<_> = std::slice::from_raw_parts(p, len)
        .iter()
        .map(|v| (v[0], v[1]))
        .collect();
    let d = |x, y| violet::paper::sdf::polygon(x, y, &points);
    if cut {
        m.cut(d);
    } else {
        m.add(d);
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovd_shape(
    m: &mut violet::paper::Mask,
    ctx: *mut std::ffi::c_void,
    shape: extern "C" fn(*mut std::ffi::c_void, f32, f32) -> f32,
    cut: bool,
) {
    let d = |x, y| shape(ctx, x, y);
    if cut {
        m.cut(d);
    } else {
        m.add(d);
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovd_plain(data: *const u32, n: usize) -> bool {
    n == 0 || soft::plain(std::slice::from_raw_parts(data, n))
}
#[no_mangle]
pub unsafe extern "C" fn ovd_glass(
    g: &mut soft::Glass,
    src: *const u32,
    dst: *mut u32,
    w: usize,
    h: usize,
    scroll: f32,
    tint: u32,
) -> usize {
    let n = w * h;
    let copy = std::slice::from_raw_parts(src, n).to_vec();
    g.draw(
        &copy,
        std::slice::from_raw_parts_mut(dst, n),
        w,
        scroll,
        (tint != 0).then_some(tint),
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovd_art(
    data: *mut u32,
    name: Text,
    x: f32,
    y: f32,
    side: f32,
    width: f32,
    color: u32,
    app: bool,
) -> bool {
    let ops = if app {
        art::app_line(name.text())
    } else {
        art::line(name.text())
    };
    if ops.is_empty() {
        return false;
    }
    fp::drawing(
        &mut Canvas::from_raw(data, 720, 1600),
        ops,
        x,
        y,
        side,
        width,
        color,
    );
    true
}
#[no_mangle]
pub unsafe extern "C" fn ovd_picture(
    data: *mut u32,
    rows: &[u16; 16],
    frame: usize,
    x: f32,
    y: f32,
    side: f32,
    color: u32,
    small: bool,
) {
    let c = &mut Canvas::from_raw(data, 720, 1600);
    let animated = fp::own_frame(rows, frame);
    if small {
        fp::matrix(
            c,
            &fp::own_small(&animated),
            9,
            x,
            y,
            side,
            color,
            fp::Dots::system(),
        );
    } else {
        fp::matrix(
            c,
            &animated.map(u32::from),
            16,
            x,
            y,
            side,
            color,
            fp::Dots::system(),
        );
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovd_count(key: Text) -> usize {
    if key.text().is_empty() {
        return look::OPTIONS.len();
    }
    look::OPTIONS
        .iter()
        .find(|(k, _)| *k == key.text())
        .map_or(0, |(_, values)| values.len())
}
#[no_mangle]
pub extern "C" fn ovd_level(m: &mut fp::edge::Memory, level: f32) {
    m.level = level.clamp(0., 1.)
}
