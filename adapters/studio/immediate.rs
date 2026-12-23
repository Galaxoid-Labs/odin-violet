use super::*;
use violet::ui::{App, Ui};
type Ptr = *mut std::ffi::c_void;
#[no_mangle]
pub unsafe extern "C" fn ovu_run(title: Text, data: Ptr, tick: u64, view: extern "C" fn(Ptr, Ptr)) {
    App::run_with_tick(title.text(), (), (tick > 0).then_some(tick), |ui, _| {
        view(data, ui as *mut Ui as Ptr)
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovu_card(ui: &mut Ui, label: Text, value: Text) {
    ui.card_stat(label.text(), value.text())
}
#[no_mangle]
pub unsafe extern "C" fn ovu_status(ui: &mut Ui, text: Text) {
    ui.status(text.text())
}
#[no_mangle]
pub unsafe extern "C" fn ovu_spacer(ui: &mut Ui, h: i32) {
    ui.spacer(h)
}
#[no_mangle]
pub unsafe extern "C" fn ovu_button(ui: &mut Ui, text: Text, primary: bool) -> bool {
    if primary {
        ui.primary_button(text.text())
    } else {
        ui.button(text.text())
    }
}
#[repr(C)]
pub struct Button {
    label: Text,
    primary: bool,
}
#[no_mangle]
pub unsafe extern "C" fn ovu_row(ui: &mut Ui, b: *const Button, n: usize) -> isize {
    let labels: Vec<_> = std::slice::from_raw_parts(b, n)
        .iter()
        .map(|e| (e.label.text(), e.primary))
        .collect();
    ui.button_row(&labels).map_or(-1, |i| i as isize)
}
#[no_mangle]
pub unsafe extern "C" fn ovu_canvas(
    ui: &mut Ui,
    h: i32,
    data: Ptr,
    draw: extern "C" fn(Ptr, *mut u32, usize, usize, Bounds),
) {
    ui.canvas(h, |cv, r| {
        draw(
            data,
            cv.px.as_mut_ptr(),
            cv.w,
            cv.h,
            Bounds {
                x: r.x0,
                y: r.y0,
                w: r.x1 - r.x0,
                h: r.y1 - r.y0,
            },
        )
    })
}
