//! One session per process. The Violet compositor owns the screen and input threads.
use super::{controls::area, Bounds, Canvas};
use std::{
    sync::{
        atomic::{AtomicBool, Ordering},
        Arc,
    },
    time::Duration,
};
use violet::{Compositor, Events, Screen};
pub struct Session {
    comp: Arc<Compositor>,
    events: Events,
    views: usize,
}
static STARTED: AtomicBool = AtomicBool::new(false);
#[no_mangle]
pub unsafe extern "C" fn ovc_start(out: &mut *mut Session) -> i32 {
    if STARTED.swap(true, Ordering::SeqCst) {
        return 16;
    }
    match Screen::open().and_then(Compositor::start) {
        Ok((comp, events)) => {
            *out = Box::into_raw(Box::new(Session {
                comp,
                events,
                views: 0,
            }));
            0
        }
        Err(e) => {
            STARTED.store(false, Ordering::SeqCst);
            e.raw_os_error().unwrap_or(5)
        }
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovc_stop(s: *mut Session) {
    drop(Box::from_raw(s))
}
#[repr(C)]
pub struct Input {
    time: u64,
    kind: u16,
    code: u16,
    x: i32,
    y: i32,
    value: i32,
}
#[no_mangle]
pub extern "C" fn ovc_next(s: &Session, out: &mut Input, ms: i32) -> i32 {
    use std::sync::mpsc::RecvTimeoutError::*;
    let event = if ms < 0 {
        s.events.recv().map_err(|_| Disconnected)
    } else {
        s.events.recv_timeout(Duration::from_millis(ms as u64))
    };
    match event {
        Ok(e) => {
            *out = Input {
                time: e.t_us,
                kind: e.kind,
                code: e.code,
                x: e.x,
                y: e.y,
                value: e.value,
            };
            1
        }
        Err(Timeout) => 0,
        Err(Disconnected) => -1,
    }
}
#[no_mangle]
pub extern "C" fn ovc_view(s: &mut Session, id: isize, r: Bounds) -> isize {
    if r.x < 0 || r.y < 0 || r.w < 1 || r.h < 1 || r.x > 720 - r.w || r.y > 1600 - r.h {
        return -1;
    }
    if id < 0 {
        if s.views >= 65535 {
            return -1;
        }
        s.views += 1;
        s.comp.add_view(area(r)) as isize
    } else if (id as usize) < s.views {
        s.comp.set_viewport(id as usize, area(r));
        id
    } else {
        -1
    }
}
#[no_mangle]
pub extern "C" fn ovc_scroll(s: &Session, id: usize, write: bool, y: i32) -> i32 {
    if id >= s.views {
        return -1;
    }
    if write {
        s.comp.set_scroll(id, y)
    }
    s.comp.scroll(id)
}
fn shade(c: &mut Canvas, r: violet::Rect) {
    for i in 0..24.min(r.height()) {
        let a = (24 - i) as u8 * 3;
        c.blend_span8(r.y0 + i, r.x0, r.x1, 0xff000000, a);
        c.blend_span8(r.y1 - i - 1, r.x0, r.x1, 0xff000000, a);
    }
}
#[no_mangle]
pub extern "C" fn ovc_style(s: &Session, id: usize, color: u32, edge: bool) -> bool {
    if id >= s.views {
        return false;
    }
    s.comp.set_indicator(id, (color != 0).then_some(color));
    s.comp.set_edge(id, if edge { Some(shade) } else { None });
    true
}
#[repr(C)]
pub struct Layer {
    canvas: *mut Canvas,
    px: *mut u32,
    w: usize,
    h: usize,
}
fn expose(mut c: Canvas, out: &mut Layer) {
    *out = Layer {
        px: c.px.as_mut_ptr(),
        w: c.w,
        h: c.h,
        canvas: Box::into_raw(Box::new(c)),
    }
}
#[no_mangle]
pub extern "C" fn ovc_new(out: &mut Layer, w: usize, h: usize) -> bool {
    if w == 0 || w > 720 || h == 0 || h > 16384 {
        return false;
    }
    expose(Canvas::new(w, h), out);
    true
}
#[no_mangle]
pub unsafe extern "C" fn ovc_free(layer: &mut Layer) {
    if !layer.canvas.is_null() {
        drop(Box::from_raw(layer.canvas));
        *layer = std::mem::zeroed()
    }
}
#[no_mangle]
pub extern "C" fn ovc_take(s: &Session, id: usize, out: &mut Layer) -> bool {
    if id >= s.views {
        return false;
    }
    if let Some(c) = s.comp.take_layer(id) {
        expose(c, out);
        true
    } else {
        false
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovc_set(
    s: &Session,
    id: usize,
    layer: &mut Layer,
    origin: i32,
    max: i32,
) -> bool {
    if id >= s.views
        || layer.canvas.is_null()
        || origin < 0
        || max < 0
        || max > 1000000
        || origin > max
    {
        return false;
    }
    s.comp
        .set_layer(id, *Box::from_raw(layer.canvas), origin, max);
    *layer = std::mem::zeroed();
    true
}
#[no_mangle]
pub unsafe extern "C" fn ovc_chrome(s: &Session, pixels: *const u32, r: Bounds) {
    let src = std::slice::from_raw_parts(pixels, 720 * 1600);
    let rect = area(r).intersect(violet::Rect::new(0, 0, 720, 1600));
    if rect.is_empty() {
        return;
    }
    s.comp.chrome(|c| {
        for y in rect.y0..rect.y1 {
            let range = (y * 720 + rect.x0) as usize..(y * 720 + rect.x1) as usize;
            c.px[range.clone()].copy_from_slice(&src[range]);
        }
        rect
    })
}
