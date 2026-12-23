# Set up odin-violet

When a user asks to set up this repository, work from its root and run `./setup.sh`. Read [the SDK skill](skills/odin-violet/SKILL.md) for app development. The skill works directly from this checkout.

- The supported host is an Apple Silicon Mac with Apple Command Line Tools and Violet Agent. If the tools are missing, explain how to finish the Apple installer. If Violet Agent has not finished Quick Start, check whether the user already has VioletOS elsewhere and set VIOLET_OS for that checkout. Do not replace an existing checkout.
- Keep the user's Odin installation. Setup uses the compiler on PATH first. If absent, it downloads a verified compiler under build/tools. Use `source scripts/environment.sh` at the SDK root before standalone Odin commands in a fresh shell. The project scripts do this themselves.
- Use the bundled Python and the available CMake. Setup reads Odin's vendor bindings and fetches the corresponding pinned raylib and SDL3 releases into build/deps. Avoid global package changes. Check the exact version if a new Odin release lacks a pin.
- Verify that tests, ABI checks and all seven app builds pass. Report the selected compiler and native dependency versions. Setup leaves Preview and connected phones alone.
- For requests to show an example, open Preview and run `./preview.sh studio` when ready. Verify a tap on the switch changes the scene. For native Studio controls run `./preview.sh native` and verify the Water counter. The seven sample IDs are listed in build.sh. Do not overwrite unrelated apps, reset storage or flash hardware.
- Read [COMPATIBILITY.md](COMPATIBILITY.md) for standard library limits and verified alternatives. Run `./compat.sh` for the full Preview suite when requested. It installs seven test apps and uses public endpoints. Review runtime.tsv against tests/compat/baseline.tsv before reporting changes.
- For files and persistence read [the filesystem guide](violet/fs/README.md). Run `./preview.sh files` for Tally. Check the saved count after exiting and launching again.
- For networking read [NETWORKING.md](NETWORKING.md). Use `./preview.sh online` for Network Lab. Setup builds it without launching or contacting demonstration endpoints. The network bridge uses the Agent toolchain with pinned Cargo dependencies.
- Setup links the SDK skill for detected Codex and Claude Code installations. Respect ODIN_VIOLET_SKIP_SKILLS=1. Report conflicts and preserve existing files and links.

For concurrency read [violet/async](violet/async/README.md). Keep Odin unchanged. Exercise tests/async and the network.async_udp check when changing loop or pool behavior.
