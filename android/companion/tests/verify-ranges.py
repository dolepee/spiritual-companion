"""Verify the standard39-2 page index, reader and English translation.

Run python3 tests/verify-ranges.py for an offline consistency check.
For a fresh check against the actual framed PDF, install PyMuPDF, NumPy and
SciPy, then run python3 tests/verify-ranges.py --reference /path/to/reference.pdf

This checks page division and chapter headings. It does not assess wording.
The framed PDF has three unnumbered leaves before page 1. Pages 1 and 2
have a different decorative layout and were checked manually (7 and 5 ayahs).
"""

from pathlib import Path
from hashlib import sha256
from argparse import ArgumentParser
import json

ROOT = Path(__file__).resolve().parents[1]
EDITION = "5c4297de1fb6b654f641eed33242408d89432cbecf8a96ff5d297cb45fea7f07"
# Frozen hashes for the 604 printed page counts, the existing 114 chapter names
# and starts, and all 6,236 reference/text pairs BEFORE any regrouping.
COUNTS = "7cb35cad64a6ba6fe3e7b77ce2ba7c3752712c192e46e9ef3bdf1e0f180d155c"
CHAPTERS = "1c3b962bacf3bb249ead333775372f0181527076fdbdb64459488892cb0eb7db"
TRANSLATIONS = "fe6dda3dcf200a1333c48e0b9c5db2968daf30530ac49b98fb9da97f7f28d1dd"


def digest(obj):
    return sha256(json.dumps(obj, ensure_ascii=False, separators=(",", ":")).encode()).hexdigest()


def validate():
    pages = json.loads((ROOT / "page-index.json").read_text(encoding="utf-8"))["pages"]
    chapter_line, info_line, _ = (ROOT / "assets/content.js").read_text(encoding="utf-8").split("\n", 2)
    assert sha256(chapter_line.encode()).hexdigest() == CHAPTERS
    chapters = json.loads(chapter_line.split("=", 1)[1].rstrip(";"))
    info = json.loads(info_line.split("=", 1)[1].rstrip(";"))
    english = json.loads(
        (ROOT / "assets/meanings.js").read_text(encoding="utf-8").split("=", 1)[1].strip().rstrip(";")
    )
    assert len(chapters) == 114
    assert len(pages) == len(info) == len(english) == 604
    starts = []
    counts = []
    all_rows = []
    multi = 0
    for n, page in enumerate(pages, 1):
        assert (n, n + 3) == (page["page"], page["referencePdfPage"])
        expected = []
        names = []
        for block in page["segments"]:
            chapter = block["surah"]
            first, last = block["firstAyah"], block["lastAyah"]
            assert 1 <= chapter <= 114 and 1 <= first <= last
            if first == 1:
                starts.append((chapter, n))
            names.append(chapters[chapter - 1][0])
            expected.extend(f"{chapter}:{v}" for v in range(first, last + 1))
        rows = english[str(n)]
        assert expected == [row[0] for row in rows], ("English references", n)
        all_rows.extend(rows)
        counts.append(len(rows))
        if len(names) == 1:
            label = names[0]
            ref = "Ayah " + str(first) if first == last else f"Ayahs {first}–{last}"
        else:
            label = ", ".join(names[:-1]) + " & " + names[-1]
            ref = f"{expected[0]} – {expected[-1]}"
            multi += 1
        assert info[str(n)] == [label, ref], ("Reader label", n)
    assert counts[:2] == [7, 5] and digest(counts) == COUNTS
    assert starts == [(i, page) for i, (_, page) in enumerate(chapters, 1)]
    assert len(all_rows) == len(set(r[0] for r in all_rows)) == 6236
    assert digest(all_rows) == TRANSLATIONS
    print(
        f"PASS 604 printed ranges, {multi} multi-surah pages, 114 chapter starts and 6,236 unchanged reference/text pairs."
    )
    return pages


def scan(path, pages):
    import fitz
    import numpy as np
    from scipy import ndimage as ndi

    assert sha256(path.read_bytes()).hexdigest() == EDITION, "Expected the framed standard39-2 PDF"
    total = headings = 0
    with fitz.open(str(path)) as doc:
        for page in pages[2:]:
            n = page["page"]
            pix = doc[page["referencePdfPage"] - 1].get_pixmap(matrix=fitz.Matrix(2, 2))
            rgb = np.frombuffer(pix.samples, dtype=np.uint8).reshape(pix.height, pix.width, 3)
            # Mirrored print margins. Isolate the text area at 144 dpi.
            left = 74 if n % 2 else 171
            r, g, b = rgb[143:952, left : left + 521].astype(np.int16).transpose(2, 0, 1)
            green = (g - b > 12) & (g > 170) & (g - r > 2)
            groups, _ = ndi.label(ndi.uniform_filter(green.astype(float), size=9) > 0.32)
            medallions = []
            banners = []
            for y, x in ndi.find_objects(groups):
                width = x.stop - x.start
                height = y.stop - y.start
                middle = (y.start + y.stop) // 2
                # The small light green centers contain verse numbers. A surah
                # heading is much wider and sometimes connects to the frame.
                if 18 <= width <= 29 and 14 <= height <= 21:
                    medallions.append(middle)
                if 200 <= width <= 510 and 40 <= height <= 59:
                    banners.append(middle)
            segments = page["segments"]
            expected_banners = []
            offset = 0
            for block in segments:
                if block["firstAyah"] == 1:
                    expected_banners.append(offset)
                offset += block["lastAyah"] - block["firstAyah"] + 1
            assert offset == len(medallions), ("Verse count", n, offset, len(medallions))
            observed_banners = [sum(m < y for m in medallions) for y in sorted(banners)]
            assert expected_banners == observed_banners, (
                "Chapter heading position",
                n,
                expected_banners,
                observed_banners,
            )
            total += len(medallions)
            headings += len(banners)
    assert (total, headings) == (6224, 112)
    print(
        "PASS Printed pages 3–604. Detected 6,224 verse markers and 112 chapter headings at the expected positions."
    )
    print("Pages 1–2 have separate decorative layouts, checked visually for 1:1–7 and 2:1–5.")


if __name__ == "__main__":
    if not __debug__:
        raise SystemExit("Use normal Python mode so checks remain enabled.")
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--reference", type=Path)
    options = parser.parse_args()
    data = validate()
    if options.reference:
        scan(options.reference, data)
