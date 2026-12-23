#!/usr/bin/env python3
"""Type-check installed Odin core packages independently of Preview execution."""
import concurrent.futures
import pathlib
import subprocess

root = pathlib.Path(subprocess.check_output(["odin", "root"], text=True).strip())
out = pathlib.Path("build/compatibility/core")
out.mkdir(parents=True, exist_ok=True)
packages = sorted({p.parent for p in (root / "core").rglob("*.odin")})

def check(package):
    name = str(package.relative_to(root / "core"))
    try:
        run = subprocess.run(["odin", "check", str(package), "-target:linux_arm64",
                              "-no-entry-point", "-thread-count:2"],
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
        log = run.stdout.decode(errors="replace")
        status = "checked" if run.returncode == 0 else "rejected"
    except subprocess.TimeoutExpired:
        log, status = "timeout", "timeout"
    (out / (name.replace("/", "--") + ".log")).write_text(log)
    return name, status

with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
    rows = list(pool.map(check, packages))
(out.parent / "core.tsv").write_text("".join(f"{name}\t{status}\n" for name,status in rows))
print(f"{sum(s == 'checked' for _,s in rows)} of {len(rows)} core directories checked. See {out.parent}/core.tsv")

baseline = dict(line.split() for line in pathlib.Path("tests/compat/core.tsv").read_text().splitlines())
now = dict(rows)
for key in sorted(now.keys() | baseline.keys()):
    if now.get(key) != baseline.get(key):
        print(f"Core inventory change {key}: {baseline.get(key)} -> {now.get(key)}")
if not rows or any(status == "timeout" for _,status in rows):
    raise SystemExit("Incomplete core inventory")
