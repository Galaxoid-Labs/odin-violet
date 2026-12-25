# Native VioletOS UI for Odin

Run `./preview.sh gallery` for **Components**, the interactive native widget gallery. The separate `sdkuitest` screen is a static rendering check and ignores taps. See [the gallery source](../../examples/gallery/main_linux.odin) and [additional screens](../../examples/gallery/pages.odin). Use the back arrow or swipe from the left edge to return to the previous page. Open **Navigation** to try [transitions and modal presentations](NAVIGATION.md). System cards takes over the event loop and Done exits the app.

Start with the [native UI guide](NATIVE.md) for themed Faceplate controls, motion, Paper, semantics and the system-owned UI loop. The Studio-specific API below remains available for fixed designs.

[Water example](../../examples/native/main_linux.odin) · [Odin API](studio.odin) · [Rust bridge](bridge.rs) · [Preview checks](../../tests/studio/main_linux.odin)

Studio paints into a Violet display owned by Odin. Your app controls layout, state, input, animation and presentation. The bridge calls the actual `violet::faceplate::studio` functions in your VioletOS checkout. It covers all 31 public functions and 27 design constants in the tested version, plus Faceplate icons and typography. It does not bind every other Faceplate module.

## App screens

See [widgets and retained scrolling](WIDGETS.md) and the [Components example](../../examples/gallery) for complete event loops and ownership rules.

## Keyboard and editable fields

Open [Notes](../../examples/notes/main_linux.odin) with `./preview.sh notes`. See [Keyboard and text editing](KEYBOARD.md) for the native tray, UTF-8 editing operations, field modes, selection and the event loop. This uses Violet’s keyboard alongside Studio typography. The search control below remains a paint-only primitive.

## Run it

From the SDK root with Violet Agent Preview running, use `./preview.sh native`. Tap Add a glass, change the daily goal and tap Undo. Water keeps its count in memory for this session.

