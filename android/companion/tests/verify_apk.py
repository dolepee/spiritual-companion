"""Check every runtime asset in the Android package against its build inputs."""

from pathlib import Path
import json, hashlib, sys, zipfile

here = Path(__file__).resolve().parents[1]
apk = Path(sys.argv[1]) if len(sys.argv) > 1 else here / "Spiritual-Companion.apk"


def val(text, symbol):
    return json.loads(text.split("const " + symbol + "=", 1)[1].split(";\n", 1)[0])


with zipfile.ZipFile(apk) as z:
    assert z.testzip() is None
    entries = z.namelist()
    assert len(entries) == len(set(entries))
    assert "AndroidManifest.xml" in entries and "classes.dex" in entries
    assert not any(
        p.endswith((".p12", ".pass", ".jks", ".keystore", ".db", ".pem", ".key", "-debug.apk"))
        or "signing/" in p
        for p in entries
    )
    assert not any("assets/pages/" in p for p in entries)
    runtime = [p for p in (here / "assets").iterdir() if p.is_file()]
    for file in runtime:
        assert z.read("assets/" + file.name) == file.read_bytes(), file.name
    assert z.read("res/raw/adhan.mp3") == (here / "res/raw/adhan.mp3").read_bytes()
    content = z.read("assets/content.js").decode()
    collection = val(content, "dhikrs")
    assert collection == json.loads(z.read("assets/adhkar.json"))
    assert [len(g) for g in collection] == [22, 19]
    assert len(val(content, "chapters")) == 114
    assert len(val(content, "info")) == 604
    old = here.parent.parent / "assets" / "adhkar_data.json"
    if not old.is_file():
        old = here / "tests" / "adhkar-original.json"
    assert old.is_file()
    if old.is_file():
        doc = json.loads(old.read_text(encoding="utf8"))
        for ix, key in enumerate(("morning", "evening")):
            assert len(doc[key]) == len(collection[ix])
            for i, item in enumerate(doc[key]):
                assert all(collection[ix][i][k] == v for k, v in item.items())
        print(
            "PASS All original Adhkar fields match, including Arabic, transliteration, English and references"
        )
    english = val(z.read("assets/meanings.js").decode(), "meanings")
    study = z.read("assets/study.js").decode()
    arabic = val(study, "uthmani")
    notes = val(study, "tafsir")
    membership = json.loads(z.read("assets/page-surahs.json"))
    assert membership == [
        list(dict.fromkeys(int(ref.split(":")[0]) for ref, _ in english[str(page)]))
        for page in range(1, 605)
    ]
    refs = [ref for p in english.values() for ref, en in p]
    assert len(english) == 604 and len(refs) == len(arabic) == len(notes) == 6236
    assert list(arabic) == refs and set(arabic) == set(notes)
    assert len(z.read("assets/printed.idx").splitlines()) == 604
    html = z.read("assets/index.html").decode()
    for script in (
        "art.js",
        "app.js",
        "adhkar.js",
        "library.js",
        "tools.js",
        "content.js",
        "dates.js",
        "reader.js",
        "mushaf.js",
        "meanings.js",
    ):
        assert 'src="' + script + '"' in html
    print(
        "PASS Both full collections, 114 surahs, 604 printed ranges, Arabic, English and tafsir for 6,236 ayahs"
    )
    print("PASS All runtime files match and neither a page bundle nor signing materials are embedded")
print(apk.name, apk.stat().st_size, "bytes")
print("SHA-256", hashlib.sha256(apk.read_bytes()).hexdigest())
