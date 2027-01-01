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


def travel(hour, slot="", day=25):
    global now
    now = int(
        datetime.datetime(2026, 12, day, hour - 1, tzinfo=datetime.timezone.utc).timestamp() * 1000
    )
    ev("window.testClock=" + str(now) + ";resumeApp('" + slot + "')")


p.set_default_timeout(17000)


def check_upgrade_experience():
    global now
    # Form a short Maghrib window for the boundary test. All records are fixtures.
    ev("save('setup',{fixed:true,page:2,manual:[320,762,960,1115,1150]});render()")
    travel(8, day=26)
    check(
        "!done()&&s.index===0&&s.page===5&&s.options.amiri",
        "Fajr starts on the last saved page with Amiri available",
    )
    click("settings size")
    check(
        """Array.from(document.querySelectorAll('.fontChoice .arabic')).map(n=>n.textContent).every(
    x=>x===document.querySelector('.fontChoice .arabic').textContent)&&
    document.querySelectorAll('.fontChoice').length===2""",
        "The two Arabic font samples use identical text",
    )
    click("font:0 stepSize:38 dismiss")
    check("s.size===38&&!s.options.amiri", "An explicit choice of Noto Naskh is respected")
    click("size font:1 dismiss today reminders edit:3")
    p.fill("#delay", "35")
    check(
        "!$('delay').checkValidity()&&$('at').textContent.includes('Isha')",
        "Reminder cannot land in the next prayer",
    )
    click("apply")
    check("!modal.hidden&&s.delays[3]===5", "Invalid offset leaves the last saved delay unchanged")
    p.fill("#delay", "34")
    click("apply today")
    check("s.delays[3]===34&&s.remind[3]===1149", "Last minute before Isha is accepted")
    ev("openWorship('daily')")
    p.wait_for_selector("#frame[data-fit] #folio")
    check(
        "view==='reader'&&mode==='routine'&&num===5",
        "Daily widget and shortcut open the current prayer reading",
    )
    click("lens:plus")
    scale = ev("printedView.snapshot().relative")
    click("outside")
    p.wait_for_selector("#frame[data-fit] #folio")
    check(
        "mode==='continue'&&s.page===5&&!s.extra.length&&!Object.keys(s.read).length",
        "Switching purpose never marks a page",
    )
    assert abs(ev("printedView.snapshot().relative") - scale) < 0.01
    click("forSalah")
    p.wait_for_selector("#frame[data-fit] #folio")
    click("lens:focus")
    travel(14, day=26)
    check(
        "view==='reader'&&mode==='routine'&&s.index===1&&printedView.full()&&num===5&&session===s.slot",
        "Dhuhr preserves the page and Focus across a missed Fajr",
    )
    check(
        "handleBack()&&!printedView.full()&&view==='reader'",
        "Back exits Focus before leaving the book",
    )
    click("mark")
    check(
        "s.page===6&&s.read[1]===5&&!s.read[0]&&document.querySelectorAll('.readSegments .filled').length===1",
        "One confirmation credits Dhuhr only",
    )
    click("undoReading dismiss")
    check("s.page===6&&s.read[1]===5", "Cancelling undo leaves the reading intact")
    click("undoReading confirmUndo")
    check(
        "s.page===5&&!Object.keys(s.read).length&&view==='today'",
        "Confirmed undo restores the same unread page",
    )
    click("quran continue")
    p.wait_for_selector("#mark:enabled")
    click("advance undoReading confirmUndo")
    check("s.page===5&&!s.extra.length", "Undo of a personal reading also corrects the journal")
    click("quran surah:18 turn:294 leave surah:36 turn:441 leave places")
    check(
        "savedChapters().includes(18)&&savedChapters().includes(36)",
        "Multiple surahs keep independent places",
    )
    click("resumeChapter:18")
    p.wait_for_selector("#frame[data-fit] #folio")
    check(
        "num===294&&s.page===5&&s.places[36]===441",
        "Returning to Al-Kahf leaves both other readings alone",
    )
    click("leave surah:111 turn:604")
    p.wait_for_selector("#frame[data-fit] #folio")
    check(
        "num===604&&chapterFocus===0&&s.places[111]===603&&s.page===5",
        "Turning past Al-Masad preserves its last real page",
    )
    click("leave surah:111")
    p.wait_for_selector("#frame[data-fit] #folio")
    check("num===603&&chapterFocus===111", "Al-Masad reopens on page 603")
    click("leave today settings readSettings pageFit:lines dismiss today")
    ev("openWorship('daily')")
    p.wait_for_selector("#frame[data-fit] #folio")
    check(
        "printedView.snapshot().profile==='lines'&&s.page===5",
        "Larger Arabic lines can be saved as the normal opening size",
    )
    click("leave today")


