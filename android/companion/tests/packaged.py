from playwright.sync_api import sync_playwright
import os, json, datetime, subprocess, sys, re, hashlib, zipfile
from pathlib import Path

apk = (
    Path(sys.argv[1]).resolve()
    if len(sys.argv) > 1
    else Path(__file__).resolve().parents[1] / "Spiritual-Companion.apk"
)
source = zipfile.ZipFile(apk)
apiRoot = "https://appassets.androidplatform.net/"
now = 1798178400000
has_print = True
base = Path(__file__).resolve().parents[1]
os.chdir(base)
db = subprocess.Popen(
    ["bash", "tests/bridge.sh"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1
)


def call(d):
    req = json.loads(d.message)
    if req["op"] == "pageStatus":
        d.accept(
            json.dumps({"ready": has_print, "available": has_print, "progress": 604, "busy": False})
        )
        return
    req["now"] = now
    db.stdin.write(json.dumps(req) + "\n")
    db.stdin.flush()
    result = db.stdout.readline().strip()
    if not result:
        raise Exception("Bridge unavailable")
    d.accept(result)


pw = sync_playwright().start()
browser = pw.chromium.launch(
    executable_path=os.getenv("CHROMIUM") or None,
    args=["--disable-gpu", "--no-sandbox", "--disable-dev-shm-usage"],
)
p = browser.new_page(
    viewport={"width": 390, "height": 840},
    offline=True,
    has_touch=True,
    is_mobile=True,
    device_scale_factor=2,
    timezone_id="Africa/Lagos",
    reduced_motion="reduce",
)
p.on("dialog", call)
errors = []
p.on("pageerror", lambda error: errors.append(str(error)))
p.on("console", lambda msg: print(msg.type, msg.text[:170]) if msg.type == "error" else None)
p.add_init_script(
    "window.Companion={request:v=>prompt(v)}; window.testClock="
    + str(now)
    + ";Date.now=()=>window.testClock;"
)
p.set_default_timeout(4600)
pages = json.loads((base / "page-checks.json").read_text())
asked = set()
failed = []


def intercept(route):
    url = route.request.url
    name = url[len(apiRoot) :] if url.startswith(apiRoot) else ""
    if not re.fullmatch(r"index[.]html|[a-z]+[.]ttf|pages/[0-9]{1,3}[.]webp|[a-z]+[.]js", name):
        failed.append(url)
        route.fulfill(status=404, body="")
        return
    asked.add(name)
    ext = name.rsplit(".", 1)[-1]
    mime = {
        "ttf": "font/ttf",
        "js": "application/javascript",
        "webp": "image/webp",
        "html": "text/html",
    }[ext]
    if ext == "webp":
        data = (base / "assets" / name).read_bytes()
        number = int(name.split("/")[1].split(".")[0])
        checkInfo = pages[number - 1]
        assert (
            len(data) == checkInfo["bytes"] and hashlib.sha256(data).hexdigest() == checkInfo["sha256"]
        )
    else:
        data = source.read("assets/" + name)
    if ext in ("js", "html"):
        mime += "; charset=UTF-8"
    route.fulfill(status=200, content_type=mime, body=data, headers={"Cache-Control": "no-store"})


p.route("**/*", intercept)
p.goto(apiRoot + "index.html", timeout=25000)


def ev(s):
    return p.evaluate(s)


def click(s):
    for a in s.split():
        p.locator('[data-act="' + a + '"]:visible').last.click()


def check(s, msg):
    assert ev(s), msg
    print("PASS", msg)


def shot(name):
    p.wait_for_timeout(235)
    p.screenshot(path="build/ui-" + name + ".png")


def travel(hour, slot=""):
    global now
    now = int(datetime.datetime(2026, 12, 25, hour - 1, tzinfo=datetime.timezone.utc).timestamp() * 1000)
    ev("window.testClock=" + str(now) + ";resumeApp('" + slot + "')")


def test():
    p.set_default_timeout(15000)
    check(
        "typeof window.resumeApp==='function' && !!document.querySelector('#screen>*') && view==='today'",
        "Packaged start page and native readiness condition",
    )
    click("begin:0")
    check(
        "document.querySelector('.duaBody').innerText.length>120&&dhikrs[0].length===22&&dhikrs[1].length===19",
        "Original collections open from the installed assets",
    )
    click("count adhkar list:1 item:17")
    check("period===1&&pos===17&&countOf(dhikrs[0][0],0)===1", "Evening starts independently of morning")
    click("adhkar quran surah:18")
    ev("$('folio').decode()")
    check(
        "s.page===2&&num===293&&$('folio').naturalWidth>1000",
        "Packaged interface renders Al-Kahf with the original page 2 still saved",
    )
    click("readMenu readerMode")
    p.wait_for_selector(".textPage")
    check(
        "!!document.getElementById('verse-18:1')&&typeof tafsir!=='undefined'",
        "Packaged study data loads through the local origin",
    )
    click("readMenu readerMode")
    ev("$('folio').decode()")
    check("!!$('folio')&&s.page===2", "Returning to print preserves the reading position")
    for start in range(1, 605, 8):
        batch = pages[start - 1 : start + 7]
        result = p.evaluate(
            """async targets=>{
          const checked=[];
          for(const [n,w,h] of targets){
            const image=new Image();
            image.src=photos[n];
            await image.decode();
            checked.push([n,image.naturalWidth,image.naturalHeight]);
            image.removeAttribute('src');
          }
          return checked
        }""",
            [[row["page"], row["width"], row["height"]] for row in batch],
        )
        assert result == [[row["page"], row["width"], row["height"]] for row in batch], start
    assert all("pages/" + str(i) + ".webp" in asked for i in range(1, 605))
    assert not errors and not failed, (errors, failed)
    print("PASS All 604 verified page images decoded at their original dimensions in an offline browser")
    print(
        "PASS Local APK asset rules provided every requested script, font and printed page without external requests"
    )


try:
    test()
finally:
    browser.close()
    pw.stop()
    db.terminate()
    source.close()