For a new app, copy `examples/native` to another directory under `examples/`. Build it with `./build.sh examples/myapp myapp native`. Replace build.sh with preview.sh to install and launch. For an external app, follow the [standalone recipe](../../README.md#start-an-app-outside-the-sdk) with examples/native and the native backend. Keep copied Odin bindings in sync with the SDK that builds the bridge.

```odin
import ui "../../adapters/studio"
import v "../../violet"

save: v.Button

// Call once before handling input.
init_controls :: proc() {
    save.bounds = ui.rect(12, 608, 336, ui.KEY_H)
}

draw :: proc(c: v.Canvas) {
    ui.page(c)
    ui.name(c, "Preferences")
    ui.row(c, 108, "Language", "English")
    ui.key(c, 12, 608, 336, "Save", pressed = save.held ? 1 : 0)
}

save_requested :: proc(e: v.Event) -> bool {
    return v.button_event(&save, e)
}
```

Call draw with `d.canvas`, present with `v.show(&d)`, and pass each event to save_requested. Handle quit and focus changes as in Water. Drawing a key never consumes an event. The search field displays supplied text and needs separate editing and keyboard logic.

## Coordinates and ownership

- Coordinates are f32 logical points on a 360 × 800 screen. Use `ui.rect` for a pixel-based v.Rect and divide touch coordinates by ui.SCALE for point-based controls. Keep interactive content clear of the status bar and the bottom 56 points.
- `ui.valid(c)` checks for a packed 720 × 1600 canvas with a 720-pixel stride. Drawing on an incompatible canvas panics. Borrow the open display only while it is mapped and draw on one thread. Each call borrows its inputs synchronously. Pass UTF-8 strings, including empty strings. Invalid UTF-8 renders as empty text.
- Colours are ARGB u32. See [the package constants](studio.odin) for the palette, standard sizes, margins and edge heights. The bridge checks these tokens at compile time. Use gap() for the configured spacing and on() to query the Studio preference. Explicit Studio calls work even when on() is false.
- The native backend statically links the local Violet crate with networking disabled. The first build uses Violet Agent’s bundled cargo, rustc, offline registry and ARM64 musl libraries. Rebuild to pick up OS changes. If offline resolution fails, check that the Agent toolchain matches VIOLET_OS. The ordinary core build and Mac day/night example do not use Rust.

## API

### Layout and colour

rect rounds both edges to device pixels. at snaps a point to the pixel grid. tone and pressed run from 0 to 1.

```odin
on :: proc() -> bool
gap :: proc() -> f32
rect :: proc(x: f32, y: f32, w: f32, h: f32) -> v.Rect
page :: proc(c: v.Canvas)
tile :: proc(c: v.Canvas, x: f32, y: f32, w: f32, h: f32, fill: u32 = TILE)
pressed_fill :: proc(rest: u32, pressed: u32, tone: f32) -> u32
picture_ink :: proc() -> u32
at :: proc(value: f32) -> f32
```

### Text and icons

words clips text to w. Text coordinates use the top of the line box. width returns points. text_style returns size, line height, tracking_em, weight, mono and uppercase. The Role enum includes Body, Title, Heading, Caption and the Readout sizes. Use Faceplate icon names such as "plus".

```odin
name :: proc(c: v.Canvas, text: string, top: f32 = NAME_TOP)
words :: proc(c: v.Canvas, text: string, x: f32, top: f32, w: f32, ink: u32 = INK)
words_centred :: proc(c: v.Canvas, text: string, cx: f32, top: f32, ink: u32 = INK)
figure :: proc(c: v.Canvas, value: string, unit: string, top: f32)
group :: proc(c: v.Canvas, text: string, top: f32, see_all: bool = false)
text_style :: proc(role: Role = .Body) -> Style
width :: proc(text: string, role: Role = .Body) -> f32
label :: proc(c: v.Canvas, text: string, x: f32, top: f32, role: Role = .Body, ink: u32 = INK)
icon :: proc(c: v.Canvas, glyph: string, x: f32, y: f32, side: f32, ink: u32 = INK)
```

### Controls

row reserves trail points for a trailing control. key accepts a named glyph instead of a Rust drawing callback. Leave glyph empty for text alone. Draw a custom mark separately if needed. Round keys are 44 points square. slider takes a fraction from 0 to 1, a formatted string and optional icon. Pass slider_stretch the overshoot in points. places uses a zero-based selection and optional fractional animation position. Empty or invalid selections draw nothing. Check the vertical hit bounds before place_at, which clamps horizontally and returns -1 for an empty list.

```odin
row :: proc(c: v.Canvas, y: f32, first: string, second: string = "", h: f32 = ROW_H, second_ink: u32 = SOFT, trail: f32 = 0, pressed: f32 = 0)
key :: proc(c: v.Canvas, x: f32, y: f32, w: f32, word: string, h: f32 = KEY_H, dark: bool = true, pressed: f32 = 0, glyph: string = "", mark: f32 = 18)
round_key :: proc(c: v.Canvas, x: f32, y: f32, pressed: f32 = 0)
round_key_over :: proc(c: v.Canvas, x: f32, y: f32, pressed: f32, over: f32)
check :: proc(c: v.Canvas, cx: f32, cy: f32)
search :: proc(c: v.Canvas, x: f32, y: f32, w: f32, placeholder: string, text: string = "")
slider :: proc(c: v.Canvas, x: f32, y: f32, w: f32, share: f32, value: string, glyph: string = "", held: f32 = 0, stretch: f32 = 0)
slider_stretch :: proc(over: f32) -> f32
places :: proc(c: v.Canvas, y: f32, names: []string, chosen: int, at: f32 = -1)
place_at :: proc(tx: f32, count: int) -> int
```

### Scroll effects

edges returns top and bottom strengths for the current scroll offset and maximum. Use these as k. edge_share interpolates ordered pairs of position and opacity. An empty curve returns zero.

```odin
edges :: proc(offset: f32, maximum: f32) -> (head, foot: f32)
edge_share :: proc(curve: [][2]f32, u: f32) -> f32
foot_edge :: proc(c: v.Canvas, top: f32, k: f32 = 1)
foot_edge_between :: proc(c: v.Canvas, from_y: f32, to_y: f32, k: f32 = 1)
head_edge :: proc(c: v.Canvas, top: f32, height: f32, k: f32 = 1)
head_edge_at :: proc(c: v.Canvas, reach: f32, k: f32 = 1)
fade_above :: proc(c: v.Canvas, y: f32, h: f32)
```

## Verification

Run `./test.sh` for host tests and ARM64 type checks. Run `./preview.sh tests/studio sdkuitest native` to link and exercise the Studio drawing API. Check for “Studio checks passed” and inspect the component gallery. This confirms execution and selected ABI results. It does not compare every pixel or establish phone performance.

## Optical text alignment

Studio positions labels by the **top of a line box**. The midpoint helpers center horizontally. For vertical alignment with switches, icons or adjacent numbers, measure the visible glyphs instead. All positions below use logical points.

```odin
// Measure on first layout and again when ui.refresh_look() reports a change.
digits := ui.ink_bounds("08", .Readout_MD)
top := ui.optical_top(digits, row.y + row.h/2)
ui.one_line(c, .Readout_MD, value, row.x, top, row.w, palette.ink_1)

// Center a short, fixed label in both directions.
ui.optical_label(c, {24, 120, 120, 44}, "Done", .Label, palette.ink_1)
```

- `ink_bounds(sample, role)` returns a `Frame` relative to the original label position and an optional success flag. Native Studio renders white on a private black canvas and measures coverage above 32/255. Bearings can be negative. Empty, blank, multiline or invalid input, samples over 4096 bytes and advances over 360 points return false with a zero-width line-height fallback.
- `optical_top(bounds, center_y)` computes the top for vertical centering. Use a stable sample per role and script, such as `08` for changing digits and `Hg` for Latin rows. Measure punctuation separately if needed.
- `optical_origin(box, bounds, horizontal, vertical)` returns x and top. Each axis accepts `.Start`, `.Center` (default) or `.End`. The renderer can round to a whole point.
- `optical_label(c, box, text, role, ink, horizontal, vertical)` measures and draws one complete label. It returns false for an invalid canvas, missing ink or insufficient room. It does not clip. For scrolling rows, cache the sample and pass the top to `one_line` or `one_line_end` to retain ellipsis and avoid measuring on every frame.

Measurement allocates temporary native pixels. The resulting frame is a plain value. Refresh it after typography changes. Use regular native line heights for paragraph layout. Existing text functions keep their original behavior.