def check_shared_pages_and_loading():
    global has_print
    has_print = False

    def pause_study():
        p.reload()
        # Hold the real local script until the test chooses the next action.
        ev("""() => {
            const append = document.head.appendChild.bind(document.head);
            window.copies = 0;
            document.head.appendChild = node => {
              if (!node.src?.endsWith('/study.js')) return append(node);
              window.copies++;
              window.releaseStudy = () => new Promise((resolve, reject) => {
                node.addEventListener("load", () => resolve(true));
                node.addEventListener("error", () => reject(new Error("Local study script failed")));
                append(node);
              });
              window.failStudy = () => node.onerror();
              return node;
            };
        }""")

    pause_study()
    check("save('start',{previous:s.page,page:293})", "Set the main place to the start of Al-Kahf")
    click("quran")
    p.fill("#ql-query", "2:255")
    click("searchAyah")
    ev("openFree(293,18)")
    check("!!$('openingText')&&copies===1", "Search and reader share one local text load")
    ev("releaseStudy()")
    p.wait_for_selector(".textPage")
    check(
        "view==='reader'&&modal.hidden&&s.page===293&&pageReadings().length===4&&!!$('verse-18:1')&&!$('verse-17:105')",
        "Opening Al-Kahf during a search finishes the reading view without reopening search",
    )
    check(
        "!!document.querySelector('.inMain[data-act=continue]')&&!document.querySelector('[data-act=countMain]')",
        "A focused chapter on a shared page cannot count as the full page",
    )
    click("readMenu")
    check(
        "!!modal.querySelector('[data-act=continue]')&&!modal.querySelector('[data-act=countMain]')",
        "The tools menu also offers the full page first",
    )
    click("continue")
    check(
        "mode==='continue'&&s.page===293&&s.places[18]===293&&pageReadings().length===11&&!!$('verse-17:105')&&!!$('verse-18:4')",
        "All seven Al-Isra ayahs and four Al-Kahf ayahs appear before main confirmation",
    )
    click("advance")
    check(
        "s.page===294&&s.places[18]===293",
        "Only explicit full-page completion advances the main place",
    )
    ev("openFree(294,18)")
    check(
        "!!document.querySelector('.inMain[data-act=countMain]')&&pageReadings().length===11",
        "A complete single-surah page can still be counted",
    )
    pause_study()
    click("quran")
    ev("openFree(293,18)")
    check("handleBack()&&view==='quran'", "Back works while the local text is still opening")
    ev("releaseStudy()")
    assert ev("typeof uthmani!=='undefined'&&!pendingText")
    check(
        "view==='quran'&&!!$('ql-query')&&!$('frame')&&modal.hidden",
        "The delayed text load cannot overwrite the library after Back",
    )
    pause_study()
    click("quran")
    ev("openFree(293,18)")
    ev("failStudy()")
    click("retryText")
    ev("releaseStudy()")
    p.wait_for_selector(".textPage")
    check(
        "copies===2&&!!$('verse-18:1')&&s.page===294",
        "A failed local load can be retried without losing progress",
    )
    has_print = True
    pause_study()
    click("quran continue")
    p.wait_for_selector("#frame[data-fit] #folio")
    click("readMenu tafsir")
    check("copies===1&&handleBack()", "Tafsir load can be dismissed")
    ev("releaseStudy()")
    assert ev("typeof tafsir!=='undefined'&&!pendingText")
    check("modal.hidden&&!!$('folio')&&s.page===294", "A dismissed tafsir does not reopen later")


