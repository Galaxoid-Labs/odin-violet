# Keyboard and text editing

Use `./preview.sh notes` to launch [Notes](../../examples/notes/main_linux.odin).
The example uses the native backend. It needs no extra manifest permissions.
The [Rust bridge](keyboard.rs) calls VioletOS's own keyboard for rendering,
touch targeting, pages, shift, repeats and key interpretation. Odin owns
the text, validation, selection, field layout and app actions.

## A focused field

This is a complete native app for a directory under examples/. Enter submits
the field and closes the keyboard. Tap the field to reopen it.

```odin
package main

import ui "../../adapters/studio"
import v "../../violet"

main :: proc() {
    d, de := v.open_display()
    if de != .NONE {return}
    defer v.close_display(&d)
    fd, fe := v.open_events()
    if fe != .NONE {return}
    defer v.close(fd)

    data, previous: [256]byte
    editor := ui.Editor{buffer = data[:], history = previous[:]}
    keyboard: ui.Keyboard
    ui.focus(&keyboard, &editor)
    defer ui.blur(&keyboard)

    box := ui.field(ui.rect(20, 150, 320, 56), "Your name")
    for {
        ui.page(d.canvas)
        ui.name(d.canvas, "Profile")
        ui.draw_field(d.canvas, &editor, box, keyboard.field == &editor)
        ui.draw_keyboard(&keyboard, d.canvas)
        if v.show(&d) != .NONE {return}

        ready, err := v.wait_readable(fd, ui.keyboard_timeout(&keyboard))
        if err == .EINTR {continue}
        if err != .NONE {return}
        if ready {
            event, read_err := v.next_event(fd)
            if read_err != .NONE || v.lifecycle(event) == .Quit {return}
            result := ui.keyboard_event(&keyboard, event)
            if result.submitted {
                // Consume ui.text(&editor) here or copy it for later.
                ui.blur(&keyboard)
            }
            if !result.handled && ui.field_event(&editor, box, event) &&
               keyboard.field != &editor {
                ui.focus(&keyboard, &editor)
            }
        }
        if ui.keyboard_timeout(&keyboard) >= 0 {
            ui.keyboard_tick(&keyboard)
        }
    }
}
```

## Ownership and events

- Start with a zeroed Keyboard and Editor, provide an editor buffer and keep
  both addresses stable. The keyboard holds a pointer to the focused Editor.
  Avoid copying a live Keyboard. Use one on the UI thread. Call blur before
  freeing the field or exiting. Focusing another field releases the old tray.
  Focus loss and quit blur automatically when routed through keyboard_event.
- Call keyboard_event before routing unconsumed touches to the fields. It
  tracks gestures starting in the tray. Pass every move and release too.
  The native keyboard generally commits letters on release. Use field_event
  to position the caret on a tap or extend a selection by dragging.
- keyboard_event and keyboard_tick return Edit_Result. Check handled for
  routing, changed for edits, submitted for an action or Tab, and rejected
  for validation or capacity failures. An app can choose the next field,
  submit a form or dismiss the keyboard. Check tick results too, as held
  backspace deletes text without a new touch.
- keyboard_timeout returns milliseconds until a repeat, key preview expiry
  or animation frame, or -1 when idle. Combine it with other deadlines,
  treating -1 as unlimited. An app with a frame loop can tick every frame.
  In an event loop, service timers after input as well as on timeout.
- Use `focus(&keyboard, &editor, .Search, exact = true, animate = true)`
  for literal targeting and a rising tray. Actions include Done, Return,
  Next, Search, Send and Go. Multiline defaults to Return, which inserts a
  newline. Address uses Violet's own Go label. Use draw_keyboard last.
  The available appearances are Light, Dark and Grey.

## Editor behavior

| Mode | Input |
| --- | --- |
| Text | Single line, no control characters |
| Multiline | Explicit newlines, word wrapping and vertical caret tracking |
| Integer | ASCII digits and an optional leading minus |
| Decimal | Integer syntax plus one decimal point |
| Address | Native address layout with dedicated period and slash |
| Password | Masked field, exact targeting, no copy, cut or undo history |

