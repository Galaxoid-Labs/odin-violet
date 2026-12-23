"""Build only the pinned public-domain amalgamation, without Cargo."""
import hashlib
import os
from pathlib import Path
import subprocess
import sys
import tarfile
import tempfile

version = "libsqlite3-sys-0.40.0"
digest = "b06e69070b7e12262b0cd90832f0a7396f142a2b330181255562decf9f0c6215"
source_hash = "0c657666d819f261cc4007526ad57e1669de9949df7a8ea847aa284a2bf0ee52"
root = Path("build/deps/sqlite-3.54.1")
root.mkdir(parents=True, exist_ok=True)
src = root / "sqlite3.c"
obj = root / "sqlite3.o"


def valid(path, checksum):
    return path.is_file() and hashlib.sha256(path.read_bytes()).hexdigest() == checksum


with tempfile.TemporaryDirectory(dir=root) as tmp:
    if not valid(src, source_hash):
        archive = Path(tmp) / "sqlite.crate"
        cache = Path(os.getenv("CARGO_HOME", Path.home() / ".cargo")) / "registry/cache"
        for item in cache.glob(f"*/{version}.crate"):
            if valid(item, digest):
                archive = item
                break
        else:
            subprocess.run(["curl", "-fsSL", "--retry", "2", "-o", archive,
                            f"https://static.crates.io/crates/libsqlite3-sys/{version}.crate"], check=True)
        if not valid(archive, digest):
            sys.exit("SQLite archive checksum mismatch")
        source = Path(tmp) / src.name
        with tarfile.open(archive) as tar:
            source.write_bytes(tar.extractfile(f"{version}/sqlite3/sqlite3.c").read())
        if not valid(source, source_hash):
            sys.exit("SQLite source checksum mismatch")
        source.replace(src)
    if not obj.exists() or obj.stat().st_mtime < max(src.stat().st_mtime, Path(__file__).stat().st_mtime):
        out = Path(tmp) / obj.name
        subprocess.run([*sys.argv[1:], "-DSQLITE_THREADSAFE=0", "-DSQLITE_OMIT_LOAD_EXTENSION",
                        "-DSQLITE_TEMP_STORE=3", "-DSQLITE_ENABLE_FTS5", "-DSQLITE_OMIT_WAL",
                        "-DSQLITE_DQS=0", "-DSQLITE_DEFAULT_FOREIGN_KEYS=1",
                        "-c", src, "-o", out], check=True)
        out.replace(obj)
print(obj)
