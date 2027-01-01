'use strict';
const $ = (id) => document.getElementById(id),
  screenEl = $('screen'),
  app = $('app'),
  modal = $('modal');
const photos = Object.fromEntries(Object.keys(info).map((n) => [n, 'pages/' + n + '.webp']));
const names = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
let s = {},
  minutes = [],
  clockTimer,
  bannerTimer,
  pendingSetup;
function api(op, args = {}) {
  return JSON.parse(Companion.request(JSON.stringify({ ...args, op })));
}
function applyState(data) {
  s = data;
  useAdhkarOptions();
  minutes = s.minutes || [];
  clearTimeout(clockTimer);
  if (s.until)
    clockTimer = setTimeout(() => resumeApp(''), Math.max(1100, s.until - Date.now() + 250));
}
function save(op, args = {}) {
  const result = api(op, args);
  if (result.error) {
    flash(result.error);
    return false;
  }
  applyState(result);
  return true;
}
function flash(text) {
  $('banner').textContent = text;
  $('banner').hidden = false;
  clearTimeout(bannerTimer);
  bannerTimer = setTimeout(() => ($('banner').hidden = true), 4200);
}
const places = [
  ['Abuja', 9.0765, 7.3986],
  ['Dubai', 25.2048, 55.2708],
  ['Ibadan', 7.3775, 3.947],
  ['Ilorin', 8.4966, 4.5421],
  ['Kano', 12.0022, 8.592],
  ['Lagos', 6.5244, 3.3792],
  ['London', 51.5072, -0.1276],
  ['Madinah', 24.47, 39.6111],
  ['Makkah', 21.4225, 39.8262],
  ['New York', 40.7128, -74.006],
  ['Port Harcourt', 4.8156, 7.0498],
];
places.push(
  ['Abeokuta', 7.1475, 3.3619],
  ['Akure', 7.2526, 5.1931],
  ['Benin City', 6.335, 5.6037],
  ['Kaduna', 10.51, 7.4167],
  ['Katsina', 12.99, 7.6],
  ['Sokoto', 13.06, 5.24],
  ['Zaria', 11.08, 7.71],
  ['Osogbo', 7.77, 4.56],
  ['Ogbomoso', 8.133, 4.25],
  ['Minna', 9.61, 6.55],
  ['Maiduguri', 11.831, 13.151],
  ['Jos', 9.93, 8.89],
  ['Accra', 5.6, -0.187],
);
places.sort((a, b) => a[0].localeCompare(b[0]));
const methods = [
  'Muslim World League',
  'Egyptian General Authority',
  'University of Islamic Sciences, Karachi',
  'North America (ISNA)',
  'Moonsighting Committee',
  'Singapore',
];
function selectField(id, label, options, val) {
  return (
    '<label class="field"><span>' +
    label +
    '</span><select id="' +
    id +
    '">' +
    options
      .map(
        (v, i) =>
          '<option value="' + i + '" ' + (i === val ? 'selected' : '') + '>' + v + '</option>',
      )
      .join('') +
    '</select></label>'
  );
}
function inputField(id, label, v, placeholder) {
  return (
    '<label class="field fill"><span>' +
    label +
    '</span><input id="' +
    id +
    '" type="text" autocomplete="off" value="' +
    (v ?? '') +
    '" placeholder="' +
    placeholder +
    '"></label>'
  );
}
function hhmm(n) {
  return String(Math.floor(n / 60)).padStart(2, '0') + ':' + String(n % 60).padStart(2, '0');
}
let setupFrom = 'prayer',
  waiting = false;
function setup() {
  let cfg = s.schedule || {},
    place = places.findIndex((x) => cfg.lat === x[1] && cfg.lon === x[2]) + 1;
  let manual = cfg.lat != null && !place;
  return (
    bar(setupFrom, 'Prayer times', s.zone) +
    '<div class="pad setup">' +
    selectField(
      'methodType',
      'Timetable',
      ['Calculate each day', 'Enter mosque times'],
      cfg.fixed ? 1 : 0,
    ) +
    '<div id="auto" ' +
    (cfg.fixed ? 'hidden' : '') +
    '><h3 class="sub">Where do you pray?</h3>' +
    btn('locate', ic('locate') + 'Use my location', 'secondary') +
    '<p id="gpsHelp" role="status" class="fine">Use an approximate location once, or choose a city below.</p>' +
    selectField(
      'place',
      'Nearby city',
      ['Choose a city', ...places.map((p) => p[0]), 'Other · enter coordinates'],
      manual ? places.length + 1 : place,
    ) +
    '<div id="coords" ' +
    (manual ? '' : 'hidden') +
    '><div class="flex">' +
    inputField('lat', 'Latitude', cfg.lat, 'e.g. 6.5244') +
    inputField('lon', 'Longitude', cfg.lon, 'e.g. 3.3792') +
    '</div></div>' +
    '<details><summary>Calculation preferences</summary>' +
    selectField('method', 'Calculation method', methods, cfg.method || 0) +
    selectField('school', 'Asr rule', ['Standard', 'Hanafi'], cfg.hanafi ? 1 : 0) +
    '</details></div>' +
    '<div id="fixed" ' +
    (!cfg.fixed ? 'hidden' : '') +
    '><p class="muted">Enter today’s local times. They repeat until you change them.</p><div class="panel list">' +
    names
      .map(
        (n, i) =>
          '<label class="cell">' +
          ic(n) +
          '<strong class="fill">' +
          n +
          '</strong><input class="entry" type="time" id="time' +
          i +
          '" value="' +
          (cfg.fixed ? hhmm(cfg.manual[i]) : '') +
          '"></label>',
      )
      .join('') +
    '</div></div>' +
    btn('reviewSetup', 'Review prayer times ' + ic('arrow'), 'primary') +
    note('Check the times with your mosque. Update your location when you travel.') +
    '</div>'
  );
}
function located(data) {
  if (view !== 'setup' || !waiting || !$('gpsHelp')) return;
  waiting = false;
  if (data.error) {
    $('gpsHelp').textContent = data.error;
    return;
  }
  $('lat').value = data.lat.toFixed(4);
  $('lon').value = data.lon.toFixed(4);
  $('coords').hidden = false;
  $('place').value = places.length + 1;
  $('gpsHelp').textContent = 'Location found. Check the times before saving.';
}
function readSetup() {
  let fixed = $('methodType').value === '1',
    page = s.page;
  let req = { fixed, page };
  if (fixed) {
    req.manual = names.map((_, i) => {
      let [h, m] = $('time' + i)
        .value.split(':')
        .map(Number);
      return h * 60 + m;
    });
    if (req.manual.some((t) => !Number.isFinite(t))) return flash('Enter a time for each prayer.');
  } else {
    const coords = [$('lat').value.trim(), $('lon').value.trim()];
    if (coords.some((v) => !v || !Number.isFinite(Number(v))))
      return flash('Select a city or enter both coordinates.');
    Object.assign(req, {
      lat: +coords[0],
      lon: +coords[1],
      method: +$('method').value,
      hanafi: $('school').value === '1',
    });
  }
  const preview = api('preview', req);
  if (preview.error) return flash(preview.error);
  pendingSetup = req;
  show(
    'Check your timetable',
    '<p class="muted">' +
      preview.day +
      ' · ' +
      preview.zone +
      '</p><div class="spacer"></div><div class="panel list">' +
      names
        .map(
          (n, i) =>
            '<div class="cell" style="min-height:46px;padding:7px 0">' +
            ic(n) +
            '<b class="fill">' +
            n +
            '</b>' +
            clock(preview.minutes[i]) +
            '</div>',
        )
        .join('') +
      '</div>' +
      note('Before Fajr, the previous prayer day is still active.') +
      btn('saveSetup', 'Save timetable', 'primary'),
    'Local prayer day',
  );
}

