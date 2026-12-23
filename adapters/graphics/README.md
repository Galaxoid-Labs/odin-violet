# Drawing with raylib and SDL3

Use [Hello](../../examples/hello/main.odin) for raylib or
[Tiles](../../examples/tiles/main.odin) for SDL3. Both use Odin vendor
bindings, the Violet app loop and a shared frame submission path.
No Odin, SDL, raylib or VioletOS source checkout is patched.

Run `./preview.sh hello` or `./preview.sh tiles`. Tap the planet or the
mint tile. Each presentation logs its path and eligible vertex count.
New projects can start from `./violet.sh new ../game --backend raylib`
or `--backend sdl3` and run `./run.sh watch`.

## Shaders and render targets

Read [GLSL fragment shaders](SHADERS.md) for custom effects and offscreen
rendering. Tap the planet or hit the active tile to toggle the CPU shader
pass. The unshaded path still validates GPU geometry. Shader frames can log
.Software with zero queued vertices because the fragment pass has already
written the target.

## Fonts and images

Raylib supports LoadFontFromMemory, MeasureTextEx, DrawTextEx and
UnloadFont for TrueType data. Keep the font alive while drawing.
See [the custom font check](../../tests/compat/raylib/shader.odin).
The SDL3 backend links vendor:sdl3/image and vendor:sdl3/ttf on demand.
The first build fetches SDL3_image 3.4.8 and SDL3_ttf 3.2.2 with the
pinned FreeType submodule. See [the SDL checks](../../tests/compat/sdl3/addons.odin)
for PNG decoding, font measurement and rendering from embedded data.
Use IOFromConstMem to avoid filesystem dependencies. Keep the backing
bytes alive until the stream closes. The compact build uses stb_image
and disables AVIF, TIFF, WebP, HarfBuzz and PlutoSVG. Complex shaping
and color emoji are outside this configuration.

## Choose a mode

Pass a mode to the raylib adapter's init or SDL3 adapter's create.
The default is .Software. The demos select .Validate.

| Mode | Behavior |
| --- | --- |
| .Software | Draw into the Violet display using SDL's software renderer. |
| .Validate | For an eligible frame, build the Adreno command stream with placeholder addresses, check draw length, vertex buffer bounds and clear state, then draw using software. No device submission. |
| .Adreno | Experimental. Probe for the A610 and submit eligible frames. Fall back to software when unavailable or unsupported. |

Call `vr.path()` or `vs.path(surface)` after a successful present.
Only .Adreno means that submission, fence wait and the Violet presentation
ioctl all succeeded. A successful ioctl can still be ignored for a hidden
app. Check visible output independently. `vr.vertices()` and
`vs.vertices(surface)` give the collected vertex count. A nonzero count
alone is insufficient to establish GPU use. Neither rendering speed nor
output has been verified on a physical phone.

## Raylib

Use `import rl "vendor:raylib"` and `import vr "../../adapters/raylib"` in
an SDK example. Inside app.run initialize with
`vr.init(a.display.canvas, .Validate)`, check the boolean result, call
`vr.present(&a.display)` from the present callback and call vr.shutdown
during shutdown. Keep the display alive for that entire interval.

```odin
rl.BeginDrawing()
rl.ClearBackground({16, 16, 37, 255})
rl.DrawCircle(360, 800, 96, {25, 200, 40, 255})
rl.DrawRectangle(32, 80, 60, 60, {255, 30, 10, 255})
rl.DrawText("Violet", 32, 180, 36, {255, 255, 255, 255})
rl.EndDrawing()
```

DrawText uses a textured font and selects software for this frame. Remove
that line to try geometry alone. Use normal raylib RGBA colors. The older
vr.image and vr.ink are still available for CPU ImageDraw operations on a
borrowed BGRA display. Never resize or unload that borrowed image.

