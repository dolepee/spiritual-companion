from playwright.sync_api import sync_playwright
import os, json, datetime, subprocess
from pathlib import Path

now = 1798178400000
base = Path(__file__).resolve().parents[1]
os.chdir(base)
db = subprocess.Popen(
    ["bash", "tests/bridge.sh"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1
)


def call(d):
    req = json.loads(d.message)
    if req["op"] == "pageStatus":
        d.accept(json.dumps({"ready": True, "available": True, "progress": 604, "busy": False}))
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


print(errors)
shot("home")
check(
    "view==='today'&&!s.configured&&document.querySelectorAll('.nav button').length===5",
    "First launch opens Home with five tabs",
)
click("prayer")
shot("prayerempty")
click("prayed:0 today")
check("s.prayed===1 && s.page===2", "Prayer tracker independent of reading")
click("dates")
shot("dates")
click("settings")
shot("settings")
click("quran")
shot("library")
p.fill("#ql-query", "kahf")
click("surah:18 readMenu meaning")
shot("meaning")
click("dismiss lib:edit293 lib:toggle293")
p.fill("#ql-text", "Review first verses <b>Friday</b>")
click("lib:save293")
if ev("!modal.hidden"):
    click("dismiss")
click("leave lib:tab2")
shot("saved")
check(
    "s.bookmarks['293']&&s.notes['293'].includes('Friday')&&s.page===2",
    "Bookmark and notes survive free browsing",
)
click("lib:tab0 today tasbih tool:count")
shot("tasbih")
click("today qibla")
shot("qiblaempty")
click("today begin:0")
shot("morning")
click("count")
check("s.counts[0][75]===1", "Adhkar work before setup")
click("undo adhkar today setup")
shot("setup")
click("today")
check("view==='today' && !s.configured", "Setup can be skipped")
click("prayer setup")
click("locate")
ev("located({error:'Location unavailable.'})")
check(
    "$('gpsHelp').textContent.includes('unavailable') && !$('place').disabled",
    "Location permission fallback",
)
click("locate")
ev("located({lat:6.525,lon:3.379,accuracy:500})")
check("!$('coords').hidden && $('lat').value==='6.5250'", "Approximate location preview is editable")
p.select_option("#place", label="Lagos")
click("reviewSetup")
shot("review")
click("saveSetup enable")
travel(8)
shot("today")
check("s.page===2 && s.slot.endsWith('/Fajr') && s.alerts", "Calculated Fajr and alert opt-in")
click("routine")
p.wait_for_selector("#mark:enabled")
shot("p2")
click("zoom")
shot("focus")
check("$('frame').scrollHeight>$('frame').clientHeight", "Page zoom")
click("zoom leave")
fajr = ev("s.slot")
travel(14, fajr)
check("s.page===2&&view==='today'&&s.index===1", "An expired notification preserves the page at Dhuhr")
travel(14, ev("s.slot"))
p.wait_for_selector("#mark:enabled")
check("num===2&&view==='reader'", "Current notification opens page 2")
click("mark")
shot("success")
click("today")
check("s.page===3&&s.read[1]===2", "Explicit reading confirmation")
click("progress")
shot("progress")
check(
    "document.querySelectorAll('.wday').length===7 && document.querySelector('.wcur span').textContent==='1'",
    "Seven-day history counts Dhuhr once",
)
click("history:" + ev("s.day") + " browse:2 leave today")
check("s.page===3 && s.read[1]===2", "Reviewing history preserves the current page")
click("quran surah:18 turn:294 leave lib:jump")
p.fill("#goPage", "604")
click("pageGo")
ev("document.getElementById('folio').decode()")
check("document.getElementById('folio').naturalWidth>1000 && num===604", "Last printed page decodes")
shot("end")
click("leave today")
check("s.page===3", "Friday and arbitrary browsing are independent")
click("prayer")
shot("prayer")
click("qibla")
shot("qibla")
click("today reminders edit:0 quick:15 apply edit:3 toggle apply")
shot("times")
check("s.delays[0]===15&&!s.enabled[3]", "Independent delay and switch")
click("settings" if ev("view==='today'") else "today settings")
click("dark today")
travel(20)
shot("night")
click("adhkar")
shot("sittings")
click("list:0 begin:0 count undo count")
shot("adhkar")
click("forward forward forward forward forward size setsize:42 dismiss")
shot("long")
check(
    "document.querySelector('.dhikr').scrollWidth<=document.querySelector('.dhikr').clientWidth+2",
    "Large Arabic text fits",
)
click("adhkar list:1 begin:1 count finishdhikr count count adhkar")
check("s.counts[0][75]===1&&s.counts[1][76]===2", "Morning and evening counters")
click("list:1 item:8")
shot("evening")
click("adhkar today settings setup")
p.select_option("#methodType", "1")
for i, v in enumerate(["05:10", "12:50", "16:11", "18:55", "19:10"]):
    p.fill("#time" + str(i), v)
click("reviewSetup saveSetup")
check("s.schedule.fixed&&s.page===3&&s.read[1]===2", "Manual timetable retains reading")
p.reload()
ev("window.testClock=" + str(now) + ";resumeApp('')")
check("s.page===3&&s.delays[0]===15&&s.dark&&s.counts[0][75]===1", "App reload retains SQLite state")
check(
    "s.bookmarks[293] && s.notes[293].includes('Friday') && s.prayed===1 && s.tasbih.counts[0]===1",
    "Saved Quran, Tasbih and prayer marks survive app reload",
)
click("settings dark today routine")
p.wait_for_selector("#mark:enabled")
shot("p3")
click("zoom")
shot("zoom3")
check("printedView.full()", "Focus hides completion controls")
click("lens:focus leave quran lib:jump")
p.fill("#goPage", "4")
click("pageGo zoom")
shot("zoom4")
click("zoom turn:5 zoom")
shot("zoom5")
click("zoom turn:6 zoom")
shot("zoom6")
click("lens:focus leave today")
for w, h in [(320, 615), (360, 720), (412, 915), (790, 390), (1280, 850)]:
    p.set_viewport_size({"width": w, "height": h})
    for page in [
        "today",
        "prayer",
        "dates",
        "quran",
        "settings",
        "adhkar",
        "other",
        "reminders",
        "tasbih",
        "qibla",
        "progress",
        "setup",
    ]:
        ev('action("' + page + '")')
        assert ev("$('mainScroll').scrollWidth<=$('mainScroll').clientWidth+1"), (w, page)
        assert ev(
            "!document.querySelector('.nav').innerText.includes('undefined') && document.querySelectorAll('.nav button').length===5"
        )
        small = ev(
            """Array.from(document.querySelectorAll('button,input,select')).filter(e=>e.offsetWidth && (e.offsetWidth<44 || e.offsetHeight<44)).map(e=>[e.dataset.act,e.offsetWidth,e.offsetHeight])"""
        )
        assert not small, (w, page, small[:2])
        if page == "today" and w == 320:
            shot("small")
    print("PASS", str(w) + " px layout, 12 destinations")
ev('action("today")')
p.keyboard.press("Tab")
check("document.activeElement.matches('button:focus-visible')", "Visible keyboard focus")
p.keyboard.press("Enter")
check("view==='reminders'", "Keyboard opens reminders")
db.terminate()
db = subprocess.Popen(
    ["bash", "tests/bridge.sh"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1
)
p.set_viewport_size({"width": 360, "height": 740})
p.goto((base / "assets/index.html").as_uri(), timeout=20000)
ev("window.testClock=" + str(now) + ";resumeApp('')")
shot("firstsmall")
click("routine")
p.wait_for_selector("#mark:enabled")
click("mark")
shot("assign")
click("assign:1 today")
check("s.page===3 && s.read[1]===2 && !s.configured", "Manual Dhuhr, no timetable or location required")
p.reload()
ev("window.testClock=" + str(now) + ";resumeApp('')")
click("routine mark")
check(
    "document.querySelector('[data-act=\"assign:1\"]').disabled",
    "Manual double credit blocked after reload",
)
click("dismiss leave settings start")
p.fill("#startPage", "11")
click("setstart today")
check("s.page===11 && s.read[1]===2", "Change next unread page without losing daily history")
for i in [0, 2, 3, 4]:
    click("routine mark assign:" + str(i) + " today")
click("quran")
check("s.page===15 && done() && view==='quran'", "Five manual readings stop at one per salah")
click("prayer setup")
p.select_option("#place", label="Lagos")
click("reviewSetup saveSetup later")
check(
    "s.page===15 && done() && s.read[1]===2 && s.configured && !s.alerts",
    "Setting a timetable keeps manual progress",
)
print("Errors", errors)
assert not errors, errors
print("PASS No script errors")
browser.close()
pw.stop()
db.terminate()