let view = 'today',
  origin = 'today',
  mode = '',
  num = 2,
  period = 0,
  pos = 0,
  tmp = {},
  oldFocus,
  session = null;
const now = () => names[s.index],
  next = () => names[(s.index + 1) % 5],
  done = () => (s.configured ? s.read[s.index] != null : Object.keys(s.read).length === 5),
  evening = () =>
    s.configured
      ? s.index >= 2
      : [0, 1, 2, 3, 4, 18, 19, 20, 21, 22, 23].includes(new Date(Date.now()).getHours());
function clock(t) {
  return (
    (Math.floor(t / 60) % 12 || 12) +
    ':' +
    String(t % 60).padStart(2, '0') +
    (t % 1440 < 720 ? ' AM' : ' PM')
  );
}
function btn(act, label, cls = '', aria = '', extra = '') {
  return (
    '<button type="button" data-act="' +
    act +
    '" class="' +
    cls +
    '" ' +
    (aria ? 'aria-label="' + aria + '" ' : '') +
    extra +
    '>' +
    label +
    '</button>'
  );
}
const icon = (act, n, aria, c = '') => btn(act, ic(n), 'icon ' + c, aria);
function glyph(n) {
  return '<span class="glyph">' + ic(n) + '</span>';
}
function note(t) {
  return '<p class="note">' + ic('info') + '<span>' + t + '</span></p>';
}
function head(cap, h, desc) {
  return (
    '<header class="head"><div class="eyebrow">' +
    cap +
    '</div><h1>' +
    h +
    '</h1><p class="muted">' +
    desc +
    '</p></header>'
  );
}
function bar(back, title, sub, end) {
  return (
    '<header class="spread bar">' +
    icon(back, 'back', 'Go back', 'back') +
    '<div class="center fill"><h3>' +
    title +
    '</h3><p class="fine">' +
    sub +
    '</p></div>' +
    (end || '<span class="icon"></span>') +
    '</header>'
  );
}
function cell(act, n, t, by = '', right = ic('right')) {
  return btn(
    act,
    glyph(n) +
      '<div class="fill"><strong>' +
      t +
      '</strong><p class="fine">' +
      by +
      '</p></div>' +
      right,
    'cell',
  );
}
function toggle(active) {
  return '<span class="switch ' + (active ? 'on' : '') + '"><b></b></span>';
}
function nav() {
  let active =
    {
      other: 'settings',
      setup: 'prayer',
      reminders: 'prayer',
      qibla: 'prayer',
      dates: 'today',
      adhkar: 'adhkar',
      tasbih: 'today',
      progress: 'today',
    }[view] || view;
  return (
    '<nav class="nav" aria-label="Main">' +
    ['Home', 'Prayer', 'Quran', 'Adhkar', 'Settings']
      .map((v, i) => {
        let target = i === 0 ? 'today' : v.toLowerCase();
        return btn(
          target,
          '<span>' + ic(['home', 'mosque', 'book', 'beads', 'settings'][i]) + '</span>' + v,
          '',
          '',
          active === target ? 'aria-current="page"' : '',
        );
      })
      .join('') +
    '</nav>'
  );
}
function prettyDate() {
  return new Date(Date.now()).toLocaleDateString('en-GB', {
    weekday: 'long',
    day: 'numeric',
    month: 'short',
  });
}
function prayerPlace() {
  if (!s.configured) return 'Set prayer times';
  if (s.schedule.fixed) return 'Mosque timetable';
  let p = places.find((v) => v[1] === s.schedule.lat && v[2] === s.schedule.lon);
  return p ? p[0] : 'Local timetable';
}
function eta() {
  let m = Math.ceil((s.until - Date.now()) / 60000);
  return m > 0 ? (m >= 60 ? Math.floor(m / 60) + 'h ' : '') + (m % 60) + 'm' : 'now';
}
function dayHero(prayers) {
  const time = new Date(Date.now()),
    hour = time.getHours();
  const phase = s.configured
    ? s.index
    : hour < 5 || hour >= 20
      ? 4
      : hour < 11
        ? 0
        : hour < 15
          ? 1
          : hour < 18
            ? 2
            : 3;
  const location = prayerPlace();
  const title = prayers ? '<h2>Prayer</h2>' : brand;
  const info = s.configured
    ? '<span class="eyebrow">Next prayer · ' +
      location +
      '</span><h1>' +
      next() +
      '</h1>' +
      '<span class="time"><strong>' +
      clock(s.nextTime) +
      '</strong><span class="timeTo">in <span id="eta">' +
      eta() +
      '</span></span></span>'
    : '<span class="eyebrow">' +
      prettyDate() +
      '</span><h1>As-salāmu<br>ʿalaykum</h1><span class="time">' +
      hijriToday() +
      '</span>';
  return (
    '<div class="hero welcome phase' +
    phase +
    '">' +
    art(phase >= 3, phase) +
    '<div class="top spread">' +
    title +
    '<div class="skyTools">' +
    icon('reminders', 'bell', 'Reading reminders', 'hbell') +
    icon(
      'dark',
      s.dark ? 'Dhuhr' : 'Isha',
      s.dark ? 'Use light theme' : 'Use dark theme',
      'hbell',
    ) +
    '</div></div>' +
    (prayers
      ? '<div class="heroText">' + info + '</div>'
      : btn(
          s.configured ? 'prayer' : 'dates',
          info,
          'heroText',
          s.configured
            ? 'Next prayer ' + next() + ' at ' + clock(s.nextTime)
            : 'Open Hijri calendar',
        )) +
    '</div>'
  );
}
setInterval(() => {
  if ($('eta')) $('eta').textContent = eta();
}, 20000);

