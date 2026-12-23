import json
from pathlib import Path
import subprocess
import tempfile
import unittest

import project


class ProjectTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="violet project ")
        self.addCleanup(temp.cleanup)
        self.path = Path(temp.name) / "demo"

    def test_templates(self):
        for backend in project.TEMPLATES:
            with self.subTest(backend=backend):
                path = self.path / backend
                project.create(path, "testapp", backend)
                self.assertEqual(json.loads((path / "violet.json").read_text())["id"], "testapp")
                self.assertEqual((path / "prism.frag").is_file(), backend in ("sdl3", "raylib"))
                self.assertTrue((path / "run.sh").stat().st_mode & 0o100)
                self.assertIn(backend, (path / "README.md").read_text())
                self.assertIn("skills/odin-violet/SKILL.md", (path / "AGENTS.md").read_text())
                self.assertEqual((path / "CLAUDE.md").read_text().strip(), "@AGENTS.md")
                subprocess.run(["odin", "check", path, "-target:linux_arm64"], check=True)

    def test_app_starters(self):
        self.assertEqual(set(project.STARTERS), {
            "blank", "navigation", "database", "network", "settings", "dashboard"
        })
        for name in project.STARTERS:
            with self.subTest(template=name):
                path = self.path / name
                project.create(path, name, title='A "title"', template=name)
                cfg = json.loads((path / "violet.json").read_text())
                self.assertEqual(cfg["backend"], "native")
                self.assertEqual(cfg.get("capabilities", []), ["net"] if name == "network" else [])
                self.assertIn("TEMPLATES.md", (path / "README.md").read_text())
                self.assertNotIn("sdk:", (path / "main_linux.odin").read_text())
                subprocess.run(["odin", "check", path, "-target:linux_arm64", "-vet"], check=True)

    def test_invalid_starters(self):
        for backend, template in [(None, "missing"), ("raylib", "network"), ("core", "blank")]:
            with self.assertRaises(ValueError):
                project.create(self.path, "demo", backend, template=template)
            self.assertFalse(self.path.exists())

    def test_preserve(self):
        self.path.mkdir()
        with self.assertRaises(FileExistsError):
            project.create(self.path, "demo", "core")
        self.assertFalse(list(self.path.iterdir()))

    def test_invalid(self):
        for name in ("", "a/b", ".config", "A", "x"*13, "a b"):
            with self.assertRaises(ValueError):
                project.create(self.path, name, "core")
        self.assertFalse(self.path.exists())

    def test_changes(self):
        project.create(self.path, "demo", "native")
        before = project.snapshot(self.path)
        (self.path / ".swap").touch()
        (self.path / "build").mkdir()
        (self.path / "build/out").touch()
        self.assertEqual(before, project.snapshot(self.path))
        asset = self.path / "sprite.png"
        asset.write_bytes(b"png")
        self.assertNotEqual(before, project.snapshot(self.path))
        asset.unlink()
        self.assertEqual(before, project.snapshot(self.path))


if __name__ == "__main__":
    unittest.main()
