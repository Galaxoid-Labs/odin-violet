# Distributing an Odin app on VioletOS

**Build the app before publishing.** The handset Store in VioletOS checkout `0b23070` can download an ARM64 VBDL from a GitHub release. This path works independently of the Mac companion's Rust/Python source sharing helper. The phone needs no Odin compiler. The commands below prepare local files. Publishing is a separate, public action.

## Start with a matching identity

```sh
./violet.sh new ../glweather --template dashboard --title "GL Weather" --repo Galaxoid-Labs/violetos-glweather
cd ../glweather
./run.sh store --probe --preview
./run.sh verify-store
```

Substitute your own owner and an unused ID. This example creates a sample dashboard. No repository is created. For an existing app add `"repository": "OWNER/violetos-ID"` to violet.json or supply `--repo OWNER/violetos-ID` to store. Older run.sh wrappers discard extra arguments. In that case use `./violet.sh store ../glweather --repo OWNER/violetos-glweather --probe --preview` from the SDK. The same command order applies to other subcommands.

- The runtime's NEW_NAME limit for installs is **12 bytes**. Existing directory records can hold 23. Use 1–12 lowercase ASCII letters, digits, underscores or hyphens, beginning with a letter or digit. Avoid trailing punctuation.
- The Store usually lowercases the repository name, removes a leading violetos- or violet-, converts dots to separators, truncates at 12 characters and trims surrounding hyphens and underscores. A few repositories have special mappings. The owner generally contributes nothing to the ID. Keep the ID stable across updates. Different repositories can collide. The SDK checks the Store mapping, reserved IDs, known catalogue entries and app directories in the checkout. Only the target OS knows its complete reserved set. There is no global uniqueness check here.
- Keep generated APP_ID and APP_TITLE in project.odin aligned with [violet.json](PACKAGING.md). The Store derives its display title from repository metadata and naming conventions. Preview uses the configured title. Check the listing printed by the probe.
- Set a version such as `1.0.0`. The release tools allow up to 64 ASCII letters, digits, dots, underscores and hyphens, starting with a letter or digit. Use the same ID and bump the version for a changed release. The OS does not enforce semantic version ordering.
- Review resources, author, description, icon and permissions. Distribution preflight accepts caps and why directives with a rationale for requested capabilities. Additional handwritten directives need separate review. Keep secrets out of binaries, resources and exported code.

## Prepare and check the binary

| Command | Result |
| --- | --- |
| `./run.sh store` | Fresh release build, ID and metadata checks, size, checksum, VBDL entry point and chunk verification |
| `./run.sh store --probe` | Also runs the local Store's GitHub search parser, ID mapping, release selector, header verifier and streaming code with simulated GitHub data and installer replies |
| `./run.sh store --probe --preview` | Also pushes that exact asset to one running Preview session and launches it |
| `./run.sh verify-store` | Rechecks the staged version and repeats the offline probe without rebuilding |
| `./run.sh verify-store --live` | Reads public GitHub metadata, requires matching topic, tag, asset size and SHA-256, and runs selection against the release response |

The probe uses Cargo offline, the installed Violet Agent dependency cache and a temporary copy of the trusted checkout's Store code. It exposes one internal stream function in that copy. It checks the final byte count and digest command. No OS sources are changed. On another OS revision, review any API drift before relying on this result.

Store Preview refuses to replace an installed ID by default. After checking that an existing app is yours, close its old instance and add `--replace` to the Store Preview command. Built-ins stay protected. Ordinary `./run.sh preview` retains its development update behavior.

Outputs are in the **SDK** at `build/ID/store/VERSION/`.

- `ID-aarch64.vbdl` is the compiled release asset. Preserve the exact filename.
- `SHA256SUMS` covers that asset. Run `shasum -a 256 -c SHA256SUMS` inside the directory.
- `release.json` records repository, tag, metadata, capabilities, resources, byte count and digest. Review it before sharing.