function shortcuts() {
  const items = [
    ['tasbih', 'beads', 'Tasbih'],
    ['qibla', 'compass', 'Qibla'],
    ['reminders', 'bell', 'Reminders'],
    ['progress', 'stats', 'Progress'],
  ];
  return '<div class="quick">' + items.map(([a, i, n]) => btn(a, glyph(i) + n)).join('') + '</div>';
}
function readingTrack() {
  const total = Object.keys(s.read).length;
  const rows = names
    .map((name, i) => {
      const page = s.read[i],
        current = i === s.index && !page;
      const desc = page ? 'page ' + page + ' read' : current ? 'current reading' : 'reading';
      return btn(
        'slot:' + i,
        '<span class="prayerStop">' +
          ic(page ? 'check' : name) +
          '</span><span>' +
          name +
          '</span>',
        'rung ' + (page ? 'filled' : current ? 'live' : ''),
        name + ' · ' + desc,
        current ? 'aria-current="step"' : '',
      );
    })
    .join('');
  return (
    '<section class="dailyTrack"><div class="spread"><strong>After salah</strong><span>' +
    total +
    ' of 5 pages</span></div><div class="rungs">' +
    rows +
    '</div></section>'
  );
}
function readCard(home) {
  const p = s.page;
  let title, sub, cap, act, label;
  if (!p) {
    cap = 'Mushaf complete';
    title = 'Alhamdulillah';
    sub = 'You reached page 604.';
    act = 'restart';
    label = 'Begin a new reading';
  } else {
    title = info[p][0];
    sub = 'Page ' + p + ' &nbsp;·&nbsp; ' + info[p][1];
    cap = done()
      ? s.configured
        ? now() + ' complete'
        : 'Daily goal complete'
      : s.configured
        ? 'After ' + now()
        : 'Your next page';
    act = done() ? 'continue' : 'routine';
    label = (done() ? 'Keep reading · Page ' : 'Read page ') + p;
  }
  return (
    '<section class="panel readCard"><div class="spread nextPage"><div class="fill"><div class="eyebrow">' +
    cap +
    '</div><h2>' +
    html(title) +
    '</h2>' +
    '<p class="muted">' +
    sub +
    '</p></div><div class="jacket"><svg class="halo" viewBox="0 0 120 120" aria-hidden="true">' +
    [57, 50, 40].map((r) => rose(60, 60, r, 'currentColor')).join('') +
    '</svg>' +
    book() +
    '</div></div>' +
    btn(act, ic('book') + '<span>' + label + '</span>' + ic('arrow'), 'primary') +
    (home ? readingTrack() : '') +
    '</section>'
  );
}
function today() {
  const friday = new Date(Date.now()).getDay() === 5;
  const last = s.places.page,
    chapter = hasChapter(last, s.places.chapter) ? s.places.chapter : 0;
  const heading = chapter ? chapters[chapter - 1][0] : last ? info[last][0] : '';
  const free = last
    ? cell('freeLast', 'book', 'Continue ' + html(heading), 'Free reading · Page ' + last)
    : '';
  const kahf =
    friday && chapter !== 18
      ? cell('surah:18', 'Isha', 'Surah Al-Kahf', 'Friday · Free reading')
      : '';
  const setup = !s.configured
    ? cell(
        'setup',
        'mosque',
        s.reviewSchedule ? 'Check your prayer city' : 'Set prayer times',
        s.reviewSchedule
          ? 'Reminders paused · Review your time zone'
          : 'Choose a reminder time for each salah',
      )
    : '';
  const calendar = cell('dates', 'calendar', hijriToday(), prettyDate());
  return (
    dayHero(false) +
    '<div class="pad homeBody">' +
    readCard(true) +
    '<div class="spread adTitle"><h3>Daily Adhkar</h3>' +
    btn('adhkar', 'View all ' + ic('right'), 'link') +
    '</div><div class="sittings">' +
    sittingCard(0) +
    sittingCard(1) +
    '</div>' +
    (free || kahf ? '<div class="homeExtras">' + free + kahf + '</div>' : '') +
    shortcuts() +
    '<div class="panel list">' +
    setup +
    calendar +
    '</div></div>'
  );
}
function prayed(i) {
  return !!(s.prayed & (1 << i));
}
function prayerRow(n, i) {
  const current = s.configured && i === s.index,
    marked = prayed(i);
  const detail = s.read[i]
    ? 'Page ' + s.read[i] + ' read'
    : marked
      ? 'Prayed'
      : current
        ? 'Current prayer'
        : s.configured && i === s.index + 1
          ? 'Up next'
          : '';
  const icon =
    '<span class="prayed ' +
    (marked ? 'checked' : '') +
    '">' +
    (marked ? ic('check') : '') +
    '</span>';
  const clockLabel = s.configured ? clock(minutes[i]) : '';
  return btn(
    'prayed:' + i,
    glyph(n) +
      '<div class="fill"><strong>' +
      n +
      '</strong>' +
      (detail ? '<p class="fine">' + detail + '</p>' : '') +
      '</div>' +
      (clockLabel ? '<span class="salahTime">' + clockLabel + '</span>' : '') +
      icon,
    'cell salahTimeRow' + (current ? ' currentTime' : ''),
    [n, clockLabel, detail, marked ? 'Unmark prayer' : 'Mark as prayed'].filter(Boolean).join(', '),
    'aria-pressed="' + marked + '"' + (current ? ' aria-current="time"' : ''),
  );
}
function prayer() {
  const cfg = s.configured;
  return (
    (cfg ? dayHero(true) : head('Daily worship', 'Prayer', prettyDate() + ' · ' + hijriToday())) +
    '<div class="pad ' +
    (cfg ? 'hasTimes' : '') +
    '">' +
    (!cfg
      ? '<section class="panel prayerIntro">' +
        mini(0) +
        '<h3>Set your prayer times</h3><p class="muted">' +
        (s.reviewSchedule
          ? 'Your saved city or timetable no longer matches the local time. Check your phone’s time zone and update your city or mosque times. You can keep reading.'
          : 'Choose a city, use your location or enter your mosque’s timetable.') +
        '</p>' +
        btn('setup', 'Set times ' + ic('arrow'), 'primary') +
        '</section>'
      : '') +
    '<div class="panel list timesList"><div class="spread"><h3>Your salah</h3>' +
    (cfg
      ? btn('setup', ic('timer') + 'Edit times', 'link')
      : '<span class="fine">' + names.filter((_, i) => prayed(i)).length + ' of 5</span>') +
    '</div>' +
    names.map(prayerRow).join('') +
    '</div>' +
    '<p class="fine trackHint">Tap a prayer to mark it as prayed.' +
    (s.day !== s.today ? ' Showing ' + s.day + ' until Fajr.' : '') +
    '</p>' +
    '<div class="panel list">' +
    cell(
      'reminders',
      'bell',
      'Reading reminders',
      cfg && s.alerts ? 'Adjust each prayer separately' : 'Choose when to read',
    ) +
    cell('qibla', 'compass', 'Qibla', 'Direction towards the Kaaba') +
    '</div></div>'
  );
}
function progress() {
  let days = names.filter((n, i) => prayed(i)).length,
    read = Object.keys(s.read).length;
  return (
    bar('today', 'Daily progress', s.day) +
    '<div class="pad"><div class="panel summary"><h2>' +
    read +
    ' of 5 after salah</h2><p class="muted">' +
    (s.page ? 'Next unread page · ' + s.page : 'Mushaf complete') +
    (s.extra.length ? ' · ' + s.extra.length + ' extra' : '') +
    '</p>' +
    readingTrack() +
    '</div>' +
    weekPanel() +
    '<h3 class="sub">Today’s worship</h3><div class="panel list">' +
    cell('prayer', 'mosque', 'Salah', days + ' of 5 marked as prayed') +
    cell(
      'begin:0',
      'Fajr',
      'Morning Adhkar',
      recited(0) + ' of ' + dhikrs[0].length + ' complete',
    ) +
    cell(
      'begin:1',
      'Isha',
      'Evening Adhkar',
      recited(1) + ' of ' + dhikrs[1].length + ' complete',
    ) +
    '</div>' +
    note(
      'Reading a page and marking a prayer are separate. Missed readings never add extra pages.',
    ) +
    '</div>'
  );
}

