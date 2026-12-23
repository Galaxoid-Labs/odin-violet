use super::fp;
use fp::interactions::{push, swipe_back, system_ask};

// Split and shade in device pixels, following the Missions slide compositor.
#[no_mangle]
pub unsafe extern "C" fn ovn_compose(dst: *mut u32, src: *const u32, visible: f32, style: u32) {
    const W: usize = 720;
    const N: usize = W * 1600;
    let dst = std::slice::from_raw_parts_mut(dst, N);
    let src = std::slice::from_raw_parts(src, N);
    let t = visible.clamp(0., 1.);
    match style {
        0 => {
            let off = ((1. - t) * W as f32).round() as usize;
            let shift = (((W - off) as f32) * push::UNDER).round() as usize;
            let shade = fp::back::Shade::new(off, W);
            for (row, front) in dst.chunks_exact_mut(W).zip(src.chunks_exact(W)) {
                row.copy_within(shift..shift + off, 0);
                shade.row(&mut row[..off]);
                row[off..].copy_from_slice(&front[..W - off]);
            }
        }
        1 => {
            let count = (1600. * t).round() as usize * W;
            dst[N - count..].copy_from_slice(&src[..count]);
        }
        4 => {
            let count = (t * W as f32).round() as usize;
            for (row, front) in dst.chunks_exact_mut(W).zip(src.chunks_exact(W)) {
                row[..count].copy_from_slice(&front[..count]);
            }
        }
        5 => {
            let scale = 0.88 + 0.12 * t;
            for y in 0..1600 {
                let sy = ((y as f32 - 799.5) / scale + 799.5).round() as i32;
                if !(0..1600).contains(&sy) {
                    continue;
                }
                for x in 0..W {
                    let sx = ((x as f32 - 359.5) / scale + 359.5).round() as i32;
                    if (0..W as i32).contains(&sx) {
                        let d = &mut dst[y * W + x];
                        *d = violet::mix(*d, src[sy as usize * W + sx as usize], t);
                    }
                }
            }
        }
        6 => {
            let count = (1600. * t).round() as usize * W;
            dst[..count].copy_from_slice(&src[N - count..]);
        }
        _ => {
            for (d, s) in dst.iter_mut().zip(src) {
                *d = violet::mix(*d, *s, t)
            }
        }
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovn_dim(dst: *mut u32, opacity: f32) {
    let weight = (opacity.clamp(0., 1.) * 256.).round() as u32;
    for px in std::slice::from_raw_parts_mut(dst, 720 * 1600) {
        *px = violet::canvas::mix_w(*px, 0xff000000, weight);
    }
}
#[no_mangle]
pub extern "C" fn ovn_slop() -> f32 {
    swipe_back::SLOP
}
#[no_mangle]
pub extern "C" fn ovn_scrim() -> f32 {
    system_ask::SCRIM
}
#[no_mangle]
pub extern "C" fn ovn_sheet_release(travel: f32, speed: f32) -> bool {
    travel >= push::DISMISS || speed > push::FLICK
}
