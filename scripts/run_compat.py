#!/usr/bin/env python3
"""Build and run the SDK probes. Only fresh process output counts."""
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time

profile = Path(os.environ.get("VIOLET_AGENT_SUPPORT_DIR", Path.home() / "Library/Application Support/Violet Agent"))
log = profile / "emulator/logs/runtime.log"
out = Path("build/compatibility")
out.mkdir(parents=True, exist_ok=True)
suites = [
    ("tests/compat", "sdkcompat", "core"),
    ("tests/fs", "sdkfsprobe", "core"),
    ("tests/app", "sdkapptest", "core"),
    ("tests/audio", "sdkaudiotest", "core"),
    ("tests/async", "sdkasync", "core"),
    ("tests/compat/raylib", "sdkcpray", "raylib"),
    ("tests/compat/sdl3", "sdkcpsdl", "sdl3"),
    ("tests/compat/native", "sdkcpui", "native"),
    ("tests/compat/compositor", "sdkcpcomp", "native"),
    ("tests/network", "odnetlab", "core"),
]

def ctl(*args):
    root = Path(os.environ.get("VIOLET_OS") or Path.home() / "Developer/VioletOS")
    reply = subprocess.check_output(
        ["scripts/python.sh", str(root / "tools/violet_emu.py"), "ctl",
         "--support-dir", str(profile), *args], timeout=30)
    return json.loads(reply)


def cleanup(apps, errors):
    try:
        if not ctl("status").get("running"):
            raise ValueError("Preview is not running")
        installed = {item["name"]: item for item in ctl("apps", "list")["apps"]}
    except (OSError, subprocess.SubprocessError, ValueError, KeyError) as err:
        errors.append(f"Cannot inspect Preview for cleanup: {err}")
        return
    for name in apps:
        item = installed.get(name)
        if not item:
            continue
        if item.get("builtIn", True) or item.get("title") != name:
            errors.append(f"Skipped unexpected app at probe ID {name}")
            continue
        try:
            reply = ctl("apps", "uninstall", name)
            if not reply.get("ok"):
                raise ValueError(reply.get("message", "uninstall failed"))
            print(f"Removed Preview probe {name}", flush=True)
        except (OSError, subprocess.SubprocessError, ValueError) as err:
            errors.append(f"Could not remove {name}: {err}")


def run(path, app, backend):
    print(f"Running {path} in Preview", flush=True)
    start = log.stat().st_size if log.exists() else 0
    with (out / f"{app}.build.log").open("wb") as f:
        subprocess.run(["./preview.sh", path, app, backend], stdout=f, stderr=subprocess.STDOUT,
                       check=True, timeout=300)
    deadline = time.monotonic() + 120
    prompt = False
    while time.monotonic() < deadline:
        with log.open("rb") as stream:
            stream.seek(start)
            text = stream.read().decode(errors="replace")
        launch = re.search(rf"started /apps/{app}/bin/{app} as pid (\d+)", text)
        if launch:
            pid = launch[1]
            text = text[launch.end():]
            if not prompt and f"policy: {app}" in text:
                print(f"Check Preview for a permission prompt for {app}", flush=True)
                prompt = True
            done = re.search(rf"{app} \(pid {pid}\) exited with status (\d+)", text)
            if done:
                text = text[:done.start()]
                lines = [s for s in text.splitlines() if s.startswith(("ODCOMPAT ", "NETWORK "))]
                (out / f"{app}.log").write_text("\n".join(lines)+"\n")
                if done[1] != "0":
                    raise ValueError(f"exit {done[1]}")
                if app == "odnetlab":
                    if "NETWORK all checks passed" not in lines:
                        raise ValueError("missing network success marker")
                    return {f"network.{name}":"PASS" for name in re.findall(r"^NETWORK (\w+) true$",text,re.M)}
                results = {key:state for state,key in re.findall(r"^ODCOMPAT (PASS|FAIL) (\S+)$",text,re.M)}
                end = re.search(r"^ODCOMPAT END (\d+) (\d+)$",text,re.M)
                if "ODCOMPAT BEGIN" not in lines or not end or [list(results.values()).count(s) for s in ("PASS","FAIL")] != list(map(int,end.groups())):
                    raise ValueError("incomplete or duplicate results")
                return results
        time.sleep(.25)
    raise TimeoutError("no completed fresh process in runtime.log")

results = {}
errors = []
if sys.argv[1:] == ["--cleanup"]:
    cleanup([app for _, app, _ in suites], errors)
    for err in errors:
        print(err, file=sys.stderr)
    sys.exit(bool(errors))

# Preview has a fixed app limit. Release each slot before installing the next probe.
for suite in suites:
    try:
        results.update(run(*suite))
    except (OSError, subprocess.SubprocessError, ValueError, TimeoutError) as err:
        errors.append(f"{suite[1]}: {err}")
    finally:
        cleanup([suite[1]], errors)

report = out / "runtime.tsv"
report.write_text("".join(f"{k}\t{v}\n" for k,v in sorted(results.items())))
print(f"{sum(v == 'PASS' for v in results.values())}/{len(results)} passed. See {report}")
for key, status in sorted(results.items()):
    if status == "FAIL":
        print(f"  failed: {key}")
baseline = Path("tests/compat/baseline.tsv")
expected = dict(line.split() for line in baseline.read_text().splitlines())
for key in sorted(results.keys() | expected.keys()):
    if expected.get(key) != results.get(key):
        errors.append(f"{key}: {expected.get(key)} -> {results.get(key)}")
for err in errors:
    print(err, file=sys.stderr)
sys.exit(bool(errors))
