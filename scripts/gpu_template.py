"""Generate a local A610 command builder from the checked VioletOS sample."""
from hashlib import sha256
from pathlib import Path
import sys

source = Path(sys.argv[1]) / "targets/moto-g-play-2024/gpu-apps/gputest/main.c"
out = Path(sys.argv[2])
if not source.exists() or sha256(source.read_bytes()).hexdigest() != "5240e009828f3f172e2e90a913f491cb9eadc80e88648056ab3e0840a1b7de0d":
    print("Unknown VioletOS gputest revision. Disabling experimental A610 support.", file=sys.stderr)
    out.write_text("#define OV_A610 0\n")
    sys.exit(0)
src = source.read_text()
header = src[:src.index("static struct bo alloc_bo")]
builder = src[src.index("static uint32_t build_ib1"):src.index("static void write_vb")]
shaders = src[src.index("static const uint32_t ir3_vs"):src.index("memset(shader_vb.ptr")]
changes = {
    "uint32_t ts, uint32_t rt)": "uint32_t ts, uint32_t rt, unsigned count, unsigned rgb, int blend)",
    "emit(96); emit(32);": "emit(count * 32); emit(32);",
    "emit(0x84); emit(1); emit(3);": "emit(0x84); emit(1); emit(count);",
    "emit(0x14); emit(0x15); emit(0x1a);": "emit(rgb >> 16 & 255); emit(rgb >> 8 & 255); emit(rgb & 255);",
}
for old, new in changes.items():
    assert builder.count(old) == 1
    builder = builder.replace(old, new)
# Premultiplied source-over state follows gpu.rs emit_blend. Keep the sample's
# opaque pipeline unmodified when no vertex uses transparency.
builder = builder.replace("/* Draw 3-vertex RGB triangle */", """
    if (blend) {
        emit(pkt4(0x0a989,1)); emit(1);
        emit(pkt4(0x08865,1)); emit(0xffff0001u);
        emit(pkt4(0x08820,2)); emit(0x783); emit(0x01000701);
    }
""")
out.write_text("#pragma once\n#define OV_A610 1\n" + header + builder + shaders)
