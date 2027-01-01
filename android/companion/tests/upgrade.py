"""Exercise SC Daily 1.1.1 and this release against the same disposable SQLite file."""

from datetime import datetime, timezone
from hashlib import sha256
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZipFile
import argparse
import json
import os
import subprocess

HERE = Path(__file__).resolve().parent
CACHE = HERE / ".cache"
CP = os.pathsep.join(
    str(CACHE / name)
    for name in (
        "adhan.jar",
        "json-20240303.jar",
        "slf4j-api-1.7.36.jar",
        "slf4j-nop-1.7.36.jar",
        "sqlite-jdbc-3.47.2.0.jar",
    )
)
BASELINE = "7cee164ca5c61f9a34cdd43e721d4ef4ad95c02315cbdd4572d2b6011b11bcff"
SOURCE = "src/dev/dolepee/spiritualcompanion/"
FILES = [SOURCE + "Routine.java", SOURCE + "Times.java", "tests/CompanionBridge.java"]
DAY = "2026-12-25"
MORNING = int(datetime(2026, 12, 25, 6, tzinfo=timezone.utc).timestamp() * 1000)


def compile_classes(work, folder, files):
    classes = work / folder
    classes.mkdir()
    subprocess.run(
        [
            "java",
            "-jar",
            CACHE / "ecj.jar",
            "-8",
            "-proc:none",
            "-encoding",
            "UTF-8",
            "-cp",
            CP,
            "-d",
            classes,
            HERE / "stubs",
            *files,
        ],
        check=True,
    )
    return classes


def invoke(classes, db, actions):
    commands = "".join(json.dumps({"now": MORNING, **action}) + "\n" for action in actions)
    proc = subprocess.run(
        [
            "java",
            "-Dtests.db=" + str(db),
            "-Dorg.sqlite.tmpdir=" + str(db),
            "-cp",
            str(classes) + os.pathsep + CP,
            "dev.dolepee.spiritualcompanion.CompanionBridge",
        ],
        input=commands,
        capture_output=True,
        text=True,
        check=True,
    )
    rows = [json.loads(line) for line in proc.stdout.splitlines()]
    assert len(rows) == len(actions)
    for action, result in zip(actions, rows):
        assert "error" not in result, (action["op"], result.get("error"))
    return rows


def compare(work, before, after, font):
    db = work / ("db-" + str(font))
    db.mkdir()
    # Yesterday's reading, plus one extra page and two separate free readings.
    options = {"meaning": True, "keepAwake": True}
    if font is not None:
        options["amiri"] = font
    steps = [
        dict(op="setup", fixed=True, manual=[320, 762, 960, 1115, 1191], page=2),
        dict(op="mark", slot="2026-12-24/Fajr", page=2, now=MORNING - 86400000),
        dict(op="advance", page=3),
        dict(op="browse", chapter=36, page=441),
        dict(op="browse", chapter=18, page=294),
        dict(op="bookmark", on=True, page=293),
        dict(op="note", page=294, text="Test note"),
        dict(op="verse", ref="18:1", saved=True, text="ملاحظة"),
        dict(op="prayed", day=DAY, index=0, on=True),
        dict(op="tasbih", data={"counts": [12, 16, 9]}),
        dict(op="options", data=options),
        dict(op="size", size=36),
        dict(op="dark", on=True),
        dict(op="alerts", on=True),
        *[dict(op="delay", index=i, on=i != 2, delay=n) for i, n in enumerate([7, 15, 0, 8, 23])],
        *[dict(op="count", day=DAY, id=761, period=i, by=1, total=3) for i in [0, 1, 0]],
        dict(op="history"),
    ]
    expected = invoke(before, db, steps)[-1]
    assert expected["history"]["2026-12-24"] == {"Fajr": 2}
    assert expected["page"] == 4 and expected["extra"] == [3]
    assert expected["places"]["18"] == 294 and expected["places"]["36"] == 441
    assert expected["counts"] == [{"761": 2}, {"761": 1}]
    assert expected["delays"] == [7, 15, 0, 8, 23] and not expected["enabled"][2]
    assert expected["options"] == options and expected["notes"]["294"] == "Test note"
    # An absent preference picks the new default. Explicit choices survive.
    expected["options"].setdefault("amiri", True)
    noon = MORNING + 6 * 3600000
    current, later, finished = invoke(
        after,
        db,
        [
            dict(op="history"),
            dict(op="state", now=noon),
            dict(op="mark", slot=DAY + "/Dhuhr", page=4, now=noon),
        ],
    )
    assert current == expected, [
        k for k in current.keys() | expected.keys() if current.get(k) != expected.get(k)
    ]
    assert later["index"] == 1 and later["page"] == 4 and later["read"] == {}
    assert finished["page"] == 5 and finished["read"] == {"1": 4}
    assert finished["places"] == expected["places"]
    restored = invoke(
        after, db, [dict(op="undoReading", ticket=finished["undoTicket"], now=noon), dict(op="history")]
    )[-1]
    assert restored == expected
    print(
        "1.1.1 → 2.0 SQLite round trip passed. Amiri choice:",
        font,
        "· snapshot keys:",
        len(current),
        "· missed Fajr → Dhuhr and undo passed",
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source_zip", type=Path, help="Verified SC Daily 1.1.1 source archive")
    args = parser.parse_args()
    if sha256(args.source_zip.read_bytes()).hexdigest() != BASELINE:
        parser.error("Expected the unchanged SC Daily 1.1.1 source archive.")
    (HERE / ".work").mkdir(exist_ok=True)
    with TemporaryDirectory(dir=HERE / ".work") as directory:
        work = Path(directory)
        old = []
        with ZipFile(args.source_zip) as archive:
            for item in FILES:
                dest = work / Path(item).name
                dest.write_bytes(archive.read("android/companion/" + item))
                old.append(dest)
        before = compile_classes(work, "before", old)
        after = compile_classes(work, "after", [HERE.parent / path for path in FILES])
        for font in (None, True, False):
            compare(work, before, after, font)


if __name__ == "__main__":
    main()