function weekPanel() {
  const h = api('history'),
    records = h.history;
  if (!records) return '<p class="fine">Reading history unavailable. Try reopening Progress.</p>';
  let dates = Object.keys(records).sort(),
    total = dates.reduce((n, k) => n + Object.keys(records[k]).length + h.more[k].length, 0);
  return (
    '<div class="spread weekTitle"><h3>Last 7 days</h3><span class="fine">' +
    total +
    (total === 1 ? ' page' : ' pages') +
    '</span></div><div class="week">' +
    dates
      .map((day, i) => {
        let n = Object.keys(records[day]).length + h.more[day].length,
          date = new Date(day + 'T12:00:00');
        return btn(
          'history:' + day,
          '<span>' +
            n +
            '</span><i style="--height:' +
            Math.min(100, n * 20) +
            '%"></i><small>' +
            date.toLocaleDateString('en-GB', { weekday: 'short' }) +
            '</small>',
          'wday ' + (i === 6 ? 'wcur' : ''),
          day + ' · ' + n + ' pages read',
        );
      })
      .join('') +
    '</div>'
  );
}
function dayRecord(d) {
  const h = api('history'),
    record = h.history?.[d];
  if (!record) return render();
  let rows = names
    .filter((n) => record[n])
    .map((n) =>
      cell(
        'browse:' + record[n],
        n,
        'After ' + n,
        'Page ' + record[n] + ' · ' + info[record[n]][0],
      ),
    )
    .join('');
  rows += h.more[d]
    .map((p) => cell('browse:' + p, 'book', 'Continued reading', 'Page ' + p + ' · ' + info[p][0]))
    .join('');
  return show(
    new Date(d + 'T12:00:00').toLocaleDateString('en-GB', {
      weekday: 'long',
      month: 'long',
      day: 'numeric',
    }),
    rows
      ? '<div class="panel list">' + rows + '</div>'
      : '<p class="muted">No readings recorded for this day. Your next page stays saved.</p>' +
          btn('dismiss', 'Close', 'primary'),
    'Reading history',
  );
}
let reminderFrom = 'prayer';

function remind() {
  if (!s.configured)
    return (
      bar(reminderFrom, 'Reading reminders', 'After salah') +
      '<div class="pad"><div class="panel prayerIntro">' +
      mini(0) +
      '<h3>One page after salah</h3><p class="muted">Set your local prayer times, then choose a reminder for each prayer. If you miss one, your page waits for you.</p>' +
      btn('setup', 'Set prayer times', 'primary') +
      '</div>' +
      btn('today', 'Back to Home', 'link') +
      '</div>'
    );
  let detail = !s.alerts
    ? 'Reading reminders are paused.'
    : !s.allowed
      ? 'Android notifications are off.'
      : s.precise
        ? 'Reminders can use precise timing.'
        : 'Android may delay alerts to save battery.';
  return (
    bar(reminderFrom, 'Reading reminders', 'Choose a delay for each salah') +
    '<div class="pad">' +
    '<div class="headerCard"><p>' +
    detail +
    '</p>' +
    (!s.allowed
      ? btn('permission', 'Allow alerts', 'link') +
        ' &nbsp; ' +
        btn('notifications', 'Phone settings', 'link')
      : !s.precise
        ? btn('precise', 'Allow precise timing', 'link')
        : '') +
    '</div>' +
    '<div class="panel list">' +
    cell(
      'alerts',
      'bell',
      'Reading reminders',
      s.alerts ? 'Enabled in the app' : 'Paused',
      toggle(s.alerts),
    ) +
    names
      .map((x, i) =>
        cell(
          'edit:' + i,
          x,
          x,
          clock(minutes[i]) +
            (s.enabled[i]
              ? s.remind[i] >= 0
                ? '  →  ' + clock(s.remind[i])
                : ' · Delay too long'
              : ''),
          '<span class="offset">' +
            (s.enabled[i] ? (s.delays[i] ? '+' + s.delays[i] + ' min' : 'At salah') : 'Off') +
            '</span>' +
            ic('right'),
        ),
      )
      .join('') +
    '</div><div class="spacer"></div>' +
    btn('test', ic('bell') + 'Send a test reminder', 'secondary') +
    note(
      'The times above are for the prayer day beginning ' +
        s.day +
        '. A reminder that would arrive during the next prayer is skipped.',
    ) +
    '<div class="panel list">' +
    cell('other', 'Fajr', 'Other reminders', 'Adhan, Adhkar and Friday') +
    cell('setup', 'timer', 'Change prayer timetable', prayerPlace()) +
    '</div>' +
    '</div>'
  );
}

