# violet/assets

A single-owner cache for app resources. Load embedded files with Odin's
`#load`, use `assets.resource("art/icon.png")` for [bundled files](../../PACKAGING.md), or use an app-owned path through violet/fs. No asset server or
additional build step is required. [Orbit](../../examples/orbit/main_linux.odin)
loads one transparent sprite sheet and borrows four tiles.

```odin
import assets "../../violet/assets"

// The store must outlive the drawing loop.
store: assets.Store
if assets.init(&store) != .NONE {return}
defer assets.destroy(&store)
h, err := assets.load_image(&store, assets.embedded("worlds", #load("worlds.png")))
if err != .NONE {return}
defer assets.release(&store, h)
sheet, ok := assets.image(&store, h)
if !ok {return}
sprite, found := assets.tile(sheet, 64, 64, 0)
if found {assets.blit(canvas, sprite, {80, 100, 128, 128})}
```

| Loader and accessor | Payload |
| --- | --- |
| load_bytes and bytes | Owned copy for arbitrary binary data, fonts or encoded music |
| load_text and text | Validated UTF-8 string |
| load_image and image | 8-bit grayscale, grayscale-alpha, RGB or RGBA decoded into native 0xAARRGGBB pixels. Preview fixtures cover PNG, JPEG, BMP, QOI, PPM and TGA. |
| load_sound and sound | Decoded 48 kHz stereo PCM for violet/audio. Hold the handle until all voices stop. |

All loaders take a Source, such as `assets.file("myapp.level")`. Names
are cache keys, scoped by resource kind. A repeated load of the same kind and
name reuses the cached payload even when the input changes. Release all users
and call unload before reloading changed content. Reads and decoding are
synchronous. Prefer loading before gameplay. Confine each Store to one thread.

- Each successful load or retain adds a reference. Balance with release.
  Returned slices, strings, canvases and sounds borrow store memory. Treat
  them as immutable and never free them individually. The last release
  invalidates that handle. A later load gets a fresh handle. Destroy releases
  all entries, including pinned ones. Stop playback and destroy any music
  decoder referencing cached bytes first.
- init takes an optional positive byte budget and allocator. Defaults are
  16 MiB and context.allocator. The cache holds 64 entries. It evicts unused
  entries in least-recently-used order. trim drops unpinned entries down to a
  target size, zero by default. Call it on low memory. stats reports resident
  entries, pinned entries, payload bytes and budget.
- The budget measures retained payload and caps each input. It excludes
  names, allocator overhead and transient decoder memory. Use trusted
  resources. Image decoding can allocate before the decoded dimensions are
  checked. Oversized input may return .EFBIG. Pinned entries can prevent new
  loads with .ENOSPC. Unloading a live entry returns .EBUSY.
- region and tile borrow a strided rectangle. tile uses a zero-based row-major
  index and ignores partial edge cells. blit handles destination clipping,
  nearest-neighbor scaling, straight-alpha blending and optional 0–255 opacity
  on an opaque canvas. Use distinct source and destination storage.

For music, load_bytes, borrow the slice and call audio.load_music. Keep the
handle pinned through audio.unload_music. See the [audio guide](../audio/README.md).
