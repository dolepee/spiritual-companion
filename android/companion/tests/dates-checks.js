'use strict';
const fs = require('node:fs'),
  vm = require('node:vm'),
  assert = require('node:assert/strict');
const code = fs.readFileSync(__dirname + '/../assets/dates.js', 'utf8');
for (const fallback of [false, true]) {
  const ctx = vm.createContext({
    Intl: fallback ? {} : Intl,
    document: {
      head: { appendChild() {} },
      createElement() {
        return {};
      },
      getElementById() {
        return { scrollTop: 0 };
      },
    },
    render() {},
    btn: (act, txt, cls, label, extra) =>
      '<button data-act="' + act + '" ' + (extra || '') + '>' + txt + '</button>',
    icon: () => '',
    ic: () => '',
    note: (t) => t,
  });
  vm.runInContext(code, ctx);
  const driver = vm.runInContext('scDates', ctx);
  const iso = (d) => new Date(d * 86400000).toISOString().slice(0, 10);
  const day = Math.trunc(Date.UTC(2025, 2, 1) / 86400000);
  if (!fallback) {
    assert.equal(driver.hijri(day).d, 1);
    assert.equal(driver.hijri(day).m, 9);
    assert.equal(driver.hijri(day).y, 1446);
    ctx.calendarAction('go' + day);
    assert.match(ctx.dates(), /Ramadan begins/);
    ctx.calendarAction('next');
    assert.match(ctx.dates(), /Eid al-Fitr/);
    ctx.calendarAction('prev');
    assert.match(ctx.dates(), /1 Ramadan 1446 AH/);
  } else {
    assert.equal(driver.hijri(1948440 - 2440588).d, 1);
    assert.equal(driver.hijri(day).m, 9);
  }
  let pos = driver.month(day - 3700).start;
  for (let i = 0; i < 360; i++) {
    const m = driver.month(pos);
    assert.equal(m.h.d, 1, iso(pos));
    assert.equal(m.start, pos);
    assert.equal(driver.hijri(pos + m.length - 1).d, m.length);
    assert.equal(driver.shift(pos, 1), pos + m.length);
    assert.equal(driver.shift(pos + m.length, -1), pos);
    const result = driver.events(pos);
    assert.ok(result.dates.length > 0);
    for (const e of result.dates) {
      assert.equal(driver.hijri(e.day).d, e.n);
      assert.equal(driver.hijri(e.day).m, e.month);
    }
    ctx.calendarAction('go' + pos);
    let html = ctx.dates();
    assert.equal((html.match(/aria-pressed=/g) || []).length, m.length);
    assert.equal((html.match(/aria-pressed="true"/g) || []).length, 1);
    pos += m.length;
  }
  ctx.calendarAction('today');
  assert.ok(ctx.dates().includes(ctx.hijriToday()));
  console.log(
    'PASS',
    fallback ? 'Civil fallback' : 'Umm al-Qura',
    '360 consecutive months, date selection, events, navigation, Today',
  );
}