function settings() {
  refreshBook();
  const font = s.options.amiri ? 'Amiri' : 'Noto Naskh Arabic';
  const paper = s.options.textReader
    ? 'Read by ayah'
    : bookState.available
      ? 'Printed pages'
      : 'Arabic text';
  const appearance =
    '<div class="panel list appearance">' +
    cell('size', 'type', 'Arabic & reading', font + ' · ' + s.size + ' px') +
    cell(
      'dark',
      s.dark ? 'Isha' : 'Dhuhr',
      'Dark mode',
      'Keep the printed page in color',
      toggle(s.dark),
    ) +
    cell(
      'awake',
      'timer',
      'Keep screen on',
      'While reading Quran or Adhkar',
      toggle(s.options.keepAwake),
    ) +
    '</div>';
  const reading =
    '<h3 class="sub">Quran</h3><div class="panel list">' +
    cell(
      'start',
      'book',
      'Main reading',
      s.page ? 'Next unread · Page ' + s.page : 'Mushaf complete',
    ) +
    cell(
      'printed',
      'offline',
      'Madinah Mushaf',
      '<span id="bookLabel">' + bookLabel(bookState) + '</span>',
    ) +
    cell('readSettings', 'expand', 'Quran display', paper + ' · Zoom and text') +
    cell('progress', 'stats', 'Daily progress', 'Reading, salah and Adhkar') +
    '</div>';
  const worship =
    '<h3 class="sub">Worship</h3><div class="panel list">' +
    cell('setup', 'mosque', 'Prayer timetable', prayerPlace()) +
    cell(
      'reminders',
      'bell',
      'After salah',
      s.alerts ? 'Edit each reminder separately' : 'Reading reminders paused',
    ) +
    cell('other', 'Fajr', 'Other reminders', 'Adhan, Adhkar and Friday Al-Kahf') +
    cell('dates', 'calendar', 'Hijri calendar', hijriToday()) +
    '</div>';
  return (
    '<header class="head"><div class="eyebrow">Spiritual Companion</div><h1>Settings</h1></header>' +
    '<div class="pad preferences">' +
    appearance +
    reading +
    worship +
    btn('about', 'Sources & credits ' + ic('right'), 'link') +
    note('Spiritual Companion 2.0.0 · Your progress, notes and preferences stay on this phone.') +
    '</div>'
  );
}
function chooseStart() {
  return show(
    'Your next unread page',
    '<p class="muted">Change where your daily reading continues. Completed readings stay in your history.</p><label class="field"><span>Page 1 to 604</span><input type="number" inputmode="numeric" required min="1" max="604" id="startPage" value="' +
      (s.page || 1) +
      '"></label><p id="pageLabel" class="fine">' +
      info[s.page || 1][0] +
      '</p>' +
      btn('setstart', 'Save reading place', 'primary'),
    'Daily reading',
  );
}
function meaning() {
  const verses = meanings[num];
  return show(
    'Page ' + num,
    '<div class="translation">' +
      verses
        .map(
          ([ref, text]) =>
            '<p><b>' +
            ref +
            '</b> ' +
            text.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;') +
            '</p>',
        )
        .join('') +
      '</div>' +
      btn('dismiss', 'Return to the Mushaf', 'primary'),
    'Saheeh International · English',
  );
}

function render(keep = false) {
  if (window.Companion?.readingScreen)
    Companion.readingScreen(!!s.options.keepAwake && ['reader', 'dhikr'].includes(view));
  const previousPrint = keep && printedView ? printedView.snapshot() : null;
  detachPrintedView();
  const passage = keep && view === 'reader' ? visiblePassage() : null;
  const focused = document.activeElement?.dataset.act;
  let top = $('reading')?.scrollTop || 0,
    st = $('mainScroll')?.scrollTop || 0;
  modal.hidden = true;
  modal.innerHTML = '';
  screenEl.inert = false;
  app.style.setProperty('--arabic-size', s.size + 'px');
  app.classList.toggle('dark', s.dark);
  app.classList.toggle('amiri', !!s.options.amiri);
  if (view === 'reader') {
    renderReader(keep, $('frame')?.scrollTop || 0, previousPrint, passage);
  } else if (view === 'dhikr') {
    screenEl.innerHTML = dhikr();
    if (keep) $('reading').scrollTop = top;
  } else {
    let fn = {
      today,
      quran: library,
      adhkar,
      reminders: remind,
      settings,
      success,
      setup,
      prayer,
      other: otherAlerts,
      progress,
      dates,
      tasbih,
      qibla,
    }[view];
    screenEl.innerHTML =
      '<div class="scroll" id="mainScroll">' + fn() + '</div>' + (view !== 'success' ? nav() : '');
    if (keep) $('mainScroll').scrollTop = st;
  }
  if (keep && focused)
    screenEl.querySelector('[data-act="' + focused + '"]')?.focus({ preventScroll: true });
  if (activePlayer()) audioUpdate(playing);
}
function show(title, body, cap = 'Spiritual Companion') {
  $('floatingAudio').innerHTML = '';
  if (modal.hidden) oldFocus = document.activeElement;
  modal.hidden = false;
  screenEl.inert = true;
  modal.innerHTML =
    '<section role="dialog" aria-modal="true" aria-labelledby="dialogTitle" class="sheet"><div class="spread"><div class="eyebrow">' +
    cap +
    '</div>' +
    icon('dismiss', 'close', 'Close dialog', 'edge') +
    '</div><h2 id="dialogTitle">' +
    title +
    '</h2>' +
    body +
    '</section>';
  modal.querySelector('button').focus({ preventScroll: true });
}
function dismiss() {
  modal.hidden = true;
  modal.innerHTML = '';
  screenEl.inert = false;
  oldFocus?.focus?.({ preventScroll: true });
  if (activePlayer()) audioUpdate(playing);
}
// Use the timetable for this day. A changing tomorrow's Fajr or a
// daylight-saving transition is resolved by the native alarm scheduler.
function lastDelay(i) {
  if (i === 4 && !s.schedule.fixed) return 60;
  const minutesToNext = (minutes[(i + 1) % 5] - minutes[i] + 1440) % 1440;
  return minutesToNext ? Math.min(60, minutesToNext - 1) : 60;
}
function delayLabel(i, delay) {
  return delay <= lastDelay(i)
    ? 'Remind me at ' + clock(minutes[i] + delay)
    : 'Choose 0–' + lastDelay(i) + ' minutes to stay before ' + names[(i + 1) % 5] + '.';
}
function offset() {
  const i = tmp.id,
    t = minutes[i],
    d = tmp.delay,
    limit = lastDelay(i);
  const step =
    '<div class="adjust">' +
    icon('less', 'minus', 'One minute less') +
    '<input id="delay" aria-label="Delay in minutes" type="number" required min="0" max="' +
    limit +
    '" step="1" inputmode="numeric" value="' +
    d +
    '">' +
    icon('more', 'plus', 'One minute more') +
    '</div>';
  const options = [0, 5, 10, 15, 30]
    .filter((n) => n <= limit)
    .map((v) =>
      btn(
        'quick:' + v,
        v ? '+' + v : '0',
        'chip ' + (d === v ? 'on' : ''),
        'After ' + v + ' minutes',
        'aria-pressed="' + (d === v) + '"',
      ),
    )
    .join('');
  const content = tmp.enabled
    ? '<p class="fine center">Minutes after ' +
      names[i] +
      '</p>' +
      step +
      '<div class="chips">' +
      options +
      '</div><div id="at" aria-live="polite" class="muted center">' +
      delayLabel(i, d) +
      '</div>'
    : '<p class="muted">Your page remains available on Home.</p>';
  show(
    names[i] + ' reminder',
    '<p class="muted">Prayer time · ' +
      clock(t) +
      '</p>' +
      btn(
        'toggle',
        glyph('bell') + '<strong class="fill">Reading reminder</strong>' + toggle(tmp.enabled),
        'cell',
        'Reading reminder',
        'role="switch" aria-checked="' + tmp.enabled + '"',
      ) +
      content +
      btn('apply', 'Save reminder', 'primary'),
    'After salah',
  );
}