The adapter supplies a 2D subset of rlgl to upstream rshapes, rtextures
and rtext. It batches vertices into SDL geometry, supports Camera2D,
scissoring, default font drawing and in-memory textures. Use
LoadTextureFromImage with one mip level and uncompressed 8-bit grayscale
through RGBA8 formats. Check the texture ID before use. UpdateTexture,
DrawTexture, DrawTexturePro and UnloadTexture work with adapter textures.
Release textures before shutdown. The table holds 254 user and font
textures combined. Use one renderer on the app thread. app.run owns the
window, event loop and presentation. Skip InitWindow and CloseWindow.
This is a partial raylib backend. 3D, arbitrary GPU shader programs,
mipmap generation and general OpenGL calls are outside its scope.

## SDL3

Use `import s "vendor:sdl3"` and `import vs "../../adapters/sdl3"`.
Create the surface with `surface, ok := vs.create(a.display.canvas, .Validate)`.
Keep it in app state, check ok, and use its renderer normally.

```odin
r := surface.renderer
s.SetRenderDrawColor(r, 16, 16, 37, 255)
s.RenderClear(r)
s.SetRenderDrawColor(r, 255, 30, 10, 255)
rect := s.FRect{32, 80, 60, 60}
s.RenderFillRect(r, &rect)
```

Check SDL return values in production. Call
`vs.present(surface, &a.display)` once from the app present callback.
Destroy user textures, then call `vs.destroy(&surface)` before the display
closes. Calling SDL RenderPresent, FlushRenderer or readback directly
can consume the queue before the adapter sees it. This adapter uses the
SDL 3.4.18 software queue as input. It does not implement SDL_GPU,
SDL's Vulkan driver or an OpenGL context.

## Experimental Adreno path

The checked target is the Moto G Play 2024 with the VioletOS Adreno
service active, chip ID 0x06010001. Preview exposes no compatible device.
The Moto G Pure has a different GPU. The build reads the local
targets/moto-g-play-2024/gpu-apps/gputest/main.c from VIOLET_OS.
[scripts/gpu_template.py](../../scripts/gpu_template.py) checks the source
digest before reusing the sample's fixed pipeline and shader words. A
missing or changed file disables encoding and device submission. Review
changes to the ABI and command builder before updating the digest.
The encoding tests require that known source. Recheck SDL's private
queue layout and fixed-point conversion before updating SDL.

For eligible frames:

1. Clear the complete 720 × 1600 target with an opaque color. Redraw all
   content every frame. Direct canvas access and GPU presentation use
   different backing buffers. Do not rely on previous CPU pixels.
2. Use full viewport, no clipping and at most 65,535 vertices after
   tessellation. The collector accepts filled rectangles and untextured
   triangles with opaque or standard source-over colors. Blended vertices
   are premultiplied. Alpha must be constant per triangle.
3. Unsupported operations such as texture copies, font glyphs, clips,
   thin line commands, other blending and partial updates use software
   for the queue. Avoid intermediate flushes or texture changes mid-frame.
4. On the phone the backend allocates GEM buffers, uploads the vertex
   data and command stream, submits the draw, waits on its fence and
   requests VIOLET_PRESENT. On failure it retains SDL's original commands
   for software rendering and stops attempting submissions on that renderer.
   Recreate the renderer to retry. This first implementation waits
   synchronously and makes no speedup guarantees.

For a first handset test, change .Validate to .Adreno in an example,
build a normal bundle and check a foreground frame against .Software.
Verify orientation, channel order, edges, blending, repeated taps and
pause/resume. Record the path and frame time separately. Do not assume a
working shader or performance improvement from a successful build.

## Checks

`./test.sh` runs [the host mock](../../tests/graphics/mock.c) against the
submission code, including chip filtering, boundary sizes, resizing, eight
error cases and cleanup. `./compat.sh` runs the [raylib](../../tests/compat/raylib/draw.odin)
and [SDL3](../../tests/compat/sdl3/draw.odin) probes in Preview. They
inspect software pixels, check generated command metadata and explicitly
exercise the no-device fallback. The mock issues no real device requests.
