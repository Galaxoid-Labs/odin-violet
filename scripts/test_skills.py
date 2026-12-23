"""Test installation in isolated homes without touching real agent profiles."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SKILL = ROOT / "skills/odin-violet"


class SkillTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="odin violet ")
        self.addCleanup(temp.cleanup)
        self.home = Path(temp.name)
        self.bin = self.home / "bin"
        self.bin.mkdir()
        self.env = dict(HOME=str(self.home), PATH=str(self.bin))

    def install(self):
        subprocess.run([sys.executable, "-B", ROOT / "scripts/install_skills.py"],
                       env=self.env, cwd=self.home, check=True, capture_output=True)

    def test_neither(self):
        self.install()
        self.assertEqual(list(self.home.iterdir()), [self.bin])

    def test_cli_only(self):
        for cli, folder in (("codex", ".codex"), ("claude", ".claude")):
            command = self.bin / cli
            command.touch(mode=0o755)
            self.install()
            self.assertTrue((self.home / folder / "skills/odin-violet").samefile(SKILL))
            if cli == "codex":
                self.assertFalse((self.home / ".claude").exists())
            command.unlink()

    def test_custom_profiles_and_repeat(self):
        self.env.update(CODEX_HOME=str(self.home / "one"), CLAUDE_CONFIG_DIR=str(self.home / "two"))
        for profile in ("one", "two"):
            (self.home / profile).mkdir()
        self.install()
        links = [self.home / profile / "skills/odin-violet" for profile in ("one", "two")]
        before = [link.lstat().st_ino for link in links]
        self.install()
        self.assertEqual(before, [link.lstat().st_ino for link in links])
        for link in links:
            self.assertTrue(link.is_symlink() and link.samefile(SKILL))

    def test_conflicts(self):
        existing = self.home / ".codex/skills/odin-violet"
        broken = self.home / ".claude/skills/odin-violet"
        existing.mkdir(parents=True)
        (existing / "SKILL.md").write_text("user skill")
        broken.parent.mkdir(parents=True)
        broken.symlink_to("missing")
        self.install()
        self.assertEqual((existing / "SKILL.md").read_text(), "user skill")
        self.assertEqual(os.readlink(broken), "missing")


if __name__ == "__main__":
    unittest.main()
