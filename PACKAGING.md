# Package an Odin app

From the SDK root, after setup, use a new directory and an unused app ID.

```sh
./violet.sh new ../trailbook --backend native --title "Trail Book"
cd ../trailbook
mkdir -p resources/text
printf 'Hello Violet\n' > resources/text/welcome.txt
./run.sh package
./run.sh inspect
```

Use `./run.sh preview` to install and launch in Violet Agent Preview. The title is passed to Preview during installation. Updating the same ID replaces the installed build. Close any existing non-watch instance first. Watch mode detects changes to resources and violet.json along with code. Restart the watcher after changing IDs.

From the SDK, try `./violet.sh package examples/postcard` and `./violet.sh inspect examples/postcard`. [Postcard](examples/postcard/main_linux.odin) reads [English](examples/postcard/resources/captions/en.md) and [Spanish](examples/postcard/resources/captions/es.md) Markdown from the installed bundle.

## Project settings

Only id and backend are required by violet.sh. The following example assumes you have supplied `resources/art/icon.png`.

```json
{
  "id": "trailbook",
  "backend": "native",
  "title": "Trail Book",
  "version": "1.2.0",
  "description": "Keep a private record of walks.",
  "icon": "art/icon.png",
  "capabilities": ["location"],
  "why": "Show the current position when you tap Locate."
}
```

- Use 1–12 lowercase ASCII letters, digits, underscores or hyphens, starting with a letter or digit. Choose core, native, raylib or sdl3.
- Title defaults to the ID and must fit 23 UTF-8 bytes. Version defaults to 1.0.0. Optional author and description are public. These values are copied to info.json inside the bundle. Version is descriptive and does not enforce upgrade order.
- The icon is a square PNG under resources/. The packager checks the header and dimensions up to 4096 pixels. Use it in your app through the resource catalog. A copy ships in the release ZIP. Current VioletOS Home chooses its own artwork or a user-selected icon. Installing this bundle does not override that choice.
- Omit capabilities and why for an ordinary drawing app. For extra access, use these fields together or supply [manifest.txt](examples/postcard/manifest.txt) at the project root. Mixing the two sources fails the build. JSON capabilities are checked for duplicates, unknown names and system-only permissions. Handwritten manifests are passed through. Read [permissions](APPLICATIONS.md#permissions-and-manifests) for runtime consent.

## Read packaged files

From an SDK example use `import res "../../violet/resources"`. In generated projects follow the existing relative import for violet. Paths are relative to resources/. The build supplies the mount root through VIOLET_BUNDLE_ROOT. A standalone compiler invocation without this setting returns ENOENT for bundle access.

```odin
print_welcome :: proc() {
    data, err := res.load("text/welcome.txt", 4096)
    if err != .NONE {return}
    defer delete(data)
    fmt.println(string(data))
}
```

- `res.load` returns owned bytes. The default limit is 4 MiB. Free with the same allocator. Use open, file_info, read, read_at, seek and close for large assets. Check short reads and errors.
- `meta, err := res.info(context.temp_allocator)` reads the title, ID, version, author, description, backend, icon path and resource list. Copy any fields needed after the temporary allocator resets or use a dedicated arena.
- Pass `assets.resource("art/icon.png")` to assets.load_image. The [asset cache](violet/assets/README.md) also accepts packaged bytes, text and sound. Keep handles pinned while using the returned data. Embedded and packaged assets have separate cache keys.
- Use violet/fs or preferences for writable data. All files in resources/ ship with your app. Keep credentials, private data and development artifacts outside it. Dot files, hidden directories and names ending in ~ are skipped. Symlinks and special files are rejected. Use stable relative paths without empty components or traversal.
- VioletOS aligns nonempty bundle files to 64 KiB. Combine many small assets into atlases or catalogs where appropriate. The packager checks the OS limits of 16,384 entries, 4 MiB of metadata and 512 MiB total. Use Odin's #load for small compile-time constants.

## Store releases

Use [Store distribution](DISTRIBUTION.md) for GitHub releases. Set an optional `repository` in violet.json such as `OWNER/violetos-glweather` with ID `glweather`. Run `./run.sh store --probe` to generate the architecture-qualified VBDL under build/ID/store/VERSION/. New installs enforce 12 bytes even though the storage format accepts longer names.

## Outputs

All artifacts live in the SDK's ignored build/ID/ directory. The build uses VioletOS's own tools/vbundle.py and a clean staging directory on each run.

| Command | Result |
| --- | --- |
| `./run.sh build` | ID-aarch64.elf, ID.vbdl and ID.json |
| `./run.sh inspect` | Check the latest build's size and SHA-256 against ID.json, then show the VioletOS chunk check, entry point, manifest and files |
| `./run.sh package` | Fresh normal build and ID-VERSION.zip containing the VBDL, JSON catalog and optional icon.png |
| `./run.sh watch` | Development build with restart token and continuous rebuilds |

The JSON catalog includes the manifest, resource names, bundle size and checksum. Keep the matching catalog alongside the bundle. The ZIP is for transferring the release. The VBDL is the application payload. Packaging does not sign, publish or deploy a release to a phone.