function action(str) {
  $('banner').hidden = true;
  let [a, b] = str.split(':'),
    i = Number(b),
    target = dhikrs[period][pos];
  if (
    [
      'today',
      'other',
      'adhkar',
      'quran',
      'reminders',
      'settings',
      'setup',
      'prayer',
      'dates',
      'tasbih',
      'qibla',
      'progress',
    ].includes(a)
  ) {
    if (a === 'adhkar' && view !== 'dhikr' && view !== 'adhkar') period = Number(evening());
    if (a === 'setup') setupFrom = view;
    if (a === 'reminders' && view !== 'setup') reminderFrom = view;
    waiting = false;
    view = a;
    return render();
  }
  switch (a) {
    case 'adhan':
      return prayerSound();
    case 'chooseAdhan':
      return changeAlert({ adhanMode: i }, i !== 0);
    case 'alertAt':
      return timedAlert(i);
    case 'setOther': {
      const field = $('extraTime');
      if (!field.reportValidity()) return;
      const [h, m] = field.value.split(':').map(Number);
      const k = alertKeys[i];
      return changeAlert({ [k + 'On']: true, [k + 'Time']: h * 60 + m }, true);
    }
    case 'offOther':
      return changeAlert({ [alertKeys[i] + 'On']: false }, false);
    case 'searchAyah':
      return searchAyah();
    case 'moreResults':
      return moreResults();
    case 'continue':
      return openMain(false);
    case 'outside':
      return switchPurpose(false);
    case 'forSalah':
      return switchPurpose(true);
    case 'undoReading':
      return askUndo();
    case 'confirmUndo': {
      if (view !== 'success' || !lastTicket) return;
      if (!save('undoReading', { ticket: lastTicket })) return;
      lastTicket = '';
      view = 'today';
      render();
      flash('Page ' + s.page + ' is ready again.');
      return;
    }
    case 'advance':
      return advanceMain();
    case 'turn':
      return openFree(i, chapterFocus);
    case 'surah':
      return openChapter(i);
    case 'resumeChapter':
      return openFree(s.places[i], i);
    case 'newChapter':
      return openFree(chapters[i - 1][1], i);
    case 'places':
      return chapterPlaces();
    case 'freeLast':
      return openFree(s.places.page, s.places.chapter);
    case 'countMain':
      if (partialReading(!$('folio'))) return openMain(false);
      return show(
        'Count page ' + num + '?',
        '<p class="muted">This is your next unread page. Finish it here to update your main reading, or keep browsing.</p>' +
          btn('advance', 'Finish this page', 'primary') +
          (!done() ? btn('routine', 'Open for salah', 'secondary') : '') +
          btn('dismiss', 'Keep browsing', 'link'),
        'My reading',
      );
    case 'printed':
      return bookSheet();
    case 'checkPages':
      api('checkPages');
      return refreshBook();
    case 'importBook':
      api('choosePages');
      return;
    case 'readMenu':
      return readerMenu();
    case 'readSettings':
      return show(
        'Quran display',
        '<div class="panel list">' +
          cell(
            'defaultPrint',
            'book',
            'Printed Mushaf',
            bookLabel(bookState),
            toggle(!s.options.textReader && bookState.available),
          ) +
          cell(
            'defaultText',
            'translate',
            'Read by ayah',
            'Font size, English and tafsir',
            toggle(s.options.textReader || !bookState.available),
          ) +
          '</div>' +
          printPreferences(),
        'Reading preferences',
      );
    case 'defaultPrint':
      if (!bookState.available) return bookSheet();
      if (preference({ textReader: false })) render(true);
      return;
    case 'defaultText':
      if (preference({ textReader: true })) {
        render(true);
        readerOptions();
      }
      return;
    case 'readerMode':
      return changeReaderMode();
    case 'readPrefs':
      return readerOptions();
    case 'switchRead':
      if (preference({ [b]: !s.options[b] })) {
        render(true);
        readerOptions();
      }
      return;
    case 'retryText':
      if (view === 'reader' && $('openingText')) render();
      return;
    case 'asText':
      if (preference({ textReader: true })) render(true);
      return;
    case 'tafsir':
      if (typeof tafsir === 'undefined') return withText(() => action('tafsir'));
      return show(
        'Page ' + num,
        '<div class="translation">' +
          meanings[num]
            .map(
              ([ref]) =>
                '<p class="arabic tafsir" dir="rtl" lang="ar"><b dir="ltr">' +
                ref +
                '</b> ' +
                html(tafsir[ref]) +
                '</p>',
            )
            .join('') +
          '</div>' +
          btn('dismiss', 'Back to reading', 'primary'),
        'Tafsir al-Muyassar',
      );
    case 'verse':
      return verseEdit(str.slice(6));
    case 'saveVerse':
    case 'deleteVerse':
    case 'removeVerse':
    case 'goVerse': {
      const ref = str.slice(a.length + 1);
      if (!/^[1-9][0-9]{0,2}:[1-9][0-9]{0,2}$/.test(ref)) return;
      if (a === 'deleteVerse')
        return show(
          'Remove saved ayah?',
          '<p class="muted">This removes the bookmark and any note for ' +
            ref +
            '.</p>' +
            btn('removeVerse:' + ref, 'Remove ayah and note', 'primary') +
            btn('dismiss', 'Keep', 'secondary'),
        );
      if (a === 'goVerse') {
        openFree(pageForVerse(ref), +ref.split(':')[0], ref);
        return;
      }
      if (save('verse', { ref, saved: a === 'saveVerse', text: $('verseNote')?.value || '' })) {
        render(true);
        flash(a === 'saveVerse' ? 'Ayah saved.' : 'Removed from Saved.');
      }
      return;
    }
    case 'listen':
      return audioSheet();
    case 'showPlayer':
    case 'stream':
    case 'sound':
    case 'silence':
    case 'pause':
    case 'play':
      return playback(a);
    case 'history':
      return dayRecord(b);
    case 'retry':
      return resumeApp('');
    case 'cal':
      return calendarAction(b);
    case 'tool':
      return toolsAction(b);
    case 'lib':
      return libraryAction(b);
    case 'locate':
      waiting = true;
      $('gpsHelp').textContent = 'Finding your approximate location…';
      api('locate');
      return;
    case 'meaning':
      return meaning();
    case 'start':
      return chooseStart();
    case 'setstart':
      if (!$('startPage').reportValidity()) return;
      if (save('start', { previous: s.page, page: +$('startPage').value })) {
        render();
        flash('Reading place saved.');
      }
      return;
    case 'prayed':
      if (save('prayed', { index: i, day: s.day, on: !prayed(i) })) render(true);
      return;
    case 'slot':
      if (s.read[i]) return action('browse:' + s.read[i]);
      if (s.configured && i !== s.index)
        return show(
          names[i] + ' reading',
          '<p class="muted">' +
            (i < s.index
              ? 'Your unread page carried forward. There’s no extra reading to catch up on.'
              : 'Your next unread page will be here after ' + names[i] + '.') +
            '</p>' +
            btn('dismiss', 'Close', 'primary'),
          'Daily reading',
        );
      if (!s.page) return action('restart');
      return action('routine');
    case 'routine':
    case 'openReminder':
      return openMain(true, a === 'openReminder');
    case 'browse':
      return openFree(i);
    case 'leave':
      view = origin;
      break;
    case 'zoom':
      return printedView?.focus();
    case 'lens':
      return printedView?.control(b);
    case 'pageFit':
      if (['whole', 'frame', 'lines'].includes(b) && preference({ printFit: b })) {
        if (view === 'reader') return render();
        render(true);
        action('readSettings');
      }
      return;
    case 'reviewSetup':
      return readSetup();
    case 'saveSetup': {
      const first = !s.configured;
      if (!save('setup', pendingSetup)) return;
      view = 'today';
      render();
      if (first)
        return show(
          'Reading reminders',
          '<p class="muted">Receive an invitation five minutes after each prayer. You can adjust each delay separately or keep alerts off.</p>' +
            btn('enable', ic('bell') + 'Enable reminders', 'primary') +
            btn('later', 'Keep alerts off', 'link', '', 'style="width:100%"'),
          'Your page is ready',
        );
      return flash('Prayer times saved.');
    }
    case 'enable':
      if (save('alerts', { on: true })) {
        render();
        if (!s.allowed) api('permission');
      }
      return;
    case 'later':
      if (save('alerts', { on: false })) render();
      return;
    case 'pageGo':
      if ($('goPage').reportValidity()) action('browse:' + Number($('goPage').value));
      return;
    case 'permission':
    case 'notifications':
    case 'precise':
      api(a);
      return;
    case 'alerts':
      if (save('alerts', { on: !s.alerts })) {
        render(true);
        if (s.alerts && !s.allowed) api('permission');
      }
      return;
    case 'test':
      if (!s.allowed) return flash('Allow notifications first.');
      if (!s.page || done()) return flash('This reading is complete. Try after the next prayer.');
      return flash(
        api('test').posted
          ? 'Test sent. Tap the notification to open your page.'
          : 'Could not send. Check Android notification settings.',
      );
    case 'mark':
    case 'assign':
      if (view !== 'reader' || mode !== 'routine' || done() || !$('mark') || $('mark').disabled)
        return;
      if (!s.configured && a === 'mark')
        return show(
          'Which prayer was this for?',
          '<p class="muted">Save page ' +
            num +
            ' for one salah. Set prayer times to choose automatically.</p><div class="panel list">' +
            names
              .map((n, j) =>
                btn(
                  'assign:' + j,
                  glyph(n) +
                    '<strong class="fill">' +
                    n +
                    '</strong>' +
                    (s.read[j] ? 'Page ' + s.read[j] + ' read' : ic('right')),
                  'cell',
                  '',
                  s.read[j] ? 'disabled' : '',
                ),
              )
              .join('') +
            '</div>' +
            btn('advance', 'Just save my page', 'secondary'),
          'Daily reading',
        );
      lastPrayer = s.configured ? s.index : i;
      lastPage = num;
      if (
        !save('mark', {
          page: num,
          index: lastPrayer,
          slot: s.configured ? session : session.split('/')[0] + '/' + names[i],
        })
      ) {
        resumeApp('');
        return;
      }
      lastTicket = s.undoTicket;
      session = null;
      view = 'success';
      break;
    case 'list':
      period = i;
      pos = 0;
      view = 'adhkar';
      break;
    case 'item':
      pos = i;
      view = 'dhikr';
      break;
    case 'eveningPraise':
      if (preference({ plusTasbeeh: !s.options.plusTasbeeh })) {
        render(true);
        flash(
          s.options.plusTasbeeh
            ? 'Evening Tasbeeh added.'
            : 'Your original evening collection is active.',
        );
      }
      return;
    case 'adfind':
      return adfind();
    case 'size':
      savedDhikrLine = $('reading') ? rememberLine($('reading')) : null;
      return readingPreferences();
    case 'quiet': {
      const line = rememberLine($('reading'));
      if (preference({ quietAd: !s.options.quietAd })) {
        render(true);
        restoreLine(line);
        flash(
          s.options.quietAd
            ? 'Arabic focus on. Tap the arrows to show details.'
            : 'Reading details visible.',
        );
      }
      return;
    }
    case 'stepSize':
    case 'setsize':
      return updateReadingOptions('size', { size: i });
    case 'font':
      return updateReadingOptions('options', { data: { ...s.options, amiri: i === 1 } });
    case 'pref':
      return updateReadingOptions('options', { data: { ...s.options, [b]: !s.options[b] } });
    case 'target':
      if (
        target.id === 92 &&
        !period &&
        [10, 100].includes(i) &&
        countOf(target) <= i &&
        preference({ longTahleel: i === 100 })
      )
        render(true);
      return;
    case 'copyDhikr': {
      const contents = [
        target.title,
        target.repeatCount,
        target.arabic,
        target.transcription,
        target.english,
        target.reference,
      ].join('\n\n');
      return flash(
        api('copy', { text: contents }).error
          ? 'Could not copy this remembrance.'
          : 'Remembrance copied.',
      );
    }
    case 'begin':
      period = i;
      pos = Math.max(0, nextUnfinished(i));
      view = 'dhikr';
      break;
    case 'prevdhikr':
      pos = Math.max(0, pos - 1);
      break;
    case 'forward':
      pos = Math.min(dhikrs[period].length - 1, pos + 1);
      break;
    case 'count':
    case 'undo':
      return countAction(target, a === 'undo' ? -1 : 1);
    case 'finishdhikr':
      if (pos < dhikrs[period].length - 1) {
        pos++;
        break;
      }
      return finishDhikr();
    case 'about':
      return show(
        'Sources & credits',
        '<p class="muted">Madinah Mushaf · Hafs, King Fahd Glorious Quran Printing Complex. Framed edition standard39-2 via Quran.ws. English translation by Saheeh International from the original app. Arabic text, English and Tafsir al-Muyassar come from the original Spiritual Companion.</p><p class="muted">Morning and evening Adhkar from your original Fortress of the Muslim collection. Source notes and transliterations are reproduced as saved.</p><p class="muted">Prayer calculations by Batoul Apps’ Adhan Java. UI typefaces are DM Sans, Fraunces, Noto Naskh Arabic and Amiri.</p>' +
          btn('dismiss', 'Close', 'primary'),
      );
    case 'restart':
      return show(
        'Begin again?',
        '<p class="muted">Page 1 will be saved for ' +
          (s.configured ? (done() ? next() : now()) : 'your next reading') +
          '. Your completed readings for today stay in place.</p>' +
          btn('confirmrestart', 'Save page 1', 'primary'),
      );
    case 'confirmrestart':
      if (!save('restart')) return;
      view = 'today';
      break;
    case 'edit':
      tmp = { id: i, enabled: s.enabled[i], delay: s.delays[i] };
      return offset();
    case 'quick':
      tmp.delay = i;
      return offset();
    case 'toggle':
      tmp.enabled = !tmp.enabled;
      return offset();
    case 'more':
    case 'less':
      tmp.delay = Math.min(lastDelay(tmp.id), Math.max(0, tmp.delay + (a === 'more' ? 1 : -1)));
      return offset();
    case 'apply':
      if (tmp.enabled && !$('delay').checkValidity()) return $('delay').reportValidity();
      if (!save('delay', { index: tmp.id, delay: tmp.delay, on: tmp.enabled })) return;
      return render(true);
    case 'awake':
      if (preference({ keepAwake: !s.options.keepAwake })) render(true);
      return;
    case 'dark':
      if (!save('dark', { on: !s.dark })) return;
      return render(true);

    case 'dismiss':
      return dismiss();
  }
  render();
}
document.addEventListener('click', (e) => {
  if (e.target === modal) return dismiss();
  let el = e.target.closest('[data-act]');
  if (el && !el.disabled) action(el.dataset.act);
});
document.addEventListener('input', (e) => {
  const el = e.target;
  if (el.id !== 'delay') return;
  const valid = el.checkValidity(),
    value = el.valueAsNumber;
  if (valid) tmp.delay = value;
  $('at').textContent =
    valid || el.validity.rangeOverflow
      ? delayLabel(tmp.id, value)
      : 'Enter a whole number from 0 to ' + lastDelay(tmp.id) + '.';
  document.querySelectorAll('[data-act^="quick:"]').forEach((v) => {
    const selected = valid && Number(v.dataset.act.slice(6)) === tmp.delay;
    v.classList.toggle('on', selected);
    v.setAttribute('aria-pressed', String(selected));
  });
});

