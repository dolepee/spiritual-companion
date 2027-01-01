"""Keep Daily independently installable and updatable without affecting existing apps."""

from pathlib import Path
from subprocess import check_output
from xml.etree import ElementTree
import sys
import zipfile

MODULE = Path(__file__).resolve().parents[1]
TOOLS = MODULE / "tools/android-15"
DAILY = "dev.dolepee.spiritualcompanion"
ORIGINAL = "com.example.spiritual_companion"
TEST = "dev.dolepee.spiritual.test"
SIGNER = "fc7fe94f61757b73acbd21d24d3a22a7d2d935228138630735e5e1893ea8af44"
ANDROID = "{http://schemas.android.com/apk/res/android}"


def require(ok, explanation):
    if not ok:
        raise SystemExit("Release check failed. " + explanation)


def verify(apk):
    manifest = ElementTree.parse(MODULE / "AndroidManifest.xml").getroot()
    code = manifest.attrib[ANDROID + "versionCode"]
    name = manifest.attrib[ANDROID + "versionName"]
    require(
        manifest.get("package") == DAILY and DAILY not in (TEST, ORIGINAL),
        "The Daily ID must remain separate from the original app and Test.",
    )
    require(int(code) >= 200, "Unexpected version code.")
    require(
        [pkg.get(ANDROID + "name") for pkg in manifest.findall("queries/package")] == [TEST],
        "Test must remain visible for local import.",
    )
    badging = check_output([TOOLS / "aapt2", "dump", "badging", apk], text=True)
    expected = f"package: name='{DAILY}' versionCode='{code}' versionName='{name}' "
    require(badging.startswith(expected), "APK package or version differs from the Daily manifest.")
    require(
        "application-label:'Spiritual Companion'" in badging
        and any(
            line.startswith(f"launchable-activity: name='{DAILY}.MainActivity'")
            and "label='Spiritual Companion'" in line
            for line in badging.splitlines()
        ),
        "Check the Android app and launcher labels.",
    )
    tree = check_output(
        [TOOLS / "aapt2", "dump", "xmltree", apk, "--file", "AndroidManifest.xml"], text=True
    )
    require(
        "E: queries " in tree and f'="{TEST}"' in tree and ORIGINAL not in tree,
        "Test is missing from the compiled package queries or the original ID remains.",
    )
    require(
        "ReadingWidget" in tree and "android.app.shortcuts" in tree,
        "Home screen shortcuts or widget missing from the packaged manifest.",
    )
    shortcuts = ElementTree.parse(MODULE / "res/xml/shortcuts.xml").getroot()
    require(
        [q.get(ANDROID + "value") for q in shortcuts.findall("shortcut/intent/extra")]
        == ["daily", "morning", "evening", "friday"],
        "Wrong launcher commands.",
    )
    for intent in shortcuts.findall("shortcut/intent"):
        require(
            intent.get(ANDROID + "targetPackage") == DAILY
            and intent.get(ANDROID + "targetClass") == DAILY + ".MainActivity",
            "Invalid shortcut target.",
        )
    with zipfile.ZipFile(apk) as package:
        dex = package.read("classes.dex")
        for component in ["MainActivity", "AlarmReceiver", "ReadingWidget"]:
            require(
                ("L" + DAILY.replace(".", "/") + "/" + component + ";").encode() in dex,
                "A manifest component is missing from DEX.",
            )
        for action in ["READING_DUE", "WORSHIP_DUE"]:
            require((DAILY + "." + action).encode() in dex, "A reminder action has the wrong prefix.")
        require(
            TEST.encode() in dex and ORIGINAL.encode() not in dex,
            "Local book importer or alarm code has the wrong app ID.",
        )
        require(
            ("Spiritual Companion " + name + " ·").encode() in package.read("assets/app.js"),
            "Settings must show the installed release version.",
        )
    sign = check_output([TOOLS / "apksigner", "verify", "--print-certs", apk], text=True)
    signers = [s.split(": ", 1)[1] for s in sign.splitlines() if "certificate SHA-256 digest:" in s]
    require(signers == [SIGNER], "The update certificate differs from the saved Daily certificate.")
    print(f"PASS Spiritual Companion {name} ({code}) has its own package, launcher and reminder actions")
    print("PASS Original and Test IDs are preserved and Test is visible for import")
    print("PASS Release signer matches the saved update certificate")


if __name__ == "__main__":
    verify(Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else MODULE / "Spiritual-Companion.apk")