Numeric modes start on the native number page. They accept intermediate
states such as a lone minus while typing. Validate the finished value and
range on submission. Assign a `proc(before, replacement, after: string) -> bool`
to editor.validate for app rules. Rejection preserves the old selection and
value. Keep validators side-effect free.

The password mode masks the field and omits prior text from keyboard targeting.
The native keyboard can still show a pressed letter. The app owns the plaintext
buffer. Masking provides no secure storage or guarantee of memory erasure.

### Editing commands

| Operation | API |
| --- | --- |
| Load or inspect | set_text validates, clears history and resets changed. text returns a borrowed UTF-8 string valid until the next edit. |
| Select | selection returns ordered byte offsets. select_range accepts anchor and cursor on grapheme boundaries in either direction. select_all selects the field. |
| Move | move_cursor supports Left, Right, Word_Left, Word_Right, Line_Start, Line_End, Start and End. Pass extend = true for selection. Word movement uses whitespace boundaries. |
| Move vertically | move_vertical takes a Field and a signed number of wrapped rows. Route HID up/down with the same layout as the drawn field, as Notes does. |
| Modify | insert replaces the selection. erase removes the selection or one grapheme. Optional forward and word arguments change direction or deletion size. |
| Undo | Supply a separate history slice at least as large as buffer for one undo and redo. A new edit discards redo. |
| Copy, cut and paste | copy_selection writes into a separate app-owned byte slice and returns a borrowed string and success flag. Pass cut = true to remove the selection. Paste with insert. |

Capacity and cursor offsets are measured in UTF-8 bytes. Movement and deletion
use Odin's grapheme iterator, including combining marks and joined emoji.
Font coverage and text shaping depend on the native typeface. The layout
assumes left-to-right text. No system clipboard or input-method composition
API is exposed by this package. The clipboard in Notes stays in the process.

For hardware keyboards, Violet TEXT events supply characters. The wrapper
also handles its Enter and Backspace events, plus HID codes for left/right,
Shift selection, Home, End, forward Delete, Tab and Escape when delivered.
The Preview probe injects these events. Physical Bluetooth input requires a
separate device test.

## Layout and persistence

Use ui.rect to convert Studio points into pixel bounds. Use the same Field
for input and drawing. ui.field initializes the colors, placeholder and text
role. The caret stays visible by scrolling a single line horizontally or a
multiline field by wrapped rows. Use keyboard_top in logical points to size the
body and position controls. It returns 800 when blurred. Give the field room
for at least one full line of the selected role.

Notes holds six notes, each with a 100-byte title and 4096-byte body. It saves
after a short idle interval, on Done, on losing focus and on exit. It alternates
`/data/sdknotes.book.a` and `/data/sdknotes.book.b` using violet/fs snapshots.
The sample refuses to overwrite an unreadable notebook. Delete requires a
second tap. Old snapshots can retain previous text, including deleted notes.
Use a distinct app ID and storage prefix when adapting it.

[Preview checks](../../tests/compat/native/editor.odin) run with
`./preview.sh tests/compat/native sdkcpui native` or the full `./compat.sh`.
They use the separate sdkcpui.test journal and never open the Notes notebook.

## Centering input text

Give `field` the full vertical bounds of a single-line control, inset horizontally for padding. For a 48-point input starting at y = 100, use `ui.field(ui.rect(24, 100, 312, 48), "Search")`. Remove old manual top offsets. Studio centers the placeholder, text, selection and caret within those bounds. It caches representative glyphs by style for regular, numeric and masked text, so edits do not shift the baseline. The field must be at least one native line high. Multiline fields start at the top and keep native line spacing and scrolling.

The [Preview checks](../../tests/studio/optical_linux.odin) measure the actual rendered positions for text, addresses, numbers, password masks, hints, selections and carets. They also verify the top-aligned multiline layout.
