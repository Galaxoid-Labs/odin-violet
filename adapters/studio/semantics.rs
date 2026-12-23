use super::controls::optional;
use super::*;
use fp::semantics::{self, UiElement, UiTreeSnapshot};
#[repr(C)]
pub struct Element {
    id: Text,
    role: Text,
    label: Text,
    value: Text,
    package_name: Text,
    rect: [isize; 4],
    color: u32,
    hidden: bool,
    running: bool,
    lead: bool,
    has_color: bool,
}
#[no_mangle]
pub unsafe extern "C" fn ovf_tree(
    app: Text,
    items: *const Element,
    n: usize,
    scroll_y: i32,
    editing: bool,
    searching: bool,
    out: *mut u8,
    cap: usize,
    publish: bool,
) -> usize {
    let items = if n == 0 {
        &[]
    } else {
        std::slice::from_raw_parts(items, n)
    };
    let elements = items
        .iter()
        .map(|e| UiElement {
            id: e.id.text().into(),
            role: e.role.text().into(),
            label: e.label.text().into(),
            value: optional(&e.value).map(str::to_owned),
            package: optional(&e.package_name).map(str::to_owned),
            rect: e.rect.map(|v| v as i32),
            visible: !e.hidden,
            running: e.running,
            lead: e.lead,
            color: e.has_color.then_some(e.color),
        })
        .collect();
    let snap = UiTreeSnapshot {
        app: app.text().into(),
        scroll_y,
        editing,
        searching,
        elements,
    };
    if publish {
        return semantics::publish(&snap)
            .err()
            .map_or(0, |e| e.raw_os_error().unwrap_or(22) as usize);
    }
    let json = semantics::to_json(&snap);
    if cap >= json.len() {
        std::ptr::copy_nonoverlapping(json.as_ptr(), out, json.len())
    }
    json.len()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_matrix(
    data: *mut u32,
    rows: *const u32,
    n: usize,
    cols: usize,
    x: f32,
    y: f32,
    side: f32,
    color: u32,
) -> super::lists::Frame {
    let rows = std::slice::from_raw_parts(rows, n);
    let dots = fp::Dots::system();
    if data.is_null() {
        fp::matrix_place(rows, cols, x, y, side, dots).into()
    } else {
        fp::matrix(
            &mut Canvas::from_raw(data, 720, 1600),
            rows,
            cols,
            x,
            y,
            side,
            color,
            dots,
        )
        .into()
    }
}
