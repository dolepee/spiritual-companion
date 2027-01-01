"""Prepare the optional printed-page test fixture without executing the source APK."""

from pathlib import Path
import hashlib, os, sys, tempfile, zipfile

base = Path(__file__).resolve().parents[1]
if len(sys.argv) != 2:
    raise SystemExit("Usage: python tests/extract_pages.py /path/to/Spiritual-Companion-0.1-test.apk")
dst = base / "assets/pages"
idx = (base / "assets/printed.idx").read_text().splitlines()
assert len(idx) == 604


def check(row, data):
    n, digest = row.split()
    if len(data) != int(n) or hashlib.sha256(data).hexdigest() != digest:
        raise SystemExit("The provided page does not match this edition.")


if os.path.lexists(dst):
    for i, row in enumerate(idx, 1):
        check(row, (dst / f"{i}.webp").read_bytes())
    print("Existing 604 test pages match. Nothing was changed.")
else:
    (base / "build").mkdir(exist_ok=True)
    with zipfile.ZipFile(sys.argv[1]) as src, tempfile.TemporaryDirectory(dir=base / "build") as folder:
        stage = Path(folder) / "pages"
        stage.mkdir()
        for i, row in enumerate(idx, 1):
            key = f"assets/pages/{i}.webp"
            if src.getinfo(key).file_size != int(row.split()[0]):
                raise SystemExit(f"The size of page {i} differs.")
            data = src.read(key)
            check(row, data)
            (stage / f"{i}.webp").write_bytes(data)
        if os.path.lexists(dst):
            raise SystemExit("Destination exists. Nothing was replaced.")
        stage.rename(dst)
    print("Verified 604 framed pages for the offline UI tests. The release build excludes these images.")
