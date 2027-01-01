'use strict';
// Offline two-calendar view. A serial number represents a local civil date,
// using UTC for day arithmetic so DST never repeats or skips a grid cell.
const scDates = (function () {
  const DAY = 86400000;
  const H = [
    'Muharram',
    'Safar',
    'Rabi al-Awwal',
    'Rabi al-Thani',
    'Jumada al-Ula',
    'Jumada al-Thani',
    'Rajab',
    'Sha’ban',
    'Ramadan',
    'Shawwal',
    'Dhul-Qadah',
    'Dhul-Hijjah',
  ];
  const G = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  const W = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
  const occasions = [
    [1, 1, 'Islamic New Year', 'First day of Muharram'],
    [1, 10, 'Ashura', 'Tenth day of Muharram'],
    [3, 12, 'Mawlid', 'Observed by some communities'],
    [9, 1, 'Ramadan begins', 'First day of fasting'],
    [10, 1, 'Eid al-Fitr', 'The celebration after Ramadan'],
    [12, 8, 'Hajj begins', 'Day of Tarwiyah'],
    [12, 9, 'Day of Arafah', 'Ninth day of Dhul-Hijjah'],
    [12, 10, 'Eid al-Adha', 'The festival of sacrifice'],
  ];
  let formatter,
    picked = null;
  try {
    const fmt = new Intl.DateTimeFormat('en-US-u-ca-islamic-umalqura-nu-latn', {
      calendar: 'islamic-umalqura',
      timeZone: 'UTC',
      year: 'numeric',
      month: 'numeric',
      day: 'numeric',
    });
    if (fmt.resolvedOptions().calendar === 'islamic-umalqura' && fmt.formatToParts) formatter = fmt;
  } catch (err) {
    /* A civil Hijri calculation keeps older WebViews usable. */
  }
  function today() {
    const date = new Date(Date.now());
    return Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()) / DAY;
  }
  function civilFirst(y, m) {
    // Julian day number 1948440 is 1 Muharram AH 1 in the civil tabular calendar.
    return 1948440 - 2440588 + 354 * (y - 1) + Math.floor((3 + 11 * y) / 30) + Math.ceil(29.5 * (m - 1));
  }
  function hijri(day) {
    if (formatter) {
      const p = {};
      for (const item of formatter.formatToParts(day * DAY)) p[item.type] = Number(item.value);
      if (p.month >= 1 && p.month <= 12 && p.day >= 1 && p.day <= 30 && p.year > 0)
        return { y: p.year, m: p.month, d: p.day };
    }
    let y = Math.floor((day - civilFirst(1, 1)) / 354.36667) + 1;
    while (day < civilFirst(y, 1)) y--;
    while (day >= civilFirst(y + 1, 1)) y++;
    let m = 1;
    while (m < 12 && day >= civilFirst(y, m + 1)) m++;
    return { y, m, d: day - civilFirst(y, m) + 1 };
  }
  function greg(day) {
    return new Date(day * DAY);
  }
  function given(h) {
    return h.d + ' ' + H[h.m - 1] + ' ' + h.y + ' AH';
  }
  function gregLabel(day, full) {
    const g = greg(day);
    return (
      (full ? W[g.getUTCDay()] + ', ' : '') +
      g.getUTCDate() +
      ' ' +
      (full ? G[g.getUTCMonth()] : G[g.getUTCMonth()].slice(0, 3)) +
      ' ' +
      g.getUTCFullYear()
    );
  }
  function month(day) {
    const h = hijri(day);
    const start = day - h.d + 1;
    const length = hijri(start + 29).d === 30 ? 30 : 29;
    return { h, start, length };
  }
  function shift(day, delta) {
    const cur = month(day);
    const dest = month(delta < 0 ? cur.start - 1 : cur.start + cur.length);
    return dest.start + Math.min(cur.h.d, dest.length) - 1;
  }
  function events(start) {
    const found = [];
    let pos = start;
    for (let i = 0; i < 13; i++) {
      const m = month(pos);
      const group = occasions.filter((v) => v[0] === m.h.m);
      for (const v of group)
        found.push({ title: v[2], desc: v[3], day: m.start + v[1] - 1, month: v[0], n: v[1] });
      if (i === 0 && found.length) return { here: true, dates: found };
      if (found.length >= 3) break;
      pos = m.start + m.length;
    }
    return { here: false, dates: found.slice(0, 3) };
  }
  function eventRow(v) {
    return btn(
      'cal:go' + v.day,
      '<span class="scd-num">' +
        v.n +
        '</span><span class="fill"><strong>' +
        v.title +
        '</strong><span class="fine">' +
        v.n +
        ' ' +
        H[v.month - 1] +
        ' · ' +
        gregLabel(v.day, false) +
        '</span></span>' +
        ic('right'),
      'cell',
      'Select ' + v.title + ', ' + gregLabel(v.day, true),
    );
  }
  function screen() {
    const t = today(),
      active = picked === null ? t : picked;
    const { h, start, length } = month(active);
    const list = events(start);
    const occasion = list.dates.find((v) => v.day === active);
    const badge = occasion
      ? '<div class="scd-special"><b>' + occasion.title + '</b> · ' + occasion.desc + '</div>'
      : '';
    const a = greg(start),
      b = greg(start + length - 1);
    const range =
      G[a.getUTCMonth()].slice(0, 3) +
      (a.getUTCFullYear() !== b.getUTCFullYear() ? ' ' + a.getUTCFullYear() : '') +
      (a.getUTCMonth() !== b.getUTCMonth() ? ' – ' + G[b.getUTCMonth()].slice(0, 3) : '') +
      ' ' +
      b.getUTCFullYear();
    let grid = W.map((w) => '<span class="scd-week">' + w.slice(0, 3) + '</span>').join('');
    for (let i = 0; i < a.getUTCDay(); i++) grid += '<span aria-hidden="true"></span>';
    for (let n = 1; n <= length; n++) {
      let stamp = start + n - 1,
        g = greg(stamp),
        d = g.getUTCDate();
      const evt = list.dates.find((v) => v.day === stamp);
      const label =
        (stamp === t ? 'Today, ' : '') +
        n +
        ' ' +
        H[h.m - 1] +
        ', ' +
        gregLabel(stamp, true) +
        (evt ? ', ' + evt.title : '');
      const small = d === 1 || n === 1 ? G[g.getUTCMonth()].slice(0, 3) + ' ' + d : d;
      grid += btn(
        'cal:go' + stamp,
        '<b>' + n + '</b><span>' + small + '</span>',
        'scd-day' + (stamp === t ? ' is-today' : '') + (evt ? ' scd-event' : ''),
        label,
        'aria-pressed="' + (stamp === active) + '"' + (stamp === t ? ' aria-current="date"' : ''),
      );
    }
    return (
      '<section class="scd pad">' +
      '<div class="spread scd-top"><h1>Islamic dates</h1>' +
      btn('cal:today', 'Today', 'scd-today') +
      '</div>' +
      '<section class="scd-hero" aria-live="polite">' +
      '<svg aria-hidden="true" viewBox="0 0 90 94"><circle cx="60" cy="48" r="42" fill="none" stroke="#fff6d4" opacity=".21"/>' +
      '<circle cx="60" cy="48" r="35" fill="none" stroke="#fff6d4" opacity=".21"/>' +
      '<path d="M54 22A25 25 0 1 0 79 57A28 28 0 0 1 54 22Z M62 29L64 35L70 37L64 39L62 45L60 39L54 37L60 35Z" fill="#f4d494"/>' +
      '<path d="M23 14v8m-4-4h8m-4 55v8m-4-4h8m53-61v6m-3-3h6" stroke="#f4d494"/></svg>' +
      '<div class="eyebrow">' +
      (active === t ? 'Today' : 'Selected date') +
      '</div>' +
      '<h2>' +
      given(h) +
      '</h2><p>' +
      gregLabel(active, true) +
      '</p>' +
      badge +
      '</section>' +
      '<div class="panel scd-panel"><div class="spread scd-month">' +
      icon('cal:prev', 'left', 'Previous Hijri month') +
      '<div class="center fill"><h3>' +
      H[h.m - 1] +
      ' ' +
      h.y +
      '</h3><div class="fine">' +
      range +
      '</div></div>' +
      icon('cal:next', 'right', 'Next Hijri month') +
      '</div>' +
      '<div class="scd-grid">' +
      grid +
      '</div>' +
      '<div class="scd-key fine"><b>Hijri</b><span>Gregorian below</span><span class="scd-legend">Notable day</span></div></div>' +
      '<h3 class="sub">' +
      (list.here ? 'Notable days this month' : 'Coming up after ' + H[h.m - 1]) +
      '</h3>' +
      '<div class="panel list">' +
      list.dates.map(eventRow).join('') +
      '</div>' +
      note(
        (formatter ? 'Umm al-Qura' : 'Civil Hijri') +
          ' dates follow the daytime of each local date. Islamic days begin at sunset. Follow your local mosque for moon sightings and observances.',
      ) +
      '</section>'
    );
  }
  function move(token) {
    let day = picked === null ? today() : picked;
    if (token === 'today') picked = null;
    else if (token === 'prev' || token === 'next') picked = shift(day, token === 'prev' ? -1 : 1);
    else if (/^go-?[0-9]{1,6}$/.test(token)) picked = Number(token.slice(2));
    else return;
    const scroll = document.getElementById('mainScroll');
    const keep = token !== 'today' && scroll && scroll.scrollTop < 135;
    render(!!keep);
  }
  return { screen, move, todayLabel: () => given(hijri(today())), hijri, month, shift, events };
})();
function dates() {
  return scDates.screen();
}
function calendarAction(b) {
  scDates.move(b);
}
function hijriToday() {
  return scDates.todayLabel();
}

