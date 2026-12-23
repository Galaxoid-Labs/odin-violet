import json
import os
from pathlib import Path
import subprocess
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch

import distribution as dist
import package_app as pkg
import project


class Releases(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="release test ")
        self.addCleanup(temp.cleanup)
        self.app = Path(temp.name) / "ovtrial"
        project.create(self.app, "ovtrial", template="blank", shared_sdk=True)
        self.cfg = json.loads((self.app / "violet.json").read_text())

    def test_new_repository(self):
        path = self.app.parent / "app"
        with self.assertRaises(ValueError):
            project.create(path, "ovtrial", repository="owner/wrong", shared_sdk=True)
        self.assertFalse(path.exists())
        project.create(path, "ovtrial", repository="owner/violetos-ovtrial", shared_sdk=True)
        self.assertEqual(json.loads((path / "violet.json").read_text())["repository"], "owner/violetos-ovtrial")

    def test_identity(self):
        for repo, expected in [
            ("org/VioletOS-OVTRIAL", "ovtrial"), ("org/violet-ovtrial", "ovtrial"),
            ("org/a..b", "a-b"), ("org/a-.b", "a-b"), ("org/skybreak-arena", "skybreak"),
            ("org/abcdefghijklmn", "abcdefghijkl"), ("org/_abc-", "abc")]:
            self.assertEqual(dist.store_id(repo), expected)
        for repo in ["", "org", "org/path/path", "org/..", "org/repo.git", "org/mismatch"]:
            with self.assertRaises(ValueError):
                dist.validate(self.app, self.cfg, repo)

    def test_release_validation(self):
        dist.validate(self.app, self.cfg, "org/ovtrial")
        for changes in [dict(version="../oops"), dict(title="Changed"), dict(repository="org/other"),
                        dict(capabilities=["net"]), dict(capabilities=["net", "net"], why="Test")]:
            cfg = dict(self.cfg, **changes)
            (self.app / "violet.json").write_text(json.dumps(cfg))
            with self.assertRaises(ValueError):
                dist.validate(self.app, cfg, "org/ovtrial")
        (self.app / "project.odin").unlink()
        for name in ("store", "python", "home", "weather"):
            cfg = dict(self.cfg, id=name)
            (self.app / "violet.json").write_text(json.dumps(cfg))
            with self.assertRaises(ValueError):
                dist.validate(self.app, cfg, "org/" + name)

    def test_source(self):
        (self.app / ".env").write_text("private")
        (self.app / "build").mkdir()
        (self.app / "build/debug.odin").write_text("private")
        (self.app / "resources/hello.txt").write_text("hello")
        with patch.object(dist, "ROOT", Path(self.app.parent) / "missing"):
            with self.assertRaises(ValueError):
                list(dist.source_files(self.app, self.cfg))
        out = Path(self.app.parent) / "restore"
        out.mkdir()
        for name, content, _ in dist.source_files(self.app, self.cfg):
            target = out / name
            target.parent.mkdir(exist_ok=True, parents=True)
            target.write_bytes(content)
        self.assertFalse((out / "app/.env").exists())
        self.assertFalse((out / "app/build/debug.odin").exists())
        self.assertEqual((out / "app/resources/hello.txt").read_text(), "hello")
        self.assertIn('"../odin-violet/', (out / "app/main_linux.odin").read_text())
        subprocess.run(["odin", "check", out / "app", "-target:linux_arm64"], check=True)

    def test_artifacts(self):
        elf = self.app / "input"
        elf.write_bytes(b"fixture")
        bundle = self.app / "ovtrial.vbdl"
        pkg.pack(self.app, "ovtrial", "native", elf, bundle, dist.OS / "tools/vbundle.py")
        opts = SimpleNamespace(preview=False, probe=False, send=False, location="0x04000000")
        dist.store(bundle, "org/ovtrial", opts)
        root = self.app / "store/1.0.0"
        asset = root / "ovtrial-aarch64.vbdl"
        self.assertEqual(asset.read_bytes(), bundle.read_bytes())
        self.assertEqual((root / "SHA256SUMS").read_text(), f"{pkg.checksum(asset)}  {asset.name}\n")
        with patch.object(dist, "verify_asset"), patch.object(dist.subprocess, "run") as run:
            dist.phone(bundle, opts)
            run.assert_not_called()
            opts.send = True
            dist.phone(bundle, opts)
            self.assertEqual(run.call_args.args[0][-1], "bundle-push=ovtrial:ovtrial")
        asset.write_bytes(b"changed")
        with self.assertRaises(ValueError):
            dist.store(bundle, "org/ovtrial", opts)
        with self.assertRaises(ValueError):
            dist.verify_asset(asset, pkg.verify(bundle))

    def test_live_listing(self):
        info = dict(version="1.0", bytes=23, sha256="a" * 64)
        repo = "org/ovtrial"
        asset = Path("ovtrial-aarch64.vbdl")
        meta = dict(full_name=repo, private=False, topics=["violetos"])
        file = dict(name=asset.name, size=23, state="uploaded", digest="sha256:" + info["sha256"])
        releases = [dict(tag_name="v1.0", assets=[file])]
        with patch.object(dist, "github_json", side_effect=[meta, releases]):
            self.assertEqual(dist.live_listing(repo, asset, info), releases)
        for update in [dict(size=11), dict(digest=None), dict(state="new"), dict(name="old.zip")]:
            changed = [dict(tag_name="v1.0", assets=[dict(file, **update)])]
            with patch.object(dist, "github_json", side_effect=[meta, changed]), self.assertRaises(ValueError):
                dist.live_listing(repo, asset, info)

    def test_preview_collision(self):
        ram = self.app / "emulator/sessions/test/guest.ram"
        ram.parent.mkdir(parents=True)
        ram.touch()
        with patch.dict(os.environ, VIOLET_AGENT_SUPPORT_DIR=str(self.app)), \
                patch.object(dist.subprocess, "check_output") as listing, \
                patch.object(dist.subprocess, "run") as run:
            for builtin, replace in [(True, True), (False, False)]:
                listing.return_value = json.dumps(dict(apps=[dict(name="ovtrial", builtIn=builtin)]))
                with self.assertRaises(ValueError):
                    dist.preview(self.app / "test", self.cfg, replace)
            run.assert_not_called()


if __name__ == "__main__":
    unittest.main()
