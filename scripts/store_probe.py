"""Offline check against a trusted local VioletOS source tree."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import shutil


def probe(root, os_root, repo, name, listing, bundle, digest):
    with tempfile.TemporaryDirectory(dir=root / "build") as directory:
        tmp = Path(directory)
        (tmp / "src").mkdir()
        (tmp / "Cargo.toml").write_text(
            '[workspace]\n[package]\nname="ov-store-check"\nversion="0.1.0"\nedition="2021"\n'
            '[dependencies]\nviolet={path=' + json.dumps(str(os_root / "apps/lib/violet")) + '}\n')
        source = (os_root / "apps/open/store/src/github.rs").read_text()
        # Expose the stream function only in the temporary test copy.
        (tmp / "src/github.rs").write_text(source.replace(
            "\nfn stream_vbdl_with_ops", "\npub fn stream_vbdl_with_ops"))
        (tmp / "src/main.rs").write_bytes(Path(__file__).with_suffix(".rs").read_bytes())
        (tmp / "fixture.json").write_text(json.dumps(listing))
        owner, slug = repo.split("/")
        result = dict(full_name=repo, owner=dict(login=owner), name=slug, topics=["violetos"])
        (tmp / "search.json").write_text(json.dumps(dict(items=[result])))
        env = os.environ.copy()
        tools = Path(env.get("VIOLET_TOOLCHAIN") or "/Applications/Violet Agent.app/Contents/Resources/toolchain")
        if (tools / "cargo-home").is_dir():
            env["CARGO_HOME"] = str(tools / "cargo-home")
        if not shutil.which("cargo"):
            env["PATH"] = str(tools / "bin") + os.pathsep + env.get("PATH", "")
        subprocess.run(["cargo", "run", "--offline", "--quiet", "--target-dir",
                        root / "build/store-check", "--", repo, name, "fixture.json",
                        bundle.resolve(), digest], cwd=tmp, check=True, env=env)