(function () {
  const sheet = document.createElement('style');
  sheet.textContent = `
.scd .scd-top{padding:17px 0 13px}
.scd h1{font-size:31px}
.scd .scd-today{padding:0 16px;background:var(--pale);color:var(--active);border-radius:16px;font-size:14px}
.scd .scd-hero{position:relative;overflow:hidden;padding:18px 16px;background:linear-gradient(105deg,#103f37,#226354);border-radius:19px;color:#fffaf0}
.scd .scd-hero svg{position:absolute;top:2px;right:-2px;width:86px;pointer-events:none}
.scd .scd-hero h2,.scd .scd-hero p{position:relative;margin-right:60px}
.scd .scd-hero .eyebrow{color:#f0ce93}
.scd .scd-hero h2{font-size:23px;margin-top:5px}
.scd .scd-hero p{font-size:13px;color:#e3efe6;margin-top:4px}
.scd .scd-special{font-size:13px;line-height:1.5;border-top:1px solid #ffffff45;margin-top:12px;padding-top:10px;color:#f7e7c5}
.scd .scd-panel{margin:15px -6px 0;padding:10px 5px 0}
.scd .scd-month{gap:2px;margin:0 2px 9px}
.scd .scd-month h3{font-size:20px}
.scd .scd-month .fine{margin-top:2px}
.scd .scd-month .icon{color:var(--active)}
.scd .scd-grid{display:grid;grid-template-columns:repeat(7,minmax(0,1fr));text-align:center;row-gap:3px}
.scd .scd-week{color:var(--muted);font-size:11.5px;padding-bottom:4px;font-weight:700}
.scd .scd-grid .scd-day{display:flex;position:relative;flex-direction:column;font-size:16px;border-radius:14px;gap:2px;line-height:1.22;min-height:50px;font-weight:400;letter-spacing:-.3px}
.scd .scd-grid .scd-day span{font-size:11px;color:var(--muted);letter-spacing:-.2px}
.scd .scd-grid .is-today{box-shadow:inset 0 0 0 1px var(--active);background:var(--pale)}
.scd .scd-grid .scd-day[aria-pressed=true]{background:var(--base);color:#fff;box-shadow:none}
.scd .scd-grid .scd-day[aria-pressed=true] span{color:#dcf4e7}
.scd .scd-event:after,.scd .scd-legend:before{content:'';display:inline-block;width:5px;height:5px;border-radius:50%;background:var(--bronze)}
.scd .scd-event:after{position:absolute;right:8%;top:13%}
.scd .scd-event[aria-pressed=true]:after{background:#ffe4ae}
.scd .scd-key{display:flex;align-items:center;justify-content:center;border-top:1px solid var(--border);margin:9px 6px 0;padding:10px 0;gap:14px;font-size:11.5px}
.scd .scd-key b{color:var(--ink)}
.scd .scd-legend:before{margin:0 5px 2px 0}
.scd .scd-num{font:21px Fraunces,serif;color:var(--active);background:var(--pale);border-radius:14px;height:42px;width:42px;display:grid;place-items:center}
.scd .cell .fine{display:block}
@media(max-width:370px){.scd .scd-hero h2{font-size:21px}.scd .scd-hero svg{width:70px}.scd .scd-hero h2,.scd .scd-hero p{margin-right:44px}.scd .scd-key{font-size:11px;gap:9px}.scd .scd-month h3{font-size:18px}.scd .scd-day span{font-size:10px}.scd h1{font-size:28px}}
`;
  document.head.appendChild(sheet);
})();
