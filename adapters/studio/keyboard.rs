//! One opaque keyboard per focused field. The caller owns the returned handle.
use super::Text;
use std::time::Instant;
use violet::{
    keyboard::{self, Key, Keyboard, Page},
    Canvas, Fonts,
};

thread_local! { static FONTS: Fonts = Fonts::load(); }

#[no_mangle]
pub extern "C" fn ovs_keyboard_new(
    mode: u32,
    action: u32,
    exact: bool,
    animate: bool,
) -> *mut Keyboard {
    let mut k = if mode == 5 {
        Keyboard::address()
    } else {
        Keyboard::with_action(match action {
            1 => "return",
            2 => "next",
            3 => "search",
            4 => "send",
            5 => "go",
            _ => "done",
        })
    };
    k.exact |= exact || (2..=4).contains(&mode);
    if mode == 3 || mode == 4 {
        k.page = Page::Numbers;
    }
    if animate {
        k.show()
    } else {
        k.stand()
    }
    Box::into_raw(Box::new(k))
}

#[no_mangle]
pub unsafe extern "C" fn ovs_keyboard_free(k: *mut Keyboard) {
    drop(Box::from_raw(k));
}

#[no_mangle]
pub unsafe extern "C" fn ovs_keyboard_top(k: &Keyboard) -> f32 {
    k.top()
}

#[no_mangle]
pub unsafe extern "C" fn ovs_keyboard_wait(k: &Keyboard) -> i32 {
    if k.moving() {
        return 16;
    }
    k.next_tick().map_or(-1, |t| {
        let d = t.saturating_duration_since(Instant::now());
        (d.as_millis() + 1).min(i32::MAX as u128) as i32
    })
}

#[no_mangle]
pub unsafe extern "C" fn ovs_keyboard_draw(k: &Keyboard, data: *mut u32, theme: u32) {
    let c = &mut Canvas::from_raw(data, 720, 1600);
    FONTS.with(|fonts| match theme {
        1 => k.draw_dark(c, fonts),
        2 => k.draw_grey(c, fonts),
        _ => k.draw(c, fonts),
    });
}

// One event or timer tick. Positive values are Unicode scalars. Adjacent
// repeats coalesce into one deletion count. A touch emits at most two keys.
#[no_mangle]
pub unsafe extern "C" fn ovs_keyboard_input(
    k: &mut Keyboard,
    kind: u16,
    code: u16,
    x: i32,
    y: i32,
    value: i32,
    prefix: Text,
    tick: bool,
    out: &mut [i32; 4],
) -> usize {
    let keys = if tick {
        k.advance(Instant::now());
        k.tick().0
    } else {
        let event = violet::Event {
            t_us: 0,
            kind,
            code,
            x,
            y,
            value,
        };
        if let Some(key) = keyboard::from_event(&event) {
            vec![key]
        } else {
            k.touch(kind, x, y, prefix.text())
        }
    };
    let mut n = 0;
    let mut s = String::new();
    for key in keys {
        if key == Key::Back && n > 0 && out[n - 1] < 0 {
            out[n - 1] -= 1;
            continue;
        }
        if n == out.len() {
            break;
        }
        out[n] = match key {
            Key::Back => -1,
            Key::Go => 0,
            _ => {
                s.clear();
                k.press(key, &mut s, 4);
                let Some(c) = s.chars().next() else {
                    continue;
                };
                c as i32
            }
        };
        n += 1;
    }
    n
}
