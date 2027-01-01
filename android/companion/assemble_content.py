"""Generate the compact build's offline reader directly from the Flutter app's original data."""

from pathlib import Path
import json, re

root = Path(__file__).resolve().parent
assets = root / "assets"
original = root.parent.parent / "assets"


def data(path):
    return json.loads(path.read_text(encoding="utf8"))


def js(obj):
    return json.dumps(obj, separators=(",", ":"), ensure_ascii=False)


chapters = data(original / "quran.json")["surahs"]
tafsir = data(original / "quran_tafsir_ar_muyassar.json")["ayahs"]
english = data(original / "quran_translation_en_sahih.json")["ayahs"]
arabic = {
    str(s["number"]) + ":" + str(v["numberInSurah"]): v["text"].lstrip("\ufeff")
    for s in chapters
    for v in s["ayahs"]
}
assert len(arabic) == len(english) == len(tafsir) == 6236
assert set(arabic) == set(english) == set(tafsir)
idx = data(root / "page-index.json")["pages"]
pages = {
    p["page"]: [
        str(v["surah"]) + ":" + str(i)
        for v in p["segments"]
        for i in range(v["firstAyah"], v["lastAyah"] + 1)
    ]
    for p in idx
}
assert [k for p in pages.values() for k in p] == list(arabic)
# The native reader needs actual membership without parsing the entire
# translation on the UI thread. Surahs can share a page at either end.
assert [row["page"] for row in idx] == list(range(1, 605))
membership = [[segment["surah"] for segment in row["segments"]] for row in idx]
(assets / "page-surahs.json").write_text(js(membership) + "\n", encoding="utf8")
en = {p: [[k, english[k]] for k in verses] for p, verses in pages.items()}
(assets / "meanings.js").write_text("const meanings=" + js(en) + ";\n", encoding="utf8")
(assets / "study.js").write_text(
    "const uthmani=" + js(arabic) + ";\nconst tafsir=" + js(tafsir) + ";\n", encoding="utf8"
)
(root / "assets" / "printed.idx").write_text(
    "".join(f"{p['bytes']} {p['sha256']}\n" for p in data(root / "page-checks.json"))
)
legacy = data(original / "adhkar_data.json")
groups = {
    75: "Quran",
    76: "Quran",
    77: "Morning and evening",
    78: "Morning and evening",
    79: "Forgiveness",
    80: "Testimony",
    81: "Gratitude",
    82: "Health",
    83: "Trust",
    84: "Protection",
    85: "Protection",
    86: "Protection",
    87: "Faith",
    88: "Mercy",
    89: "Guidance",
    90: "Faith",
    91: "Praise",
    92: "Tahleel",
    94: "Praise",
    95: "After Fajr",
    96: "Forgiveness",
    97: "Protection",
    98: "Salawat",
}
dhikr = []
for t, when in enumerate(("morning", "evening")):
    result = []
    for index, row in enumerate(legacy[when], 1):
        n = int(row["duaId"].split()[-1])
        assert (
            row["category"] == when
            and row["sourceIndex"] == index
            and all(
                row[k]
                for k in ("arabic", "english", "transcription", "reference", "repeatCount", "title")
            )
        )
        obj = dict(row, id=n, group=groups[n], total=int(re.match(r"\d+", row["repeatCount"])[0]))
        if n == 76:
            assert len(row["arabic"].split("\n\n")) == 3
        result.append(obj)
    dhikr.append(result)
assert [len(a) for a in dhikr] == [22, 19]
assert [d["id"] for d in dhikr[0]] == [
    75,
    76,
    77,
    78,
    80,
    81,
    79,
    82,
    83,
    84,
    85,
    86,
    87,
    88,
    89,
    90,
    91,
    92,
    94,
    95,
    96,
    98,
]
assert [d["id"] for d in dhikr[1]] == [
    75,
    76,
    77,
    78,
    79,
    80,
    81,
    82,
    83,
    84,
    85,
    86,
    87,
    88,
    89,
    90,
    92,
    97,
    98,
]
raw = (original / "adhkar.txt").read_text(encoding="utf8").split("# Evening Adhkar")
assert [len(re.findall(r"^\d+\. ", t, re.M)) for t in raw] == [22, 19]
print(
    "Reading data", len(arabic), "verses", len(pages), "pages. Original Adhkar", [len(a) for a in dhikr]
)
content = (root / "reader-index.txt").read_text(encoding="utf8").rstrip()
(assets / "content.js").write_text(content + "\nconst dhikrs=" + js(dhikr) + ";\n", encoding="utf8")
(assets / "adhkar.json").write_text(js(dhikr) + "\n", encoding="utf8")
(root / "adhkar.json").write_text(
    json.dumps(dhikr, ensure_ascii=False, indent=2) + "\n", encoding="utf8"
)
