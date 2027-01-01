from playwright.sync_api import sync_playwright
import os, json, datetime, subprocess
from pathlib import Path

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
p.goto((base / "assets/index.html").as_uri(), timeout=20000)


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


import base64, html

p.set_default_timeout(15500)
gallery = []


def capture(name, caption, quality=84):
    ev("document.fonts.ready.then(()=>true)")
    p.wait_for_timeout(180)
    data = p.screenshot(type="jpeg", quality=quality)
    gallery.append((name, caption, base64.b64encode(data).decode()))
    print("Captured", name, len(data))


def run():
    ev("document.fonts.ready")
    click("prayer setup")
    p.select_option("#place", label="Lagos")
    click("reviewSetup saveSetup enable")
    travel(8)
    click("today")
    capture("Home", "Your next page and both Adhkar collections are one tap away.")
    click("begin:0")
    capture("Morning Adhkar", "Amiri Arabic, a live count and direct access to all 22 morning entries.")
    click("adhkar today routine")
    p.wait_for_selector("#frame[data-fit] #folio")
    capture(
        "After salah", "Open the next Madinah page. If you miss Fajr, Dhuhr offers this same page.", 91
    )
    click("leave today dark")
    travel(21)
    capture(
        "Night mode",
        "A quieter palette for the evening. Your printed pages retain their original colors.",
    )
    click("dark")
    travel(8)
    click("routine")
    p.wait_for_selector("#frame[data-fit] #folio")
    click("lens:focus")
    capture(
        "Focus",
        "Tap the page to read full screen. Pinch or use the plus and minus controls to adjust the size.",
        91,
    )
    click("lens:focus mark")
    capture("A page completed", "See which prayer counted. Undo a mistaken confirmation here.")
    click("today begin:1 size")
    capture("Reading options", "Compare Amiri and Noto Naskh Arabic at your preferred size.")
    click("dismiss adhkar list:1")
    capture("Evening Adhkar", "19 original entries with their own counts, references and meanings.")
    click("quran surah:18 turn:294 turn:295")
    p.wait_for_selector("#frame[data-fit] #folio")
    assert ev("s.page===3&&num===295&&mode==='browse'")
    capture(
        "Surah Al-Kahf", "Your main reading stays on page 3. The free reading remembers page 295.", 90
    )
    click("leave")
    capture("Quran", "Continue your main reading or return to a separate surah, juz or saved ayah.")
    click("today")
    travel(14)
    click("prayer")
    capture("Prayer", "Review your local times and mark each salah independently of reading.")
    click("today reminders edit:0 quick:15 apply edit:3 toggle apply")
    capture("Reading reminders", "Choose a delay for each salah or turn individual reminders off.")
    assert not errors, errors
    # Four actual app screenshots in a single small file for metered connections.
    small = browser.new_page(viewport={"width": 1376, "height": 868}, offline=True)

    def tile(index):
        name, _, payload = gallery[index]
        return (
            '<figure><img src="data:image/jpeg;base64,'
            + payload
            + '"><figcaption>'
            + html.escape(name)
            + "</figcaption></figure>"
        )

    small.set_content(
        """<!doctype html><meta charset=utf-8><style>
    *{box-sizing:border-box}body{margin:0;background:#f2efe6;color:#123f38;font:17px Arial,sans-serif}
    header{display:flex;align-items:baseline;justify-content:space-between;padding:25px 38px 24px}
    h1{margin:0;font:36px Georgia,serif;letter-spacing:-1px}
    main{display:flex;justify-content:center;gap:21px}figure{margin:0;text-align:center}
    figcaption{font-weight:bold;margin:16px auto;color:#194d43;font-size:19px}
    img{display:block;width:310px;border-radius:17px;outline:1px solid #163b3019;box-shadow:0 6px 15px #061b111a}
    footer{text-align:center;margin-top:10px;color:#4b6259;font-size:15px}
    </style><header><h1>Spiritual Companion</h1><div>Android &nbsp; / &nbsp; 2.0.0</div></header><main>"""
        + "".join(tile(index) for index in [0, 1, 2, 3])
        + "</main><footer>Example times and reading progress · Offline interface preview</footer>"
    )
    small.evaluate("Promise.all([...document.images].map(i=>i.decode())).then(()=>true)")
    small.screenshot(path="build/Spiritual-Companion-2.0-Preview.jpg", type="jpeg", quality=88)
    small.close()
    result = """<!doctype html><html lang=en><meta charset=utf-8><meta name=viewport content="width=device-width, initial-scale=1">
    <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline';img-src data:"><title>Spiritual Companion · Android preview</title>
    <style>
    *{box-sizing:border-box}body{margin:0;background:#faf8f1;color:#153c33;font:16px/1.5 system-ui,sans-serif}
    header{background:#103e38;color:#fffdf4;padding:30px max(5vw,18px) 26px}
    section{max-width:1500px;margin:auto}
    b{font:700 11px/1.4 system-ui,sans-serif;letter-spacing:1.8px;text-transform:uppercase;color:#f4d39a}
    h1,h2{font:normal clamp(32px,4vw,49px)/1.15 Georgia,serif;margin:8px 0}
    h2{font-size:25px;letter-spacing:-.45px;margin:5px 0 6px}
    p{margin:0;color:#506459;font-size:15px}header p{color:#d8e4db}
    main{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(310px,100%),1fr));max-width:1580px;margin:auto;gap:40px 26px;padding:30px clamp(16px,4vw,40px)}
    figure{max-width:390px;margin:0 auto;display:flex;flex-direction:column}
    figcaption{margin:0 0 16px;flex:1}
    img{display:block;width:100%;height:auto;outline:1px solid #143b3420;border-radius:17px;box-shadow:0 8px 24px #143b340e}
    figcaption b{color:#92652b}footer{font-size:14px;text-align:center;color:#556960;padding:10px 20px 32px}
    </style>
    <header><section><b>Android &nbsp; / &nbsp; 2.0.0</b><h1>Spiritual Companion</h1>
    <p>Twelve screens from the app with sample times and progress. Scroll to preview.</p></section></header><main>"""
    for i, (name, caption, data) in enumerate(gallery, 1):
        result += f'<figure><figcaption><b>{i:02} / {len(gallery)}</b><h2>{html.escape(name)}</h2><p>{html.escape(caption)}</p></figcaption><img alt="{html.escape(name)} screen" width=390 height=840 src="data:image/jpeg;base64,{data}"></figure>'
    result += "</main><footer>Offline preview · Screenshots of the app interface in Chromium. Times shown are examples for Lagos.</footer></html>"
    file = base / "build" / "Spiritual-Companion-Preview.html"
    file.write_text(result)
    p.goto(file.as_uri())
    ev("Promise.all([...document.images].map(i=>i.decode())).then(()=>true)")
    for width in [320, 390, 1440]:
        p.set_viewport_size(dict(width=width, height=930))
        assert ev(
            "document.documentElement.scrollWidth<=innerWidth&&document.images.length===12&&Array.from(document.images).every(i=>i.naturalWidth===390&&i.naturalHeight===840)"
        )
    p.screenshot(path="build/preview-check.jpg", type="jpeg", quality=78)
    print("Verified offline preview", file.stat().st_size)


try:
    run()
finally:
    browser.close()
    pw.stop()
    db.terminate()
