use super::{fp, Canvas, Text};
use violet::keyboard::{Key, Keyboard, Page};
#[repr(C)]
pub struct KeyHit {
    kind: u32,
    character: u32,
}
#[no_mangle]
pub unsafe extern "C" fn ovx_hit(
    k: &Keyboard,
    x: i32,
    y: i32,
    text: Text,
    contextual: bool,
) -> KeyHit {
    let key = if contextual {
        k.key_for_text(x, y, text.text())
    } else {
        k.key_at(x, y)
    };
    let (kind, character) = match key {
        None => (0, 0),
        Some(Key::Char(c)) => (1, c as u32),
        Some(Key::Typed(c)) => (2, c as u32),
        Some(Key::Shift) => (3, 0),
        Some(Key::Back) => (4, 0),
        Some(Key::Space) => (5, 0),
        Some(Key::Go) => (6, 0),
        Some(Key::Page(p)) => (
            match p {
                Page::Letters => 7,
                Page::Numbers => 8,
                Page::Symbols => 9,
            },
            0,
        ),
    };
    KeyHit { kind, character }
}
#[repr(C)]
pub struct Tray {
    top: f32,
    up: f32,
    visible: bool,
    moving: bool,
}
#[no_mangle]
pub extern "C" fn ovx_tray(k: &mut Keyboard, action: u32, carry: f32) -> Tray {
    match action {
        1 => k.show(),
        2 => k.hide(),
        3 => k.stand(),
        4 => *k = std::mem::take(k).carrying(carry),
        _ => {}
    }
    Tray {
        top: k.top(),
        up: k.up(),
        visible: k.in_view(),
        moving: k.moving(),
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovx_presses(p: &fp::parts::Presses, out: *mut u64, n: usize) -> usize {
    let mut count = 0;
    p.each_moving(|id| {
        if count < n {
            out.add(count).write(id)
        }
        count += 1
    });
    count
}
#[repr(C)]
pub struct Sample {
    time: u64,
    x: f32,
    speed: f32,
}
#[no_mangle]
pub unsafe extern "C" fn ovx_history(t: &fp::spring::Tracker, out: *mut Sample, n: usize) -> usize {
    let mut count = 0;
    for (time, x, speed) in t.history() {
        if count < n {
            out.add(count).write(Sample { time, x, speed })
        }
        count += 1
    }
    count
}
#[no_mangle]
pub unsafe extern "C" fn ovx_mark(
    name: Text,
    fps: f64,
    count: usize,
    from: usize,
    turns: bool,
    elapsed: f64,
    fidget: bool,
    next: &mut f64,
) -> usize {
    if count == 0 || from >= count || fps <= 0.0 {
        *next = -1.;
        return 0;
    }
    let (i, at) = fp::marks::at(name.text(), fps, count, from, turns, elapsed, fidget);
    *next = at.unwrap_or(-1.);
    i
}
#[no_mangle]
pub unsafe extern "C" fn ovx_grid(
    data: *mut u32,
    rows: *const u32,
    n: usize,
    cols: usize,
    x: f32,
    y: f32,
    side: f32,
    color: u32,
    shape: Text,
    join: Text,
    alpha: f32,
    live: *const fp::Live,
) -> super::lists::Frame {
    let how = fp::Dots {
        shape: shape.text(),
        join: join.text(),
        alpha: alpha.clamp(0., 1.),
        live: live.as_ref(),
        ..fp::Dots::system()
    };
    fp::matrix(
        &mut Canvas::from_raw(data, 720, 1600),
        std::slice::from_raw_parts(rows, n),
        cols,
        x,
        y,
        side,
        color,
        how,
    )
    .into()
}
#[no_mangle]
pub unsafe extern "C" fn ovx_moves(
    c: *mut u32,
    ops: *const Op,
    n: usize,
    x: f32,
    y: f32,
    side: f32,
    width: f32,
    color: u32,
) {
    let mut paths = Vec::with_capacity(n);
    for op in std::slice::from_raw_parts(ops, n) {
        let Some(kind) = char::from_u32(op.kind) else {
            continue;
        };
        let count = match kind {
            'l' => 4,
            'p' | 'g' | 't' if op.len % 2 == 0 => 4,
            'c' | 'd' => 3,
            'w' | 'a' | 'r' | 'f' => 5,
            _ => continue,
        };
        if op.len < count {
            continue;
        }
        paths.push((kind, std::slice::from_raw_parts(op.data, op.len)));
    }
    fp::drawing(
        &mut Canvas::from_raw(c, 720, 1600),
        &paths,
        x,
        y,
        side,
        width,
        color,
    )
}
#[repr(C)]
pub struct Op {
    kind: u32,
    data: *const f32,
    len: usize,
}