document.addEventListener('change', (e) => {
  const el = e.target;
  if (el.id === 'methodType') {
    $('auto').hidden = el.value === '1';
    $('fixed').hidden = el.value !== '1';
  }
  if (el.id === 'place') {
    waiting = false;
    let v = places[+el.value - 1];
    $('coords').hidden = +el.value !== places.length + 1;
    $('lat').value = v ? v[1] : '';
    $('lon').value = v ? v[2] : '';
    $('gpsHelp').textContent = 'Use your location once, or choose a nearby city.';
  }
  if (el.id === 'chapter' && +el.value) action('browse:' + chapters[+el.value - 1][1]);
});
document.addEventListener('input', (e) => {
  let el = e.target;
  if (el.id === 'lat' || el.id === 'lon') {
    waiting = false;
    $('place').value = places.length + 1;
  }
  if (el.id === 'startPage')
    $('pageLabel').textContent = info[+el.value]
      ? 'Page ' + +el.value + ' · ' + info[+el.value][0]
      : 'Choose a page from 1 to 604.';
});
function handleBack() {
  if (!modal.hidden) {
    dismiss();
    return true;
  }
  if (view === 'reader' && printedView?.full()) {
    printedView.focus();
    return true;
  }
  if (view === 'reader') action('leave');
  else if (view === 'dhikr') action('adhkar');
  else if (view === 'setup') action(setupFrom);
  else if (view === 'reminders') action(reminderFrom);
  else if (view === 'other') action('settings');
  else if (view === 'qibla') action('prayer');
  else if (view === 'today') return false;
  else action('today');
  return true;
}
function resumeApp(slot) {
  const old = s;
  let result = api('state');
  if (result.error) {
    flash(result.error);
    if (!s.configured) {
      screenEl.innerHTML =
        '<div class="pad"><h2>Unable to open saved data</h2>' +
        btn('retry', 'Try again', 'primary') +
        '</div>';
    }
    return;
  }
  applyState(result);
  if (window.refreshBook) refreshBook();
  if (slot) {
    $('banner').hidden = true;
    if (s.slot === slot && s.page && !done()) {
      action('openReminder');
      return;
    }
    view = 'today';
    render();
    flash('Showing your current reading.');
    return;
  }
  if (!old.slot) {
    view = 'today';
    render();
    return;
  }
  if (old.slot !== s.slot && view !== 'setup') {
    if (view === 'reader' && mode === 'routine' && s.page === num && !done()) {
      session = s.slot;
      const label = document.querySelector('.reader .bar .fine');
      if (label)
        label.textContent = (s.configured ? 'After ' + now() : 'Daily reading') + ' · Page ' + num;
      if (modal.querySelector('[data-act^="assign:"]')) dismiss();
      flash(
        'Page ' +
          num +
          ' is still yours to read.' +
          (s.configured ? ' It now counts for ' + now() + '.' : ''),
      );
      return;
    }
    if ((view === 'reader' && mode !== 'routine') || (view === 'dhikr' && old.day === s.day))
      return;
    if (['reader', 'success'].includes(view)) view = 'today';
    render();
    return;
  }
  if (
    modal.hidden &&
    (view === 'other' ||
      view === 'reminders' ||
      view === 'prayer' ||
      (view === 'today' && s.today !== old.today) ||
      (view === 'today' && JSON.stringify(old.minutes) !== JSON.stringify(s.minutes)))
  )
    render(true);
}
document.addEventListener('keydown', (e) => {
  if (e.key === 'Escape') handleBack();
});
resumeApp('');
