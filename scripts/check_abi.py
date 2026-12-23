"""Compare declarations with the user's installed VioletOS ABI, without Rust."""
import os
import re
import subprocess
from pathlib import Path

root = Path(__file__).resolve().parents[1]
repo = Path(os.environ.get("VIOLET_OS", Path.home() / "Developer/VioletOS"))
source = (repo / "runtime/open/abi.rs").read_text()
out = root / "build/abi"
out.mkdir(parents=True, exist_ok=True)
lines = ["package main", 'import r "../../violet/raw"', "main :: proc() {"]
paths = []
constants = re.findall(r"pub const (\w+): [^=]+ = ([^;]+);", source)
for key, value in constants:
    if key.startswith("DEV_"):
        name = {"MIC":"Microphone", "SYS":"System", "BIO":"Biometrics"}.get(key[4:], key[4:].title())
        if not re.fullmatch(r'"/dev/violet/[a-z]+"', value):
            raise ValueError(value)
        paths.append(f"assert(string(r.PATHS[.{name}]) == {value})")
        continue
    if not re.fullmatch(r"[0-9a-fA-F_x <]+", value):
        raise ValueError(value)
    expr = f"r.{key}"
    for prefix, enum in [("EVENT_", "Event_Kind"), ("KEY_", "Key"), ("LIFECYCLE_", "Lifecycle"), ("AUDIO_FMT_", "Audio_Format")]:
        if key.startswith(prefix):
            item = key[len(prefix):].replace("TOUCH_SLOT","SLOT").replace("VOL_","VOLUME_")
            if enum != "Audio_Format":
                item = item.title()
            expr = f"int(r.{enum}.{item})"
    lines.append(f"#assert({expr} == {value})")
structs = re.findall(r"pub struct (\w+) \{([^}]+)\}",source)
for name,body in structs:
    typ = "r." + re.sub(r"(?<!^)([A-Z])",r"_\1",name)
    pos = 0
    alignment = 1
    for field,bits in re.findall(r"pub (\w+): [ui](\d+)",body):
        width = int(bits)//8
        alignment = max(alignment,width)
        pos = (pos+width-1)//width*width
        lines.append(f"#assert(offset_of({typ},{field}) == {pos})")
        lines.append(f"#assert(size_of({typ}{{}}.{field}) == {width})")
        pos += width
    lines.append(f"#assert(size_of({typ}) == {(pos+alignment-1)//alignment*alignment})")
if len(constants)<40 or len(structs)<7:
    raise ValueError("Unrecognized runtime ABI")
(out/"main.odin").write_text("\n".join(lines+paths+["}"]))
subprocess.run(["odin","run",str(out),f"-out:{out}/verify"],check=True)
print(f"Checked {len(constants)} constants and {len(structs)} records")
