"""Drive real touch events through the offline reader against the Java/SQLite bridge."""

import json
import os
import subprocess
from pathlib import Path

from playwright.sync_api import sync_playwright

root = Path(__file__).resolve().parents[1]
os.chdir(root)
(root / "build").mkdir(exist_ok=True)
db = subprocess.Popen(
    ["bash", "tests/bridge.sh"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1
)
time = 1798178400000


def answer(dialog):
    args = json.loads(dialog.message)
    if args["op"] == "pageStatus":
        dialog.accept(json.dumps(dict(ready=True, available=True, progress=604, busy=False)))
        return
    args["now"] = time
    db.stdin.write(json.dumps(args) + "\n")
    db.stdin.flush()
    dialog.accept(db.stdout.readline().strip())


def check_reader(p):
    errors = []
    p.on("dialog", answer)
    p.on("pageerror", lambda err: errors.append(str(err)))
    p.add_init_script("window.Companion={request:m=>prompt(m)}; Date.now=()=>" + str(time))
    p.set_default_timeout(15000)
    p.goto((root / "assets/index.html").as_uri(), timeout=30000)
    device = p.context.new_cdp_session(p)
    ev = p.evaluate

    def click(act):
        p.locator('[data-act="' + act + '"]:visible').first.tap()

    def ready():
        p.wait_for_selector("#frame[data-fit] #folio")
        assert ev("!!printedView && loadedPage===num")

    def touch(kind, *points):
        device.send(
            "Input.dispatchTouchEvent",
            dict(
                type="touch" + kind,
                touchPoints=[
                    dict(x=x, y=y, radiusX=3, radiusY=3, id=i + 1) for i, (x, y) in enumerate(points)
                ],
            ),
        )

    def position():
        return ev("""()=>{
         const f=$('frame'),r=f.getBoundingClientRect(),a=$('folio');
         const w=a.naturalWidth,h=a.naturalHeight;
         const width=Math.min(a.clientWidth,a.clientHeight*w/h);
         return {x:f.scrollLeft,y:f.scrollTop,w:width,
          cx:(f.scrollLeft+f.clientWidth/2)/width,cy:(f.scrollTop+f.clientHeight/2)/(width*h/w),
          top:r.top,height:r.height,scale:Number.parseInt($('scaleValue').value),
          full:printedView.full(),num};
        }""")

    def capture(name):
        ev("document.fonts.ready")
        p.screenshot(path="build/gesture-" + name + ".png")

    click("routine")
    ready()
    assert ev("s.page===2 && Object.keys(s.read).length===0")
    capture("opening")
    p.touchscreen.tap(175, 334)
    ready()
    before = position()
    assert before["full"] and before["scale"] > 190, before
    capture("focus")
    mid = before["top"] + before["height"] / 2
    touch("Start", (150, mid), (240, mid))
    for spread in [52, 63, 76, 90]:
        touch("Move", (195 - spread, mid), (195 + spread, mid))
    touch("End")
    after = position()
    assert after["full"] and 1.95 < after["w"] / before["w"] < 2.06, (before, after)
    assert abs(after["cx"] - before["cx"]) < 0.01 and abs(after["cy"] - before["cy"]) < 0.01, (
        before,
        after,
    )
    touch("Start", (125, 308))
    touch("Move", (165, 355))
    touch("Move", (229, 422))
    touch("End")
    shifted = position()
    assert shifted["x"] < after["x"] - 85 and shifted["y"] < after["y"] - 95 and shifted["full"]
    capture("pinch")
    assert ev("s.page===2&&num===2&&Object.keys(s.read).length===0")
    print("PASS One-tap Focus, anchored two-finger zoom, drag and no accidental completion")
    ev("handleBack()")
    assert not position()["full"] and ev("view==='reader'")
    click("lens:plus")
    larger = position()
    click("lens:minus")
    assert position()["scale"] < larger["scale"]
    click("lens:fit")
    assert position()["scale"] == 100
    click("leave")
    click("quran")
    click("surah:18")
    ready()
    assert ev("num===293&&s.page===2")
    capture("kahf")
    touch("Start", (90, 300))
    touch("Move", (166, 300))
    touch("Move", (260, 309))
    touch("End")
    ready()
    assert ev("num===294&&s.page===2"), position()
    before = position()
    assert ev("$('frame').dataset.fit==='frame'")
    click("lens:plus")
    assert 1.18 < position()["scale"] / before["scale"] < 1.22, (before, position())
    touch("Start", (90, 300))
    touch("Move", (166, 300))
    touch("Move", (260, 309))
    touch("End")
    assert ev("num===294&&s.page===2"), position()
    print("PASS Free-reading swipe direction, zoomed pan and separate main position")
    # A new tap after a swipe must register exactly one zoom step. Reopen
    # the preceding page each time to reset the framing and scroll offset.
    for rep in range(4):
        click("turn:293")
        ready()
        assert ev("num===293")
        touch("Start", (90, 300))
        touch("Move", (166, 300))
        touch("Move", (260, 309))
        touch("End")
        ready()
        before = position()
        click("lens:plus")
        after = position()
        assert after["num"] == 294 and 1.18 < after["scale"] / before["scale"] < 1.22, (
            rep,
            before,
            after,
        )
    p.locator('[data-act="lens:minus"]').press("Enter")
    assert abs(position()["scale"] - before["scale"]) <= 1
    assert ev("num===294&&s.page===2&&!Object.keys(s.read).length")
    print("PASS Consecutive swipe-to-zoom taps and keyboard control each change zoom exactly once")
    click("lens:focus")
    p.set_viewport_size({"width": 800, "height": 390})
    p.wait_for_timeout(180)
    assert position()["full"] and ev("num===294")
    capture("landscape")
    click("lens:focus")
    click("leave")
    p.set_viewport_size({"width": 390, "height": 840})
    click("settings")
    click("readSettings")
    click("pageFit:lines")
    click("dismiss")
    p.reload()
    click("routine")
    ready()
    assert ev("s.options.printFit==='lines'&&s.page===2")
    assert position()["scale"] > 190
    print("PASS Back exits full screen first, explicit Fit, rotation and saved print preference")
    for n in [1, 2, 3, 4, 293, 604]:
        ev("openFree(" + str(n) + ")")
        ready()
        assert ev("num===" + str(n))
        capture("lines" + str(n))
        for w, h in [(320, 568), (360, 740), (412, 915), (744, 360)]:
            p.set_viewport_size({"width": w, "height": h})
            p.wait_for_timeout(70)
            assert ev("""(()=>{
                const r=document.querySelector('.reader');
                return r.scrollWidth<=r.clientWidth+1 && r.scrollHeight<=r.clientHeight+1
                  && $('frame').clientHeight>40
                  && Array.from(r.querySelectorAll('button')).every(b=>!b.offsetWidth||b.offsetWidth>=44&&b.offsetHeight>=44);
            })()"""), (n, w, h, position())
        p.set_viewport_size({"width": 390, "height": 840})
    assert ev("Object.keys(s.read).length===0&&s.page===2")
    assert not errors, errors
    print("PASS Opening pages, odd and even margins, Al-Kahf and page 604 at four screen sizes")


try:
    with sync_playwright() as pw:
        browser = pw.chromium.launch(
            executable_path=os.getenv("CHROMIUM") or None,
            args=["--disable-gpu", "--no-sandbox", "--disable-dev-shm-usage"],
        )
        page = browser.new_page(
            offline=True,
            has_touch=True,
            is_mobile=True,
            timezone_id="Africa/Lagos",
            reduced_motion="reduce",
            viewport={"width": 390, "height": 840},
        )
        check_reader(page)
        browser.close()
finally:
    db.terminate()