A matching staged release can be reused. If files differ, the SDK refuses to overwrite the version. Keep previous releases for recovery. A rebuilt app can differ across toolchains and checkout paths. Recheck the original staged bytes with verify-store.

## Public release checklist

1. Review the app and distribution rights. Use a public GitHub repository matching the validated name, set its description and add the **violetos** topic. The Store downloader uses the release asset. Source publication is optional for this binary path, subject to your licenses.
2. Create a regular GitHub release tagged `v1.0.0` for version `1.0.0`. Attach `glweather-aarch64.vbdl` directly for the example above. Include SHA256SUMS and release notes as appropriate. Keep only one matching ARM64 payload. The normal package ZIP and bare ID.vbdl lack the Store's required architecture filename. Drafts and prereleases are skipped.
3. After publishing, run `./run.sh verify-store --live`. This contacts api.github.com without authentication. It checks the first stable release among the three returned and fails closed on missing GitHub digests. It checks metadata against local bytes, without downloading the remote binary. Rate limits and publication delays can affect results.
4. Test the GitHub address in the handset Store. Verify launch, permissions, assets, persistent state and an update on real hardware. Topic discovery is bounded by GitHub search rankings, request budgets and cache age. A successful check cannot guarantee indexing or approval.

The reviewed Store path computes SHA-256 as it streams a VBDL, and the runtime checks transfer integrity and bundle metadata. No developer certificate or signing step appeared in this third-party path. Checksums alone do not authenticate a publisher. Protect the GitHub account and release process. System package signing and Chariot backend publishing are separate mechanisms.

## Optional source archive

`./run.sh source` exports `build/ID/ID-VERSION-source.zip` separately. It includes app Odin sources, supported shader files, violet.json, manifest, app LICENSE or LICENSE.md, bundled resources and SDK build sources. SDK imports are rewritten relative to the included SDK. Extract with permissions preserved and run `cd app && ./run.sh package` on a configured Mac. Odin, Violet Agent, matching VioletOS sources and external dependencies remain prerequisites.

Hidden files, build, dist and vendor project directories are excluded. Check custom imports, #load inputs outside resources, extra native libraries and licenses manually. Inspect all files for secrets before sharing. Fixed archive timestamps and sorted inputs make repeated exports stable on the same machine. A source archive rebuild does not guarantee byte-identical compiled output.

## USB development transfer

Run `./run.sh phone --location 0x04100000` with your actual USB location for a dry run. It builds and verifies a fresh bundle and prints the transfer plan. Only adding `--send` sends bytes. This uses the VioletOS fogona-host bundle-push protocol over authorized USB, with the location explicitly selected. Set FOGONA_HOST to the binary path or place it on PATH. Check the phone, ID and backups first. A transfer can replace the installed app. This developer path has no Preview collision check and has not been tested on a physical phone.

## Evidence and boundaries

In Preview the core, Studio, raylib and SDL3 release assets launched after passing the checkout's Store selection and simulated stream. Reinstall protection was exercised. An exported Studio project rebuilt from a separate folder. GitHub response checks used fixtures. No public repository, public release, live Store install, or physical device was used.

Reference code in [VioletOS](https://github.com/Immortal-Protocols/VioletOS/tree/0b23070) includes [Store discovery and download](https://github.com/Immortal-Protocols/VioletOS/blob/0b23070/apps/open/store/src/github.rs), [runtime installation](https://github.com/Immortal-Protocols/VioletOS/blob/0b23070/runtime/open/appstore.rs), [install commands](https://github.com/Immortal-Protocols/VioletOS/blob/0b23070/runtime/open/device.rs), [Mac sharing](https://github.com/Immortal-Protocols/VioletOS/blob/0b23070/companion/mac/scripts/share.py) and [USB push](https://github.com/Immortal-Protocols/VioletOS/blob/0b23070/tools/violet_dev.py).
