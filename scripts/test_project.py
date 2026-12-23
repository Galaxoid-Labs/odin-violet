import json
import os
import shutil
from unittest.mock import patch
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
                project.create(path, "testapp", backend, shared_sdk=True)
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
                project.create(path, name, title='A "title"', template=name, shared_sdk=True)
                cfg = json.loads((path / "violet.json").read_text())
                self.assertEqual(cfg["backend"], "native")
                self.assertEqual(cfg.get("capabilities", []), ["net"] if name == "network" else [])
                self.assertIn("TEMPLATES.md", (path / "README.md").read_text())
                self.assertNotIn("sdk:", (path / "main_linux.odin").read_text())
                subprocess.run(["odin", "check", path, "-target:linux_arm64", "-vet"], check=True)

    def test_invalid_starters(self):
        for backend, template in [(None, "missing"), ("raylib", "network"), ("core", "blank")]:
            with self.assertRaises(ValueError):
                project.create(self.path, "demo", backend, template=template, shared_sdk=True)
            self.assertFalse(self.path.exists())

    def test_preserve(self):
        self.path.mkdir()
        with self.assertRaises(FileExistsError):
            project.create(self.path, "demo", "core", shared_sdk=True)
        self.assertFalse(list(self.path.iterdir()))

    def test_invalid(self):
        for name in ("", "a/b", ".config", "A", "x"*13, "a b"):
            with self.assertRaises(ValueError):
                project.create(self.path, name, "core", shared_sdk=True)
        self.assertFalse(self.path.exists())

    def test_submodule_lifecycle(self):
        # Isolated offline origin. Never write to the user's SDK or their remotes.
        root = self.path.parent
        upstream = root / "sdk upstream"
        upstream.mkdir()

        def git(path, *args):
            return subprocess.check_output(["git", *args], cwd=path, text=True).strip()

        git(upstream, "init", "-qb", "main")
        if subprocess.run(["git", "var", "GIT_AUTHOR_IDENT"], cwd=upstream,
                          capture_output=True).returncode:
            self.skipTest("Git identity required for temporary test commits")
        for folder in ("scripts", "templates/blank", "violet", "adapters"):
            shutil.copytree(project.ROOT / folder, upstream / folder)
        for name in ("build.sh", "preview.sh", "violet.sh"):
            shutil.copy2(project.ROOT / name, upstream / name)
        git(upstream, "add", ".")
        git(upstream, "commit", "-qm", "Initial SDK fixture")
        first = git(upstream, "rev-parse", "HEAD")
        with patch.object(project, "SDK_URL", str(upstream)), patch.dict(
                os.environ, GIT_ALLOW_PROTOCOL="file", GIT_CONFIG_NOSYSTEM="1"):
            project.create(self.path, "demo", template="blank")
            pin = project.SDK_DIR
            module = self.path / pin
            self.assertEqual(git(self.path, "rev-parse", ":" + pin), first)
            self.assertIn('"vendor/odin-violet/violet/app"', (self.path / "main_linux.odin").read_text())
            git(self.path, "add", ".")
            git(self.path, "commit", "-qm", "Generated project fixture")
            before = project.snapshot(self.path)
            (module / "scratch").touch()
            self.assertEqual(before, project.snapshot(self.path))
            (upstream / "revision").write_text("next")
            git(upstream, "add", "revision")
            git(upstream, "commit", "-qm", "Next SDK fixture")
            second = git(upstream, "rev-parse", "HEAD")
            update = [self.path / "run.sh", "update-sdk"]
            self.assertNotEqual(subprocess.run(update, capture_output=True).returncode, 0)
            self.assertEqual(git(module, "rev-parse", "HEAD"), first)
            (module / "scratch").unlink()
            subprocess.run(update, check=True)
            self.assertEqual(git(self.path, "rev-parse", ":" + pin), second)
            self.assertEqual(git(self.path, "rev-parse", "HEAD:" + pin), first)
            self.assertEqual(git(self.path, "diff", "--cached", "--name-only"), pin)
            clone = root / "fresh clone"
            git(root, "clone", "-q", str(self.path), str(clone))
            subprocess.run([clone / "run.sh", "source"], check=True)
            self.assertEqual(git(clone / pin, "rev-parse", "HEAD"), first)
            subprocess.run(["odin", "check", clone, "-target:linux_arm64"], check=True)
            import zipfile
            with zipfile.ZipFile(clone / pin / "build/demo/demo-1.0.0-source.zip") as archive:
                self.assertIn(b'"../odin-violet/violet/app"', archive.read("app/main_linux.odin"))
            git(self.path, "commit", "-qm", "Pin next SDK fixture")
            updated = root / "recursive"
            git(root, "clone", "-q", "--recurse-submodules", str(self.path), str(updated))
            self.assertEqual(git(updated / pin, "rev-parse", "HEAD"), second)

    def test_changes(self):
        project.create(self.path, "demo", "native", shared_sdk=True)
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
