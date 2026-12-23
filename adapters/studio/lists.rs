use super::controls::optional;
use super::*;
use fp::parts as p;

// Row icons and slider glyphs must outlive the call in Violet's API.
// Resolve known names to literals without leaking caller strings.
fn glyph(s: &str) -> Option<&'static str> {
    const NAMES: &[&str] = &[
        "aid",
        "arcade",
        "arrow-down",
        "arrow-left",
        "arrow-right",
        "arrow-up",
        "arrow-up-right",
        "bag",
        "battery",
        "bell",
        "berries",
        "bluetooth",
        "bolt",
        "book",
        "bookmark",
        "box",
        "browser",
        "build",
        "calculator",
        "calendar",
        "camera",
        "campsite",
        "castle",
        "chapel",
        "check",
        "chemist",
        "chess",
        "chevron-down",
        "chevron-left",
        "chevron-right",
        "chevron-up",
        "church",
        "clinic",
        "clock",
        "close",
        "community",
        "compass",
        "contrast",
        "copy",
        "dam",
        "dentist",
        "doctor",
        "download",
        "drop",
        "edit",
        "error",
        "expand",
        "eye",
        "fan",
        "file",
        "files",
        "filter",
        "finger",
        "flag",
        "flame",
        "folder",
        "food",
        "forward",
        "fuel",
        "globe",
        "grid",
        "hardware",
        "health",
        "heart",
        "help",
        "hill",
        "home",
        "hospital",
        "image",
        "info",
        "keys",
        "lake",
        "library",
        "link",
        "list",
        "locate",
        "lock",
        "mail",
        "maps",
        "meld",
        "menu",
        "message",
        "messages",
        "mic",
        "minus",
        "mirror",
        "missions",
        "moon",
        "more",
        "music",
        "next",
        "notes",
        "notes-caret",
        "notes-nib",
        "notes-pencil",
        "notes-quill",
        "open",
        "orchard",
        "pause",
        "peak",
        "people",
        "pharmacy",
        "pill",
        "pin",
        "pixels",
        "place",
        "plane",
        "play",
        "plus",
        "police",
        "pond",
        "power",
        "prev",
        "pump",
        "qr",
        "record",
        "recorder",
        "refresh",
        "reservoir",
        "rewind",
        "ring-plus",
        "roof",
        "school",
        "search",
        "settings",
        "share",
        "shelter",
        "shield",
        "signal",
        "sliders",
        "speaker",
        "spring",
        "star",
        "station",
        "stop",
        "store",
        "sun",
        "sun-dim",
        "sun-half",
        "supply",
        "swap",
        "tap",
        "tape",
        "tent",
        "timer",
        "tooth",
        "trail",
        "train",
        "trash",
        "tree",
        "undo",
        "university",
        "unlock",
        "upload",
        "user",
        "viewpoint",
        "vineyard",
        "volume",
        "volume-low",
        "volume-off",
        "warning",
        "water",
        "wave",
        "weather",
        "wifi",
    ];
    NAMES.binary_search(&s).ok().map(|i| NAMES[i])
}
#[repr(C)]
pub struct Row {
    label: Text,
    caption: Text,
    value: Text,
    icon: Text,
    trail: u32,
    progress: f32,
    held: f32,
    small: bool,
    disabled: bool,
}
#[no_mangle]
pub unsafe extern "C" fn ovf_list(
    data: *mut u32,
    x: f32,
    y: f32,
    w: f32,
    rows: *const Row,
    n: usize,
    pressed: isize,
    tops: *mut f32,
) -> f32 {
    if n == 0 {
        return 0.;
    }
    let rows: Vec<_> = std::slice::from_raw_parts(rows, n)
        .iter()
        .map(|r| p::Row {
            label: r.label.text().to_owned(),
            caption: optional(&r.caption).map(str::to_owned),
            value: optional(&r.value).map(str::to_owned),
            icon: glyph(r.icon.text()),
            trail: match r.trail {
                1 => p::Trail::Chevron,
                2 => p::Trail::Switch(r.progress),
                3 => p::Trail::Check(r.progress >= 0.5),
                _ => p::Trail::None,
            },
            small: r.small,
            disabled: r.disabled,
            held: r.held,
        })
        .collect();
    FONT.with(|f| {
        if data.is_null() {
            return p::list_height(f, &rows, w);
        }
        let edges = p::list(
            &mut Canvas::from_raw(data, 720, 1600),
            f,
            x,
            y,
            w,
            &rows,
            usize::try_from(pressed).ok(),
        );
        if !tops.is_null() {
            std::ptr::copy_nonoverlapping(edges.as_ptr(), tops, edges.len().min(n + 1))
        }
        edges.last().copied().unwrap_or(y) - y
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_segments(
    data: *mut u32,
    x: f32,
    y: f32,
    w: f32,
    options: *const Text,
    n: usize,
    at: f32,
    chosen: usize,
    boxed: bool,
) {
    let options: Vec<_> = std::slice::from_raw_parts(options, n)
        .iter()
        .map(|t| t.text())
        .collect();
    FONT.with(|f| {
        p::segmented(
            &mut Canvas::from_raw(data, 720, 1600),
            f,
            x,
            y,
            w,
            &options,
            at,
            chosen,
            boxed,
        )
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_level(
    data: *mut u32,
    x: f32,
    y: f32,
    w: f32,
    share: f32,
    value: Text,
    unit: Text,
    icon: Text,
) {
    FONT.with(|f| {
        p::slider(
            &mut Canvas::from_raw(data, 720, 1600),
            f,
            x,
            y,
            w,
            share,
            value.text(),
            unit.text(),
            glyph(icon.text()).unwrap_or(""),
        )
    })
}
#[repr(C)]
#[derive(Default)]
pub struct Frame {
    x: f32,
    y: f32,
    w: f32,
    h: f32,
}
impl From<(f32, f32, f32, f32)> for Frame {
    fn from((x, y, w, h): (f32, f32, f32, f32)) -> Self {
        Self { x, y, w, h }
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_notice(
    data: *mut u32,
    heading: Text,
    message: Text,
    action: Text,
    y: f32,
    pressed: bool,
    button: *mut Frame,
) -> Frame {
    FONT.with(|f| {
        let (frame, key) =
            p::notice_frames(f, heading.text(), message.text(), optional(&action), y);
        if !data.is_null() {
            p::notice(
                &mut Canvas::from_raw(data, 720, 1600),
                f,
                heading.text(),
                message.text(),
                optional(&action),
                pressed,
                y,
            );
        }
        *button = key.map(Frame::from).unwrap_or_default();
        frame.into()
    })
}
#[no_mangle]
pub unsafe extern "C" fn ovf_fit(
    out: *mut u8,
    n: usize,
    text: Text,
    role: u32,
    w: f32,
    wrap: bool,
) -> usize {
    let result = FONT.with(|f| {
        if wrap {
            p::wrap(f, style(role), text.text(), w).join("\n")
        } else {
            p::one_line_text(f, style(role), text.text(), w)
        }
    });
    if !result.is_empty() && n >= result.len() {
        std::ptr::copy_nonoverlapping(result.as_ptr(), out, result.len())
    }
    result.len()
}
