use super::controls::{area, duration_ms, optional, roles};
use super::*;
use fp::parts as p;
fn now() -> std::time::Instant {
    std::time::Instant::now()
}
#[repr(C)]
pub struct Velocity {
    x: f32,
    y: f32,
}
impl From<(f32, f32)> for Velocity {
    fn from((x, y): (f32, f32)) -> Self {
        Self { x, y }
    }
}
#[repr(C)]
pub struct Release {
    commit: bool,
    velocity: f32,
}
#[repr(C)]
pub struct Lift {
    id: isize,
    flash: bool,
}
#[no_mangle]
pub unsafe extern "C" fn ovf_project(velocity: f32, deceleration: f32) -> f32 {
    fp::spring::project(velocity, deceleration)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_rubberband(x: f32, dim: f32) -> f32 {
    fp::spring::rubberband(x, dim)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_smoothstep(a: f32, b: f32, x: f32) -> f32 {
    fp::spring::smoothstep(a, b, x)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_ease(t: f32) -> f32 {
    fp::spring::ease(t)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_create(
    view: f32,
    max_offset: f32,
    hard_start: bool,
) -> *mut fp::scroll::Scroller {
    Box::into_raw(Box::new(
        fp::scroll::Scroller::new(view, max_offset).hard_start(hard_start),
    ))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_destroy(state: *mut fp::scroll::Scroller) {
    drop(Box::from_raw(state))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_past_start(state: *mut fp::scroll::Scroller) -> f32 {
    (&mut *state).past_start()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_offset(state: *mut fp::scroll::Scroller) -> f32 {
    (&mut *state).offset()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_shown(state: *mut fp::scroll::Scroller) -> f32 {
    (&mut *state).shown()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_grab(
    state: *mut fp::scroll::Scroller,
    offset: f32,
    y: f32,
    time_us: u64,
) {
    (&mut *state).grab(offset, y, time_us)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_tracking(state: *mut fp::scroll::Scroller) -> bool {
    (&mut *state).tracking()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_edge(state: *mut fp::scroll::Scroller) -> f32 {
    (&mut *state).edge()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_set(state: *mut fp::scroll::Scroller, offset: f32) {
    (&mut *state).set(offset)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_resize(
    state: *mut fp::scroll::Scroller,
    view: f32,
    max_offset: f32,
) {
    (&mut *state).resize(view, max_offset)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_moving(state: *mut fp::scroll::Scroller) -> bool {
    (&mut *state).moving()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_down(
    state: *mut fp::scroll::Scroller,
    y: f32,
    time_us: u64,
) -> bool {
    (&mut *state).down(y, time_us, now())
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_sample(state: *mut fp::scroll::Scroller, y: f32, time_us: u64) {
    (&mut *state).sample(y, time_us)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_moved(state: *mut fp::scroll::Scroller, y: f32, time_us: u64) {
    (&mut *state).moved(y, time_us)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_up(state: *mut fp::scroll::Scroller, time_us: u64) {
    (&mut *state).up(time_us, now())
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_cancel(state: *mut fp::scroll::Scroller) {
    (&mut *state).cancel(now())
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_at(state: *mut fp::scroll::Scroller) -> f32 {
    (&mut *state).at(now())
}
#[no_mangle]
pub unsafe extern "C" fn ovf_scroll_step(state: *mut fp::scroll::Scroller) -> bool {
    (&mut *state).step(now())
}
#[no_mangle]
pub unsafe extern "C" fn ovf_swipe_create() -> *mut fp::swipe::SwipeRow {
    Box::into_raw(Box::new(fp::swipe::SwipeRow::default()))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_swipe_destroy(state: *mut fp::swipe::SwipeRow) {
    drop(Box::from_raw(state))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_swipe_clear(state: *mut fp::swipe::SwipeRow) {
    (&mut *state).clear()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_swipe_close(state: *mut fp::swipe::SwipeRow) {
    (&mut *state).close()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_swipe_engaged(state: *mut fp::swipe::SwipeRow) -> bool {
    (&mut *state).engaged()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_swipe_animating(state: *mut fp::swipe::SwipeRow) -> bool {
    (&mut *state).animating()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_swipe_committed(state: *mut fp::swipe::SwipeRow) -> isize {
    (&mut *state).committed().map_or(-1, |i| i as isize)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_swipe_advance(state: *mut fp::swipe::SwipeRow) -> isize {
    (&mut *state).advance().map_or(-1, |i| i as isize)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_swipe_begin(
    state: *mut fp::swipe::SwipeRow,
    index: isize,
    frame: Bounds,
    x: i32,
    y: i32,
    time_us: u64,
) {
    (&mut *state).begin(
        (index >= 0).then(|| (index as usize, area(frame))),
        x,
        y,
        time_us,
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovf_swipe_follow(
    state: *mut fp::swipe::SwipeRow,
    x: i32,
    y: i32,
    time_us: u64,
) -> bool {
    (&mut *state).follow(x, y, time_us)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_swipe_release(
    state: *mut fp::swipe::SwipeRow,
    x: i32,
    y: i32,
    time_us: u64,
) -> bool {
    (&mut *state).release(x, y, time_us)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_swipe_draw(state: *mut fp::swipe::SwipeRow, c: *mut u32) {
    (&mut *state).draw(&mut Canvas::from_raw(c, 720, 1600))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_presses_create() -> *mut p::Presses {
    Box::into_raw(Box::new(p::Presses::default()))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_presses_destroy(state: *mut p::Presses) {
    drop(Box::from_raw(state))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_presses_travel(state: *mut p::Presses, id: u64, held: bool) -> f32 {
    (&mut *state).travel(id, held)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_presses_tone(state: *mut p::Presses, id: u64, held: bool) -> f32 {
    (&mut *state).tone(id, held)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_presses_moving(state: *mut p::Presses) -> bool {
    (&mut *state).moving()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_presses_let_go(state: *mut p::Presses) {
    (&mut *state).let_go()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_presses_clear(state: *mut p::Presses) {
    (&mut *state).clear()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_offer_clock_create() -> *mut p::OfferClock {
    Box::into_raw(Box::new(p::OfferClock::default()))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_offer_clock_destroy(state: *mut p::OfferClock) {
    drop(Box::from_raw(state))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_offer_clock_track(state: *mut p::OfferClock, words: Text) -> bool {
    (&mut *state).track(optional(&words))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_offer_clock_frame(state: *mut p::OfferClock) -> isize {
    (&mut *state).frame() as isize
}
#[no_mangle]
pub unsafe extern "C" fn ovf_offer_clock_playing(state: *mut p::OfferClock) -> bool {
    (&mut *state).playing()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_offer_clock_changed(state: *mut p::OfferClock) -> bool {
    (&mut *state).changed()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_offer_clock_next_ms(state: *mut p::OfferClock) -> isize {
    (&mut *state).next_change().map_or(-1, duration_ms)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_dropping_create(stay_ms: u64) -> *mut p::Dropping {
    Box::into_raw(Box::new(p::Dropping::new(
        std::time::Duration::from_millis(stay_ms),
        None,
        now(),
    )))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_dropping_destroy(state: *mut p::Dropping) {
    drop(Box::from_raw(state))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_dropping_top(state: *mut p::Dropping) -> f32 {
    (&mut *state).top()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_dropping_moving(state: *mut p::Dropping) -> bool {
    (&mut *state).moving()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_dropping_gone(state: *mut p::Dropping) -> bool {
    (&mut *state).gone()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_dropping_step(state: *mut p::Dropping, stay: bool) {
    (&mut *state).step(now(), stay)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_dropping_leave(state: *mut p::Dropping) {
    (&mut *state).leave(now())
}
#[no_mangle]
pub unsafe extern "C" fn ovf_dropping_due_ms(state: *mut p::Dropping) -> isize {
    (&mut *state).due(now()).map_or(-1, duration_ms)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_motion_create(value: f32) -> *mut fp::spring::Motion {
    Box::into_raw(Box::new(fp::spring::Motion::at(value)))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_motion_destroy(state: *mut fp::spring::Motion) {
    drop(Box::from_raw(state))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_motion_set(state: *mut fp::spring::Motion, value: f32) {
    (&mut *state).set(value)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_motion_to(state: *mut fp::spring::Motion, target: f32, velocity: f32) {
    (&mut *state).to(target, velocity)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_motion_aim(state: *mut fp::spring::Motion, target: f32) {
    (&mut *state).aim(target)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_motion_moving(state: *mut fp::spring::Motion) -> bool {
    (&mut *state).moving()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_motion_step(
    state: *mut fp::spring::Motion,
    dt: f32,
    response: f32,
    damping: f32,
    precision: f32,
) {
    (&mut *state).step(dt, &fp::spring::spring(response, damping), precision)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_motion_advance(
    state: *mut fp::spring::Motion,
    response: f32,
    damping: f32,
    precision: f32,
) {
    (&mut *state).advance(now(), &fp::spring::spring(response, damping), precision)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_motion_value(state: *mut fp::spring::Motion) -> f32 {
    (&mut *state).value
}
#[no_mangle]
pub unsafe extern "C" fn ovf_motion_target(state: *mut fp::spring::Motion) -> f32 {
    (&mut *state).target
}
#[no_mangle]
pub unsafe extern "C" fn ovf_motion_velocity(state: *mut fp::spring::Motion) -> f32 {
    (&mut *state).velocity
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glide_create(value: f32) -> *mut fp::spring::Glide {
    Box::into_raw(Box::new(fp::spring::Glide::at(value)))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glide_destroy(state: *mut fp::spring::Glide) {
    drop(Box::from_raw(state))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glide_set(state: *mut fp::spring::Glide, value: f32) {
    (&mut *state).set(value)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glide_to(
    state: *mut fp::spring::Glide,
    target: f32,
    opening: bool,
    speed: f32,
) {
    (&mut *state).to(target, opening, speed, now())
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glide_release(
    state: *mut fp::spring::Glide,
    target: f32,
    opening: bool,
    speed: f32,
) {
    (&mut *state).release(target, opening, speed, now())
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glide_speed(state: *mut fp::spring::Glide) -> f32 {
    (&mut *state).speed_now(now())
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glide_velocity(state: *mut fp::spring::Glide) -> f32 {
    (&mut *state).velocity()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glide_moving(state: *mut fp::spring::Glide) -> bool {
    (&mut *state).moving()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glide_advance(state: *mut fp::spring::Glide) -> f32 {
    (&mut *state).advance(now())
}
#[no_mangle]
pub unsafe extern "C" fn ovf_tracker_create() -> *mut fp::spring::Tracker {
    Box::into_raw(Box::new(fp::spring::Tracker::default()))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_tracker_destroy(state: *mut fp::spring::Tracker) {
    drop(Box::from_raw(state))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_tracker_start(
    state: *mut fp::spring::Tracker,
    time_us: u64,
    x: f32,
    y: f32,
) {
    (&mut *state).start(time_us, x, y)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_tracker_clear(state: *mut fp::spring::Tracker) {
    (&mut *state).clear()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_tracker_add(
    state: *mut fp::spring::Tracker,
    time_us: u64,
    x: f32,
    y: f32,
) {
    (&mut *state).add(time_us, x, y)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_tracker_velocity(state: *mut fp::spring::Tracker) -> Velocity {
    (&mut *state).velocity().into()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_tracker_slowest(state: *mut fp::spring::Tracker) -> f32 {
    (&mut *state).slowest().unwrap_or(0.)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_tracker_last(state: *mut fp::spring::Tracker) -> u64 {
    (&mut *state).last().unwrap_or(0)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_tracker_back_release(
    state: *mut fp::spring::Tracker,
    share: f32,
    width: f32,
) -> Release {
    {
        let (commit, velocity) = fp::back::release(&*state, share, width);
        Release { commit, velocity }
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_held_create() -> *mut fp::scroll::Held<isize> {
    Box::into_raw(Box::new(fp::scroll::Held::<isize>::default()))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_held_destroy(state: *mut fp::scroll::Held<isize>) {
    drop(Box::from_raw(state))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_held_down(
    state: *mut fp::scroll::Held<isize>,
    id: isize,
    in_list: bool,
) -> isize {
    (&mut *state)
        .down((id >= 0).then_some(id), in_list, now())
        .unwrap_or(-1)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_held_shown(state: *mut fp::scroll::Held<isize>) -> isize {
    (&mut *state).shown().unwrap_or(-1)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_held_step(state: *mut fp::scroll::Held<isize>) -> isize {
    (&mut *state).step(now()).unwrap_or(-1)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_held_cancel(state: *mut fp::scroll::Held<isize>) -> bool {
    (&mut *state).cancel()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_held_lift(state: *mut fp::scroll::Held<isize>) -> Lift {
    {
        use fp::scroll::Lift::*;
        match (&mut *state).lift(now()) {
            Nothing => Lift {
                id: -1,
                flash: false,
            },
            Now(id) => Lift { id, flash: false },
            Flash(id) => Lift { id, flash: true },
        }
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_held_due(state: *mut fp::scroll::Held<isize>, force: bool) -> isize {
    (&mut *state).due(now(), force).unwrap_or(-1)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_held_pending(state: *mut fp::scroll::Held<isize>) -> bool {
    (&mut *state).pending()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_held_wait_ms(state: *mut fp::scroll::Held<isize>) -> isize {
    (&mut *state).wait(now()).map_or(-1, duration_ms)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_orb_create(form: u32) -> *mut fp::orb::Orb {
    Box::into_raw(Box::new(fp::orb::Orb::new(
        90,
        match form {
            1 => fp::orb::Form::Ring,
            2 => fp::orb::Form::Grain,
            _ => fp::orb::Form::Orb,
        },
    )))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_orb_destroy(state: *mut fp::orb::Orb) {
    drop(Box::from_raw(state))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_orb_push(state: *mut fp::orb::Orb, level: f32) {
    (&mut *state).push(level)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_orb_lively(state: *mut fp::orb::Orb) -> bool {
    (&mut *state).lively()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_orb_advance(state: *mut fp::orb::Orb, dt: f32) {
    (&mut *state).advance(dt)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_orb_draw(
    state: *mut fp::orb::Orb,
    c: *mut u32,
    x: f32,
    y: f32,
    w: f32,
    h: f32,
    color: u32,
) {
    (&mut *state).draw(&mut Canvas::from_raw(c, 720, 1600), x, y, w, h, color)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_tape_create(w: f32, h: f32) -> *mut fp::tape::Tape {
    Box::into_raw(Box::new(fp::tape::Tape::new(w, h)))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_tape_destroy(state: *mut fp::tape::Tape) {
    drop(Box::from_raw(state))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_tape_start(state: *mut fp::tape::Tape) {
    (&mut *state).start()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_tape_push(state: *mut fp::tape::Tape, agent: f32, you: f32) {
    (&mut *state).push(agent, you)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_tape_step(state: *mut fp::tape::Tape, dt: f32) {
    (&mut *state).step(dt)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_tape_lively(state: *mut fp::tape::Tape) -> bool {
    (&mut *state).lively()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_tape_draw(
    state: *mut fp::tape::Tape,
    c: *mut u32,
    x: f32,
    y: f32,
    ink: u32,
    accent: u32,
) {
    (&mut *state).draw(&mut Canvas::from_raw(c, 720, 1600), x, y, ink, accent)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_voice_create() -> *mut fp::voice::Voice {
    Box::into_raw(Box::new(fp::voice::Voice::default()))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_voice_destroy(state: *mut fp::voice::Voice) {
    drop(Box::from_raw(state))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_voice_push(state: *mut fp::voice::Voice, level: f32) {
    (&mut *state).push(level)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_voice_clear(state: *mut fp::voice::Voice) {
    (&mut *state).clear()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_voice_advance(state: *mut fp::voice::Voice, dt: f32) {
    (&mut *state).advance(dt)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_voice_lively(state: *mut fp::voice::Voice) -> bool {
    (&mut *state).lively()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_voice_draw(
    state: *mut fp::voice::Voice,
    c: *mut u32,
    x: f32,
    y: f32,
    color: u32,
    mirror: bool,
    boxed: bool,
) {
    (&mut *state).draw(
        &mut Canvas::from_raw(c, 720, 1600),
        x,
        y,
        color,
        mirror,
        roles(boxed),
    )
}
#[no_mangle]
pub unsafe extern "C" fn ovf_voice_bars(
    state: *mut fp::voice::Voice,
    c: *mut u32,
    x: f32,
    y: f32,
    color: u32,
    mirror: bool,
) {
    (&mut *state).bars(&mut Canvas::from_raw(c, 720, 1600), x, y, color, mirror)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_voice_wave(
    state: *mut fp::voice::Voice,
    c: *mut u32,
    x: f32,
    y: f32,
    w: f32,
    color: u32,
    mirror: bool,
) {
    (&mut *state).wave(&mut Canvas::from_raw(c, 720, 1600), x, y, w, color, mirror)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glass_create() -> *mut fp::soft::Glass {
    Box::into_raw(Box::new(fp::soft::Glass::new()))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glass_destroy(state: *mut fp::soft::Glass) {
    drop(Box::from_raw(state))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_glass_draw(
    state: *mut fp::soft::Glass,
    c: *mut u32,
    scroll: f32,
    tint: u32,
) -> isize {
    {
        let cv = &mut Canvas::from_raw(c, 720, 1600);
        let n = fp::soft::rows_at(scroll).min(1600) * 720;
        let src = cv.px[..n].to_vec();
        (&mut *state).draw(&src, &mut cv.px, 720, scroll, (tint != 0).then_some(tint)) as isize
    }
}
#[no_mangle]
pub unsafe extern "C" fn ovf_edge_create(width: f32) -> *mut fp::edge::Edge {
    Box::into_raw(Box::new(fp::edge::Edge::new(width)))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_edge_destroy(state: *mut fp::edge::Edge) {
    drop(Box::from_raw(state))
}
#[no_mangle]
pub unsafe extern "C" fn ovf_edge_count(state: *mut fp::edge::Edge) -> isize {
    (&mut *state).count() as isize
}
#[no_mangle]
pub unsafe extern "C" fn ovf_edge_start(state: *mut fp::edge::Edge) {
    (&mut *state).start()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_edge_push(state: *mut fp::edge::Edge, agent: f32, you: f32) {
    (&mut *state).push(agent, you)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_edge_step(state: *mut fp::edge::Edge, dt: f32) {
    (&mut *state).step(dt)
}
#[no_mangle]
pub unsafe extern "C" fn ovf_edge_shown(state: *mut fp::edge::Edge) -> f32 {
    (&mut *state).shown()
}
#[no_mangle]
pub unsafe extern "C" fn ovf_edge_draw(
    state: *mut fp::edge::Edge,
    c: *mut u32,
    top: f32,
    accent: u32,
    ink: u32,
) {
    (&mut *state).draw(&mut Canvas::from_raw(c, 720, 1600), top, accent, ink)
}
