import hashlib
import json
import os
from pathlib import Path
import shutil
import tempfile
import unittest

import package_app as pkg

ROOT = Path(__file__).resolve().parents[1]
TOOL = Path(os.environ.get("VIOLET_OS") or Path.home() / "Developer/VioletOS") / "tools/vbundle.py"


class Bundles(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="package tests ")
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.assets = self.root / "resources"
        self.assets.mkdir()
        self.config = self.root / "violet.json"
        self.elf = self.root / "main.elf"
        self.elf.write_bytes(b"fixture")
        self.out = self.root / "demo.vbdl"

    def plan(self, **extra):
        self.config.write_text(json.dumps(extra))
        return pkg.plan(self.root, "demo", "core")

    def pack(self):
        pkg.pack(self.root, "demo", "core", self.elf, self.out, TOOL)

    def test_defaults(self):
        info, text = self.plan()
        self.assertEqual((info["id"], info["title"], info["resources"], text), ("demo", "demo", [], ""))

    def test_manifest(self):
        _, text = self.plan(capabilities=["net", "camera"], why="Test capture")
        self.assertEqual(text, "caps: net camera\nwhy: Test capture\n")
        (self.root / "manifest.txt").write_text("caps: mic\n")
        self.assertEqual(self.plan()[1], "caps: mic\n")
        with self.assertRaises(ValueError):
            self.plan(capabilities=["net"])

    def test_validation(self):
        for cfg in [dict(title="a\tb"), dict(title="é"*12), dict(version=12),
                    dict(backend="native"), dict(id="different"), dict(icon="../icon.png"),
                    dict(capabilities=["system"]), dict(capabilities=["net","net"]),
                    dict(why="multi\ncaps: camera")]:
            with self.subTest(cfg=cfg), self.assertRaises(ValueError):
                self.plan(**cfg)

    def test_symlinks(self):
        (self.assets / "escape").symlink_to(self.elf)
        with self.assertRaises(ValueError):
            self.plan()

    def test_icon(self):
        icon = self.assets / "icon.png"
        icon.write_bytes(b"invalid")
        with self.assertRaises(ValueError):
            self.plan(icon="icon.png")
        shutil.copyfile(ROOT / "tests/compat/fixtures/pixel.png", icon)
        self.assertEqual(self.plan(icon="icon.png")[0]["icon"], "icon.png")

    def test_real_bundle(self):
        (self.assets / "lang").mkdir()
        file = self.assets / "lang/é.txt"
        file.write_text("resource body", encoding="utf-8")
        for name in [".env", "secret~"]:
            (self.assets / name).write_bytes(b"unintended")
        (self.root / "ignored").write_bytes(b"unintended")
        self.plan(title="Demo")
        self.pack()
        first = self.out.read_bytes()
        index = json.loads(self.out.with_suffix(".json").read_text())
        self.assertEqual(index["resources"], ["lang/é.txt"])
        self.assertEqual(index["sha256"], hashlib.sha256(first).hexdigest())
        self.assertIn(b"resource body", first)
        self.assertNotIn(b"unintended", first)
        self.pack()
        self.assertEqual(self.out.read_bytes(), first)
        self.assertEqual(pkg.verify(self.out), index)
        self.out.write_bytes(first[:-1] + bytes([first[-1] ^ 1]))
        with self.assertRaises(ValueError):
            pkg.verify(self.out)
        file.unlink()
        self.pack()
        self.assertNotIn(b"resource body", self.out.read_bytes())
        self.assertFalse(list(self.root.glob("stage.*")))


if __name__ == "__main__":
    unittest.main()
