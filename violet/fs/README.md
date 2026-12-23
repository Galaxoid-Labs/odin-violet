# File storage in Odin

[Operations](fs.odin) · [Persistence](persistence.odin) · [Usage](usage.odin) · [Tally app](../../examples/files/main_linux.odin) · [Preview checks](../../tests/fs/main_linux.odin)

Use `import fs "../../violet/fs"` from an SDK example or `import fs "violet/fs"` with a local copy of violet. This package uses POSIX descriptors and works with any SDK graphics backend. There is no Rust dependency. It avoids the /proc/self/fd and statx dependencies of core:os on the tested build.

## Paths and errors

Names start with your application ID and are relative to /data. For an app installed as myapp, use `myapp/state.json` or `myapp.state`. Call mkdir_all before writing into a folder. A file and a directory cannot have the same path. Violet enforces app ownership. No additional manifest capability is needed.

Paths must fit in 1,024 bytes including /data/, with at most 255 bytes per component. Leave space for suffixes. The wrapper rejects absolute names, empty components, NUL, traversal, a leading dot and trailing slashes. Keep journals and temporary siblings separate from unrelated files.

Use `.NONE` for success. Common errors include .ENOENT for missing data, .EEXIST for an occupied name, .EFBIG for the configured size bound, .ENOBUFS for short output storage, and .EINVAL for invalid input. Always handle close, write and sync failures. A failed operation can already have affected its target, especially if a sync failed after publication.

## Settings

```odin
import fs "../../violet/fs"

Settings :: struct {
    volume: int,
    muted: bool,
}

save_preferences :: proc(value: Settings) -> fs.Error {
    fs.mkdir_all("myapp") or_return
    return fs.save_json("myapp/state.json", value)
}

load_preferences :: proc() -> (value: Settings, err: fs.Error) {
    err = fs.load_json("myapp/state.json", &value)
    if err == .ENOENT {return {volume = 70}, .NONE}
    return
}
```

The JSON helpers use core:encoding/json. Codec errors map to .EINVAL. Decode into fresh storage and only adopt the result on success. For records with dynamic members, use an appropriate allocator and release those members when done. Use the Odin codec directly if detailed parse errors matter.

## Choosing a write strategy

| Operation | Behavior |
| --- | --- |
| `write_file(name, bytes)` | Create an exclusive sibling ending in .tmp, write and sync it, close it, rename over the destination and sync the published file. An existing sibling causes .EEXIST. |
| `copy_file(from, to)` | Use the same replacement path and a 16 KiB transfer buffer. Source and destination must differ. |
| `append_file(name, bytes)` | Open for append, write and close. For explicit durability use open, write, flush and close. |
| `save_snapshot(name, bytes, limit)` | Alternate between name.a and name.b. Write and sync the older slot, retaining the other. Use one writer per journal. |
| `load_snapshot(name, dst, limit)` | Validate both files and return the newest intact payload as a slice of dst, its generation and an error. |

Replacement protects an existing destination from an incomplete temporary write. Use one writer per destination. An interrupted save may leave a .tmp sibling. Inspect it and the destination before removing it. Never assume the sibling is disposable or use the reserved name for another file.

Journal files have a 16-byte header with CRC32, the OVJ1 tag and a little-endian 64-bit generation. CRC32 detects accidental damage. It provides no confidentiality or authentication. Missing slots yield .ENOENT, two unusable slots yield .EIO, and one corrupt slot plus one valid slot recovers the valid generation. Oversized files and I/O errors are reported to avoid silently reverting to an older save. Both slots may exist simultaneously, so budget memory and storage accordingly. This format is specific to odin-violet.

```odin
save_progress :: proc(bytes: []byte) -> fs.Error {
    return fs.save_snapshot("myapp.game", bytes)
}

resume_progress :: proc(buf: []byte) -> (data: []byte, generation: u64, err: fs.Error) {
    return fs.load_snapshot("myapp.game", buf)
}
```

## Streaming and directories

- `read_file(name, limit, allocator)` returns owned bytes. Delete with the same allocator. The default limit for reads and snapshots is 4 MiB. The default is a defensive allocation bound. Actual capacity depends on the device. A concurrent size change can produce an error.
- `open(name, mode)` supports .Read, .Update (existing), .Create (read/write without truncation), .Replace (truncate immediately), .Append and .Exclusive (create only). Close exactly once with `close(&f)`. Treat copied handles as borrowed.
- `read(f, dst)` returns a count and error. A zero count on a nonempty buffer with .NONE means EOF. `read_exact` treats early EOF as .EIO. `write` loops until all bytes are sent or an error occurs.
- `seek(f, offset, origin)` supports .Start, .Current and .End. `read_at` and `write_at` take a slice and a byte offset and return counts. Handle short transfers. Use .Update or .Create for positional writes. Other operations include truncate, flush, file_info, stat, exists, rename and remove.
- Use mkdir or mkdir_all to create directories and rmdir to remove an empty directory. Use open_dir, next and close_dir for iteration. Each returned entry name is borrowed until the next call. An empty name with .NONE means the end.
- `usage(root)` counts files, directories including the root, and logical bytes. Traversal depth is bounded at 32. It cannot predict remaining app quota or free volume space. Handle .EDQUOT and .ENOSPC from the OS. Use violet/async for expensive traversal and large transfers.

## Try it

Run `./preview.sh files`. Tap Add one, Save and exit, then launch SDK Tally again. It stores only the count in sdktally.count.a and sdktally.count.b. Unsaved edits are discarded on quit.

Run `./preview.sh tests/fs sdkfsprobe core` for the isolated probe, or `./compat.sh` for the whole suite. The probe reserves sdkfsprobe.test and refuses to start if it already exists. Its checks include replacement and copying of 70,000 bytes, directory iteration, JSON, and simulated torn or damaged saves. Tally was also tested across three fresh Preview processes. Power interruption, full-disk behavior, actual quota exhaustion and physical hardware remain untested.