def run_web_tests():
    global now, has_print
    real = base.parent.parent / "assets/adhkar_data.json"
    baseline = json.loads(
        (real if real.is_file() else base / "tests/adhkar-original.json").read_text()
    )
    active = ev("dhikrs")
    for i, period in enumerate(["morning", "evening"]):
        assert len(active[i]) == len(baseline[period])
        for ix, item in enumerate(baseline[period]):
            assert all(active[i][ix][k] == v for k, v in item.items()), (i, ix)
    print(
        "PASS All stored fields in the 22 morning and 19 evening entries exactly match the original project"
    )
    click("adhkar list:0")
    click("adfind")
    p.fill("#adSearch", "Ayatul")
    check("document.querySelectorAll('#adMatches .cell').length===1", "Adhkar search by title")
    p.fill("#adSearch", "بسم الله")
    check(
        "document.querySelectorAll('#adMatches .cell').length>0",
        "Arabic search ignores vowel marks",
    )
    click("dismiss list:0 begin:0 count finishdhikr count count")
    check("s.counts[0][75]===1&&s.counts[0][76]===2&&pos===1", "Three Quls counted by complete set")
    p.reload()
    click("begin:0")
    check(
        "pos===1&&document.querySelector('.adRing strong').textContent==='2'",
        "Reopening resumes at the correct count and remembrance",
    )
    click("undo")
    check("s.counts[0][76]===1", "Undo one recitation")
    click("adhkar list:1 item:1 count")
    check("s.counts[1][76]===1&&s.counts[0][76]===1", "Evening and morning have independent counts")
    click("adhkar list:0 item:17 target:100")
    check(
        "goalOf(dhikrs[0][17],0)===100&&goalOf(dhikrs[1][16],1)===10",
        "Long Tahleel is morning-only",
    )
    click("target:10 size setsize:36 pref:latin pref:meaning dismiss")
    check(
        "s.size===36&&document.querySelectorAll('.duaMore[open]').length===2",
        "Arabic size, transliteration and meaning options",
    )
    shot("expanded")
    for t in (0, 1):
        ev("action('list:" + str(t) + "')")
        shot("all-" + str(t))
        assert ev("document.querySelectorAll('.dhikrRows .cell').length") == len(active[t])
        for pos, v in enumerate(active[t]):
            ev("action('item:" + str(pos) + "')")
            disp = ev(
                "Array.from(document.querySelectorAll('.duaBody .arabic'),n=>n.textContent).join('\\n\\n')"
            )
            assert disp == v["arabic"], (pos, t)
            assert ev("Array.from(document.querySelectorAll('.duaMore p'),n=>n.textContent)") == [
                v["transcription"],
                v["english"],
                v["reference"],
            ]
            assert ev("$('reading').scrollWidth<=$('reading').clientWidth+1"), (
                pos,
                t,
                "horizontal",
            )
            ev(
                """()=>{const d=dhikrs[period][pos];for(let j=countOf(d);j<goalOf(d);j++)action('count')}"""
            )
            assert ev("document.querySelector('.adCount').dataset.act==='finishdhikr'"), (
                t,
                pos,
                v["id"],
            )
        assert ev("recited(" + str(t) + ")") == len(active[t])
        click("finishdhikr")
        assert ev("!modal.hidden&&$('dialogTitle').textContent==='Alhamdulillah'")
        click("adhkar")
        shot("done-" + str(t))
        print(
            "PASS All entries rendered, full Arabic and supporting texts, every repetition and finish action for",
            len(active[t]),
            "entries",
        )
    p.reload()
    check("recited(0)===22&&recited(1)===19", "All 41 completions survive restart")
    click("adhkar list:1 eveningPraise")
    check(
        "dhikrs[1].length===20&&recited(1)===19&&dhikrs[1][16].id===91",
        "Optional evening praise maintains all original counts",
    )
    click("eveningPraise")
    check("dhikrs[1].length===19&&recited(1)===19", "Restoring the original list keeps its count")
    click("settings other alertAt:0")
    p.fill("#extraTime", "07:14")
    click("setOther:0 alertAt:2")
    p.fill("#extraTime", "08:35")
    click("setOther:2")
    check(
        "s.options.morningOn&&s.options.morningTime===434&&s.options.fridayOn&&s.options.fridayTime===515&&!s.alerts",
        "Independent Adhkar and Friday reminder preferences",
    )
    shot("otheralerts")
    ev("openWorship('morning')")
    check("view==='dhikr'&&period===0&&s.page===2", "Morning notification opens Adhkar")
    ev("openWorship('evening')")
    check("view==='dhikr'&&period===1&&s.page===2", "Evening notification opens the correct set")
    ev("openWorship('friday')")
    check(
        "mode==='browse'&&num===293&&s.page===2", "Friday notification opens Al-Kahf independently"
    )
    click("leave today quran continue")
    p.wait_for_selector("#mark:enabled")
    click("advance")
    check(
        "s.page===3&&s.extra[0]===2&&Object.keys(s.read).length===0",
        "Personal reading advances main page without prayer credit",
    )
    click("continue")
    p.wait_for_selector("#mark:enabled")
    click("advance today")
    check("s.page===4&&s.extra[1]===3", "Keep reading continues one page at a time")
    click("routine")
    p.wait_for_selector("#mark:enabled")
    click("mark assign:0 today quran surah:18 turn:294 turn:295")
    p.wait_for_selector("#folio")
    ev("$('folio').decode()")
    shot("kahf")
    click("leave")
    check(
        "s.page===5 && s.read[0]===4 && s.places[18]===295 && s.places.page===295",
        "After salah and Friday reading maintain two places",
    )
    click("surah:18")
    shot("kahf-resume")
    click("resumeChapter:18")
    check("num===295 && chapterFocus===18", "Resume a separately saved surah")
    click("leave surah:18 newChapter:18")
    check("num===293&&s.page===5", "Friday restart from ayah 18:1 keeps the main page")
    click("readMenu listen")
    check(
        "document.querySelectorAll('#reciter option').length===6&&document.querySelector('#reciter').value==='0'",
        "All six original reciters available, no automatic playback",
    )
    shot("listen")
    click("dismiss readMenu tafsir")
    p.wait_for_selector(".translation .tafsir")
    check(
        "document.querySelector('.translation .tafsir').textContent.includes(tafsir['17:105'])",
        "Offline tafsir loads on demand",
    )
    click("dismiss readMenu readerMode")
    p.wait_for_selector("#verse-18\\:1")
    check(
        "!$('folio')&&$('verse-18:1').textContent.includes(uthmani['18:1'])",
        "Arabic text includes the correct verse on a shared page",
    )
    click("verse:18:1")
    p.fill("#verseNote", "Friday <hello> & notes")
    click("saveVerse:18:1")
    check("s.verses['18:1']==='Friday <hello> & notes'", "Personal ayah note saved")
    click("leave lib:tab2")
    check(
        "!document.querySelector('hello')&&$('ql-list').textContent.includes('<hello>')",
        "Saved ayah text displayed safely",
    )
    click("goVerse:18:1")
    check("num===293&&s.page===5&&!!$('verse-18:1')", "Saved verse returns to its page")
    click("readMenu readPrefs switchRead:showEnglish switchRead:showTafsir asText")
    shot("study")
    check(
        "document.querySelectorAll('.enVerse').length===pageReadings().length&&document.querySelectorAll('.tafsir').length===pageReadings().length&&pageReadings()[0][0]==='18:1'",
        "English and tafsir follow the Arabic text",
    )
    click("readMenu readerMode leave lib:tab0")
    p.fill("#ql-query", "2:255")
    click("searchAyah")
    check(
        "document.querySelectorAll('.verseHit').length===1",
        "Ayah reference lookup returns one result",
    )
    click("goVerse:2:255")
    check(
        "num===42&&s.page===5&&!!$('verse-2:255')",
        "Ayatul Kursi opens in a separate reading on page 42",
    )
    click("leave")
    p.fill("#ql-query", "الرحمن")
    click("searchAyah")
    check(
        "document.querySelectorAll('.verseHit').length>0",
        "Quran phrase search handles Arabic vowel marks",
    )
    click("dismiss")
    p.fill("#ql-query", "mercy")
    click("searchAyah")
    check("document.querySelectorAll('.verseHit').length===20", "English verse search is paginated")
    click("moreResults")
    check(
        "document.querySelectorAll('.verseHit').length===40", "More English search results appear"
    )
    click("dismiss lib:clear surah:18 leave today progress")
    check(
        "document.querySelector('.wcur span').textContent==='3'",
        "Extra pages count in history without extra salah",
    )
    shot("extra-history")
    click("today")
    has_print = False
    click("routine")
    p.wait_for_selector(".textPage")
    check(
        "!!$('mark')&&!$('mark').disabled&&s.page===5",
        "No original APK still gives an offline Quran reader",
    )
    shot("fallback")
    click("printed")
    check("!!document.querySelector('[data-act=importBook]')", "Local import available from reader")
    click("dismiss leave settings printed")
    shot("import")
    click("dismiss today quran")
    p.reload()
    click("quran freeLast")
    p.wait_for_selector(".textPage")
    check("num===293&&s.places[18]===293&&s.page===5", "Independent places reopen with no donor")
    has_print = True
    click("leave today")
    now += 86400000
    ev("window.testClock=" + str(now) + ";resumeApp('')")
    check(
        "recited(0)===0&&recited(1)===0&&s.page===5",
        "Adhkar reset on a fresh day, Quran stays saved",
    )
    check_upgrade_experience()
    check_shared_pages_and_loading()
    print("Errors", errors)
    assert not errors


try:
    run_web_tests()
finally:
    browser.close()
    pw.stop()
    db.terminate()
